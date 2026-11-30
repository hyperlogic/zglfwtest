const std = @import("std");
const math = @import("../math/root.zig");
const gl = @import("zopengl").bindings;
const Program = @import("program.zig").Program;
const Vao = @import("vao.zig").Vao;

pub const Mesh = struct {
    const Self = @This;

    allocator: std.mem.Allocator,

    vao: *Vao,
    prog: *Program,
    node: *Node,
};
