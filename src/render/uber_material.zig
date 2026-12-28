const math = @import("../math/root.zig");
const std = @import("std");
const zopengl = @import("zopengl");
const gl = zopengl.bindings;

const Program = @import("Program.zig");
const Texture = @import("Texture.zig");

const Vec2f = math.Vec2f;
const Vec3f = math.Vec3f;
const Vec4f = math.Vec4f;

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
    const type_info = @typeInfo(UberMaterialKey).@"struct";
    for (type_info.field_names, type_info.field_types) |name, T| {
        if (T == bool) {
            len += "#define ".len + name.len + "\n".len;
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
    gpa: std.mem.Allocator,
    map: std.AutoHashMap(UberMaterialKey, Program),

    pub fn init(gpa: std.mem.Allocator) UberMaterialCache {
        return UberMaterialCache{
            .gpa = gpa,
            .map = std.AutoHashMap(UberMaterialKey, Program).init(gpa),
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
            const type_info = @typeInfo(UberMaterialKey).@"struct";
            inline for (type_info.field_names, type_info.field_types) |name, T| {
                if (T == bool) {
                    if (@field(key, name)) {
                        defines_arr.appendSliceAssumeCapacity(comptime fieldNameToDefineMacro(name));
                    }
                }
            }
            const src = Program.SourceCode{
                .vert = @embedFile("shader/uber_vert.glsl"),
                .frag = @embedFile("shader/uber_frag.glsl"),
                .macros = &.{
                    .{ .name = "/*%%UBERMATERIAL%%*/", .value = defines_arr.items },
                },
                .log_uniforms = true,
            };
            std.log.info("{s}: {s}", .{ src.macros[0].name, src.macros[0].value });
            const prog = try Program.init(self.gpa, src);
            gop_result.value_ptr.* = prog;
        }
        return gop_result.value_ptr.*;
    }
};

pub const UberMaterial = struct {
    key: UberMaterialKey,
    prog: Program,

    base_color_factor: Vec4f = Vec4f.one,
    base_color_tex: ?Texture = null,
    base_color_uv_index: i32 = 0,
    base_color_uv_offset: Vec2f = Vec2f.zero,
    base_color_uv_scale: Vec2f = Vec2f.one,
    base_color_uv_rotation: f32 = 0,

    metallic_factor: f32 = 1,
    roughness_factor: f32 = 1,

    metallic_roughness_factor: Vec3f = Vec3f.zero,
    metallic_roughness_tex: ?Texture = null,
    metallic_roughness_uv_index: i32 = 0,
    metallic_roughness_uv_offset: Vec2f = Vec2f.zero,
    metallic_roughness_uv_scale: Vec2f = Vec2f.one,
    metallic_roughness_uv_rotation: f32 = 0,

    emissive_color_factor: Vec3f = Vec3f.zero,
    emissive_color_tex: ?Texture = null,
    emissive_color_uv_index: i32 = 0,
    emissive_color_uv_offset: Vec2f = Vec2f.zero,
    emissive_color_uv_scale: Vec2f = Vec2f.one,
    emissive_color_uv_rotation: f32 = 0,

    specular_color_factor: Vec3f = Vec3f.zero,
    specular_exponent: f32 = 32,

    pub fn init(key: UberMaterialKey, prog: Program) UberMaterial {
        return UberMaterial{
            .key = key,
            .prog = prog,
        };
    }

    pub fn deinit(self: *UberMaterial) void {
        if (self.base_color_tex) |*t| t.deinit();
        if (self.metallic_roughness_tex) |*t| t.deinit();
        if (self.emissive_color_tex) |*t| t.deinit();
        self.* = undefined;
    }

    pub fn bind(self: UberMaterial) !void {
        self.prog.bind();

        try self.prog.setUniformVec4f("base_color_factor", self.base_color_factor);
        if (self.key.has_base_texture) {
            if (self.base_color_tex) |tex| {
                gl.activeTexture(gl.TEXTURE0);
                gl.bindTexture(gl.TEXTURE_2D, tex.obj);
                try self.prog.setUniformInt("base_color_tex", 0);
                try self.prog.setUniformInt("base_color_uv_index", self.base_color_uv_index);
                if (self.key.has_base_texture_uv_transform) {
                    try self.prog.setUniformVec2f("base_color_uv_offset", self.base_color_uv_offset);
                    try self.prog.setUniformVec2f("base_color_uv_scale", self.base_color_uv_scale);
                    try self.prog.setUniformFloat("base_color_uv_rotation", self.base_color_uv_rotation);
                }
            }
        }

        if (self.key.has_specular) {
            try self.prog.setUniformVec3f("specular_color_factor", self.specular_color_factor);
            try self.prog.setUniformFloat("specular_exponent", self.specular_exponent);
        } else {
            try self.prog.setUniformFloat("metallic_factor", self.metallic_factor);
            try self.prog.setUniformFloat("roughness_factor", self.roughness_factor);
        }

        if (self.key.has_metallic_roughness_texture) {
            if (self.metallic_roughness_tex) |tex| {
                gl.activeTexture(gl.TEXTURE1);
                gl.bindTexture(gl.TEXTURE_2D, tex.obj);
                try self.prog.setUniformInt("metallic_roughness_tex", 1);
                try self.prog.setUniformInt("metallic_rougness_uv_index", self.metallic_roughness_uv_index);
                if (self.key.has_metallic_roughness_texture_uv_transform) {
                    try self.prog.setUniformVec2f("metallic_roughness_uv_offset", self.metallic_roughness_uv_offset);
                    try self.prog.setUniformVec2f("metallic_roughness_uv_scale", self.metallic_roughness_uv_scale);
                    try self.prog.setUniformFloat("metallic_roughness_uv_rotation", self.metallic_roughness_uv_rotation);
                }
            }
        }

        if (self.key.has_emissive_texture) {
            if (self.emissive_color_tex) |tex| {
                gl.activeTexture(gl.TEXTURE2);
                gl.bindTexture(gl.TEXTURE_2D, tex.obj);
                try self.prog.setUniformInt("emissive_color_tex", 2);
                try self.prog.setUniformInt("metallic_rougness_uv_index", self.emissive_color_uv_index);
                if (self.key.has_emissive_texture_uv_transform) {
                    try self.prog.setUniformVec2f("emissive_color_uv_offset", self.emissive_color_uv_offset);
                    try self.prog.setUniformVec2f("emissive_color_uv_scale", self.emissive_color_uv_scale);
                    try self.prog.setUniformFloat("emissive_color_uv_rotation", self.emissive_color_uv_rotation);
                }
            }
        }
    }
};

test {
    std.testing.refAllDecls(UberMaterial);
}
