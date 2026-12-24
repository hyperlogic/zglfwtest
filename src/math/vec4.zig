const std = @import("std");
const Vec3 = @import("vec3.zig").Vec3;

pub const Vec4f = Vec4(f32);
pub const Vec4d = Vec4(f64);

pub fn Vec4(comptime T: type) type {
    const type_info = @typeInfo(T);
    switch (type_info) {
        .float => {},
        else => @compileError("Vec4 is only defined for floating point types. Type '" ++ @typeName(T) ++ "' is not supported."),
    }

    return extern struct {
        const Self = @This();

        x: T,
        y: T,
        z: T,
        w: T,

        pub const zero: Self = Self.init(0, 0, 0, 0);
        pub const one: Self = Self.init(1, 1, 1, 1);

        pub fn init(x: T, y: T, z: T, w: T) Self {
            return Self{ .x = x, .y = y, .z = z, .w = w };
        }

        pub fn splat(v: T) Self {
            return Self.init(v, v, v, v);
        }

        pub fn initVec3(v3: Vec3(T), w: T) Self {
            return Self.init(v3.x, v3.y, v3.z, w);
        }

        pub fn neg(self: Self) Self {
            return Self.init(-self.x, -self.y, -self.z, -self.w);
        }

        pub fn add(self: Self, other: Self) Self {
            return Self.init(self.x + other.x, self.y + other.y, self.z + other.z, self.w + other.w);
        }

        pub fn sub(self: Self, other: Self) Self {
            return Self.init(self.x - other.x, self.y - other.y, self.z - other.z, self.w - other.w);
        }

        pub fn mul(self: Self, other: Self) Self {
            return Self.init(self.x * other.x, self.y * other.y, self.z * other.z, self.w * other.w);
        }

        pub fn mulScalar(self: Self, scalar: T) Self {
            return Self.init(self.x * scalar, self.y * scalar, self.z * scalar, self.w * scalar);
        }

        pub fn div(self: Self, other: Self) Self {
            return Self.init(self.x / other.x, self.y / other.y, self.z / other.z, self.w / other.w);
        }

        pub fn divScalar(self: Self, scalar: T) Self {
            return Self.init(self.x / scalar, self.y / scalar, self.z / scalar, self.w / scalar);
        }

        pub fn dot(self: Self, other: Self) T {
            return self.x * other.x + self.y * other.y + self.z * other.z + self.w * other.w;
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

        pub fn fuzzyEqual(self: Self, other: Self, eps: T) bool {
            return @abs(self.x - other.x) <= eps and
                @abs(self.y - other.y) <= eps and
                @abs(self.z - other.z) <= eps and
                @abs(self.w - other.w) <= eps;
        }

        pub fn format(self: Self, writer: *std.Io.Writer) std.Io.Writer.Error!void {
            try writer.print("({d:.3}, {d:.3}, {d:.3}, {d:.3})", .{ self.x, self.y, self.z, self.w });
        }
    };
}

test "Vec4 compiles" {
    std.testing.refAllDecls(Vec4f);
}

test "Vec4 neg" {
    const a = Vec4f.init(1.0, 2.0, 3.0, 4.0);
    const c = a.neg();
    try std.testing.expectApproxEqAbs(@as(f32, -1.0), c.x, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, -2.0), c.y, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, -3.0), c.z, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, -4.0), c.w, 1e-5);
}

test "Vec4 add" {
    const a = Vec4f.init(1.0, 2.0, 3.0, 4.0);
    const b = Vec4f.init(5.0, 6.0, 7.0, 8.0);
    const c = a.add(b);
    try std.testing.expectApproxEqAbs(@as(f32, 6.0), c.x, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 8.0), c.y, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 10.0), c.z, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 12.0), c.w, 1e-5);
}

test "Vec4 sub" {
    const a = Vec4f.init(1.0, 2.0, 3.0, 4.0);
    const b = Vec4f.init(5.0, 6.0, 7.0, 8.0);
    const c = a.sub(b);
    try std.testing.expectApproxEqAbs(@as(f32, -4.0), c.x, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, -4.0), c.y, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, -4.0), c.z, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, -4.0), c.w, 1e-5);
}

test "Vec4 mul" {
    const a = Vec4f.init(1.0, 2.0, 3.0, 4.0);
    const b = Vec4f.init(5.0, 6.0, 7.0, 8.0);
    const c = a.mul(b);
    try std.testing.expectApproxEqAbs(@as(f32, 5.0), c.x, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 12.0), c.y, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 21.0), c.z, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 32.0), c.w, 1e-5);
}

test "Vec4 mulScalar" {
    const a = Vec4f.init(1.0, 2.0, 3.0, 4.0);
    const b = @as(f32, 5.0);
    const c = a.mulScalar(b);
    try std.testing.expectApproxEqAbs(@as(f32, 5.0), c.x, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 10.0), c.y, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 15.0), c.z, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 20.0), c.w, 1e-5);
}

test "Vec4 div" {
    const a = Vec4f.init(1.0, 2.0, 3.0, 4.0);
    const b = Vec4f.init(5.0, 6.0, 7.0, 8.0);
    const c = a.div(b);
    try std.testing.expectApproxEqAbs(@as(f32, 1.0 / 5.0), c.x, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 2.0 / 6.0), c.y, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 3.0 / 7.0), c.z, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 4.0 / 8.0), c.w, 1e-5);
}

test "Vec4 divScalar" {
    const a = Vec4f.init(1.0, 2.0, 3.0, 4.0);
    const b = @as(f32, 5.0);
    const c = a.divScalar(b);
    try std.testing.expectApproxEqAbs(@as(f32, 1.0 / 5.0), c.x, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 2.0 / 5.0), c.y, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 3.0 / 5.0), c.z, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 4.0 / 5.0), c.w, 1e-5);
}

test "Vec4 dot" {
    const a = Vec4f.init(1.0, 2.0, 3.0, 4.0);
    const b = Vec4f.init(5.0, 6.0, 7.0, 8.0);
    const c = a.dot(b);
    try std.testing.expectApproxEqAbs(@as(f32, 70.0), c, 1e-5);
}

test "Vec4 len" {
    const a = Vec4f.init(1.0, 2.0, 3.0, 4.0);
    const len = a.len();
    try std.testing.expectApproxEqAbs(@as(f32, @sqrt(30.0)), len, 1e-5);
}

test "Vec4 unit" {
    const a = Vec4f.init(1.0, 2.0, 3.0, 4.0);
    const c = a.unit();
    try std.testing.expectApproxEqAbs(@as(f32, 1.0 / @sqrt(30.0)), c.x, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 2.0 / @sqrt(30.0)), c.y, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 3.0 / @sqrt(30.0)), c.z, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 4.0 / @sqrt(30.0)), c.w, 1e-5);
    try std.testing.expectApproxEqAbs(c.len(), 1.0, 1e-5);

    const b = Vec4f.zero;
    const d = b.unit();
    try std.testing.expect(std.math.isNan(d.x));
    try std.testing.expect(std.math.isNan(d.y));
}

test "Vec4 safeUnit" {
    const safe = Vec4f.init(2.0, 0.0, 0.0, 0.0);
    const a = Vec4f.init(1.0, 2.0, 3.0, 4.0);
    const c = a.safeUnit(safe);
    try std.testing.expectApproxEqAbs(@as(f32, 1.0 / @sqrt(30.0)), c.x, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 2.0 / @sqrt(30.0)), c.y, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 3.0 / @sqrt(30.0)), c.z, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 4.0 / @sqrt(30.0)), c.w, 1e-5);
    try std.testing.expectApproxEqAbs(c.len(), 1.0, 1e-5);
    const b = Vec4f.zero;
    const d = b.safeUnit(safe);
    try std.testing.expectApproxEqAbs(@as(f32, 1.0), d.x, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 0.0), d.y, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 0.0), d.z, 1e-5);
    try std.testing.expectApproxEqAbs(@as(f32, 0.0), d.w, 1e-5);
    try std.testing.expectApproxEqAbs(d.len(), 1.0, 1e-5);
}

test "Vec4 fuzzyEqual" {
    const eps = @as(f32, 0.0625);
    const small_eps = @as(f32, eps / 2.0);
    const large_eps = @as(f32, eps * 2.0);

    const a = Vec4f.init(1.0, 2.0, 3.0, 4.0);

    const a_p_eps_x = a.add(Vec4f.init(eps, 0.0, 0.0, 0.0));
    const a_s_eps_x = a.sub(Vec4f.init(eps, 0.0, 0.0, 0.0));
    const a_p_eps_y = a.add(Vec4f.init(0.0, eps, 0.0, 0.0));
    const a_s_eps_y = a.sub(Vec4f.init(0.0, eps, 0.0, 0.0));
    const a_p_eps_z = a.add(Vec4f.init(0.0, 0.0, eps, 0.0));
    const a_s_eps_z = a.sub(Vec4f.init(0.0, 0.0, eps, 0.0));
    const a_p_eps_w = a.add(Vec4f.init(0.0, 0.0, 0.0, eps));
    const a_s_eps_w = a.sub(Vec4f.init(0.0, 0.0, 0.0, eps));

    const a_p_small_eps_x = a.add(Vec4f.init(small_eps, 0.0, 0.0, 0.0));
    const a_s_small_eps_x = a.sub(Vec4f.init(small_eps, 0.0, 0.0, 0.0));
    const a_p_small_eps_y = a.add(Vec4f.init(0.0, small_eps, 0.0, 0.0));
    const a_s_small_eps_y = a.sub(Vec4f.init(0.0, small_eps, 0.0, 0.0));
    const a_p_small_eps_z = a.add(Vec4f.init(0.0, 0.0, small_eps, 0.0));
    const a_s_small_eps_z = a.sub(Vec4f.init(0.0, 0.0, small_eps, 0.0));
    const a_p_small_eps_w = a.add(Vec4f.init(0.0, 0.0, 0.0, small_eps));
    const a_s_small_eps_w = a.sub(Vec4f.init(0.0, 0.0, 0.0, small_eps));

    const a_p_large_eps_x = a.add(Vec4f.init(large_eps, 0.0, 0.0, 0.0));
    const a_s_large_eps_x = a.sub(Vec4f.init(large_eps, 0.0, 0.0, 0.0));
    const a_p_large_eps_y = a.add(Vec4f.init(0.0, large_eps, 0.0, 0.0));
    const a_s_large_eps_y = a.sub(Vec4f.init(0.0, large_eps, 0.0, 0.0));
    const a_p_large_eps_z = a.add(Vec4f.init(0.0, 0.0, large_eps, 0.0));
    const a_s_large_eps_z = a.sub(Vec4f.init(0.0, 0.0, large_eps, 0.0));
    const a_p_large_eps_w = a.add(Vec4f.init(0.0, 0.0, 0.0, large_eps));
    const a_s_large_eps_w = a.sub(Vec4f.init(0.0, 0.0, 0.0, large_eps));

    try std.testing.expect(a.fuzzyEqual(a, eps));

    try std.testing.expect(a.fuzzyEqual(a_p_eps_x, eps));
    try std.testing.expect(a.fuzzyEqual(a_s_eps_x, eps));
    try std.testing.expect(a.fuzzyEqual(a_p_eps_y, eps));
    try std.testing.expect(a.fuzzyEqual(a_s_eps_y, eps));
    try std.testing.expect(a.fuzzyEqual(a_p_eps_z, eps));
    try std.testing.expect(a.fuzzyEqual(a_s_eps_z, eps));
    try std.testing.expect(a.fuzzyEqual(a_p_eps_w, eps));
    try std.testing.expect(a.fuzzyEqual(a_s_eps_w, eps));

    try std.testing.expect(a.fuzzyEqual(a_p_small_eps_x, eps));
    try std.testing.expect(a.fuzzyEqual(a_s_small_eps_x, eps));
    try std.testing.expect(a.fuzzyEqual(a_p_small_eps_y, eps));
    try std.testing.expect(a.fuzzyEqual(a_s_small_eps_y, eps));
    try std.testing.expect(a.fuzzyEqual(a_p_small_eps_z, eps));
    try std.testing.expect(a.fuzzyEqual(a_s_small_eps_z, eps));
    try std.testing.expect(a.fuzzyEqual(a_p_small_eps_w, eps));
    try std.testing.expect(a.fuzzyEqual(a_s_small_eps_w, eps));

    try std.testing.expect(!a.fuzzyEqual(a_p_large_eps_x, eps));
    try std.testing.expect(!a.fuzzyEqual(a_s_large_eps_x, eps));
    try std.testing.expect(!a.fuzzyEqual(a_p_large_eps_y, eps));
    try std.testing.expect(!a.fuzzyEqual(a_s_large_eps_y, eps));
    try std.testing.expect(!a.fuzzyEqual(a_p_large_eps_z, eps));
    try std.testing.expect(!a.fuzzyEqual(a_s_large_eps_z, eps));
    try std.testing.expect(!a.fuzzyEqual(a_p_large_eps_w, eps));
    try std.testing.expect(!a.fuzzyEqual(a_s_large_eps_w, eps));
}

test "Vec4 splat" {
    try std.testing.expectEqual(Vec4f.init(3.0, 3.0, 3.0, 3.0), Vec4f.splat(3.0));
}

test "Vec4 initVec3" {
    const v = Vec3(f32).init(1.0, 2.0, 3.0);
    try std.testing.expectEqual(Vec4f.init(1.0, 2.0, 3.0, 4.0), Vec4f.initVec3(v, 4.0));
}

test "Vec4 format" {
    var buf: [64]u8 = undefined;
    const actual = try std.fmt.bufPrint(&buf, "{f}", .{Vec4f.init(1.0, -2.5, 3.25, 0.0)});
    try std.testing.expectEqualStrings("(1.000, -2.500, 3.250, 0.000)", actual);
}
