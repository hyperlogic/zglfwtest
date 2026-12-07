pub const Program = @import("program.zig").Program;
pub const Vao = @import("vao.zig").Vao;
pub const Mesh = @import("mesh.zig").Mesh;
pub const MeshBuilder = @import("mesh.zig").MeshBuilder;

const util = @import("util.zig");
pub const checkError = util.checkError;
pub const createArrayBuffer = util.createArrayBuffer;
