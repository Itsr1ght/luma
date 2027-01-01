const std = @import("std");
const options = @import("options.zig");
const SourceManager = @import("../source/manager.zig").SourceManager;

pub const LumaError = error{
    NotImplemented,
} || std.Io.Dir.ReadFileAllocError;

pub const Compiler = struct {
    const Self = @This();
    allocator: std.mem.Allocator,
    sources: SourceManager,

    pub fn init(allocator: std.mem.Allocator) Compiler {
        return .{
            .allocator = allocator,
            .sources = SourceManager.init(allocator),
        };
    }

    pub fn deinit(self: *Self) void {
        self.sources.deinit();
    }

    pub fn compile(self: *Self, io: std.Io, source: []const u8, config: options.CompileOptions) LumaError![]u8 {
        _ = config;

        const source_id = try self.sources.loadFromFile(io, source);
        _ = source_id;

        return LumaError.NotImplemented;
    }
};

test "Compiler Init" {
    var compiler = Compiler.init(std.testing.allocator);
    defer compiler.deinit();
    return std.testing.expect(true);
}
