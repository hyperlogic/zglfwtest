const std = @import("std");
const Io = std.Io;
const zglfw = @import("zglfw");
const zopengl = @import("zopengl");
const gl = zopengl.bindings;
const zglfwtest = @import("zglfwtest");
const math = @import("math/root.zig");
const render = @import("render/root.zig");
const LightingParams = render.LightingParams;
const MeshBuilder = render.MeshBuilder;
const RenderParams = render.RenderParams;
const Mesh = render.Mesh;
const FlyCam = @import("FlyCam.zig");
const gltf = @import("render/gltf.zig");
const uber = @import("render/uber_material.zig");
const UberMaterialCache = uber.UberMaterialCache;
const UberMaterialKey = uber.UberMaterialKey;
const UberMaterial = uber.UberMaterial;

var arena_buf: [10 * 1024 * 1024]u8 = undefined;
var arena_fba: std.heap.FixedBufferAllocator = .init(&arena_buf);

/// Non-indexed triangles for an x, y, z axes gizmo. Each axis is a cylinder capped with a cone.
/// Front faces are counter-clockwise.
const AxesGeometry = struct {
    const Vec3f = math.Vec3f;
    const Vec4f = math.Vec4f;

    const num_segments = 24;
    const cylinder_radius = 0.03;
    const cylinder_length = 0.8;
    const cone_radius = 0.08;
    const cone_length = 0.2;

    // per segment: cylinder side (2 tris), cylinder cap, cone side, cone base
    const verts_per_axis = num_segments * 5 * 3;
    const num_verts = 3 * verts_per_axis;

    positions: [num_verts]Vec3f = undefined,
    normals: [num_verts]Vec3f = undefined,
    colors: [num_verts]Vec4f = undefined,
    len: usize = 0,

    fn init() AxesGeometry {
        var self = AxesGeometry{};
        // cross(u, v) == dir for each axis
        self.addAxis(Vec3f.x_axis, Vec3f.y_axis, Vec3f.z_axis, Vec4f.init(1, 0, 0, 1));
        self.addAxis(Vec3f.y_axis, Vec3f.z_axis, Vec3f.x_axis, Vec4f.init(0, 1, 0, 1));
        self.addAxis(Vec3f.z_axis, Vec3f.x_axis, Vec3f.y_axis, Vec4f.init(0, 0, 1, 1));
        std.debug.assert(self.len == num_verts);
        return self;
    }

    fn addAxis(self: *AxesGeometry, dir: Vec3f, u: Vec3f, v: Vec3f, color: Vec4f) void {
        const back = dir.neg();
        const cone_base = dir.mulScalar(cylinder_length);
        const tip = dir.mulScalar(cylinder_length + cone_length);

        for (0..num_segments) |i| {
            const r0 = radial(u, v, @floatFromInt(i));
            const r1 = radial(u, v, @floatFromInt(i + 1));
            const r_mid = radial(u, v, @as(f32, @floatFromInt(i)) + 0.5);

            // cylinder side
            const b0 = r0.mulScalar(cylinder_radius);
            const b1 = r1.mulScalar(cylinder_radius);
            const t0 = b0.add(cone_base);
            const t1 = b1.add(cone_base);
            self.addTriangle(.{ b0, b1, t1 }, .{ r0, r1, r1 }, color);
            self.addTriangle(.{ b0, t1, t0 }, .{ r0, r1, r0 }, color);

            // cylinder cap at the origin
            self.addTriangle(.{ Vec3f.zero, b1, b0 }, .{ back, back, back }, color);

            // cone side
            const c0 = r0.mulScalar(cone_radius).add(cone_base);
            const c1 = r1.mulScalar(cone_radius).add(cone_base);
            self.addTriangle(
                .{ c0, c1, tip },
                .{ coneNormal(r0, dir), coneNormal(r1, dir), coneNormal(r_mid, dir) },
                color,
            );

            // cone base
            self.addTriangle(.{ cone_base, c1, c0 }, .{ back, back, back }, color);
        }
    }

    fn radial(u: Vec3f, v: Vec3f, segment: f32) Vec3f {
        const angle = segment * (2.0 * std.math.pi / @as(f32, num_segments));
        return u.mulScalar(@cos(angle)).add(v.mulScalar(@sin(angle)));
    }

    fn coneNormal(r: Vec3f, dir: Vec3f) Vec3f {
        return r.mulScalar(cone_length).add(dir.mulScalar(cone_radius)).unit();
    }

    fn addTriangle(self: *AxesGeometry, positions: [3]Vec3f, normals: [3]Vec3f, color: Vec4f) void {
        for (positions, normals) |p, n| {
            self.positions[self.len] = p;
            self.normals[self.len] = n;
            self.colors[self.len] = color;
            self.len += 1;
        }
    }
};

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    const arena = arena_fba.allocator();

    // Accessing command line arguments:
    const args = try init.minimal.args.toSlice(arena);
    for (args) |arg| {
        std.log.info("arg: {s}", .{arg});
    }

    _ = zglfw.setErrorCallback(onGlfwError);

    try zglfw.init();
    defer zglfw.terminate();

    zglfw.windowHint(.context_version_major, 4);
    zglfw.windowHint(.context_version_minor, 1);
    zglfw.windowHint(.opengl_profile, .opengl_core_profile);
    zglfw.windowHint(.opengl_forward_compat, true);
    zglfw.windowHint(.client_api, .opengl_api);
    zglfw.windowHint(.srgb_capable, true);

    const window = try zglfw.createWindow(600, 600, "zig-gamedev: minimal_glfw_gl", null, null);
    defer zglfw.destroyWindow(window);

    // The OpenGL context must be current on this thread, otherwise
    // swapBuffers() is a no-op and on Wayland the surface never gets a
    // buffer, so the compositor never shows the window.
    zglfw.makeContextCurrent(window);
    zglfw.swapInterval(1);

    try zopengl.loadCoreProfile(zglfw.getProcAddress, 4, 1);
    gl.enable(gl.DEPTH_TEST);

    // shaders output linear color, the framebuffer converts it to sRGB
    gl.enable(gl.FRAMEBUFFER_SRGB);

    // shaders output pre-multiplied alpha
    gl.enable(gl.BLEND);
    gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);

    var uber_material_cache = UberMaterialCache.init(gpa);
    defer uber_material_cache.deinit();

    // TODO: REMOVE
    const uber_key = UberMaterialKey{};
    const uber_prog = try uber_material_cache.getOrPut(uber_key);
    const uber_mat = UberMaterial.init(uber_key, uber_prog);
    try uber_mat.bind();

    const axes = AxesGeometry.init();

    var mesh_builder = MeshBuilder.init();
    defer mesh_builder.deinit();
    mesh_builder.setPositions(&axes.positions);
    mesh_builder.setNormals(&axes.normals);
    mesh_builder.setColors(&axes.colors);
    var mesh = try mesh_builder.build(gpa, &uber_material_cache, .{});
    defer mesh.deinit();
    // white, non-metallic material; the vertex colors tint it per axis
    mesh.uber_mat.base_color_factor = math.Vec4f.one;
    mesh.uber_mat.metallic_factor = 0;

    var flycam = FlyCam.init(
        math.Vec3f.init(0, 1, 0), // world_up
        math.Vec3f.init(0, 0, 10), // pos
        math.Quatf.identity, // rot
        10.0, // speed
        1.0, // rot_speed
    );

    const exe_dir = try std.process.executableDirPathAlloc(init.io, arena);
    const scene_path = try std.fs.path.join(arena, &.{ exe_dir, "mesh", "test_scene.glb" });
    var load_result = try gltf.load(init.io, gpa, arena, &uber_material_cache, scene_path);
    defer load_result.deinit();
    const hier = &load_result.hierarchy;
    for (0..hier.len) |i| {
        std.log.info("hier[{d}]", .{i});
        std.log.info("    name = {s}", .{hier.names.items[i] orelse "(unamed)"});
        std.log.info("    parent_index = {d}", .{hier.parent_indices.items[i]});
        std.log.info("    rel_mat = {f}", .{hier.rel_mats.items[i]});
    }

    var last_time = zglfw.getTime();
    while (!window.shouldClose()) {
        arena_fba.reset();

        const now = zglfw.getTime();
        const dt: f32 = @min(@as(f32, @floatCast(now - last_time)), 0.1);
        last_time = now;

        zglfw.pollEvents();

        var left_stick = math.Vec2f.splat(0);
        var right_stick = math.Vec2f.splat(0);

        if (window.getKey(.w) == .press) {
            left_stick.y += 1;
        }
        if (window.getKey(.a) == .press) {
            left_stick.x -= 1;
        }
        if (window.getKey(.s) == .press) {
            left_stick.y -= 1;
        }
        if (window.getKey(.d) == .press) {
            left_stick.x += 1;
        }
        if (window.getKey(.left) == .press) {
            right_stick.x -= 1;
        }
        if (window.getKey(.right) == .press) {
            right_stick.x += 1;
        }
        if (window.getKey(.up) == .press) {
            right_stick.y += 1;
        }
        if (window.getKey(.down) == .press) {
            right_stick.y -= 1;
        }
        if (window.getKey(.escape) == .press) {
            window.setShouldClose(true);
        }

        flycam.process(left_stick, right_stick, 0.0, 0.0, dt);

        const fb_size = window.getFramebufferSize();
        gl.viewport(0, 0, fb_size[0], fb_size[1]);
        const width: f32 = @floatFromInt(fb_size[0]);
        const height: f32 = @floatFromInt(fb_size[1]);
        const aspect = width / height;
        const near = 0.01;
        const far = 1000.0;
        const proj_mat = math.Mat4f.initPerspective(std.math.degreesToRadians(45), aspect, near, far);

        const color = [_]f32{ 0.0, 0.0, 0.0, 1.0 };
        gl.clearBufferfv(gl.COLOR, 0, &color);
        const depth = [_]f32{1.0};
        gl.clearBufferfv(gl.DEPTH, 0, &depth);

        const r_params = RenderParams{
            .camera_mat = flycam.camera_mat,
            .proj_mat = proj_mat,
            .viewport = math.Vec4f.init(0.0, 0.0, @floatFromInt(fb_size[0]), @floatFromInt(fb_size[1])),
            .near_far = math.Vec2f.init(near, far),
        };

        const l_params = LightingParams{};

        try mesh.drawArrays(r_params, l_params, null);

        for (load_result.meshes.items) |m| {
            try m.drawElements(r_params, l_params, hier);
        }

        render.checkError("end render");

        window.swapBuffers();
    }
    zglfw.pollEvents(); // flush Wayland queue before terminate
}

fn onGlfwError(code: zglfw.ErrorCode, desc: ?[*:0]const u8) callconv(.c) void {
    std.log.err("glfw error {d}: {s}", .{ code, desc orelse "" });
}

test {
    // Reference the math modules so their tests are analyzed and run.
    _ = .{
        math.Aabbf,
        math.Mat3f,
        math.Mat4f,
        math.Vec3f,
        math.Vec3f,
        math.Vec4f,
        math.Quatf,
        math.Xformf,
    };
    _ = .{FlyCam};
    _ = .{ gltf, uber };
    _ = .{
        render.Image,
        render.Hierarchy,
        render.Mesh,
        render.MeshBuilder,
        render.Program,
        render.RenderParams,
        render.Texture,
        render.Vao,
    };
}

test "simple test" {
    const gpa = std.testing.allocator;
    var list: std.ArrayList(i32) = .empty;
    defer list.deinit(gpa); // Try commenting this out and see if zig detects the memory leak!
    try list.append(gpa, 42);
    try std.testing.expectEqual(@as(i32, 42), list.pop());
}

test "fuzz example" {
    try std.testing.fuzz({}, testOne, .{});
}

fn testOne(context: void, smith: *std.testing.Smith) !void {
    _ = context;
    // Try command `zig build test --fuzz -Doptimize=ReleaseFast` to see if it manages to fail this test case!

    const gpa = std.testing.allocator;
    var list: std.ArrayList(u8) = .empty;
    defer list.deinit(gpa);
    while (!smith.eos()) switch (smith.value(enum { add_data, dup_data })) {
        .add_data => {
            const slice = try list.addManyAsSlice(gpa, smith.value(u4));
            smith.bytes(slice);
        },
        .dup_data => {
            if (list.items.len == 0) continue;
            if (list.items.len > std.math.maxInt(u32)) return error.SkipZigTest;
            const len = smith.valueRangeAtMost(u32, 1, @min(32, list.items.len));
            const off = smith.valueRangeAtMost(u32, 0, @intCast(list.items.len - len));
            try list.appendSlice(gpa, list.items[off..][0..len]);
            try std.testing.expectEqualSlices(
                u8,
                list.items[off..][0..len],
                list.items[list.items.len - len ..],
            );
        },
    };
}
