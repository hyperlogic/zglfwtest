const std = @import("std");
const math = @import("../math/root.zig");
const Vec3f = math.Vec3f;
const Quatf = math.Quat4f;
const Mat4f = math.Mat4f;

pub const Hierarchy = struct {
    const Self = @This(),

    allocator: std.mem.Allocator,
    rel_mats: std.ArrayList(Mat4f) = .empty,
    abs_mats: std.ArrayList(Mat4f) = .empty,
    parent_indices: std.ArrayList(i64) = .empty,
    names: std.ArrayList(?[]const u8) = .empty,
    name_to_index_map: std.StringHashMap(i64),

    pub fn create(allocator: std.mem.Allocator, count: usize) !*Self {
        const rel_mats = try std.ArrayList(Mat4f).initCapacity(allocator, count);
        errdefer rel_mats.deinit(allocator);

        const abs_mats = try std.ArrayList(Mat4f).initCapacity(allocator, count);
        errdefer abs_mats.deinit(allocator);

        const parent_indices = try std.ArrayList(i64).initCapacity(allocator, count);
        errdefer parent_indices.deinit(allocator);

        const names = try std.ArrayList(?[]const u8).initCapacity(allocator, count);
        errdefer names.deinit(allocator);

        const self try allocator.create(Self);
        self.* = .{
            .allocator = allocator,
            .rel_mats = rel_mats,
            .abs_mats = abs_mats,
            .parent_indices = parent_indices,
            .names = names,
            .name_to_index_map = std.StringHashMap(i64).init(allocator),
        };
    }

    pub fn destroy(self: *Self) void {
        const a = self.allocator;

        for (self.names.items) |n| {
            a.free(n);
        }
        self.names.deinit(a);
        self.name_to_index_map.deinit(a);
        self.rel_mats.deinit(a);
        self.abs_mats.deinit(a);
        self.parent_indices.deinit(a);

        a.destroy(self);
    }

    pub fn addNode(self: *Self, parent_index: i64, name: []const u8, rel_mat: Mat4f) !i64 {
        const a = self.allocator;
        const index: i64 = @intCast(self.rel_mats.items.len);
        if (parent_index < -1 or parent_index >= index) {
            return error.InvalidParent;
        }

        // Reserve everything up front so a failure can't leave the arrays out of sync.
        try self.rel_mats.ensureUnusedCapacity(a, 1);
        try self.abs_mats.ensureUnusedCapacity(a, 1);
        try self.parent_indices.ensureUnusedCapacity(a, 1);
        try self.names.ensureUnusedCapacity(a, 1);
        try self.name_to_index_map.ensureUnusedCapacity(a, 1);
        const owned_name = try a.dupe(u8, name);
        const abs_mat = if (parent_index >= 0)
            self.abs_mats.items[@intCast(parent_index)].mul(rel_mat)
        else
            rel_mat;

        self.rel_mats.appendAssumeCapacity(rel_mat);
        self.abs_mats.appendAssumeCapacity(abs_mat);
        self.parent_indices.appendAssumeCapacity(parent_index);
        self.names.appendAssumeCapacity(owned_name);
        self.name_to_index_map.putAssumeCapacity(owned_name, index);
        return index;
    }
};
