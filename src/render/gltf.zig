const std = @import("std");
const c = @import("cgltf");
const Hierarchy = @import("Hierarchy.zig");
const Image = @import("Image.zig");
const Mesh = @import("Mesh.zig");
const MeshBuilder = @import("MeshBuilder.zig");
const Texture = @import("Texture.zig");
const math = @import("../math/root.zig");

const uber_material = @import("uber_material.zig");
const UberMaterial = uber_material.UberMaterial;
const UberMaterialCache = uber_material.UberMaterialCache;
const UberMaterialKey = uber_material.UberMaterialKey;

const Vec2f = math.Vec2f;
const Vec3f = math.Vec3f;
const Vec4f = math.Vec4f;
const Quatf = math.Quatf;
const Mat4f = math.Mat4f;

fn checkGltfResult(result: c.cgltf_result) !void {
    return switch (result) {
        c.cgltf_result_success => {},
        c.cgltf_result_data_too_short => error.DataTooShort,
        c.cgltf_result_unknown_format => error.UnknownFormat,
        c.cgltf_result_invalid_json => error.InvalidJson,
        c.cgltf_result_invalid_gltf => error.InvalidGltf,
        c.cgltf_result_invalid_options => error.InvalidOptions,
        c.cgltf_result_file_not_found => error.FileNotFound,
        c.cgltf_result_io_error => error.IoError,
        c.cgltf_result_out_of_memory => error.OutOfMemory,
        c.cgltf_result_legacy_gltf => error.LegacyGltf,
        c.cgltf_result_max_enum => error.MaxEnum,
        else => error.Unknown,
    };
}

fn extractNodeMat(node: *const c.cgltf_node) Mat4f {
    var m: [16]c.cgltf_float = undefined;
    c.cgltf_node_transform_local(node, &m);
    return Mat4f.init(
        Vec4f.init(m[0], m[1], m[2], m[3]),
        Vec4f.init(m[4], m[5], m[6], m[7]),
        Vec4f.init(m[8], m[9], m[10], m[11]),
        Vec4f.init(m[12], m[13], m[14], m[15]),
    );
}

fn buildHierarchy(
    hier: *Hierarchy,
    node_to_idx_map: *std.AutoHashMap(*c.cgltf_node, i64),
    node: *c.cgltf_node,
) !void {
    var parent_idx: i64 = -1;
    if (node.parent) |parent| {
        parent_idx = node_to_idx_map.get(parent) orelse return error.ParentNotFound;
    }

    const node_name: []const u8 = if (node.name != null) std.mem.span(node.name) else "<unnamed>";
    const rel_mat = extractNodeMat(node);
    const idx = try hier.addNode(parent_idx, node_name, rel_mat);
    try node_to_idx_map.put(node, idx);
    if (node.children != null) {
        for (node.children[0..node.children_count]) |child| {
            try buildHierarchy(hier, node_to_idx_map, child);
        }
    }
}

fn logAccessor(acc: *c.cgltf_accessor) void {
    const name: []const u8 = if (acc.name != null) std.mem.span(acc.name) else "<unnamed>";
    std.log.info("        name = {s}", .{name});
    var tmp: []const u8 = "<unknown>";
    switch (acc.component_type) {
        c.cgltf_component_type_invalid => tmp = "invalid",
        c.cgltf_component_type_r_8 => tmp = "i8", // BYTE
        c.cgltf_component_type_r_8u => tmp = "u8", // UNSIGNED_BYTE
        c.cgltf_component_type_r_16 => tmp = "i16", // SHORT
        c.cgltf_component_type_r_16u => tmp = "u16", // UNSIGNED_SHORT
        c.cgltf_component_type_r_32u => tmp = "u32", // UNSIGNED_INT
        c.cgltf_component_type_r_32f => tmp = "f32", // FLOAT
        else => {},
    }
    std.log.info("        component_type = {s}", .{tmp});
    std.log.info("        normalized = {s}", .{if (acc.normalized != 0) "true" else "false"});
    tmp = "<unknown>";
    switch (acc.type) {
        c.cgltf_type_invalid => tmp = "invalid",
        c.cgltf_type_scalar => tmp = "scalar",
        c.cgltf_type_vec2 => tmp = "vec2",
        c.cgltf_type_vec3 => tmp = "vec3",
        c.cgltf_type_vec4 => tmp = "vec4",
        c.cgltf_type_mat2 => tmp = "mat2",
        c.cgltf_type_mat3 => tmp = "mat3",
        c.cgltf_type_mat4 => tmp = "mat4",
        else => {},
    }
    std.log.info("        type = {s}", .{tmp});
    std.log.info("        offset = {d}", .{acc.offset});
    std.log.info("        stride = {d}", .{acc.stride});
}

/// Caller owns the returned slice.
fn unpackVec(comptime T: type, allocator: std.mem.Allocator, acc: *const c.cgltf_accessor) ![]T {
    const expected_type, const num_components = switch (T) {
        Vec2f => .{ c.cgltf_type_vec2, 2 },
        Vec3f => .{ c.cgltf_type_vec3, 3 },
        else => @compileError("unsupported vector type"),
    };
    if (acc.type != expected_type) {
        std.log.err("Expected a vec{d} accessor, got type {d}", .{ num_components, acc.type });
        return error.UnexpectedAccessorType;
    }
    const result = try allocator.alloc(T, acc.count);
    errdefer allocator.free(result);
    const num_floats = result.len * num_components;
    const num_unpacked = c.cgltf_accessor_unpack_floats(acc, @ptrCast(result.ptr), num_floats);
    if (num_unpacked != num_floats) {
        std.log.err("Failed to unpack floats, expected {d} got {d}", .{ num_floats, num_unpacked });
        return error.UnpackFloatsFailed;
    }
    return result;
}

fn samplerParams(maybe_sampler: ?*const c.cgltf_sampler) !Texture.Params {
    var params = Texture.Params{
        .min_filter = .linear_mipmap_linear,
        .mag_filter = .linear,
        .s_wrap = .repeat,
        .t_wrap = .repeat,
    };
    const sampler = maybe_sampler orelse return params;
    params.min_filter = switch (sampler.min_filter) {
        c.cgltf_filter_type_undefined => params.min_filter,
        c.cgltf_filter_type_nearest => .nearest,
        c.cgltf_filter_type_linear => .linear,
        c.cgltf_filter_type_nearest_mipmap_nearest => .nearest_mipmap_nearest,
        c.cgltf_filter_type_linear_mipmap_nearest => .linear_mipmap_nearest,
        c.cgltf_filter_type_nearest_mipmap_linear => .nearest_mipmap_linear,
        c.cgltf_filter_type_linear_mipmap_linear => .linear_mipmap_linear,
        else => return error.InvalidSampler,
    };
    params.mag_filter = switch (sampler.mag_filter) {
        c.cgltf_filter_type_undefined => params.mag_filter,
        c.cgltf_filter_type_nearest => .nearest,
        c.cgltf_filter_type_linear => .linear,
        else => return error.InvalidSampler,
    };
    params.s_wrap = try wrapType(sampler.wrap_s);
    params.t_wrap = try wrapType(sampler.wrap_t);
    return params;
}

fn wrapType(wrap_mode: c.cgltf_wrap_mode) !Texture.WrapType {
    return switch (wrap_mode) {
        c.cgltf_wrap_mode_repeat => .repeat,
        c.cgltf_wrap_mode_mirrored_repeat => .mirrored_repeat,
        c.cgltf_wrap_mode_clamp_to_edge => .clamp_to_edge,
        else => error.InvalidSampler,
    };
}

fn loadImage(
    io: std.Io,
    gpa: std.mem.Allocator,
    arena: std.mem.Allocator,
    gltf_filename: []const u8,
    image: *const c.cgltf_image,
    is_srgb: bool,
) !Image {
    if (image.buffer_view != null) {
        const bytes = c.cgltf_buffer_view_data(image.buffer_view);
        if (bytes == null) return error.MissingImageData;
        return Image.initBytes(bytes[0..image.buffer_view.*.size], is_srgb);
    }
    if (image.uri == null) return error.MissingImageData;
    if (std.mem.startsWith(u8, std.mem.span(image.uri), "data:")) {
        std.log.err("images embedded as data: uris are not supported", .{});
        return error.UnsupportedImageUri;
    }

    // cgltf_decode_uri decodes percent escapes in place
    const uri = try arena.dupeSentinel(u8, std.mem.span(image.uri), 0);
    const uri_len = c.cgltf_decode_uri(uri.ptr);
    const dir = std.fs.path.dirname(gltf_filename) orelse ".";
    const path = try std.fs.path.join(arena, &.{ dir, uri[0..uri_len] });
    return Image.initFile(io, gpa, path, is_srgb);
}

/// Returns one Texture per glTF texture, in the same order.
/// Caller owns the returned slice and the textures in it.
fn loadTextures(
    io: std.Io,
    gpa: std.mem.Allocator,
    arena: std.mem.Allocator,
    filename: []const u8,
    data: *const c.cgltf_data,
) ![]Texture {
    const num_textures: usize = data.textures_count;
    const textures = try gpa.alloc(Texture, num_textures);
    errdefer gpa.free(textures);
    if (num_textures == 0) return textures;

    // Color textures are sRGB, everything else is linear.
    const Usage = struct { color: bool = false, linear: bool = false };
    const usages = try arena.alloc(Usage, num_textures);
    @memset(usages, .{});
    if (data.materials != null) {
        for (data.materials[0..data.materials_count]) |*mat| {
            const pbr = &mat.pbr_metallic_roughness;
            for ([_]*const c.cgltf_texture_view{ &pbr.base_color_texture, &mat.emissive_texture }) |view| {
                if (view.texture != null) usages[c.cgltf_texture_index(data, view.texture)].color = true;
            }
            for ([_]*const c.cgltf_texture_view{ &pbr.metallic_roughness_texture, &mat.normal_texture, &mat.occlusion_texture }) |view| {
                if (view.texture != null) usages[c.cgltf_texture_index(data, view.texture)].linear = true;
            }
        }
    }

    var num_loaded: usize = 0;
    errdefer for (textures[0..num_loaded]) |tex| tex.deinit();
    for (data.textures[0..num_textures], usages, textures, 0..) |*gltf_tex, usage, *tex, i| {
        if (usage.color and usage.linear) {
            std.log.warn("texture {d} is used as both color and linear data, treating it as sRGB", .{i});
        }
        if (gltf_tex.image == null) {
            std.log.err("texture {d} has no png or jpeg image", .{i});
            return error.UnsupportedImage;
        }
        const params = try samplerParams(gltf_tex.sampler);
        var image = try loadImage(io, gpa, arena, filename, gltf_tex.image, usage.color);
        defer image.deinit();
        tex.* = try Texture.initImage(image, params);
        num_loaded += 1;
    }
    return textures;
}

fn viewUvIndex(view: *const c.cgltf_texture_view) i32 {
    if (view.has_transform != 0 and view.transform.has_texcoord != 0) {
        return view.transform.texcoord;
    }
    return view.texcoord;
}

/// True if there is a texture and the mesh has the uvs needed to sample it.
fn canUseTexture(view: *const c.cgltf_texture_view, has_uv0: bool, name: []const u8) bool {
    if (view.texture == null) return false;
    const uv_index = viewUvIndex(view);
    if (uv_index != 0) {
        std.log.warn("{s}: TEXCOORD_{d} is not supported, skipping texture", .{ name, uv_index });
        return false;
    }
    if (!has_uv0) {
        std.log.warn("{s}: mesh has no TEXCOORD_0, skipping texture", .{name});
        return false;
    }
    return true;
}

/// The shader features needed by a material.
fn materialKey(maybe_mat: ?*const c.cgltf_material, has_uv0: bool) UberMaterialKey {
    var key = UberMaterialKey{};
    const mat = maybe_mat orelse return key;
    const name: []const u8 = if (mat.name != null) std.mem.span(mat.name) else "<unnamed>";
    const pbr = &mat.pbr_metallic_roughness;
    if (mat.has_pbr_metallic_roughness != 0) {
        if (canUseTexture(&pbr.base_color_texture, has_uv0, name)) {
            key.has_base_texture = true;
            key.has_base_texture_uv_transform = pbr.base_color_texture.has_transform != 0;
        }
        if (canUseTexture(&pbr.metallic_roughness_texture, has_uv0, name)) {
            key.has_metallic_roughness_texture = true;
            key.has_metallic_roughness_texture_uv_transform = pbr.metallic_roughness_texture.has_transform != 0;
        }
    }
    if (canUseTexture(&mat.emissive_texture, has_uv0, name)) {
        key.has_emissive_texture = true;
        key.has_emissive_texture_uv_transform = mat.emissive_texture.has_transform != 0;
    }
    return key;
}

/// Sets the texture fields of an UberMaterial, prefix is "base_color", "metallic_roughness" or "emissive_color".
fn applyTexture(
    comptime prefix: []const u8,
    uber_mat: *UberMaterial,
    data: *const c.cgltf_data,
    textures: []const Texture,
    view: *const c.cgltf_texture_view,
) void {
    @field(uber_mat, prefix ++ "_tex") = textures[c.cgltf_texture_index(data, view.texture)];
    @field(uber_mat, prefix ++ "_uv_index") = viewUvIndex(view);
    if (view.has_transform != 0) {
        const t = &view.transform;
        @field(uber_mat, prefix ++ "_uv_offset") = Vec2f.init(t.offset[0], t.offset[1]);
        @field(uber_mat, prefix ++ "_uv_scale") = Vec2f.init(t.scale[0], t.scale[1]);
        @field(uber_mat, prefix ++ "_uv_rotation") = t.rotation;
    }
}

/// uber_mat must have been built with the key from materialKey().
fn applyMaterial(
    uber_mat: *UberMaterial,
    data: *const c.cgltf_data,
    textures: []const Texture,
    maybe_mat: ?*const c.cgltf_material,
) void {
    const mat = maybe_mat orelse return;
    if (mat.has_pbr_metallic_roughness != 0) {
        const pbr = &mat.pbr_metallic_roughness;
        const color = pbr.base_color_factor;
        uber_mat.base_color_factor = Vec4f.init(color[0], color[1], color[2], color[3]);
        uber_mat.metallic_factor = pbr.metallic_factor;
        uber_mat.roughness_factor = pbr.roughness_factor;
        if (uber_mat.key.has_base_texture) {
            applyTexture("base_color", uber_mat, data, textures, &pbr.base_color_texture);
        }
        if (uber_mat.key.has_metallic_roughness_texture) {
            applyTexture("metallic_roughness", uber_mat, data, textures, &pbr.metallic_roughness_texture);
        }
    }
    const strength = if (mat.has_emissive_strength != 0) mat.emissive_strength.emissive_strength else 1;
    const emissive = mat.emissive_factor;
    uber_mat.emissive_color_factor = Vec3f.init(emissive[0], emissive[1], emissive[2]).mulScalar(strength);
    if (uber_mat.key.has_emissive_texture) {
        applyTexture("emissive_color", uber_mat, data, textures, &mat.emissive_texture);
    }
}

/// Appends one Mesh per primitive to meshes.
fn buildMeshes(
    gpa: std.mem.Allocator,
    arena: std.mem.Allocator,
    uber_material_cache: *UberMaterialCache,
    data: *const c.cgltf_data,
    textures: []const Texture,
    mesh: *c.cgltf_mesh,
    hier_idx: usize,
    meshes: *std.ArrayList(Mesh),
) !void {
    try meshes.ensureUnusedCapacity(gpa, mesh.primitives_count);
    const name: []const u8 = if (mesh.*.name != null) std.mem.span(mesh.*.name) else "<unnamed>";
    std.log.info("buildMeshes({s})", .{name});
    for (mesh.primitives[0..mesh.primitives_count]) |prim| {
        var builder = MeshBuilder.init();
        defer builder.deinit();
        for (prim.attributes[0..prim.attributes_count]) |attrib| {
            switch (attrib.type) {
                c.cgltf_attribute_type_position => {
                    std.log.info("    position[{d}]", .{attrib.index});
                    logAccessor(attrib.data);
                    const positions = try unpackVec(Vec3f, arena, attrib.data);
                    defer arena.free(positions);
                    builder.setPositions(positions);
                },
                c.cgltf_attribute_type_normal => {
                    std.log.info("    normal[{d}]", .{attrib.index});
                    logAccessor(attrib.data);
                    const normals = try unpackVec(Vec3f, arena, attrib.data);
                    defer arena.free(normals);
                    builder.setNormals(normals);
                },
                c.cgltf_attribute_type_tangent => {
                    std.log.info("    tangent[{d}]", .{attrib.index});
                    logAccessor(attrib.data);
                },
                c.cgltf_attribute_type_texcoord => {
                    std.log.info("    texcoord[{d}]", .{attrib.index});
                    logAccessor(attrib.data);
                    if (attrib.index == 0) {
                        const uvs = try unpackVec(Vec2f, arena, attrib.data);
                        defer arena.free(uvs);
                        builder.setUvs(uvs);
                    }
                },
                c.cgltf_attribute_type_color => {
                    std.log.info("    color[{d}]", .{attrib.index});
                    logAccessor(attrib.data);
                },
                c.cgltf_attribute_type_joints => {
                    std.log.info("    joints[{d}]", .{attrib.index});
                    logAccessor(attrib.data);
                },
                c.cgltf_attribute_type_weights => {
                    std.log.info("    weights[{d}]", .{attrib.index});
                    logAccessor(attrib.data);
                },
                c.cgltf_attribute_type_custom => {
                    std.log.info("    custom[{d}]", .{attrib.index});
                    logAccessor(attrib.data);
                },
                else => unreachable,
            }
        }
        if (prim.type == c.cgltf_primitive_type_triangles) {
            if (prim.indices != null) {
                std.log.info("    indices", .{});
                logAccessor(prim.indices);
                // u8 and u16 indices are widened to u32
                const indices = try arena.alloc(u32, prim.indices.*.count);
                defer arena.free(indices);
                const num_unpacked = c.cgltf_accessor_unpack_indices(prim.indices, indices.ptr, @sizeOf(u32), indices.len);
                if (num_unpacked != indices.len) {
                    std.log.err("Failed to unpack indices, expected {d} got {d}", .{ indices.len, num_unpacked });
                    return error.UnpackIndicesFailed;
                }
                builder.setIndices(indices);
            } else {
                std.log.err("Triangles with no indices not supported", .{});
                return error.UnsupportedPrimType;
            }
        } else {
            std.log.err("Unsupported prim type {d}", .{prim.type});
            return error.UnsupportedPrimType;
        }
        std.log.info("    {d}", .{prim.type});
        if (builder.normal_buffer == null) {
            std.log.warn("{s} has a primitive without normals, it will not be lit correctly", .{name});
        }
        const material_key = materialKey(prim.material, builder.uv_buffer != null);
        var result = try builder.build(gpa, uber_material_cache, material_key);
        applyMaterial(&result.uber_mat, data, textures, prim.material);
        result.hier_idx = hier_idx;
        meshes.appendAssumeCapacity(result);
    }
}

pub const LoadResult = struct {
    gpa: std.mem.Allocator,
    hierarchy: Hierarchy,
    meshes: std.ArrayList(Mesh),
    textures: []Texture, // shared by the materials in meshes

    pub fn deinit(self: *LoadResult) void {
        self.hierarchy.deinit();
        for (self.meshes.items) |*mesh| {
            mesh.deinit();
        }
        self.meshes.deinit(self.gpa);
        for (self.textures) |tex| {
            tex.deinit();
        }
        self.gpa.free(self.textures);
    }
};

pub fn load(
    io: std.Io,
    gpa: std.mem.Allocator,
    arena: std.mem.Allocator,
    uber_material_cache: *UberMaterialCache,
    filename: []const u8,
) !LoadResult {
    const options = std.mem.zeroes(c.cgltf_options);
    var data: [*c]c.cgltf_data = null;
    const filename_z = try arena.dupeSentinel(u8, filename, 0);

    var result = c.cgltf_parse_file(&options, filename_z.ptr, &data);
    try checkGltfResult(result);
    defer c.cgltf_free(data);

    result = c.cgltf_load_buffers(&options, data, filename_z.ptr);
    try checkGltfResult(result);

    if (data.*.nodes == null or data.*.nodes_count == 0) {
        return error.ZeroNodeCount;
    }
    const scene = data.*.scene;
    if (scene == null or scene.*.nodes_count == 0) {
        return error.EmptyScene;
    }

    std.log.info("found {any} nodes, and {any} scene nodes\n", .{ data.*.nodes_count, data.*.scene.*.nodes_count });

    const num_nodes: usize = data.*.nodes_count;
    var hier = try Hierarchy.init(gpa, num_nodes);
    errdefer hier.deinit();

    var node_to_idx_map = std.AutoHashMap(*c.cgltf_node, i64).init(arena);
    defer node_to_idx_map.deinit();
    try node_to_idx_map.ensureTotalCapacity(@intCast(data.*.nodes_count));

    for (scene.*.nodes[0..scene.*.nodes_count]) |gltf_node| {
        try buildHierarchy(&hier, &node_to_idx_map, gltf_node);
    }

    const textures = try loadTextures(io, gpa, arena, filename, data);
    errdefer {
        for (textures) |tex| tex.deinit();
        gpa.free(textures);
    }

    const num_meshes: usize = data.*.meshes_count;
    var meshes = try std.ArrayList(Mesh).initCapacity(gpa, num_meshes);
    errdefer {
        for (meshes.items) |*m| m.deinit();
        meshes.deinit(gpa);
    }

    for (data.*.nodes[0..num_nodes]) |*gltf_node| {
        // nodes that aren't part of the scene are not in the hierarchy
        const hier_idx = node_to_idx_map.get(gltf_node) orelse continue;
        const mesh = gltf_node.mesh;
        const gltf_skin = gltf_node.skin;
        if (mesh == null) {
            continue;
        }
        if (gltf_skin != null) {
            const name: []const u8 = if (mesh.*.name != null) std.mem.span(mesh.*.name) else "<unnamed>";
            std.log.warn("skeletal mesh not supported, skipping {s}", .{name});
            continue;
        }

        try buildMeshes(gpa, arena, uber_material_cache, data, textures, mesh, @intCast(hier_idx), &meshes);
    }

    return .{
        .gpa = gpa,
        .hierarchy = hier,
        .meshes = meshes,
        .textures = textures,
    };
}

test {
    std.testing.refAllDecls(@This());
}

test "samplerParams defaults" {
    const expected = Texture.Params{
        .min_filter = .linear_mipmap_linear,
        .mag_filter = .linear,
        .s_wrap = .repeat,
        .t_wrap = .repeat,
    };
    try std.testing.expectEqual(expected, try samplerParams(null));

    // sampler without filters
    var sampler = std.mem.zeroes(c.cgltf_sampler);
    sampler.wrap_s = c.cgltf_wrap_mode_repeat;
    sampler.wrap_t = c.cgltf_wrap_mode_repeat;
    try std.testing.expectEqual(expected, try samplerParams(&sampler));
}

test "samplerParams maps filters and wrap modes" {
    var sampler = std.mem.zeroes(c.cgltf_sampler);
    sampler.min_filter = c.cgltf_filter_type_nearest_mipmap_linear;
    sampler.mag_filter = c.cgltf_filter_type_nearest;
    sampler.wrap_s = c.cgltf_wrap_mode_clamp_to_edge;
    sampler.wrap_t = c.cgltf_wrap_mode_mirrored_repeat;
    try std.testing.expectEqual(Texture.Params{
        .min_filter = .nearest_mipmap_linear,
        .mag_filter = .nearest,
        .s_wrap = .clamp_to_edge,
        .t_wrap = .mirrored_repeat,
    }, try samplerParams(&sampler));

    sampler.mag_filter = c.cgltf_filter_type_linear_mipmap_linear;
    try std.testing.expectError(error.InvalidSampler, samplerParams(&sampler));
}
