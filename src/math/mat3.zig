const std = @import("std");
const Vec3 = @import("vec3.zig").Vec3;
const Quat = @import("quat.zig").Quat;

pub const Mat3f = Mat3(f32);
pub const Mat3d = Mat3(f64);

pub fn Mat3(comptime T: type) type {
    const type_info = @typeInfo(T);
    switch (type_info) {
        .float => {},
        else => @compileError("Mat3 is only defined for floating point types. Type '" ++ @typeName(T) ++ "' is not supported."),
    }

    return extern struct {
        const Self = @This();

        // column vectors
        x: Vec3(T),
        y: Vec3(T),
        z: Vec3(T),

        pub const identity = Self.init(
            Vec3(T).init(1, 0, 0),
            Vec3(T).init(0, 1, 0),
            Vec3(T).init(0, 0, 1),
        );

        pub fn init(x: Vec3(T), y: Vec3(T), z: Vec3(T)) Self {
            return Self{ .x = x, .y = y, .z = z };
        }

        pub fn initRot(r: Quat(T)) Self {
            const x = r.rotate(Vec3(T).x_axis);
            const y = r.rotate(Vec3(T).y_axis);
            const z = r.rotate(Vec3(T).z_axis);
            return Self.init(x, y, z);
        }

        pub fn initRotScale(r: Quat(T), s: Vec3(T)) Self {
            const x = r.rotate(Vec3(T).x_axis).mulScalar(s.x);
            const y = r.rotate(Vec3(T).y_axis).mulScalar(s.y);
            const z = r.rotate(Vec3(T).z_axis).mulScalar(s.z);
            return Self.init(x, y, z);
        }

        pub fn initRotUniformScale(r: Quat(T), s: T) Self {
            const x = r.rotate(Vec3(T).x_axis).mulScalar(s);
            const y = r.rotate(Vec3(T).y_axis).mulScalar(s);
            const z = r.rotate(Vec3(T).z_axis).mulScalar(s);
            return Self.init(x, y, z);
        }

        pub fn initScale(s: Vec3(T)) Self {
            return Self.init(
                Vec3(T).init(s.x, 0.0, 0.0),
                Vec3(T).init(0.0, s.y, 0.0),
                Vec3(T).init(0.0, 0.0, s.z),
            );
        }

        pub fn initUniformScale(s: T) Self {
            return Self.initScale(Vec3(T).init(s, s, s));
        }

        pub fn mul(self: Self, other: Self) Self {
            const r0 = self.extractRow0();
            const r1 = self.extractRow1();
            const r2 = self.extractRow2();
            return Self.init(
                Vec3(T).init(r0.dot(other.x), r1.dot(other.x), r2.dot(other.x)),
                Vec3(T).init(r0.dot(other.y), r1.dot(other.y), r2.dot(other.y)),
                Vec3(T).init(r0.dot(other.z), r1.dot(other.z), r2.dot(other.z)),
            );
        }

        pub fn extractRot(self: Self) Quat(T) {
            return Quat(T).initMat3(self);
        }

        pub fn extractScale(self: Self) Vec3(T) {
            return Vec3(T).init(self.x.len(), self.y.len(), self.z.len());
        }

        pub fn extractRotScale(self: Self) struct { Quat(T), Vec3(T) } {
            return .{ self.extractRot(), self.extractScale() };
        }

        pub fn extractRow0(self: Self) Vec3(T) {
            return Vec3(T).init(self.x.x, self.y.x, self.z.x);
        }

        pub fn extractRow1(self: Self) Vec3(T) {
            return Vec3(T).init(self.x.y, self.y.y, self.z.y);
        }

        pub fn extractRow2(self: Self) Vec3(T) {
            return Vec3(T).init(self.x.z, self.y.z, self.z.z);
        }

        pub fn xform(self: Self, v: Vec3(T)) Vec3(T) {
            const r0 = self.extractRow0();
            const r1 = self.extractRow1();
            const r2 = self.extractRow2();
            return Vec3(T).init(r0.dot(v), r1.dot(v), r2.dot(v));
        }

        pub fn format(self: Self, writer: *std.Io.Writer) std.Io.Writer.Error!void {
            try writer.print("({f}, {f}, {f})", .{ self.x, self.y, self.z });
        }
    };
}

test "Mat3 compiles" {
    std.testing.refAllDecls(Mat3(f32));
}

fn _testExpectMat3(expected: Mat3f, actual: Mat3f) !void {
    const eps: f32 = 0.0001;
    const pass = expected.x.fuzzyEqual(actual.x, eps) and
        expected.y.fuzzyEqual(actual.y, eps) and
        expected.z.fuzzyEqual(actual.z, eps);
    if (!pass) {
        std.debug.print("expected = {f}, actual = {f}\n", .{ expected, actual });
    }
    try std.testing.expect(pass);
}

// columns are (1, 2, 3), (4, 5, 6), (7, 8, 10)
fn _testMat3() Mat3f {
    const Vec3f = Vec3(f32);
    return Mat3f.init(Vec3f.init(1, 2, 3), Vec3f.init(4, 5, 6), Vec3f.init(7, 8, 10));
}

test "Mat3 initRot" {
    const Vec3f = Vec3(f32);
    try _testExpectMat3(Mat3f.identity, Mat3f.initRot(Quat(f32).identity));

    // 90 about z: x -> y, y -> -x, z -> z
    const r = Quat(f32).initAxisAngle(Vec3f.z_axis, std.math.pi / 2.0);
    const expected = Mat3f.init(Vec3f.init(0, 1, 0), Vec3f.init(-1, 0, 0), Vec3f.init(0, 0, 1));
    try _testExpectMat3(expected, Mat3f.initRot(r));
}

test "Mat3 initRotScale" {
    const Vec3f = Vec3(f32);
    const r = Quat(f32).initAxisAngle(Vec3f.z_axis, std.math.pi / 2.0);
    // scale is applied before rotation
    const expected = Mat3f.init(Vec3f.init(0, 2, 0), Vec3f.init(-3, 0, 0), Vec3f.init(0, 0, 4));
    try _testExpectMat3(expected, Mat3f.initRotScale(r, Vec3f.init(2, 3, 4)));
}

test "Mat3 initRotUniformScale" {
    const Vec3f = Vec3(f32);
    const r = Quat(f32).initAxisAngle(Vec3f.z_axis, std.math.pi / 2.0);
    const expected = Mat3f.init(Vec3f.init(0, 2, 0), Vec3f.init(-2, 0, 0), Vec3f.init(0, 0, 2));
    try _testExpectMat3(expected, Mat3f.initRotUniformScale(r, 2));
}

test "Mat3 initScale" {
    const Vec3f = Vec3(f32);
    const expected = Mat3f.init(Vec3f.init(2, 0, 0), Vec3f.init(0, 3, 0), Vec3f.init(0, 0, 4));
    try _testExpectMat3(expected, Mat3f.initScale(Vec3f.init(2, 3, 4)));
}

test "Mat3 initUniformScale" {
    const Vec3f = Vec3(f32);
    const expected = Mat3f.init(Vec3f.init(2, 0, 0), Vec3f.init(0, 2, 0), Vec3f.init(0, 0, 2));
    try _testExpectMat3(expected, Mat3f.initUniformScale(2));
}

test "Mat3 mul" {
    const Vec3f = Vec3(f32);
    const a = _testMat3();
    const b = Mat3f.init(Vec3f.init(1, 0, 2), Vec3f.init(0, 1, -1), Vec3f.init(3, 1, 0));

    try _testExpectMat3(a, a.mul(Mat3f.identity));
    try _testExpectMat3(a, Mat3f.identity.mul(a));

    const expected = Mat3f.init(Vec3f.init(15, 18, 23), Vec3f.init(-3, -3, -4), Vec3f.init(7, 11, 15));
    try _testExpectMat3(expected, a.mul(b));

    // b is applied first
    const v = Vec3f.init(1, -2, 0.5);
    try std.testing.expect(a.mul(b).xform(v).fuzzyEqual(a.xform(b.xform(v)), 0.0001));
}

test "Mat3 extractRotScale" {
    const Vec3f = Vec3(f32);
    const eps: f32 = 0.0001;
    const r = Quat(f32).initAxisAngle(Vec3f.init(1, 2, 3), 0.7);
    const s = Vec3f.init(2, 3, 0.5);
    const m = Mat3f.initRotScale(r, s);

    try std.testing.expect(m.extractRot().fuzzyEqual(r, eps));
    try std.testing.expect(m.extractScale().fuzzyEqual(s, eps));

    const rot, const scale = m.extractRotScale();
    try std.testing.expect(rot.fuzzyEqual(r, eps));
    try std.testing.expect(scale.fuzzyEqual(s, eps));
}

test "Mat3 extractRow" {
    const Vec3f = Vec3(f32);
    const m = _testMat3();
    try std.testing.expectEqual(Vec3f.init(1, 4, 7), m.extractRow0());
    try std.testing.expectEqual(Vec3f.init(2, 5, 8), m.extractRow1());
    try std.testing.expectEqual(Vec3f.init(3, 6, 10), m.extractRow2());
}

test "Mat3 xform" {
    const Vec3f = Vec3(f32);
    const eps: f32 = 0.0001;
    const m = _testMat3();
    try std.testing.expect(m.xform(Vec3f.y_axis).fuzzyEqual(m.y, eps));
    try std.testing.expect(m.xform(Vec3f.init(1, 2, -1)).fuzzyEqual(Vec3f.init(2, 4, 5), eps));

    // agrees with quat rotation
    const r = Quat(f32).initAxisAngle(Vec3f.init(1, 2, 3), 0.7);
    const v = Vec3f.init(4, 5, 6);
    try std.testing.expect(Mat3f.initRot(r).xform(v).fuzzyEqual(r.rotate(v), eps));
}

test "Mat3 format" {
    var buf: [128]u8 = undefined;
    const actual = try std.fmt.bufPrint(&buf, "{f}", .{Mat3f.identity});
    try std.testing.expectEqualStrings("((1.000, 0.000, 0.000), (0.000, 1.000, 0.000), (0.000, 0.000, 1.000))", actual);
}
