const std = @import("std");
const math = @import("../math/root.zig");
const util = @import("util.zig");
const gl = @import("zopengl").bindings;
const Program = @import("program.zig").Program;

pub const Vao = struct {
    const Self = @This();

    allocator: std.mem.Allocator,
    vao: gl.Uint = 0,
    attribs: std.ArrayList(gl.Uint) = .empty,

    pub fn create(allocator: std.mem.Allocator) !*Self {
        const self = try allocator.create(Self);
        errdefer allocator.destroy(self);
        var vao: gl.Uint = undefined;
        gl.genVertexArrays(1, &vao);
        self.* = .{
            .allocator = allocator,
            .vao = vao,
            .attribs = .empty,
        };
        return self;
    }

    pub fn destroy(self: *Self) void {
        for (self.attribs.items) |attrib| {
            gl.deleteBuffers(1, &attrib);
        }
        self.attribs.deinit(self.allocator);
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
        try self.attribs.append(self.allocator, buffer);
    }

    pub fn bind(self: Self) void {
        gl.bindVertexArray(self.vao);
    }
};
