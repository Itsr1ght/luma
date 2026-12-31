const std = @import("std");
const loader = @import("loader.zig");

const SourceFile = @import("file.zig").SourceFile;
const SourceId = @import("span.zig").SourceId;

pub const SourceManager = struct {
    allocator: std.mem.Allocator,
    files: std.ArrayList(SourceFile) = .empty,

    pub fn init(allocator: std.mem.Allocator) SourceManager {
        return .{
            .allocator = allocator,
            .files = .empty,
        };
    }

    pub fn loadFromFile(self: *SourceManager, io: std.Io, path: []const u8) !SourceId {
        const content = try loader.load(
            self.allocator,
            io,
            path,
        );
        defer self.allocator.free(content);
        return try self.add(path, content);
    }

    pub fn add(self: *SourceManager, name: []const u8, content: []const u8) !SourceId {
        const id: SourceId = @intCast(self.files.items.len);

        const owned_name = try self.allocator.dupe(u8, name);
        errdefer self.allocator.free(owned_name);

        const owned_content = try self.allocator.dupe(u8, content);
        errdefer self.allocator.free(owned_content);

        try self.files.append(self.allocator, .{
            .id = id,
            .name = owned_name,
            .content = owned_content,
        });

        return id;
    }

    pub fn get(self: *SourceManager, id: SourceId) ?*const SourceFile {
        if (id >= self.files.items.len) return null;
        return &self.files.items[id];
    }

    pub fn count(self: *SourceManager) u32 {
        return self.files.items.len;
    }

    pub fn deinit(self: *SourceManager) void {
        for (self.files.items) |file| {
            self.allocator.free(file.name);
            self.allocator.free(file.content);
        }
        self.files.deinit(self.allocator);
    }
};
