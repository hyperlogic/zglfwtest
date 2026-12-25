const std = @import("std");
const math = @import("../math/root.zig");
const gl = @import("zopengl").bindings;
const Program = @import("Program.zig");
const Vao = @import("Vao.zig");
const render = @import("root.zig");
const Hierarchy = render.Hierarchy;
const LightingParams = render.LightingParams;
const RenderParams = render.RenderParams;
const uber_material = @import("uber_material.zig");
const UberMaterial = uber_material.UberMaterial;
const Mesh = @This();

const Mat3f = math.Mat3f;
const Mat4f = math.Mat4f;

vao: Vao,
uber_mat: UberMaterial,
draw_count: usize, // number of indices if there is an element buffer, otherwise number of vertices
hier_idx: usize = 0, // index into the Hierarchy passed to the draw calls

pub fn init(vao: Vao, uber_mat: UberMaterial, draw_count: usize) Mesh {
    return Mesh{
        .vao = vao,
        .uber_mat = uber_mat,
        .draw_count = draw_count,
    };
}

pub fn deinit(self: *Mesh) void {
    self.vao.deinit();
    self.uber_mat.deinit();
    self.* = undefined;
}

pub fn drawArrays(self: Mesh, r_params: RenderParams, l_params: LightingParams, maybe_hier: ?*const Hierarchy) !void {
    try self.bind(r_params, l_params, maybe_hier);
    gl.drawArrays(gl.TRIANGLES, 0, @intCast(self.draw_count));
}

pub fn drawElements(self: Mesh, r_params: RenderParams, l_params: LightingParams, maybe_hier: ?*const Hierarchy) !void {
    std.debug.assert(self.vao.element_buffer != 0);
    try self.bind(r_params, l_params, maybe_hier);
    gl.drawElements(gl.TRIANGLES, @intCast(self.draw_count), gl.UNSIGNED_INT, null);
}

fn bind(self: Mesh, r_params: RenderParams, l_params: LightingParams, maybe_hier: ?*const Hierarchy) !void {
    try self.uber_mat.bind();
    self.vao.bind();

    const view_mat = r_params.camera_mat.orthoInverse();

    try self.uber_mat.prog.setUniformVec3f("camera_pos", r_params.camera_mat.extractTrans());
    if (maybe_hier) |hier| {
        try self.uber_mat.prog.setUniformMat4f("model_mat", hier.abs_mats.items[self.hier_idx]);
        const normal_mat = hier.abs_mats.items[self.hier_idx].extractMat3().inverse().transpose();
        try self.uber_mat.prog.setUniformMat3f("normal_model_mat", normal_mat);
    } else {
        try self.uber_mat.prog.setUniformMat4f("model_mat", Mat4f.identity);
        try self.uber_mat.prog.setUniformMat3f("normal_model_mat", Mat3f.identity);
    }
    try self.uber_mat.prog.setUniformMat4f("view_mat", view_mat);
    try self.uber_mat.prog.setUniformMat4f("proj_mat", r_params.proj_mat);

    try self.uber_mat.prog.setUniformVec3f("light_direct_dir", l_params.direct_dir.unit());
    try self.uber_mat.prog.setUniformVec3f("light_direct_color", l_params.direct_color);
    if (self.uber_mat.key.has_env_irradiance_sh) {
        try self.uber_mat.prog.setUniformVec4f("env_irr_r_sh0", l_params.env_irr_sh.r_sh0);
        try self.uber_mat.prog.setUniformVec4f("env_irr_r_sh1", l_params.env_irr_sh.r_sh1);
        try self.uber_mat.prog.setUniformVec4f("env_irr_r_sh2", l_params.env_irr_sh.r_sh2);
        try self.uber_mat.prog.setUniformVec4f("env_irr_r_sh3", l_params.env_irr_sh.r_sh3);
        try self.uber_mat.prog.setUniformVec4f("env_irr_g_sh0", l_params.env_irr_sh.g_sh0);
        try self.uber_mat.prog.setUniformVec4f("env_irr_g_sh1", l_params.env_irr_sh.g_sh1);
        try self.uber_mat.prog.setUniformVec4f("env_irr_g_sh2", l_params.env_irr_sh.g_sh2);
        try self.uber_mat.prog.setUniformVec4f("env_irr_g_sh3", l_params.env_irr_sh.g_sh3);
        try self.uber_mat.prog.setUniformVec4f("env_irr_b_sh0", l_params.env_irr_sh.b_sh0);
        try self.uber_mat.prog.setUniformVec4f("env_irr_b_sh1", l_params.env_irr_sh.b_sh1);
        try self.uber_mat.prog.setUniformVec4f("env_irr_b_sh2", l_params.env_irr_sh.b_sh2);
        try self.uber_mat.prog.setUniformVec4f("env_irr_b_sh3", l_params.env_irr_sh.b_sh3);
    } else {
        try self.uber_mat.prog.setUniformVec3f("light_ambient_color", l_params.ambient_color);
    }
}

test {
    std.testing.refAllDecls(@This());
}
