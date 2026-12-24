const std = @import("std");
const Vec3 = @import("vec3.zig").Vec3;

pub const Aabbf = Aabb(f32);
pub const Aabbd = Aabb(f64);

pub fn Aabb(comptime T: type) type {
    const type_info = @typeInfo(T);
    switch (type_info) {
        .float => {},
        else => @compileError("Aabb is only defined for floating point types. Type '" ++ @typeName(T) ++ "' is not supported."),
    }

    return struct {
        const Self = @This();

        min: Vec3(T),
        max: Vec3(T),

        pub fn init(min: Vec3(T), max: Vec3(T)) Self {
            return Self{ .min = min, .max = max };
        }

        pub fn initEmpty() Self {
            const inf = std.math.inf(T);
            return Self.init(Vec3(T).splat(inf), Vec3(T).splat(-inf));
        }

        pub fn contains(self: Self, p: Vec3(T)) bool {
            return (p.x >= self.min.x and p.x <= self.max.x) and
                (p.y >= self.min.y and p.y <= self.max.y) and
                (p.z >= self.min.z and p.z <= self.max.z);
        }
    };
}

test "Aabb compiles" {
    std.testing.refAllDecls(Aabbf);
}

test "Aabb init" {
    const min = Vec3(f32).init(-1, -2, -3);
    const max = Vec3(f32).init(1, 2, 3);
    const a = Aabbf.init(min, max);
    try std.testing.expectEqual(min, a.min);
    try std.testing.expectEqual(max, a.max);
}

test "Aabb initEmpty" {
    const Vec3f = Vec3(f32);
    const a = Aabbf.initEmpty();
    const inf = std.math.inf(f32);
    // inverted, so that the first min/max against a point yields that point.
    try std.testing.expectEqual(Vec3f.splat(inf), a.min);
    try std.testing.expectEqual(Vec3f.splat(-inf), a.max);

    try std.testing.expect(!a.contains(Vec3f.zero));
    try std.testing.expect(!a.contains(Vec3f.init(1, -2, 3)));
}

test "Aabb contains" {
    const Vec3f = Vec3(f32);
    const a = Aabbf.init(Vec3f.init(-1, -2, -3), Vec3f.init(1, 2, 3));
    const cases = [_]struct { Vec3f, bool }{
        .{ Vec3f.zero, true },

        // boundary is inclusive
        .{ a.min, true },
        .{ a.max, true },

        // outside on exactly one side of one axis
        .{ Vec3f.init(-1.5, 0, 0), false },
        .{ Vec3f.init(1.5, 0, 0), false },
        .{ Vec3f.init(0, -2.5, 0), false },
        .{ Vec3f.init(0, 2.5, 0), false },
        .{ Vec3f.init(0, 0, -3.5), false },
        .{ Vec3f.init(0, 0, 3.5), false },
    };
    for (cases) |case| {
        const p, const expected = case;
        try std.testing.expectEqual(expected, a.contains(p));
    }
}
