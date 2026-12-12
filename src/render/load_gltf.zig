const std = @import("std");
const c = @import("cgltf");
const Hierarchy = @import("hierarchy.zig").Hierarchy;
const Mesh = @import("mesh.zig").Mesh;
const MeshBuilder = @import("mesh.zig").MeshBuilder;
const math = @import("../math/root.zig");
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

fn extractNodeMat(node: *c.cgltf_node) Mat4f {
    if (node.has_matrix != 0) {
        const col0 = Vec4f.init(node.matrix[0], node.matrix[1], node.matrix[2], node.matrix[3]);
        const col1 = Vec4f.init(node.matrix[4], node.matrix[5], node.matrix[6], node.matrix[7]);
        const col2 = Vec4f.init(node.matrix[8], node.matrix[9], node.matrix[10], node.matrix[11]);
        const col3 = Vec4f.init(node.matrix[12], node.matrix[13], node.matrix[14], node.matrix[15]);
        return Mat4f.init(col0, col1, col2, col3);
    } else {
        var t = Vec3f.zero;
        if (node.has_translation != 0) {
            t = Vec3f.init(node.translation[0], node.translation[1], node.translation[2]);
        }
        var r = Quatf.identity;
        if (node.has_rotation != 0) {
            r = Quatf.init(node.rotation[0], node.rotation[1], node.rotation[2], node.rotation[3]);
        }
        var s = Vec3f.one;
        if (node.has_scale != 0) {
            s = Vec3f.init(node.scale[0], node.scale[1], node.scale[2]);
        }
        return Mat4f.initTransRotScale(t, r, s);
    }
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

    const node_name: []const u8 = std.mem.span(node.name);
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

fn buildMesh(
    gpa: std.mem.Allocator,
    arena: std.mem.Allocator,
    gltf_mesh: *c.cgltf_mesh,
) !?Mesh {
    _ = .{ gpa, arena };
    // const attrib_count: usize = 0;
    const name: []const u8 = if (gltf_mesh.*.name != null) std.mem.span(gltf_mesh.*.name) else "<unnamed>";
    std.log.info("buildMesh({s})", .{name});
    for (gltf_mesh.primitives[0..gltf_mesh.primitives_count]) |gltf_prim| {
        var builder = MeshBuilder.init();
        for (gltf_prim.attributes[0..gltf_prim.attributes_count]) |gltf_attrib| {
            switch (gltf_attrib.type) {
                c.cgltf_attribute_type_position => {
                    std.log.err("    position", .{});
                    logAccessor(gltf_attrib.data);
                },
                c.cgltf_attribute_type_normal => {
                    std.log.err("    normal", .{});
                    logAccessor(gltf_attrib.data);
                },
                c.cgltf_attribute_type_tangent => {
                    std.log.err("    tangent", .{});
                    logAccessor(gltf_attrib.data);
                },
                c.cgltf_attribute_type_texcoord => {
                    std.log.err("    texcoord", .{});
                    logAccessor(gltf_attrib.data);
                },
                c.cgltf_attribute_type_color => {
                    std.log.err("    color", .{});
                    logAccessor(gltf_attrib.data);
                },
                c.cgltf_attribute_type_joints => {
                    std.log.err("    joints", .{});
                    logAccessor(gltf_attrib.data);
                },
                c.cgltf_attribute_type_weights => {
                    std.log.err("    weights", .{});
                    logAccessor(gltf_attrib.data);
                },
                c.cgltf_attribute_type_custom => {
                    std.log.err("    custom", .{});
                    logAccessor(gltf_attrib.data);
                },
                else => unreachable,
            }
        }
        if (gltf_prim.type == c.cgltf_primitive_type_triangles) {
            if (gltf_prim.indices != null) {
                // triangles
                //uint32_t* indices = malloc(acc->count * sizeof(uint32_t));
                //cgltf_accessor_unpack_indices(acc, indices, sizeof(uint32_t), acc->count);
            } else {
                std.log.err("Triangles with no indices not supported", .{});
                return error.UnsupportedPrimType;
            }
        } else {
            std.log.err("Unsupported prim type {d}", .{gltf_prim.type});
            return error.UnsupportedPrimType;
        }
        std.log.info("    {d}", .{gltf_prim.type});
        return try builder.build(gpa);
    }
    return undefined;
}

pub fn loadGltf(
    gpa: std.mem.Allocator,
    arena: std.mem.Allocator,
    filename: []const u8,
) !*Hierarchy {
    const options = std.mem.zeroes(c.cgltf_options);
    var data: [*c]c.cgltf_data = null;
    const filename_z = try arena.dupeSentinel(u8, filename, 0);

    const result = c.cgltf_parse_file(&options, filename_z.ptr, &data);
    try checkGltfResult(result);
    defer c.cgltf_free(data);

    if (data.*.nodes == null or data.*.nodes_count == 0) {
        return error.ZeroNodeCount;
    }
    const scene = data.*.scene;
    if (scene == null or scene.*.nodes_count == 0) {
        return error.EmptyScene;
    }

    std.log.info("found {any} nodes, and {any} scene nodes\n", .{ data.*.nodes_count, data.*.scene.*.nodes_count });

    const num_nodes: usize = data.*.nodes_count;
    const hier = try Hierarchy.create(gpa, num_nodes);
    errdefer hier.destroy();

    var node_to_idx_map = std.AutoHashMap(*c.cgltf_node, i64).init(arena);
    defer node_to_idx_map.deinit();
    try node_to_idx_map.ensureTotalCapacity(@intCast(data.*.nodes_count));

    for (scene.*.nodes[0..scene.*.nodes_count]) |gltf_node| {
        try buildHierarchy(hier, &node_to_idx_map, gltf_node);
    }

    for (0..hier.len) |i| {
        const gltf_node = scene.*.nodes[i];
        const gltf_mesh = gltf_node.*.mesh;
        const gltf_skin = gltf_node.*.skin;
        if (gltf_mesh == null) {
            continue;
        }
        if (gltf_skin != null) {
            const name: []const u8 = if (gltf_mesh.*.name != null) std.mem.span(gltf_mesh.*.name) else "<unnamed>";
            std.log.warn("skeletal mesh not supported, skipping {s}", .{name});
            continue;
        }

        const name: []const u8 = if (gltf_mesh.*.name != null) std.mem.span(gltf_mesh.*.name) else "<unnamed>";
        std.log.info("TODO: build mesh {s}", .{name});
        const mesh = try buildMesh(gpa, arena, gltf_mesh);
        _ = .{mesh};
    }

    return hier;
}
