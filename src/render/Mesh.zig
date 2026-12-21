const std = @import("std");
const math = @import("../math/root.zig");
const gl = @import("zopengl").bindings;
const Program = @import("Program.zig");
const Vao = @import("Vao.zig");
const RenderParams = @import("RenderParams.zig");

const Mesh = @This();

vao: Vao,
prog: Program,
draw_count: usize,

pub fn init(vao: Vao, prog: Program, draw_count: usize) Mesh {
    return Mesh{ .vao = vao, .prog = prog, .draw_count = draw_count };
}

pub fn deinit(self: *Mesh) void {
    self.vao.deinit();
    self.prog.deinit();
    self.* = undefined;
}

pub fn drawArrays(self: Mesh, render_params: RenderParams) !void {
    self.prog.bind();
    self.vao.bind();

    const view_mat = render_params.camera_mat.orthoInverse();
    const model_view_proj_mat = render_params.proj_mat.mul(view_mat);
    try self.prog.setUniformMat4f("model_view_proj_mat", model_view_proj_mat);
    gl.drawArrays(gl.LINES, 0, @intCast(self.draw_count));
}

test {
    std.testing.refAllDecls(@This());
}
