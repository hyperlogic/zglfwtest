const std = @import("std");
const gl = @import("zopengl").bindings;

pub fn checkError(msg: []const u8) void {
    const err_val = gl.getError();
    if (err_val == gl.NO_ERROR) {
        return;
    }
    const err_str = switch (err_val) {
        gl.INVALID_ENUM => "GL_INVALID_ENUM",
        gl.INVALID_VALUE => "GL_INVALID_VALUE",
        gl.INVALID_OPERATION => "GL_INVALID_OPERATION",
        gl.INVALID_FRAMEBUFFER_OPERATION => "GL_INVALID_FRAMEBUFFER_OPERATION",
        gl.OUT_OF_MEMORY => "GL_OUT_OF_MEMORY",
        gl.STACK_UNDERFLOW => "GL_STACK_UNDERFLOW",
        gl.STACK_OVERFLOW => "GL_STACK_OVERFLOW",
        else => "UNKNOWN_ERROR",
    };
    std.log.warn("{s} glGetError {s} ({any})", .{ msg, err_str, err_val });
}

pub fn compileShader(source: []const u8, shader_type: gl.Enum) !gl.Uint {
    const shader = gl.createShader(shader_type);
    if (shader == 0) {
        return error.CreateShaderFailed;
    }
    errdefer gl.deleteShader(shader);

    const src_ptr: [*c]const gl.Char = source.ptr;
    const src_len: gl.Int = @intCast(source.len);
    gl.shaderSource(shader, 1, &src_ptr, &src_len);
    gl.compileShader(shader);

    var compiled: gl.Int = gl.FALSE;
    gl.getShaderiv(shader, gl.COMPILE_STATUS, &compiled);

    if (compiled == 0) {
        var log_buf: [1024]u8 = undefined;
        var log_len: gl.Sizei = 0;
        gl.getShaderInfoLog(shader, log_buf.len, &log_len, &log_buf);
        std.log.err("shader compile failed:\n{s}", .{log_buf[0..@intCast(log_len)]});
        return error.ShaderCompileFailed;
    }
    return shader;
}

pub fn createArrayBuffer(comptime T: type, array: []const T) gl.Uint {
    var buffer: gl.Uint = undefined;
    gl.genBuffers(1, &buffer);
    errdefer gl.deleteBuffers(1, &buffer);
    gl.bindBuffer(gl.ARRAY_BUFFER, buffer);
    gl.bufferData(gl.ARRAY_BUFFER, @intCast(array.len * @sizeOf(T)), array.ptr, gl.STATIC_DRAW);
    gl.bindBuffer(gl.ARRAY_BUFFER, 0);
    return buffer;
}

pub fn createElementArrayBuffer(comptime T: type, array: []const T) gl.Uint {
    var buffer: gl.Uint = undefined;
    gl.genBuffers(1, &buffer);
    errdefer gl.deleteBuffers(1, &buffer);
    // Upload via ARRAY_BUFFER, the ELEMENT_ARRAY_BUFFER binding belongs to whichever vao is currently bound.
    gl.bindBuffer(gl.ARRAY_BUFFER, buffer);
    gl.bufferData(gl.ARRAY_BUFFER, @intCast(array.len * @sizeOf(T)), array.ptr, gl.STATIC_DRAW);
    gl.bindBuffer(gl.ARRAY_BUFFER, 0);
    return buffer;
}

pub fn srgbToLinear(v: f32) f32 {
    return if (v <= 0.04045) v / 12.92 else std.math.pow(f32, (v + 0.055) / 1.055, 2.4);
}

pub fn linearToSrgb(v: f32) f32 {
    return if (v <= 0.0031308) v * 12.92 else 1.055 * std.math.pow(f32, v, 1.0 / 2.4) - 0.055;
}
