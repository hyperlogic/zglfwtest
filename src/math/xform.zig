const std = @import("std");
const Quat = @import("quat.zig").Quat;
const Vec3 = @import("vec3.zig").Vec3;

pub const Xformf = Xform(f32);
pub const Xformd = Xform(f64);

pub fn Xform(comptime T: type) type {
    const type_info = @typeInfo(T);
    switch (type_info) {
        .float => {},
        else => @compileError("Xform is only defined for floating point types. Type '" ++ @typeName(T) ++ "' is not supported."),
    }

    return struct {
        const Self = @This();

        trans: Vec3(T),
        rot: Quat(T),
        scale: T,

        pub fn init(trans: Vec3(T), rot: Quat(T), scale: T) Self {
            return Self{ .trans = trans, .rot = rot, .scale = scale };
        }

        pub fn initRot(rot: Quat(T)) Self {
            return Self.init(Vec3(T).zero, rot, 1.0);
        }

        pub fn initRotScale(rot: Quat(T), scale: T) Self {
            return Self.init(Vec3(T).zero, rot, scale);
        }

        pub fn initTrans(trans: Vec3(T)) Self {
            return Self.init(trans, Quat(T).identity, 1.0);
        }

        pub fn initTransScale(trans: Vec3(T), scale: T) Self {
            return Self.init(trans, Quat(T).identity, scale);
        }

        pub fn initTransRot(trans: Vec3(T), rot: Quat(T)) Self {
            return Self.init(trans, rot, 1.0);
        }
    };
}

test "Xform compiles" {
    std.testing.refAllDecls(Xformf);
}

test "Xform init" {
    const trans = Vec3(f32).init(1, 2, 3);
    const rot = Quat(f32).initAxisAngle(Vec3(f32).y_axis, 0.5);
    const zero = Vec3(f32).zero;
    const identity = Quat(f32).identity;

    const cases = [_]struct { Xformf, Vec3(f32), Quat(f32), f32 }{
        .{ Xformf.init(trans, rot, 2), trans, rot, 2 },
        .{ Xformf.initRot(rot), zero, rot, 1 },
        .{ Xformf.initRotScale(rot, 2), zero, rot, 2 },
        .{ Xformf.initTrans(trans), trans, identity, 1 },
        .{ Xformf.initTransScale(trans, 2), trans, identity, 2 },
        .{ Xformf.initTransRot(trans, rot), trans, rot, 1 },
    };
    for (cases) |case| {
        const actual, const expected_trans, const expected_rot, const expected_scale = case;
        try std.testing.expectEqual(expected_trans, actual.trans);
        try std.testing.expectEqual(expected_rot, actual.rot);
        try std.testing.expectEqual(expected_scale, actual.scale);
    }
}
