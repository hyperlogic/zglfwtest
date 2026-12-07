const std = @import("std");
const math = @import("../math/root.zig");
const util = @import("util.zig");
const gl = @import("zopengl").bindings;
const Program = @import("program.zig").Program;

pub const Vao = struct {
    const Self = @This();

    allocator: std.mem.Allocator,
    vao: gl.Uint = 0,
    attrib_buffers: std.ArrayList(gl.Uint) = .empty,
    element_buffer: gl.Uint = 0,

    pub fn create(allocator: std.mem.Allocator) !*Self {
        const self = try allocator.create(Self);
        errdefer allocator.destroy(self);
        var vao: gl.Uint = undefined;
        gl.genVertexArrays(1, &vao);
        self.* = .{
            .allocator = allocator,
            .vao = vao,
            .attrib_buffers = .empty,
            .element_buffer = 0,
        };
        return self;
    }

    pub fn destroy(self: *Self) void {
        gl.deleteBuffers(1, &self.element_buffer);
        for (self.attrib_buffers.items) |buffer| {
            gl.deleteBuffers(1, &buffer);
        }
        self.attrib_buffers.deinit(self.allocator);
        gl.deleteVertexArrays(1, &self.vao);
        self.allocator.destroy(self);
    }

    pub fn setAttribBuffer(self: *Self, active_var: Program.ActiveVar, buffer: gl.Uint) !void {
        gl.bindVertexArray(self.vao);
        gl.bindBuffer(gl.ARRAY_BUFFER, buffer);
        const loc: gl.Uint = @intCast(active_var.loc);
        const num_components: gl.Int = switch (active_var.type) {
            gl.FLOAT => 1,
            gl.FLOAT_VEC2 => 2,
            gl.FLOAT_VEC3 => 3,
            gl.FLOAT_VEC4 => 4,
            else => unreachable,
        };
        gl.vertexAttribPointer(loc, num_components, gl.FLOAT, gl.FALSE, 0, null);
        gl.enableVertexAttribArray(loc);
        try self.attrib_buffers.append(self.allocator, buffer);
    }

    pub fn setElementBuffer(self: *Self, buffer: gl.Uint) !void {
        gl.bindVertexArray(self.vao);
        gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, buffer);
        self.element_buffer = buffer;
    }

    pub fn bind(self: Self) void {
        gl.bindVertexArray(self.vao);
    }
};
