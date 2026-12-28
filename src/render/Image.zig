const std = @import("std");
const c = @import("stb_image");

const Image = @This();

pub const PixelFormat = enum {
    r8,
    rg8,
    rgb8,
    rgba8,
};

width: usize,
height: usize,
pixel_format: PixelFormat,
is_srgb: bool,
data: []u8,

/// Rows are stored top to bottom, which matches glTF's top-left uv origin.
/// Alpha is not pre-multiplied, the uber shader does that.
/// Grayscale images are expanded to rgb8 or rgba8.
/// is_srgb should be true for color textures and false for data, such as metallic-roughness.
pub fn initBytes(bytes: []const u8, is_srgb: bool) !Image {
    var w: c_int = undefined;
    var h: c_int = undefined;
    var channels: c_int = undefined;
    if (c.stbi_info_from_memory(bytes.ptr, @intCast(bytes.len), &w, &h, &channels) == 0) {
        const reason = c.stbi_failure_reason();
        std.log.err("Image.initBytes InfoFromMemoryError: {s}", .{std.mem.span(reason)});
        return error.InfoFromMemoryError;
    }

    const pixel_format: PixelFormat, const desired_channels: c_int = switch (channels) {
        1, 3 => .{ .rgb8, 3 },
        2, 4 => .{ .rgba8, 4 },
        else => {
            std.log.err("Image.initBytes unsupported channel count {d}", .{channels});
            return error.UnsupportedChannelCount;
        },
    };

    const stbi_data = c.stbi_load_from_memory(bytes.ptr, @intCast(bytes.len), &w, &h, &channels, desired_channels);
    if (stbi_data == null) {
        const reason = c.stbi_failure_reason();
        std.log.err("Image.initBytes LoadFromMemoryError: {s}", .{std.mem.span(reason)});
        return error.LoadFromMemoryError;
    }

    const width: usize = @intCast(w);
    const height: usize = @intCast(h);
    const pixel_size: usize = @intCast(desired_channels);
    const data_size = width * height * pixel_size;
    const data = stbi_data[0..data_size];

    return Image{
        .width = width,
        .height = height,
        .pixel_format = pixel_format,
        .data = data,
        .is_srgb = is_srgb,
    };
}

pub fn initFile(io: std.Io, gpa: std.mem.Allocator, path: []const u8, is_srgb: bool) !Image {
    const bytes = std.Io.Dir.cwd().readFileAlloc(io, path, gpa, .limited(256 * 1024 * 1024)) catch |err| {
        std.log.err("Image.initFile {s}: {t}", .{ path, err });
        return err;
    };
    defer gpa.free(bytes);

    return initBytes(bytes, is_srgb);
}

pub fn deinit(self: *Image) void {
    c.stbi_image_free(self.data.ptr);
    self.* = undefined;
}

test {
    std.testing.refAllDecls(@This());
}

test "initBytes rgb rows are top to bottom" {
    // 1x2 binary ppm, red above blue
    var image = try initBytes("P6\n1 2\n255\n" ++ "\xff\x00\x00" ++ "\x00\x00\xff", true);
    defer image.deinit();
    try std.testing.expectEqual(@as(usize, 1), image.width);
    try std.testing.expectEqual(@as(usize, 2), image.height);
    try std.testing.expectEqual(PixelFormat.rgb8, image.pixel_format);
    try std.testing.expect(image.is_srgb);
    try std.testing.expectEqualSlices(u8, &.{ 255, 0, 0, 0, 0, 255 }, image.data);
}

test "initBytes expands grayscale to rgb" {
    // 2x1 binary pgm
    var image = try initBytes("P5\n2 1\n255\n" ++ "\x40\x80", false);
    defer image.deinit();
    try std.testing.expectEqual(PixelFormat.rgb8, image.pixel_format);
    try std.testing.expect(!image.is_srgb);
    try std.testing.expectEqualSlices(u8, &.{ 0x40, 0x40, 0x40, 0x80, 0x80, 0x80 }, image.data);
}
