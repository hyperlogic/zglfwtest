const std = @import("std");

pub fn OwnedStringHashMap(comptime V: type) type {
    return struct {
        map: std.StringHashMap(V),

        const Self = @This();
        const K = []const u8;

        pub fn init(allocator: std.mem.Allocator) Self {
            return .{ .map = std.StringHashMap(V).init(allocator) };
        }

        pub fn deinit(self: *Self) void {
            var it = self.map.keyIterator();
            while (it.next()) |key| {
                self.map.allocator.free(key.*);
            }
            self.map.deinit();
            self.* = undefined;
        }

        pub fn put(self: *Self, key: K, value: V) !void {
            const gop_result = try self.map.getOrPut(key);
            if (!gop_result.found_existing) {
                errdefer self.map.removeByPtr(gop_result.key_ptr);
                gop_result.key_ptr.* = try self.map.allocator.dupe(u8, key);
            }
            gop_result.value_ptr.* = value;
        }

        pub fn get(self: Self, key: K) ?V {
            return self.map.get(key);
        }
    };
}
