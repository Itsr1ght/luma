const std = @import("std");

const MAX_FILE_SIZE = 10 * 1024 * 1024;

pub fn load(allocator: std.mem.Allocator, io: std.Io, path: []const u8) ![]u8 {
    return try std.Io.Dir.cwd().readFileAlloc(io, path, allocator, .limited(MAX_FILE_SIZE));
}
