const std = @import("std");
const math = @import("../math/root.zig");
const gl = @import("zopengl").bindings;
const util = @import("util.zig");
const Program = @import("Program.zig");
const Vao = @import("Vao.zig");
const Mesh = @import("Mesh.zig");

const Vec2f = math.Vec2f;
const Vec3f = math.Vec3f;
const Vec4f = math.Vec4f;
const Mat4f = math.Mat4f;

const MeshBuilder = @This();

const vert_shader_source = @embedFile("../shader/vert.glsl");
const frag_shader_source = @embedFile("../shader/frag.glsl");

position_buffer: ?gl.Uint = null,
uv_buffer: ?gl.Uint = null,
normal_buffer: ?gl.Uint = null,
color_buffer: ?gl.Uint = null,
index_buffer: ?gl.Uint = null,
draw_count: usize = 0,

pub fn init() MeshBuilder {
    return MeshBuilder{};
}

pub fn deinit(self: *MeshBuilder) void {
    inline for (.{ "position_buffer", "uv_buffer", "normal_buffer", "color_buffer", "index_buffer" }) |name| {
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
    self.draw_count = positions.len;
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

pub fn setIndices(self: *MeshBuilder, indices: []const u32) void {
    if (self.index_buffer) |buffer| {
        gl.deleteBuffers(1, &buffer);
    }
    self.index_buffer = util.createElementArrayBuffer(u32, indices);
}

pub fn build(self: *MeshBuilder, gpa: std.mem.Allocator) !Mesh {
    var prog = try Program.init(gpa, .{
        .vert = MeshBuilder.vert_shader_source,
        .frag = MeshBuilder.frag_shader_source,
        .log_uniforms = true,
        .log_attribs = true,
    });
    errdefer prog.deinit();
    var vao = Vao.init(gpa);
    errdefer vao.deinit();

    if (self.position_buffer) |buffer| {
        const active_var = try prog.getActiveAttrib("position");
        try vao.setAttribBuffer(active_var, buffer);
    }
    self.position_buffer = null;

    if (self.uv_buffer) |buffer| {
        const active_var = try prog.getActiveAttrib("uv");
        try vao.setAttribBuffer(active_var, buffer);
    }
    self.uv_buffer = null;

    if (self.normal_buffer) |buffer| {
        const active_var = try prog.getActiveAttrib("normal");
        try vao.setAttribBuffer(active_var, buffer);
    }
    self.normal_buffer = null;

    if (self.color_buffer) |buffer| {
        const active_var = try prog.getActiveAttrib("color");
        try vao.setAttribBuffer(active_var, buffer);
    }
    self.color_buffer = null;

    if (self.index_buffer) |buffer| {
        try vao.setElementBuffer(buffer);
    }
    self.index_buffer = null;

    return Mesh.init(vao, prog, self.draw_count);
}

test {
    std.testing.refAllDecls(@This());
}
