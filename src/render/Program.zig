const builtin = @import("builtin");
const math = @import("../math/root.zig");
const std = @import("std");
const util = @import("util.zig");
const zopengl = @import("zopengl");
const gl = zopengl.bindings;
const OwnedStringHashMap = @import("owned_string_hash_map.zig").OwnedStringHashMap;

const Vec2f = math.Vec2f;
const Vec3f = math.Vec3f;
const Vec4f = math.Vec4f;
const Mat3f = math.Mat3f;
const Mat4f = math.Mat4f;

const Program = @This();

pub const ActiveVar = struct {
    size: gl.Int,
    type: gl.Uint,
    loc: gl.Int,
};

pub const Macro = struct { name: []const u8, value: []const u8 };

pub const SourceCode = struct {
    vert: []const u8,
    frag: []const u8,
    geom: ?[]const u8 = null,
    macros: []const Macro = &.{},
    log_uniforms: bool = false,
    log_attribs: bool = false,
};

allocator: std.mem.Allocator,
prog: gl.Uint = 0,
vert_shader: gl.Uint = 0,
geom_shader: gl.Uint = 0,
frag_shader: gl.Uint = 0,

uniform_map: OwnedStringHashMap(ActiveVar),
attrib_map: OwnedStringHashMap(ActiveVar),

pub fn init(allocator: std.mem.Allocator, src: SourceCode) !Program {
    var self = Program{
        .allocator = allocator,
        .uniform_map = OwnedStringHashMap(ActiveVar).init(allocator),
        .attrib_map = OwnedStringHashMap(ActiveVar).init(allocator),
    };

    const header = if (builtin.os.tag == .emscripten)
        "#version 300 es\nprecision highp float;"
    else if (builtin.abi.isAndroid())
        "#version 320 es\nprecision highp float;"
    else if (builtin.os.tag.isDarwin())
        "#version 410"
    else
        "#version 460";

    const max_num_macros = 10;
    var macro_buf: [max_num_macros]Macro = undefined;
    macro_buf[0] = .{ .name = "/*%%HEADER%%*/", .value = header };
    var num_macros: usize = 1;
    if (num_macros + src.macros.len > max_num_macros) {
        return error.TooManyMacros;
    }
    @memcpy(macro_buf[num_macros..][0..src.macros.len], src.macros);
    num_macros += src.macros.len;

    // const expanded = try expandMacros(allocator, source.vert, macro_buf[0..n]);

    self.vert_shader = try util.compileShader(src.vert, gl.VERTEX_SHADER);
    errdefer gl.deleteShader(self.vert_shader);

    self.frag_shader = try util.compileShader(src.frag, gl.FRAGMENT_SHADER);
    errdefer gl.deleteShader(self.frag_shader);

    if (src.geom) |s| {
        self.geom_shader = try util.compileShader(s, gl.GEOMETRY_SHADER);
        errdefer gl.deleteShader(self.geom_shader);
    }

    self.prog = gl.createProgram();
    if (self.prog == 0) {
        return error.CreateProgramFailed;
    }
    errdefer gl.deleteProgram(self.prog);

    gl.attachShader(self.prog, self.vert_shader);
    gl.attachShader(self.prog, self.frag_shader);
    if (self.geom_shader > 0) {
        gl.attachShader(self.prog, self.geom_shader);
    }

    gl.linkProgram(self.prog);

    var linked: gl.Int = gl.FALSE;
    gl.getProgramiv(self.prog, gl.LINK_STATUS, &linked);

    var str_buf: [1024]u8 = undefined;
    var str_len: gl.Sizei = 0;

    if (linked == gl.FALSE) {
        gl.getProgramInfoLog(self.prog, str_buf.len, &str_len, &str_buf);
        std.log.err("program link failed:\n{s}", .{str_buf[0..@intCast(str_len)]});
        return error.ProgramLinkFailed;
    }

    var num_uniforms: gl.Int = undefined;
    gl.getProgramiv(self.prog, gl.ACTIVE_UNIFORMS, &num_uniforms);
    if (src.log_uniforms) std.log.info("uniforms", .{});
    const uniform_count: usize = @intCast(num_uniforms);
    for (0..uniform_count) |i| {
        var var_size: gl.Int = undefined;
        var var_type: gl.Uint = undefined;
        gl.getActiveUniform(self.prog, @intCast(i), str_buf.len, &str_len, &var_size, &var_type, &str_buf);
        const var_loc: gl.Int = gl.getUniformLocation(self.prog, &str_buf);
        const name = str_buf[0..@intCast(str_len)];
        const active_var = ActiveVar{ .size = var_size, .type = var_type, .loc = var_loc };
        if (src.log_uniforms) std.log.info("    {s}: {any}", .{ name, active_var });
        try self.uniform_map.put(name, active_var);
    }

    var num_attribs: gl.Int = undefined;
    gl.getProgramiv(self.prog, gl.ACTIVE_ATTRIBUTES, &num_attribs);
    if (src.log_attribs) std.log.info("attribs", .{});
    const attrib_count: usize = @intCast(num_attribs);
    for (0..attrib_count) |i| {
        var var_size: gl.Int = undefined;
        var var_type: gl.Uint = undefined;
        gl.getActiveAttrib(self.prog, @intCast(i), str_buf.len, &str_len, &var_size, &var_type, &str_buf);
        const name = str_buf[0..@intCast(str_len)];
        const var_loc: gl.Int = gl.getAttribLocation(self.prog, &str_buf);
        const active_var = ActiveVar{ .size = var_size, .type = var_type, .loc = var_loc };
        if (src.log_attribs) std.log.info("    {s}: {any}, ", .{ name, active_var });
        try self.attrib_map.put(name, active_var);
    }

    util.checkError("Program.create");
    return self;
}

pub fn deinit(self: *Program) void {
    self.uniform_map.deinit();
    self.attrib_map.deinit();
    gl.deleteShader(self.vert_shader);
    gl.deleteShader(self.geom_shader);
    gl.deleteShader(self.frag_shader);
    gl.deleteProgram(self.prog);
    self.* = undefined;
}

pub fn addMacro(self: Program, key: []const u8, value: []const u8) !void {
    self.macros.push(key, value);
}

pub fn setUniformFloat(self: Program, name: []const u8, value: f32) !void {
    const active_var = try self.getActiveUniform(name);
    gl.uniform1fv(active_var.loc, 1, @ptrCast(&value));
}

pub fn setUniformVec2f(self: Program, name: []const u8, value: Vec2f) !void {
    const active_var = try self.getActiveUniform(name);
    gl.uniform2fv(active_var.loc, 1, @ptrCast(&value));
}

pub fn setUniformVec3f(self: Program, name: []const u8, value: Vec3f) !void {
    const active_var = try self.getActiveUniform(name);
    gl.uniform3fv(active_var.loc, 1, @ptrCast(&value));
}

pub fn setUniformVec4f(self: Program, name: []const u8, value: Vec4f) !void {
    const active_var = try self.getActiveUniform(name);
    gl.uniform4fv(active_var.loc, 1, @ptrCast(&value));
}

pub fn setUniformMat3f(self: Program, name: []const u8, value: Mat3f) !void {
    const active_var = try self.getActiveUniform(name);
    gl.uniformMatrix3fv(active_var.loc, 1, gl.FALSE, @ptrCast(&value));
}

pub fn setUniformMat4f(self: Program, name: []const u8, value: Mat4f) !void {
    const active_var = try self.getActiveUniform(name);
    gl.uniformMatrix4fv(active_var.loc, 1, gl.FALSE, @ptrCast(&value));
}

pub fn getActiveUniform(self: Program, name: []const u8) !ActiveVar {
    if (self.uniform_map.get(name)) |u| {
        return u;
    } else {
        return error.UniformNotFound;
    }
}

pub fn getActiveAttrib(self: Program, name: []const u8) !ActiveVar {
    if (self.attrib_map.get(name)) |u| {
        return u;
    } else {
        return error.AttribNotFound;
    }
}

pub fn bind(self: Program) void {
    gl.useProgram(self.prog);
}

test {
    std.testing.refAllDecls(@This());
}
