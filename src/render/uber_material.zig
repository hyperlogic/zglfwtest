const math = @import("../math/root.zig");
const std = @import("std");
const Program = @import("Program.zig");

pub const UberMaterialKey = packed struct(u32) {
    has_bones: bool = false, // lsb
    has_base_texture: bool = false,
    has_base_texture_uv_transform: bool = false,
    has_emissive_texture: bool = false,
    has_emissive_texture_uv_transform: bool = false,
    has_metallic_roughness_texture: bool = false,
    has_metallic_roughness_texture_uv_transform: bool = false,
    has_uv0: bool = false,
    has_uv1: bool = false,
    has_vertex_colors: bool = false,
    has_emissive_vertex_colors: bool = false,
    has_specular: bool = false,
    has_env_irradiance_sh: bool = false,
    _padding: u19 = 0,

    pub fn toInt(self: UberMaterialKey) u32 {
        return @bitCast(self);
    }

    pub fn fromInt(bits: u32) UberMaterialKey {
        return @bitCast(bits);
    }

    /// Equivalent of `a | b`
    pub fn merge(a: UberMaterialKey, b: UberMaterialKey) UberMaterialKey {
        return fromInt(a.toInt() | b.toInt());
    }

    /// Equivalent of `(self & other) == other`
    pub fn contains(self: UberMaterialKey, other: UberMaterialKey) bool {
        return self.toInt() & other.toInt() == other.toInt();
    }
};

// Iterate over all the fields in UberMaterialKey at comptime to determine max length of defines string.
const defines_str_max_len = blk: {
    var len: usize = 0;
    for (std.meta.fields(UberMaterialKey)) |field| {
        if (field.type == bool) {
            len += "#define ".len + field.name.len + "\n".len;
        }
    }
    break :blk len;
};

// Turns a field_name like has_uv0  into "#define HAS_UV0\n"
fn fieldNameToDefineMacro(comptime field_name: []const u8) []const u8 {
    var buf: [field_name.len]u8 = undefined;
    _ = std.ascii.upperString(&buf, field_name);
    return "#define " ++ buf ++ "\n";
}

pub const UberMaterialCache = struct {
    allocator: std.mem.Allocator,
    map: std.AutoHashMap(UberMaterialKey, Program),

    pub fn init(allocator: std.mem.Allocator) UberMaterialCache {
        return UberMaterialCache{
            .allocator = allocator,
            .map = std.AutoHashMap(UberMaterialKey, Program).init(allocator),
        };
    }

    pub fn deinit(self: *UberMaterialCache) void {
        var it = self.map.valueIterator();
        while (it.next()) |value| {
            value.deinit();
        }
        self.map.deinit();
        self.* = undefined;
    }

    pub fn getOrPut(self: *UberMaterialCache, key: UberMaterialKey) !Program {
        const gop_result = try self.map.getOrPut(key);
        if (!gop_result.found_existing) {
            // build the defines macro for the ubershader.
            // Turns the fields of UberMaterialKey into an array of "#define FIELD_NAME\n"
            var buf: [defines_str_max_len]u8 = undefined;
            var defines_arr: std.ArrayList(u8) = .initBuffer(&buf);
            inline for (std.meta.fields(UberMaterialKey)) |field| {
                if (field.type == bool) {
                    defines_arr.appendAssumeCapacity(comptime fieldNameToDefineMacro(field.name));
                }
            }
            const src = .{
                .vert = @embedFile("shader/uber_vert.glsl"),
                .frag = @embedFile("shader/uber_frag.glsl"),
                .macro = .{ "/*%%UBERMATERIAL%%*/", defines_arr.items },
            };
            const prog = Program.init(self.allocator, src);
            gop_result.value_ptr.* = prog;
        }
        return gop_result.value_ptr.*;
    }
};

pub const UberMaterial = struct {};
