const std = @import("std");
const c = @import("cgltf");
const Hierarchy = @import("hierarchy.zig").Hierarchy;

fn check_cgltf_result(result: c.cgltf_result) !void {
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

pub fn load_gltf(
    gpa: std.mem.Allocator,
    arena: std.mem.Allocator,
    filename: []const u8,
) !*Hierarchy {
    const options = std.mem.zeroes(c.cgltf_options);
    var data: [*c]c.cgltf_data = null;

    const filename_z = try arena.dupeSentinel(u8, filename, 0);

    const result = c.cgltf_parse_file(&options, filename_z.ptr, &data);
    try check_cgltf_result(result);
    defer c.cgltf_free(data);

    return Hierarchy.create(gpa, 10);
}
