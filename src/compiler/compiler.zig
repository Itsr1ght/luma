const std = @import("std");
const options = @import("options.zig");
const SourceManager = @import("../source/manager.zig").SourceManager;
const DiagnosticEngine = @import("diagnostics/engine.zig").DiagnosticEngine;
const Lexer = @import("../frontend/lexer.zig").Lexer;

pub const LumaError = error{
    NotImplemented,
} || std.Io.Dir.ReadFileAllocError;

pub const Compiler = struct {
    const Self = @This();
    allocator: std.mem.Allocator,
    sources: SourceManager,
    diagnotics: DiagnosticEngine,

    pub fn init(allocator: std.mem.Allocator) Compiler {
        return .{
            .allocator = allocator,
            .sources = .init(allocator),
            .diagnotics = .init(allocator),
        };
    }

    pub fn deinit(self: *Self) void {
        self.sources.deinit();
        self.diagnotics.deinit();
    }

    pub fn compile(self: *Self, io: std.Io, source: []const u8, config: options.CompileOptions) LumaError![]u8 {
        _ = config;

        const source_id = try self.sources.loadFromFile(io, source);
        var lexer = Lexer.init(self.allocator, source_id, self.sources.get(source_id));
        defer lexer.deinit();

        return LumaError.NotImplemented;
    }
};

test "Compiler Init" {
    var compiler = Compiler.init(std.testing.allocator);
    defer compiler.deinit();
    return std.testing.expect(true);
}
