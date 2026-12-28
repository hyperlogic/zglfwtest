const std = @import("std");
const math = @import("../math/root.zig");
const gl = @import("zopengl").bindings;
const util = @import("util.zig");
const Program = @import("Program.zig");
const Vao = @import("Vao.zig");
const Mesh = @import("Mesh.zig");
const uber_material = @import("uber_material.zig");
const UberMaterial = uber_material.UberMaterial;
const UberMaterialCache = uber_material.UberMaterialCache;
const UberMaterialKey = uber_material.UberMaterialKey;

const Vec2f = math.Vec2f;
const Vec3f = math.Vec3f;
const Vec4f = math.Vec4f;
const Mat4f = math.Mat4f;

const MeshBuilder = @This();

const vert_shader_source = @embedFile("shader/vert.glsl");
const frag_shader_source = @embedFile("shader/frag.glsl");

position_buffer: ?gl.Uint = null,
uv_buffer: ?gl.Uint = null,
normal_buffer: ?gl.Uint = null,
color_buffer: ?gl.Uint = null,
emissive_color_buffer: ?gl.Uint = null,
index_buffer: ?gl.Uint = null,
vertex_count: usize = 0,
index_count: usize = 0,

pub fn init() MeshBuilder {
    return MeshBuilder{};
}

pub fn deinit(self: *MeshBuilder) void {
    inline for (.{ "position_buffer", "uv_buffer", "normal_buffer", "color_buffer", "emissive_color_buffer", "index_buffer" }) |name| {
        if (@field(self, name)) |buffer| {
            gl.deleteBuffers(1, &buffer);
        }
    }
    self.* = undefined;
}

pub fn setPositions(self: *MeshBuilder, positions: []const Vec3f) void {
    if (self.position_buffer) |buffer| {
        gl.deleteBuffers(1, &buffer);
    }
    self.position_buffer = util.createArrayBuffer(Vec3f, positions);
    self.vertex_count = positions.len;
}

pub fn setUvs(self: *MeshBuilder, uvs: []const Vec2f) void {
    if (self.uv_buffer) |buffer| {
        gl.deleteBuffers(1, &buffer);
    }
    self.uv_buffer = util.createArrayBuffer(Vec2f, uvs);
}

pub fn setNormals(self: *MeshBuilder, normals: []const Vec3f) void {
    if (self.normal_buffer) |buffer| {
        gl.deleteBuffers(1, &buffer);
    }
    self.normal_buffer = util.createArrayBuffer(Vec3f, normals);
}

pub fn setColors(self: *MeshBuilder, colors: []const Vec4f) void {
    if (self.color_buffer) |buffer| {
        gl.deleteBuffers(1, &buffer);
    }
    self.color_buffer = util.createArrayBuffer(Vec4f, colors);
}

pub fn setEmissiveColors(self: *MeshBuilder, emissive_colors: []const Vec3f) void {
    if (self.emissive_color_buffer) |buffer| {
        gl.deleteBuffers(1, &buffer);
    }
    self.emissive_color_buffer = util.createArrayBuffer(Vec3f, emissive_colors);
}

pub fn setIndices(self: *MeshBuilder, indices: []const u32) void {
    if (self.index_buffer) |buffer| {
        gl.deleteBuffers(1, &buffer);
    }
    self.index_buffer = util.createElementArrayBuffer(u32, indices);
    self.index_count = indices.len;
}

/// material_key holds the features the material needs, such as textures.
/// Features that depend on vertex attributes are added automatically.
pub fn build(
    self: *MeshBuilder,
    gpa: std.mem.Allocator,
    uber_material_cache: *UberMaterialCache,
    material_key: UberMaterialKey,
) !Mesh {
    const attrib_key = UberMaterialKey{
        .has_uv0 = self.uv_buffer != null,
        .has_vertex_colors = self.color_buffer != null,
        .has_emissive_vertex_colors = self.emissive_color_buffer != null,
        .has_env_irradiance_sh = true,
    };
    const key = attrib_key.merge(material_key);

    const prog = try uber_material_cache.getOrPut(key);
    const uber_mat = UberMaterial.init(key, prog);

    var vao = Vao.init(gpa);
    errdefer vao.deinit();

    if (self.position_buffer) |buffer| {
        const active_var = try uber_mat.prog.getActiveAttrib("position");
        try vao.setAttribBuffer(active_var, buffer);
    }
    self.position_buffer = null;

    if (self.uv_buffer) |buffer| {
        // The shader compiler removes uv0 when no texture samples it.
        // In that case keep the buffer, so that deinit() will free it.
        if (uber_mat.prog.getActiveAttrib("uv0")) |active_var| {
            try vao.setAttribBuffer(active_var, buffer);
            self.uv_buffer = null;
        } else |err| switch (err) {
            error.AttribNotFound => {},
        }
    }

    if (self.normal_buffer) |buffer| {
        const active_var = try uber_mat.prog.getActiveAttrib("normal");
        try vao.setAttribBuffer(active_var, buffer);
    }
    self.normal_buffer = null;

    if (self.color_buffer) |buffer| {
        const active_var = try uber_mat.prog.getActiveAttrib("color");
        try vao.setAttribBuffer(active_var, buffer);
    }
    self.color_buffer = null;

    if (self.emissive_color_buffer) |buffer| {
        const active_var = try uber_mat.prog.getActiveAttrib("emissive_color");
        try vao.setAttribBuffer(active_var, buffer);
    }
    self.emissive_color_buffer = null;

    const draw_count = if (self.index_buffer != null) self.index_count else self.vertex_count;
    if (self.index_buffer) |buffer| {
        try vao.setElementBuffer(buffer);
    }
    self.index_buffer = null;

    return Mesh.init(vao, uber_mat, draw_count);
}

test {
    std.testing.refAllDecls(@This());
}
