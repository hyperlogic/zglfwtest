const std = @import("std");
const util = @import("util.zig");
const zopengl = @import("zopengl");
const gl = zopengl.bindings;

const Texture = @This();

obj: gl.Uint = 0,

pub fn init() !Texture {
    return Texture{ .obj = 0 };
}

test {
    std.testing.refAllDecls(@This());
}
