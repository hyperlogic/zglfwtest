const std = @import("std");
const math = @import("../math/root.zig");

const Vec2f = math.Vec2f;
const Vec3f = math.Vec3f;
const Vec4f = math.Vec4f;
const Mat4f = math.Mat4f;

const RenderParams = @This();

camera_mat: Mat4f, // inverse of view matrix
proj_mat: Mat4f,
viewport: Vec4f,
near_far: Vec2f,

test {
    std.testing.refAllDecls(@This());
}
