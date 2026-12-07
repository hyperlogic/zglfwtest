const std = @import("std");
const math = @import("../math/root.zig");
const gl = @import("zopengl").bindings;
const Program = @import("program.zig").Program;
const Vao = @import("vao.zig").Vao;
const util = @import("util.zig");

const Vec2f = math.Vec2f;
const Vec3f = math.Vec3f;
const Vec4f = math.Vec4f;
const Mat4f = math.Mat4f;

pub const RenderParams = struct {
    camera_mat: Mat4f, // inverse of view matrix
    proj_mat: Mat4f,
    viewport: Vec4f,
    near_far: Vec2f,
};

pub const Mesh = struct {
    const Self = @This();

    vao: *Vao,
    prog: *Program,
    draw_count: usize,

    pub fn init(vao: *Vao, prog: *Program, draw_count: usize) Self {
        return Mesh{ .vao = vao, .prog = prog, .draw_count = draw_count };
    }

    pub fn deinit(self: *Self) void {
        self.vao.destroy();
        self.vao = undefined;
        self.prog.destroy();
        self.prog = undefined;
    }

    pub fn drawArrays(self: Self, render_params: RenderParams) !void {
        self.prog.bind();
        self.vao.bind();

        const view_mat = render_params.camera_mat.orthoInverse();
        const model_view_proj_mat = render_params.proj_mat.mul(view_mat);
        try self.prog.setUniformMat4f("model_view_proj_mat", model_view_proj_mat);
        gl.drawArrays(gl.LINES, 0, @intCast(self.draw_count));
    }
};

pub const MeshBuilder = struct {
    const Self = @This();

    const vert_shader_source = @embedFile("../shader/vert.glsl");
    const frag_shader_source = @embedFile("../shader/frag.glsl");

    position_buffer: ?gl.Uint = null,
    uv_buffer: ?gl.Uint = null,
    normal_buffer: ?gl.Uint = null,
    color_buffer: ?gl.Uint = null,
    index_buffer: ?gl.Uint = null,
    draw_count: usize = 0,

    pub fn init() Self {
        return MeshBuilder{};
    }

    pub fn deinit(self: *Self) void {
        inline for (.{ "position_buffer", "uv_buffer", "normal_buffer", "color_buffer", "index_buffer" }) |name| {
            if (@field(self, name)) |buffer| {
                gl.deleteBuffers(1, &buffer);
            }
            @field(self, name) = null;
        }
    }

    pub fn setPositions(self: *Self, positions: []const Vec3f) void {
        if (self.position_buffer) |buffer| {
            gl.deleteBuffers(1, &buffer);
        }
        self.position_buffer = util.createArrayBuffer(Vec3f, positions);
        self.draw_count = positions.len;
    }

    pub fn setUvs(self: *Self, uvs: []const Vec2f) void {
        if (self.uv_buffer) |buffer| {
            gl.deleteBuffers(1, &buffer);
        }
        self.uv_buffer = util.createArrayBuffer(Vec2f, uvs);
    }

    pub fn setNormals(self: *Self, normals: []const Vec3f) void {
        if (self.normal_buffer) |buffer| {
            gl.deleteBuffers(1, &buffer);
        }
        self.normal_buffer = util.createArrayBuffer(Vec3f, normals);
    }

    pub fn setColors(self: *Self, colors: []const Vec4f) void {
        if (self.color_buffer) |buffer| {
            gl.deleteBuffers(1, &buffer);
        }
        self.color_buffer = util.createArrayBuffer(Vec4f, colors);
    }

    pub fn setIndices(self: *Self, indices: []const u32) void {
        if (self.index_buffer) |buffer| {
            gl.deleteBuffers(1, &buffer);
        }
        self.index_buffer = util.createElementArrayBuffer(u32, indices);
    }

    pub fn build(self: *Self, gpa: std.mem.Allocator) !Mesh {
        const prog = try Program.create(gpa, .{ .vert = Self.vert_shader_source, .frag = Self.frag_shader_source });
        errdefer prog.destroy();
        const vao = try Vao.create(gpa);
        errdefer vao.destroy();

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
};
