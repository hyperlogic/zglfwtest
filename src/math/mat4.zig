const std = @import("std");
const Mat3 = @import("mat3.zig").Mat3;
const Vec3 = @import("vec3.zig").Vec3;
const Vec4 = @import("vec4.zig").Vec4;
const Quat = @import("quat.zig").Quat;

pub const Mat4f = Mat4(f32);
pub const Mat4d = Mat4(f64);

pub fn Mat4(comptime T: type) type {
    const type_info = @typeInfo(T);
    switch (type_info) {
        .float => {},
        else => @compileError("Mat3 is only defined for floating point types. Type '" ++ @typeName(T) ++ "' is not supported."),
    }

    return extern struct {
        const Self = @This();

        // column vectors
        x: Vec4(T),
        y: Vec4(T),
        z: Vec4(T),
        w: Vec4(T),

        pub const identity = Self.init(
            Vec4(T).init(1, 0, 0, 0),
            Vec4(T).init(0, 1, 0, 0),
            Vec4(T).init(0, 0, 1, 0),
            Vec4(T).init(0, 0, 0, 1),
        );

        pub fn init(x: Vec4(T), y: Vec4(T), z: Vec4(T), w: Vec4(T)) Self {
            return Self{ .x = x, .y = y, .z = z, .w = w };
        }

        pub fn splat(v: T) Self {
            return Self.init(Vec4(T).splat(v), Vec4(T).splat(v), Vec4(T).splat(v), Vec4(T).splat(v));
        }

        pub fn initRot(r: Quat(T)) Self {
            const x = r.rotate(Vec3(T).x_axis);
            const y = r.rotate(Vec3(T).y_axis);
            const z = r.rotate(Vec3(T).z_axis);
            return Self.init(
                Vec4(T).initVec3(x, 0),
                Vec4(T).initVec3(y, 0),
                Vec4(T).initVec3(z, 0),
                Vec4(T).init(0, 0, 0, 1),
            );
        }

        pub fn initRotScale(r: Quat(T), s: Vec3(T)) Self {
            const x = r.rotate(Vec3(T).x_axis).mulScalar(s.x);
            const y = r.rotate(Vec3(T).y_axis).mulScalar(s.y);
            const z = r.rotate(Vec3(T).z_axis).mulScalar(s.z);
            return Self.init(
                Vec4(T).initVec3(x, 0),
                Vec4(T).initVec3(y, 0),
                Vec4(T).initVec3(z, 0),
                Vec4(T).init(0, 0, 0, 1),
            );
        }

        pub fn initRotUniformScale(r: Quat(T), s: T) Self {
            const x = r.rotate(Vec3(T).x_axis).mulScalar(s);
            const y = r.rotate(Vec3(T).y_axis).mulScalar(s);
            const z = r.rotate(Vec3(T).z_axis).mulScalar(s);
            return Self.init(
                Vec4(T).initVec3(x, 0),
                Vec4(T).initVec3(y, 0),
                Vec4(T).initVec3(z, 0),
                Vec4(T).init(0, 0, 0, 1),
            );
        }

        pub fn initScale(s: Vec3(T)) Self {
            return Self.init(
                Vec4(T).init(s.x, 0, 0, 0),
                Vec4(T).init(0, s.y, 0, 0),
                Vec4(T).init(0, 0, s.z, 0),
                Vec4(T).init(0, 0, 0, 1),
            );
        }

        pub fn initTrans(t: Vec3(T)) Self {
            return initTransScale(t, Vec3(T).init(1.0, 1.0, 1.0));
        }

        pub fn initTransRot(t: Vec3(T), r: Quat(T)) Self {
            return initTransRotScale(t, r, Vec3(T).init(1.0, 1.0, 1.0));
        }

        pub fn initTransRotScale(t: Vec3(T), r: Quat(T), s: Vec3(T)) Self {
            const x = r.rotate(Vec3(T).x_axis).mulScalar(s.x);
            const y = r.rotate(Vec3(T).y_axis).mulScalar(s.y);
            const z = r.rotate(Vec3(T).z_axis).mulScalar(s.z);
            return Self.init(
                Vec4(T).initVec3(x, 0),
                Vec4(T).initVec3(y, 0),
                Vec4(T).initVec3(z, 0),
                Vec4(T).initVec3(t, 1),
            );
        }

        pub fn initTransRotUniformScale(t: Vec3(T), r: Quat(T), s: T) Self {
            const x = r.rotate(Vec3(T).x_axis).mulScalar(s);
            const y = r.rotate(Vec3(T).y_axis).mulScalar(s);
            const z = r.rotate(Vec3(T).z_axis).mulScalar(s);
            return Self.init(
                Vec4(T).initVec3(x, 0),
                Vec4(T).initVec3(y, 0),
                Vec4(T).initVec3(z, 0),
                Vec4(T).initVec3(t, 1),
            );
        }

        pub fn initTransScale(t: Vec3(T), s: Vec3(T)) Self {
            return Self.init(
                Vec4(T).init(s.x, 0, 0, 0),
                Vec4(T).init(0.0, s.y, 0, 0),
                Vec4(T).init(0, 0, s.z, 0),
                Vec4(T).initVec3(t, 1),
            );
        }

        pub fn initUniformScale(s: T) Self {
            return Self.initScale(Vec3(T).init(s, s, s));
        }

        pub fn initPerspective(fovy: T, aspect: T, near: T, far: T) Self {
            const t = 1.0 / @tan(fovy * 0.5);
            var result = Self.splat(0);
            result.x.x = t / aspect;
            result.y.y = t;
            result.z.z = (far + near) / (near - far);
            result.z.w = -1;
            result.w.z = (2 * far * near) / (near - far);
            return result;
        }

        pub fn initOrtho(left: T, right: T, bottom: T, top: T, near: T, far: T) Self {
            var result = Self.splat(0);
            result.x.x = 2 / (right - left);
            result.y.y = 2 / (top - bottom);
            result.z.z = -2 / (far - near);
            result.w.x = -(right + left) / (right - left);
            result.w.y = -(top + bottom) / (top - bottom);
            result.w.z = -(far + near) / (far - near);
            result.w.w = 1;
            return result;
        }

        pub fn mul(self: Self, other: Self) Self {
            const r0 = self.extractRow0();
            const r1 = self.extractRow1();
            const r2 = self.extractRow2();
            const r3 = self.extractRow3();
            return Self.init(
                Vec4(T).init(r0.dot(other.x), r1.dot(other.x), r2.dot(other.x), r3.dot(other.x)),
                Vec4(T).init(r0.dot(other.y), r1.dot(other.y), r2.dot(other.y), r3.dot(other.y)),
                Vec4(T).init(r0.dot(other.z), r1.dot(other.z), r2.dot(other.z), r3.dot(other.z)),
                Vec4(T).init(r0.dot(other.w), r1.dot(other.w), r2.dot(other.w), r3.dot(other.w)),
            );
        }

        pub fn transpose(self: Self) Self {
            return Self.init(self.extractRow0(), self.extractRow1(), self.extractRow2(), self.extractRow3());
        }

        pub fn orthoInverse(self: Self) Self {
            var result = self.transpose();
            result.x.w = 0;
            result.y.w = 0;
            result.z.w = 0;
            result.w.w = 1;
            const trans = result.xformVec(self.extractTrans()).neg();
            result.w.x = trans.x;
            result.w.y = trans.y;
            result.w.z = trans.z;
            return result;
        }

        pub fn extractTrans(self: Self) Vec3(T) {
            return Vec3(T).init(self.w.x, self.w.y, self.w.z);
        }

        pub fn extractRot(self: Self) Quat(T) {
            return Quat(T).initMat4(self);
        }

        pub fn extractScale(self: Self) Vec3(T) {
            return Vec3(T).init(
                Vec3(T).initVec4(self.x).len(),
                Vec3(T).initVec4(self.y).len(),
                Vec3(T).initVec4(self.z).len(),
            );
        }

        pub fn extractTransRotScale(self: Self) struct { Vec3(T), Quat(T), Vec3(T) } {
            return .{ self.extractTrans(), self.extractRot(), self.extractScale() };
        }

        pub fn extractRow0(self: Self) Vec4(T) {
            return Vec4(T).init(self.x.x, self.y.x, self.z.x, self.w.x);
        }

        pub fn extractRow1(self: Self) Vec4(T) {
            return Vec4(T).init(self.x.y, self.y.y, self.z.y, self.w.y);
        }

        pub fn extractRow2(self: Self) Vec4(T) {
            return Vec4(T).init(self.x.z, self.y.z, self.z.z, self.w.z);
        }

        pub fn extractRow3(self: Self) Vec4(T) {
            return Vec4(T).init(self.x.w, self.y.w, self.z.w, self.w.w);
        }

        pub fn extractMat3(self: Self) Mat3(T) {
            return Mat3(T).init(Vec3(T).initVec4(self.x), Vec3(T).initVec4(self.y), Vec3(T).initVec4(self.z));
        }

        pub fn xformPoint(self: Self, p: Vec3(T)) Vec3(T) {
            const r0 = self.extractRow0();
            const r1 = self.extractRow1();
            const r2 = self.extractRow2();
            const r3 = self.extractRow3();
            const v = Vec4(T).init(p.x, p.y, p.z, 1.0);
            const result = Vec4(T).init(r0.dot(v), r1.dot(v), r2.dot(v), r3.dot(v));
            return Vec3(T).init(result.x / result.w, result.y / result.w, result.z / result.w);
        }

        pub fn xformPointOrtho(self: Self, p: Vec3(T)) Vec3(T) {
            const r0 = Vec3(T).init(self.x.x, self.y.x, self.z.x);
            const r1 = Vec3(T).init(self.x.y, self.y.y, self.z.y);
            const r2 = Vec3(T).init(self.x.z, self.y.z, self.z.z);
            const result = Vec3(T).init(r0.dot(p) + self.w.x, r1.dot(p) + self.w.y, r2.dot(p) + self.w.z);
            return result;
        }

        pub fn xformVec(self: Self, v: Vec3(T)) Vec3(T) {
            const r0 = Vec3(T).init(self.x.x, self.y.x, self.z.x);
            const r1 = Vec3(T).init(self.x.y, self.y.y, self.z.y);
            const r2 = Vec3(T).init(self.x.z, self.y.z, self.z.z);
            const result = Vec3(T).init(r0.dot(v), r1.dot(v), r2.dot(v));
            return result;
        }

        pub fn format(self: Self, writer: *std.Io.Writer) std.Io.Writer.Error!void {
            try writer.print("({f}, {f}, {f}, {f})", .{ self.x, self.y, self.z, self.w });
        }
    };
}

test "Mat4 compiles" {
    std.testing.refAllDecls(Mat4(f32));
}

fn _testExpectMat4(expected: Mat4f, actual: Mat4f) !void {
    const eps: f32 = 0.0001;
    const pass = expected.x.fuzzyEqual(actual.x, eps) and
        expected.y.fuzzyEqual(actual.y, eps) and
        expected.z.fuzzyEqual(actual.z, eps) and
        expected.w.fuzzyEqual(actual.w, eps);
    if (!pass) {
        std.debug.print("expected = {f}, actual = {f}\n", .{ expected, actual });
    }
    try std.testing.expect(pass);
}

fn _testExpectVec3(expected: Vec3(f32), actual: Vec3(f32)) !void {
    const pass = expected.fuzzyEqual(actual, 0.0001);
    if (!pass) {
        std.debug.print("expected = {f}, actual = {f}\n", .{ expected, actual });
    }
    try std.testing.expect(pass);
}

// columns are (1, 2, 3, 4), (5, 6, 7, 8), (9, 10, 11, 12), (13, 14, 15, 16)
fn _testMat4() Mat4f {
    const Vec4f = Vec4(f32);
    return Mat4f.init(Vec4f.init(1, 2, 3, 4), Vec4f.init(5, 6, 7, 8), Vec4f.init(9, 10, 11, 12), Vec4f.init(13, 14, 15, 16));
}

test "Mat4 splat" {
    const v = Vec4(f32).init(2, 2, 2, 2);
    try std.testing.expectEqual(Mat4f.init(v, v, v, v), Mat4f.splat(2));
}

test "Mat4 init from trans, rot & scale" {
    const Vec3f = Vec3(f32);
    const Vec4f = Vec4(f32);
    const t = Vec3f.init(5, 6, 7);
    const s = Vec3f.init(2, 3, 4);
    // 90 about z: x -> y, y -> -x, z -> z
    const r = Quat(f32).initAxisAngle(Vec3f.z_axis, std.math.pi / 2.0);

    const no_trans = Vec4f.init(0, 0, 0, 1);
    const trans = Vec4f.init(5, 6, 7, 1);

    const cases = [_]struct { Mat4f, Mat4f }{
        // expected, actual
        .{ Mat4f.init(Vec4f.init(0, 1, 0, 0), Vec4f.init(-1, 0, 0, 0), Vec4f.init(0, 0, 1, 0), no_trans), Mat4f.initRot(r) },
        .{ Mat4f.init(Vec4f.init(0, 2, 0, 0), Vec4f.init(-3, 0, 0, 0), Vec4f.init(0, 0, 4, 0), no_trans), Mat4f.initRotScale(r, s) },
        .{ Mat4f.init(Vec4f.init(0, 2, 0, 0), Vec4f.init(-2, 0, 0, 0), Vec4f.init(0, 0, 2, 0), no_trans), Mat4f.initRotUniformScale(r, 2) },
        .{ Mat4f.init(Vec4f.init(2, 0, 0, 0), Vec4f.init(0, 3, 0, 0), Vec4f.init(0, 0, 4, 0), no_trans), Mat4f.initScale(s) },
        .{ Mat4f.init(Vec4f.init(2, 0, 0, 0), Vec4f.init(0, 2, 0, 0), Vec4f.init(0, 0, 2, 0), no_trans), Mat4f.initUniformScale(2) },
        .{ Mat4f.init(Vec4f.init(1, 0, 0, 0), Vec4f.init(0, 1, 0, 0), Vec4f.init(0, 0, 1, 0), trans), Mat4f.initTrans(t) },
        .{ Mat4f.init(Vec4f.init(0, 1, 0, 0), Vec4f.init(-1, 0, 0, 0), Vec4f.init(0, 0, 1, 0), trans), Mat4f.initTransRot(t, r) },
        .{ Mat4f.init(Vec4f.init(0, 2, 0, 0), Vec4f.init(-3, 0, 0, 0), Vec4f.init(0, 0, 4, 0), trans), Mat4f.initTransRotScale(t, r, s) },
        .{ Mat4f.init(Vec4f.init(0, 2, 0, 0), Vec4f.init(-2, 0, 0, 0), Vec4f.init(0, 0, 2, 0), trans), Mat4f.initTransRotUniformScale(t, r, 2) },
        .{ Mat4f.init(Vec4f.init(2, 0, 0, 0), Vec4f.init(0, 3, 0, 0), Vec4f.init(0, 0, 4, 0), trans), Mat4f.initTransScale(t, s) },
    };
    for (cases) |case| {
        const expected, const actual = case;
        try _testExpectMat4(expected, actual);
    }
}

test "Mat4 initPerspective" {
    const Vec3f = Vec3(f32);
    // 90 degree fovy, so at distance d the half height is d and the half width is 2d.
    const m = Mat4f.initPerspective(std.math.pi / 2.0, 2.0, 1.0, 10.0);

    // view space looks down -z, near and far map to -1 and 1
    try _testExpectVec3(Vec3f.init(0, 0, -1), m.xformPoint(Vec3f.init(0, 0, -1)));
    try _testExpectVec3(Vec3f.init(0, 0, 1), m.xformPoint(Vec3f.init(0, 0, -10)));

    // frustum corners
    try _testExpectVec3(Vec3f.init(1, 1, -1), m.xformPoint(Vec3f.init(2, 1, -1)));
    try _testExpectVec3(Vec3f.init(-1, -1, 1), m.xformPoint(Vec3f.init(-20, -10, -10)));
}

test "Mat4 initOrtho" {
    const Vec3f = Vec3(f32);
    const m = Mat4f.initOrtho(-1, 3, 2, 8, 1, 10);

    // opposite corners and center of the view volume
    try _testExpectVec3(Vec3f.init(-1, -1, -1), m.xformPoint(Vec3f.init(-1, 2, -1)));
    try _testExpectVec3(Vec3f.init(1, 1, 1), m.xformPoint(Vec3f.init(3, 8, -10)));
    try _testExpectVec3(Vec3f.zero, m.xformPoint(Vec3f.init(1, 5, -5.5)));
}

test "Mat4 mul" {
    const Vec3f = Vec3(f32);
    const Vec4f = Vec4(f32);
    const a = _testMat4();

    try _testExpectMat4(a, a.mul(Mat4f.identity));
    try _testExpectMat4(a, Mat4f.identity.mul(a));

    const b = Mat4f.init(Vec4f.init(1, 0, 0, 1), Vec4f.init(0, 2, 0, 0), Vec4f.init(0, 1, -1, 0), Vec4f.init(1, 0, 1, 0));
    const expected = Mat4f.init(Vec4f.init(14, 16, 18, 20), Vec4f.init(10, 12, 14, 16), Vec4f.init(-4, -4, -4, -4), Vec4f.init(10, 12, 14, 16));
    try _testExpectMat4(expected, a.mul(b));

    // right hand side is applied first
    const t = Mat4f.initTrans(Vec3f.init(1, 2, 3));
    const s = Mat4f.initUniformScale(2);
    try _testExpectVec3(Vec3f.init(3, 4, 5), t.mul(s).xformPoint(Vec3f.one));
    try _testExpectVec3(Vec3f.init(4, 6, 8), s.mul(t).xformPoint(Vec3f.one));
}

test "Mat4 transpose" {
    const Vec4f = Vec4(f32);
    const m = _testMat4();
    const expected = Mat4f.init(Vec4f.init(1, 5, 9, 13), Vec4f.init(2, 6, 10, 14), Vec4f.init(3, 7, 11, 15), Vec4f.init(4, 8, 12, 16));
    try std.testing.expectEqual(expected, m.transpose());
    try std.testing.expectEqual(m, m.transpose().transpose());
}

test "Mat4 orthoInverse" {
    const Vec3f = Vec3(f32);
    const r = Quat(f32).initAxisAngle(Vec3f.init(1, 2, 3), 0.7);
    const m = Mat4f.initTransRot(Vec3f.init(5, -6, 7), r);
    const inv = m.orthoInverse();
    try _testExpectMat4(Mat4f.identity, m.mul(inv));
    try _testExpectMat4(Mat4f.identity, inv.mul(m));
}

test "Mat4 extractTransRotScale" {
    const Vec3f = Vec3(f32);
    const eps: f32 = 0.0001;
    const t = Vec3f.init(5, -6, 7);
    const r = Quat(f32).initAxisAngle(Vec3f.init(1, 2, 3), 0.7);
    const s = Vec3f.init(2, 3, 0.5);
    const m = Mat4f.initTransRotScale(t, r, s);

    try _testExpectVec3(t, m.extractTrans());
    try std.testing.expect(m.extractRot().fuzzyEqual(r, eps));
    try _testExpectVec3(s, m.extractScale());

    const trans, const rot, const scale = m.extractTransRotScale();
    try _testExpectVec3(t, trans);
    try std.testing.expect(rot.fuzzyEqual(r, eps));
    try _testExpectVec3(s, scale);
}

test "Mat4 extractRow" {
    const Vec4f = Vec4(f32);
    const m = _testMat4();
    try std.testing.expectEqual(Vec4f.init(1, 5, 9, 13), m.extractRow0());
    try std.testing.expectEqual(Vec4f.init(2, 6, 10, 14), m.extractRow1());
    try std.testing.expectEqual(Vec4f.init(3, 7, 11, 15), m.extractRow2());
    try std.testing.expectEqual(Vec4f.init(4, 8, 12, 16), m.extractRow3());
}

test "Mat4 extractMat3" {
    const Vec3f = Vec3(f32);
    const expected = Mat3(f32).init(Vec3f.init(1, 2, 3), Vec3f.init(5, 6, 7), Vec3f.init(9, 10, 11));
    try std.testing.expectEqual(expected, _testMat4().extractMat3());
}

test "Mat4 xformPoint, xformPointOrtho & xformVec" {
    const Vec3f = Vec3(f32);
    const r = Quat(f32).initAxisAngle(Vec3f.z_axis, std.math.pi / 2.0);
    const m = Mat4f.initTransRotScale(Vec3f.init(5, 6, 7), r, Vec3f.init(2, 3, 4));
    const v = Vec3f.init(1, 2, 3);

    // scale -> (2, 6, 12), rotate -> (-6, 2, 12), translate -> (-1, 8, 19)
    try _testExpectVec3(Vec3f.init(-1, 8, 19), m.xformPoint(v));
    try _testExpectVec3(Vec3f.init(-1, 8, 19), m.xformPointOrtho(v));
    // vectors ignore translation
    try _testExpectVec3(Vec3f.init(-6, 2, 12), m.xformVec(v));

    // xformPoint divides by w
    var p = Mat4f.identity;
    p.w.w = 2;
    try _testExpectVec3(Vec3f.init(0.5, 1, 1.5), p.xformPoint(v));
}

test "Mat4 format" {
    var buf: [256]u8 = undefined;
    const actual = try std.fmt.bufPrint(&buf, "{f}", .{Mat4f.identity});
    try std.testing.expectEqualStrings(
        "((1.000, 0.000, 0.000, 0.000), (0.000, 1.000, 0.000, 0.000), (0.000, 0.000, 1.000, 0.000), (0.000, 0.000, 0.000, 1.000))",
        actual,
    );
}
