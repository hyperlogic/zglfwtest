const std = @import("std");
const math = @import("../math/root.zig");
const Vec3f = math.Vec3f;
const Quatf = math.Quat4f;
const Mat4f = math.Mat4f;

pub const Hierarchy = struct {
    const Self = @This();

    gpa: std.mem.Allocator,
    rel_mats: std.ArrayList(Mat4f) = .empty,
    abs_mats: std.ArrayList(Mat4f) = .empty,
    parent_indices: std.ArrayList(i64) = .empty,
    names: std.ArrayList(?[]const u8) = .empty,
    name_to_index_map: std.StringHashMap(i64),
    len: usize,

    pub fn create(gpa: std.mem.Allocator, capacity: usize) !*Self {
        var rel_mats = try std.ArrayList(Mat4f).initCapacity(gpa, capacity);
        errdefer rel_mats.deinit(gpa);

        var abs_mats = try std.ArrayList(Mat4f).initCapacity(gpa, capacity);
        errdefer abs_mats.deinit(gpa);

        var parent_indices = try std.ArrayList(i64).initCapacity(gpa, capacity);
        errdefer parent_indices.deinit(gpa);

        var names = try std.ArrayList(?[]const u8).initCapacity(gpa, capacity);
        errdefer names.deinit(gpa);

        const self = try gpa.create(Self);
        self.* = .{
            .gpa = gpa,
            .rel_mats = rel_mats,
            .abs_mats = abs_mats,
            .parent_indices = parent_indices,
            .names = names,
            .name_to_index_map = std.StringHashMap(i64).init(gpa),
            .len = 0,
        };
        return self;
    }

    pub fn destroy(self: *Self) void {
        const gpa = self.gpa;
        for (self.names.items) |n| {
            if (n) |name| gpa.free(name);
        }
        self.names.deinit(gpa);
        self.name_to_index_map.deinit();
        self.rel_mats.deinit(gpa);
        self.abs_mats.deinit(gpa);
        self.parent_indices.deinit(gpa);

        gpa.destroy(self);
    }

    pub fn addNode(self: *Self, parent_index: i64, name: []const u8, rel_mat: Mat4f) !i64 {
        const gpa = self.gpa;
        const index: i64 = @intCast(self.rel_mats.items.len);
        if (parent_index < -1 or parent_index >= index) {
            return error.InvalidParent;
        }

        // Reserve everything up front so a failure can't leave the arrays out of sync.
        try self.rel_mats.ensureUnusedCapacity(gpa, 1);
        try self.abs_mats.ensureUnusedCapacity(gpa, 1);
        try self.parent_indices.ensureUnusedCapacity(gpa, 1);
        try self.names.ensureUnusedCapacity(gpa, 1);
        try self.name_to_index_map.ensureUnusedCapacity(1);
        const owned_name = try gpa.dupe(u8, name);
        const abs_mat = if (parent_index >= 0)
            self.abs_mats.items[@intCast(parent_index)].mul(rel_mat)
        else
            rel_mat;

        self.rel_mats.appendAssumeCapacity(rel_mat);
        self.abs_mats.appendAssumeCapacity(abs_mat);
        self.parent_indices.appendAssumeCapacity(parent_index);
        self.names.appendAssumeCapacity(owned_name);
        self.name_to_index_map.putAssumeCapacity(owned_name, index);
        self.len += 1;
        return index;
    }
};
