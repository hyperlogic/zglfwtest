const std = @import("std");
const util = @import("util.zig");
const c = @import("stb_image");

const Image = @This();

const PixelFormat = enum {
    gray,
    gray_alpha,
    rgb,
    rgb_alpha,
};

width: usize,
height: usize,
pixel_format: PixelFormat,
is_srgb: bool,
data: []u8,

fn preMultiplyAlpha(bytes: []u8, pixel_format: PixelFormat) void {
    const pixel_size: usize = switch (pixel_format) {
        .gray_alpha => 2,
        .rgb_alpha => 4,
        else => {
            return;
        },
    };
    for (0..bytes.len / pixel_size) |i| {
        const pixel = bytes[i * pixel_size ..][0..pixel_size];
        const alpha: u16 = pixel[pixel_size - 1]; // use u16 to prevent overflow when multiplying
        if (alpha == 255) continue;

        // do pre-multiply in linear space
        const a = @as(f32, @floatFromInt(alpha)) / 255.0;
        for (pixel[0 .. pixel_size - 1]) |*p| {
            const linear = util.srgbToLinear(@as(f32, @floatFromInt(p.*)) / 255.0);
            p.* = @intFromFloat(@round(util.linearToSrgb(linear * a) * 255.0));
        }
    }
}

pub fn initBytes(bytes: []const u8) !Image {
    var w: c_int = undefined;
    var h: c_int = undefined;
    var channels: c_int = undefined;
    c.stbi_set_flip_vertically_on_load(1);
    const stbi_data = c.stbi_load_from_memory(bytes.ptr, @intCast(bytes.len), &w, &h, &channels, 0);
    if (stbi_data == null) {
        const reason = c.stbi_failure_reason();
        std.log.err("Image.initBytes LoadFromMemoryError: {s}", .{std.mem.span(reason)});
        return error.LoadFromMemoryError;
    }
    errdefer c.stbi_image_free(stbi_data);

    const pixel_format = switch (channels) {
        1 => PixelFormat.gray,
        2 => PixelFormat.gray_alpha,
        3 => PixelFormat.rgb,
        4 => PixelFormat.rgb_alpha,
        else => {
            std.log.err("Image.initBytes unsupported channel count {d}", .{channels});
            return error.UnsupportedChannelCount;
        },
    };

    const width: usize = @intCast(w);
    const height: usize = @intCast(h);
    const pixel_size: usize = @intCast(channels);
    const data_size = width * height * pixel_size;
    const data = stbi_data[0..data_size];

    preMultiplyAlpha(data, pixel_format);

    return Image{
        .width = width,
        .height = height,
        .pixel_format = pixel_format,
        .data = data,
        .is_srgb = true,
    };
}

pub fn initFile(io: std.Io, gpa: std.mem.Allocator, path: []const u8) !Image {
    const bytes = std.Io.Dir.cwd().readFileAlloc(io, path, gpa, .limited(256 * 1024 * 1024)) catch |err| {
        std.log.err("Image.initFile {s}: {t}", .{ path, err });
        return err;
    };
    defer gpa.free(bytes);

    return initBytes(bytes);
}

pub fn deinit(self: *Image) void {
    c.stbi_image_free(self.data.ptr);
    self.* = undefined;
}

test {
    std.testing.refAllDecls(@This());
}
