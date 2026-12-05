const std = @import("std");
const Io = std.Io;
const zglfw = @import("zglfw");
const zopengl = @import("zopengl");
const gl = zopengl.bindings;
const zglfwtest = @import("zglfwtest");
const math = @import("math/root.zig");
const render = @import("render/root.zig");
const Program = render.Program;
const Vao = render.Vao;
const FlyCam = @import("flycam.zig").FlyCam;
const loadGltf = @import("render/load_gltf.zig").loadGltf;

const vert_shader_source = @embedFile("shader/vert.glsl");
const frag_shader_source = @embedFile("shader/frag.glsl");

var arena_buf: [10 * 1024 * 1024]u8 = undefined;
var arena_fba: std.heap.FixedBufferAllocator = .init(&arena_buf);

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

    const window = try zglfw.createWindow(600, 600, "zig-gamedev: minimal_glfw_gl", null, null);
    defer zglfw.destroyWindow(window);

    // The OpenGL context must be current on this thread, otherwise
    // swapBuffers() is a no-op and on Wayland the surface never gets a
    // buffer, so the compositor never shows the window.
    zglfw.makeContextCurrent(window);
    zglfw.swapInterval(1);

    try zopengl.loadCoreProfile(zglfw.getProcAddress, 4, 1);

    // setup your graphics context here
    const prog = try Program.create(gpa, .{ .vert = vert_shader_source, .frag = frag_shader_source });
    defer prog.destroy();
    render.checkError("after get uniform loc");

    const positions = [_]math.Vec3f{
        math.Vec3f.init(0, 0, 0), math.Vec3f.init(1, 0, 0),
        math.Vec3f.init(0, 0, 0), math.Vec3f.init(0, 1, 0),
        math.Vec3f.init(0, 0, 0), math.Vec3f.init(0, 0, 1),
    };

    const colors = [_]math.Vec4f{
        math.Vec4f.init(1, 0, 0, 1), math.Vec4f.init(1, 0, 0, 1),
        math.Vec4f.init(0, 1, 0, 1), math.Vec4f.init(0, 1, 0, 1),
        math.Vec4f.init(0, 0, 1, 1), math.Vec4f.init(0, 0, 1, 1),
    };

    var flycam = FlyCam.init(
        math.Vec3f.init(1, 0, 0), // world_up
        math.Vec3f.init(0, 0, 10), // pos
        math.Quatf.identity, // rot
        10.0, // speed
        1.0, // rot_speed
    );

    const vao = try Vao.create(gpa);
    defer vao.destroy();

    const positions_array_buffer = render.createArrayBuffer(math.Vec3f, &positions);
    const position_var = try prog.getActiveAttrib("position");
    try vao.setAttribBuffer(position_var, positions_array_buffer);

    const colors_array_buffer = render.createArrayBuffer(math.Vec4f, &colors);
    const color_var = try prog.getActiveAttrib("color");
    try vao.setAttribBuffer(color_var, colors_array_buffer);

    const exe_dir = try std.process.executableDirPathAlloc(init.io, arena);
    const ybot_path = try std.fs.path.join(arena, &.{ exe_dir, "mesh", "ybot.glb" });
    const hier = try loadGltf(gpa, arena, ybot_path);
    for (0..hier.len) |i| {
        std.log.info("hier[{d}]", .{i});
        std.log.info("    name = {s}", .{hier.names.items[i] orelse "(unamed)"});
        std.log.info("    parent_index = {d}", .{hier.parent_indices.items[i]});
        std.log.info("    rel_mat = {f}", .{hier.rel_mats.items[i]});
    }
    defer hier.destroy();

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
        const proj_mat = math.Mat4f.initPerspective(std.math.degreesToRadians(45), aspect, 0.01, 1000.0);

        const color = [_]f32{ 0.0, 0.0, 0.0, 1.0 };
        gl.clearBufferfv(gl.COLOR, 0, &color);

        const cam_mat = flycam.camera_mat;
        const view_mat = cam_mat.orthoInverse();
        const model_view_proj_mat = proj_mat.mul(view_mat);

        prog.bind();
        vao.bind();
        try prog.setUniformMat4f("model_view_proj_mat", model_view_proj_mat);
        gl.drawArrays(gl.LINES, 0, @intCast(positions.len));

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
    _ = .{ math.Vec3f, math.Vec3f, math.Vec4f, math.Quatf, math.Mat3f, math.Mat4f, math.Aabbf, math.Xformf };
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
