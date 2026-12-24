const std = @import("std");
const math = @import("../math/root.zig");
const gl = @import("zopengl").bindings;
const Program = @import("Program.zig");
const Vao = @import("Vao.zig");
const RenderParams = @import("RenderParams.zig");
const uber_material = @import("uber_material.zig");
const UberMaterial = uber_material.UberMaterial;
const Mesh = @This();

const Mat3f = math.Mat3f;
const Mat4f = math.Mat4f;

vao: Vao,
uber_mat: UberMaterial,
draw_count: usize,

pub fn init(vao: Vao, uber_mat: UberMaterial, draw_count: usize) Mesh {
    return Mesh{ .vao = vao, .uber_mat = uber_mat, .draw_count = draw_count };
}

pub fn deinit(self: *Mesh) void {
    self.vao.deinit();
    self.uber_mat.deinit();
    self.* = undefined;
}

pub fn drawArrays(self: Mesh, render_params: RenderParams) !void {
    try self.uber_mat.bind();
    self.vao.bind();

    const view_mat = render_params.camera_mat.orthoInverse();

    try self.uber_mat.prog.setUniformMat4f("model_mat", Mat4f.identity);
    try self.uber_mat.prog.setUniformMat4f("view_mat", view_mat);
    try self.uber_mat.prog.setUniformMat4f("proj_mat", render_params.proj_mat);
    try self.uber_mat.prog.setUniformMat3f("normal_model_mat", Mat3f.identity);

    gl.drawArrays(gl.TRIANGLES, 0, @intCast(self.draw_count));
}

test {
    std.testing.refAllDecls(@This());
}
