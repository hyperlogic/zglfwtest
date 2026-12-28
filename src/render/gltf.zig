const std = @import("std");
const c = @import("cgltf");
const Hierarchy = @import("Hierarchy.zig");
const Mesh = @import("Mesh.zig");
const MeshBuilder = @import("MeshBuilder.zig");
const math = @import("../math/root.zig");

const uber_material = @import("uber_material.zig");
const UberMaterialCache = uber_material.UberMaterialCache;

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
fn unpackVec3f(allocator: std.mem.Allocator, acc: *const c.cgltf_accessor) ![]Vec3f {
    if (acc.type != c.cgltf_type_vec3) {
        std.log.err("Expected a vec3 accessor, got type {d}", .{acc.type});
        return error.UnexpectedAccessorType;
    }
    const result = try allocator.alloc(Vec3f, acc.count);
    errdefer allocator.free(result);
    const num_floats = result.len * 3;
    const num_unpacked = c.cgltf_accessor_unpack_floats(acc, @ptrCast(result.ptr), num_floats);
    if (num_unpacked != num_floats) {
        std.log.err("Failed to unpack floats, expected {d} got {d}", .{ num_floats, num_unpacked });
        return error.UnpackFloatsFailed;
    }
    return result;
}

/// Appends one Mesh per primitive to meshes.
fn buildMeshes(
    gpa: std.mem.Allocator,
    arena: std.mem.Allocator,
    uber_material_cache: *UberMaterialCache,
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
                    const positions = try unpackVec3f(arena, attrib.data);
                    defer arena.free(positions);
                    builder.setPositions(positions);
                },
                c.cgltf_attribute_type_normal => {
                    std.log.info("    normal[{d}]", .{attrib.index});
                    logAccessor(attrib.data);
                    const normals = try unpackVec3f(arena, attrib.data);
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
        var result = try builder.build(gpa, uber_material_cache);
        result.hier_idx = hier_idx;
        meshes.appendAssumeCapacity(result);
    }
}

pub const LoadResult = struct {
    gpa: std.mem.Allocator,
    hierarchy: Hierarchy,
    meshes: std.ArrayList(Mesh),

    pub fn deinit(self: *LoadResult) void {
        self.hierarchy.deinit();
        for (self.meshes.items) |*mesh| {
            mesh.deinit();
        }
        self.meshes.deinit(self.gpa);
    }
};

pub fn load(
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

        try buildMeshes(gpa, arena, uber_material_cache, mesh, @intCast(hier_idx), &meshes);
    }

    return .{
        .gpa = gpa,
        .hierarchy = hier,
        .meshes = meshes,
    };
}

test {
    std.testing.refAllDecls(@This());
}
