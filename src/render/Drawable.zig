const std = @import("std");
const math = @import("../math/root.zig");
const Hierarchy = @import("Hierarchy.zig");
const Mesh = @import("Mesh.zig");
const Texture = @import("Texture.zig");
const render = @import("root.zig");
const LightingParams = render.LightingParams;
const RenderParams = render.RenderParams;

const Mat4f = math.Mat4f;

/// A set of meshes, along with the hierarchy that positions them and the textures they share.
/// Owns everything in it, except for the shader programs, which belong to UberMaterialCache.
const Drawable = @This();

gpa: std.mem.Allocator,
base_mat: Mat4f = Mat4f.identity, // places the whole drawable in the world
hierarchy: Hierarchy,
meshes: std.ArrayList(Mesh),
textures: []Texture, // shared by the materials in meshes

pub fn deinit(self: *Drawable) void {
    self.hierarchy.deinit();
    for (self.meshes.items) |*mesh| {
        mesh.deinit();
    }
    self.meshes.deinit(self.gpa);
    for (self.textures) |tex| {
        tex.deinit();
    }
    self.gpa.free(self.textures);
    self.* = undefined;
}

pub fn draw(self: *const Drawable, r_params: RenderParams, l_params: LightingParams) !void {
    for (self.meshes.items) |mesh| {
        try mesh.draw(r_params, l_params, self.base_mat, &self.hierarchy);
    }
}

test {
    std.testing.refAllDecls(@This());
}
