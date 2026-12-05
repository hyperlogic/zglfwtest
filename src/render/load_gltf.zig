const std = @import("std");
const c = @import("cgltf");
const Hierarchy = @import("hierarchy.zig").Hierarchy;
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
    const parent_idx: i64 = if (node.parent == null) -1 else node_to_idx_map.get(node.parent) orelse return error.ParentNotFound;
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
    if (data.*.scene == null or data.*.scene.*.nodes_count == 0) {
        return error.EmptyScene;
    }

    std.log.info("found {any} nodes, and {any} scene nodes\n", .{ data.*.nodes_count, data.*.scene.*.nodes_count });

    const hier = try Hierarchy.create(gpa, data.*.nodes_count);
    errdefer hier.destroy();

    var node_to_idx_map = std.AutoHashMap(*c.cgltf_node, i64).init(arena);
    defer node_to_idx_map.deinit();
    try node_to_idx_map.ensureTotalCapacity(@intCast(data.*.nodes_count));

    try buildHierarchy(hier, &node_to_idx_map, data.*.scene.*.nodes[0]);

    return hier;
}
