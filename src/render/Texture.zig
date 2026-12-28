const std = @import("std");
const util = @import("util.zig");
const zopengl = @import("zopengl");
const gl = zopengl.bindings;
const Image = @import("Image.zig");

const Texture = @This();

pub const MinFilter = enum(gl.Int) {
    nearest = gl.NEAREST,
    linear = gl.LINEAR,
    nearest_mipmap_nearest = gl.NEAREST_MIPMAP_NEAREST,
    linear_mipmap_nearest = gl.LINEAR_MIPMAP_NEAREST,
    nearest_mipmap_linear = gl.NEAREST_MIPMAP_LINEAR,
    linear_mipmap_linear = gl.LINEAR_MIPMAP_LINEAR,

    pub fn toGlInt(self: MinFilter) gl.Int {
        return @backingInt(self);
    }
};

pub const MagFilter = enum(gl.Int) {
    nearest = gl.NEAREST,
    linear = gl.LINEAR,

    pub fn toGlInt(self: MagFilter) gl.Int {
        return @backingInt(self);
    }
};

pub const WrapType = enum(gl.Int) {
    repeat = gl.REPEAT,
    mirrored_repeat = gl.MIRRORED_REPEAT,
    clamp_to_edge = gl.CLAMP_TO_EDGE,

    pub fn toGlInt(self: WrapType) gl.Int {
        return @backingInt(self);
    }
};

pub const Params = struct {
    min_filter: MinFilter,
    mag_filter: MagFilter,
    s_wrap: WrapType,
    t_wrap: WrapType,
};

fn setTexParameters(params: Params) void {
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, params.min_filter.toGlInt());
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, params.mag_filter.toGlInt());
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, params.s_wrap.toGlInt());
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, params.t_wrap.toGlInt());
}

obj: gl.Uint,
has_alpha_channel: bool,

pub fn initImage(image: Image, params: Params) !Texture {
    var obj: gl.Uint = 0;
    gl.genTextures(1, &obj);
    gl.bindTexture(gl.TEXTURE_2D, obj);

    setTexParameters(params);
    gl.pixelStorei(gl.UNPACK_ALIGNMENT, 1);

    const pixel_format: gl.Enum = switch (image.pixel_format) {
        .r8 => gl.RED,
        .rg8 => gl.RG,
        .rgb8 => gl.RGB,
        .rgba8 => gl.RGBA,
    };

    const internal_format: gl.Enum = switch (image.pixel_format) {
        .r8 => gl.R8,
        .rg8 => gl.RG8,
        .rgb8 => if (image.is_srgb) gl.SRGB8 else gl.RGB8,
        .rgba8 => if (image.is_srgb) gl.SRGB8_ALPHA8 else gl.RGBA8,
    };

    gl.texImage2D(gl.TEXTURE_2D, 0, internal_format, @intCast(image.width), @intCast(image.height), 0, pixel_format, gl.UNSIGNED_BYTE, image.data.ptr);

    switch (params.min_filter) {
        .nearest_mipmap_nearest, .linear_mipmap_nearest, .nearest_mipmap_linear, .linear_mipmap_linear => {
            gl.generateMipmap(gl.TEXTURE_2D);
        },
        else => {},
    }
    const has_alpha_channel = switch (image.pixel_format) {
        .rgba8 => true,
        else => false,
    };
    return Texture{ .obj = obj, .has_alpha_channel = has_alpha_channel };
}

//pub fn init(width: usize, height: usize, internal_format: gl.UInt, format: gl.UInt, type: gl.UInt, params: Params) !Texture {}

pub fn deinit(self: Texture) void {
    gl.deleteTextures(1, &self.obj);
}

test {
    std.testing.refAllDecls(@This());
}
