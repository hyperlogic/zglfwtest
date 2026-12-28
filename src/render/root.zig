const std = @import("std");
pub const Image = @import("Image.zig");
pub const Drawable = @import("Drawable.zig");
pub const Hierarchy = @import("Hierarchy.zig");
pub const Mesh = @import("Mesh.zig");
pub const MeshBuilder = @import("MeshBuilder.zig");
pub const Program = @import("Program.zig");
pub const Texture = @import("Texture.zig");
pub const Vao = @import("Vao.zig");

const util = @import("util.zig");
pub const checkError = util.checkError;
pub const createArrayBuffer = util.createArrayBuffer;

const math = @import("../math/root.zig");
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

const light_intensity: f32 = 1.0;
const env_intensity: f32 = 0.5;

// defaults to a bright outdoor scene
pub const EnvIrradianceSH = struct {
    // "Peter-Pike Sloan" packing — 4 vec4s per channel, 12 vec4s total = 48 floats, "Stupid SH Tricks"
    // sh coeff for red channel (up to third-order)
    r_sh0: Vec4f = Vec4f.init(0.000247, 0.067317, 0.049472, 0.044667).mulScalar(env_intensity),
    r_sh1: Vec4f = Vec4f.init(0.067317, -0.000247, 0.038672, -0.016214).mulScalar(env_intensity),
    r_sh2: Vec4f = Vec4f.init(0.049472, 0.038672, 0.041687, -0.063235).mulScalar(env_intensity),
    r_sh3: Vec4f = Vec4f.init(0.044667, -0.016214, -0.063235, 0.732629).mulScalar(env_intensity),
    // sh coeff for greeen channel
    g_sh0: Vec4f = Vec4f.init(0.005058, 0.063251, 0.042333, 0.042035).mulScalar(env_intensity),
    g_sh1: Vec4f = Vec4f.init(0.063251, -0.005058, 0.032467, 0.063713).mulScalar(env_intensity),
    g_sh2: Vec4f = Vec4f.init(0.042333, 0.032467, 0.003732, -0.054176).mulScalar(env_intensity),
    g_sh3: Vec4f = Vec4f.init(0.042035, 0.063713, -0.054176, 0.800368).mulScalar(env_intensity),
    // sh coeff for blue channel
    b_sh0: Vec4f = Vec4f.init(0.003552, 0.046977, 0.030923, 0.025932).mulScalar(env_intensity),
    b_sh1: Vec4f = Vec4f.init(0.046977, -0.003552, 0.024697, 0.184137).mulScalar(env_intensity),
    b_sh2: Vec4f = Vec4f.init(0.030923, 0.024697, -0.052322, -0.042096).mulScalar(env_intensity),
    b_sh3: Vec4f = Vec4f.init(0.025932, 0.184137, -0.042096, 0.955088).mulScalar(env_intensity),
};

pub const LightingParams = struct {
    direct_dir: Vec3f = Vec3f.init(0.2, 1.0, 0.2).unit(),
    direct_color: Vec3f = Vec3f.init(1.0, 1.0, 1.0).mulScalar(light_intensity),
    ambient_color: Vec3f = Vec3f.init(0.2, 0.2, 0.2),
    env_irr_sh: EnvIrradianceSH = .{},
};

test {
    std.testing.refAllDecls(@This());
}
