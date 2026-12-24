const std = @import("std");
const Vec4 = @import("vec4.zig").Vec4;

pub const Vec3f = Vec3(f32);
pub const Vec3d = Vec3(f64);

pub fn Vec3(comptime T: type) type {
    const type_info = @typeInfo(T);
    switch (type_info) {
        .float => {},
        else => @compileError("Vec3 is only defined for floating point types. Type '" ++ @typeName(T) ++ "' is not supported."),
    }

    return extern struct {
        const Self = @This();

        x: T,
        y: T,
        z: T,

        pub const zero: Self = Self.init(0, 0, 0);
        pub const one: Self = Self.init(1, 1, 1);
        pub const x_axis: Self = Self.init(1, 0, 0);
        pub const y_axis: Self = Self.init(0, 1, 0);
        pub const z_axis: Self = Self.init(0, 0, 1);

        pub fn init(x: T, y: T, z: T) Self {
            return Self{ .x = x, .y = y, .z = z };
        }

        pub fn initVec4(v: Vec4(T)) Self {
            return Self.init(v.x, v.y, v.z);
        }

        pub fn splat(v: T) Self {
            return Self.init(v, v, v);
        }

        pub fn neg(self: Self) Self {
            return Self.init(-self.x, -self.y, -self.z);
        }

        pub fn add(self: Self, other: Self) Self {
            return Self.init(self.x + other.x, self.y + other.y, self.z + other.z);
        }

        pub fn sub(self: Self, other: Self) Self {
            return Self.init(self.x - other.x, self.y - other.y, self.z - other.z);
        }

        pub fn mul(self: Self, other: Self) Self {
            return Self.init(self.x * other.x, self.y * other.y, self.z * other.z);
        }

        pub fn mulScalar(self: Self, scalar: T) Self {
            return Self.init(self.x * scalar, self.y * scalar, self.z * scalar);
        }

        pub fn div(self: Self, other: Self) Self {
            return Self.init(self.x / other.x, self.y / other.y, self.z / other.z);
        }

        pub fn divScalar(self: Self, scalar: T) Self {
            return Self.init(self.x / scalar, self.y / scalar, self.z / scalar);
        }

        pub fn dot(self: Self, other: Self) T {
            return self.x * other.x + self.y * other.y + self.z * other.z;
        }

        pub fn cross(self: Self, other: Self) Self {
            return Self.init(
                self.y * other.z - self.z * other.y,
                self.z * other.x - self.x * other.z,
                self.x * other.y - self.y * other.x,
            );
        }

        pub fn len(self: Self) T {
            return @sqrt(self.dot(self));
        }

        pub fn unit(self: Self) Self {
            const l = self.len();
            return self.divScalar(l);
        }

        pub fn safeUnit(self: Self, safe: Self) Self {
            const l = self.len();
            if (l == 0.0) {
                return safe.unit();
            } else {
                return self.divScalar(l);
            }
        }

        pub fn randomUnit(rng: std.Random) Self {
            const theta = rng.float(T) * 2.0 * std.math.pi;
            const phi = rng.float(T) * 2.0 * std.math.pi;
            return Self.init(@cos(theta) * @sin(phi), @sin(theta) * @sin(phi), @cos(phi));
        }

        pub fn fuzzyEqual(self: Self, other: Self, eps: T) bool {
            return @abs(self.x - other.x) <= eps and
                @abs(self.y - other.y) <= eps and
                @abs(self.z - other.z) <= eps;
        }

        pub fn format(self: Self, writer: *std.Io.Writer) std.Io.Writer.Error!void {
            try writer.print("({d:.3}, {d:.3}, {d:.3})", .{ self.x, self.y, self.z });
        }
    };
}

test "Vec3 compiles" {
    std.testing.refAllDecls(Vec3f);
}

test "Vec3 neg" {
    const a = Vec3f.init(1.0, 2.0, 3.0);
    const c = a.neg();
    try std.testing.expectApproxEqAbs(@as(f32, -1.0), c.x, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, -2.0), c.y, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, -3.0), c.z, 1e-5);
}

test "Vec3 add" {
    const a = Vec3f.init(1.0, 2.0, 3.0);
    const b = Vec3f.init(4.0, 5.0, 6.0);
    const c = a.add(b);
    try std.testing.expectApproxEqAbs(@as(f32, 5.0), c.x, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 7.0), c.y, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 9.0), c.z, 1e-5);
}

test "Vec3 sub" {
    const a = Vec3f.init(1.0, 2.0, 3.0);
    const b = Vec3f.init(4.0, 5.0, 6.0);
    const c = a.sub(b);
    try std.testing.expectApproxEqAbs(@as(f32, -3.0), c.x, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, -3.0), c.y, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, -3.0), c.z, 1e-5);
}

test "Vec3 mul" {
    const a = Vec3f.init(1.0, 2.0, 3.0);
    const b = Vec3f.init(4.0, 5.0, 6.0);
    const c = a.mul(b);
    try std.testing.expectApproxEqAbs(@as(f32, 4.0), c.x, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 10.0), c.y, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 18.0), c.z, 1e-5);
}

test "Vec3 mulScalar" {
    const a = Vec3f.init(1.0, 2.0, 3.0);
    const b = @as(f32, 5.0);
    const c = a.mulScalar(b);
    try std.testing.expectApproxEqAbs(@as(f32, 5.0), c.x, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 10.0), c.y, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 15.0), c.z, 1e-5);
}

test "Vec3 div" {
    const a = Vec3f.init(1.0, 2.0, 3.0);
    const b = Vec3f.init(5.0, 6.0, 7.0);
    const c = a.div(b);
    try std.testing.expectApproxEqAbs(@as(f32, 1.0 / 5.0), c.x, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 2.0 / 6.0), c.y, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 3.0 / 7.0), c.z, 1e-5);
}

test "Vec3 divScalar" {
    const a = Vec3f.init(1.0, 2.0, 3.0);
    const b = @as(f32, 4.0);
    const c = a.divScalar(b);
    try std.testing.expectApproxEqAbs(@as(f32, 1.0 / 4.0), c.x, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 2.0 / 4.0), c.y, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 3.0 / 4.0), c.z, 1e-5);
}

test "Vec3 dot" {
    const a = Vec3f.init(1.0, 2.0, 3.0);
    const b = Vec3f.init(4.0, 5.0, 6.0);
    const c = a.dot(b);
    try std.testing.expectApproxEqAbs(@as(f32, 32.0), c, 1e-5);
}

test "Vec3 len" {
    const a = Vec3f.init(1.0, 2.0, 3.0);
    const len = a.len();
    try std.testing.expectApproxEqAbs(@as(f32, @sqrt(14.0)), len, 1e-5);
}

test "Vec3 unit" {
    const a = Vec3f.init(1.0, 2.0, 3.0);
    const c = a.unit();
    try std.testing.expectApproxEqAbs(@as(f32, 1.0 / @sqrt(14.0)), c.x, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 2.0 / @sqrt(14.0)), c.y, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 3.0 / @sqrt(14.0)), c.z, 1e-5);
    try std.testing.expectApproxEqAbs(c.len(), 1.0, 1e-5);

    const b = Vec3f.zero;
    const d = b.unit();
    try std.testing.expect(std.math.isNan(d.x));
    try std.testing.expect(std.math.isNan(d.y));
}

test "Vec3 safeUnit" {
    const safe = Vec3f.init(2.0, 0.0, 0.0);
    const a = Vec3f.init(1.0, 2.0, 3.0);
    const c = a.safeUnit(safe);
    try std.testing.expectApproxEqAbs(@as(f32, 1.0 / @sqrt(14.0)), c.x, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 2.0 / @sqrt(14.0)), c.y, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 3.0 / @sqrt(14.0)), c.z, 1e-5);
    try std.testing.expectApproxEqAbs(c.len(), 1.0, 1e-5);
    const b = Vec3f.zero;
    const d = b.safeUnit(safe);
    try std.testing.expectApproxEqAbs(@as(f32, 1.0), d.x, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 0.0), d.y, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 0.0), d.z, 1e-5);
    try std.testing.expectApproxEqAbs(d.len(), 1.0, 1e-5);
}

test "Vec3 randomUnit" {
    var prng = std.Random.DefaultPrng.init(42);
    for (0..10) |_| {
        const v = Vec3f.randomUnit(prng.random());
        try std.testing.expectApproxEqAbs(@as(f32, 1.0), v.dot(v), 1e-5);
    }
}

test "Vec3 fuzzyEqual" {
    const eps = @as(f32, 0.0625);
    const small_eps = @as(f32, eps / 2.0);
    const large_eps = @as(f32, eps * 2.0);

    const a = Vec3f.init(1.0, 2.0, 3.0);

    const a_p_eps_x = a.add(Vec3f.init(eps, 0.0, 0.0));
    const a_s_eps_x = a.sub(Vec3f.init(eps, 0.0, 0.0));
    const a_p_eps_y = a.add(Vec3f.init(0.0, eps, 0.0));
    const a_s_eps_y = a.sub(Vec3f.init(0.0, eps, 0.0));
    const a_p_eps_z = a.add(Vec3f.init(0.0, 0.0, eps));
    const a_s_eps_z = a.sub(Vec3f.init(0.0, 0.0, eps));

    const a_p_small_eps_x = a.add(Vec3f.init(small_eps, 0.0, 0.0));
    const a_s_small_eps_x = a.sub(Vec3f.init(small_eps, 0.0, 0.0));
    const a_p_small_eps_y = a.add(Vec3f.init(0.0, small_eps, 0.0));
    const a_s_small_eps_y = a.sub(Vec3f.init(0.0, small_eps, 0.0));
    const a_p_small_eps_z = a.add(Vec3f.init(0.0, 0.0, small_eps));
    const a_s_small_eps_z = a.sub(Vec3f.init(0.0, 0.0, small_eps));

    const a_p_large_eps_x = a.add(Vec3f.init(large_eps, 0.0, 0.0));
    const a_s_large_eps_x = a.sub(Vec3f.init(large_eps, 0.0, 0.0));
    const a_p_large_eps_y = a.add(Vec3f.init(0.0, large_eps, 0.0));
    const a_s_large_eps_y = a.sub(Vec3f.init(0.0, large_eps, 0.0));
    const a_p_large_eps_z = a.add(Vec3f.init(0.0, 0.0, large_eps));
    const a_s_large_eps_z = a.sub(Vec3f.init(0.0, 0.0, large_eps));

    try std.testing.expect(a.fuzzyEqual(a, eps));

    try std.testing.expect(a.fuzzyEqual(a_p_eps_x, eps));
    try std.testing.expect(a.fuzzyEqual(a_s_eps_x, eps));
    try std.testing.expect(a.fuzzyEqual(a_p_eps_y, eps));
    try std.testing.expect(a.fuzzyEqual(a_s_eps_y, eps));
    try std.testing.expect(a.fuzzyEqual(a_p_eps_z, eps));
    try std.testing.expect(a.fuzzyEqual(a_s_eps_z, eps));

    try std.testing.expect(a.fuzzyEqual(a_p_small_eps_x, eps));
    try std.testing.expect(a.fuzzyEqual(a_s_small_eps_x, eps));
    try std.testing.expect(a.fuzzyEqual(a_p_small_eps_y, eps));
    try std.testing.expect(a.fuzzyEqual(a_s_small_eps_y, eps));
    try std.testing.expect(a.fuzzyEqual(a_p_small_eps_z, eps));
    try std.testing.expect(a.fuzzyEqual(a_s_small_eps_z, eps));

    try std.testing.expect(!a.fuzzyEqual(a_p_large_eps_x, eps));
    try std.testing.expect(!a.fuzzyEqual(a_s_large_eps_x, eps));
    try std.testing.expect(!a.fuzzyEqual(a_p_large_eps_y, eps));
    try std.testing.expect(!a.fuzzyEqual(a_s_large_eps_y, eps));
    try std.testing.expect(!a.fuzzyEqual(a_p_large_eps_z, eps));
    try std.testing.expect(!a.fuzzyEqual(a_s_large_eps_z, eps));
}

test "Vec3 initVec4" {
    const v = Vec4(f32).init(1.0, 2.0, 3.0, 4.0);
    try std.testing.expectEqual(Vec3f.init(1.0, 2.0, 3.0), Vec3f.initVec4(v));
}

test "Vec3 splat" {
    try std.testing.expectEqual(Vec3f.init(3.0, 3.0, 3.0), Vec3f.splat(3.0));
}

test "Vec3 cross" {
    const eps: f32 = 1e-5;

    // right handed basis
    try std.testing.expect(Vec3f.x_axis.cross(Vec3f.y_axis).fuzzyEqual(Vec3f.z_axis, eps));
    try std.testing.expect(Vec3f.y_axis.cross(Vec3f.z_axis).fuzzyEqual(Vec3f.x_axis, eps));
    try std.testing.expect(Vec3f.z_axis.cross(Vec3f.x_axis).fuzzyEqual(Vec3f.y_axis, eps));

    const a = Vec3f.init(1.0, 2.0, 3.0);
    const b = Vec3f.init(4.0, 5.0, 7.0);
    const c = a.cross(b);
    try std.testing.expect(c.fuzzyEqual(Vec3f.init(-1.0, 5.0, -3.0), eps));
    try std.testing.expect(b.cross(a).fuzzyEqual(c.neg(), eps));

    // parallel
    try std.testing.expect(a.cross(a.mulScalar(2.0)).fuzzyEqual(Vec3f.zero, eps));
}

test "Vec3 format" {
    var buf: [64]u8 = undefined;
    const actual = try std.fmt.bufPrint(&buf, "{f}", .{Vec3f.init(1.0, -2.5, 3.25)});
    try std.testing.expectEqualStrings("(1.000, -2.500, 3.250)", actual);
}
