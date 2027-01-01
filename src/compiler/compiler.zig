const std = @import("std");
const options = @import("options.zig");
const SourceManager = @import("../source/manager.zig").SourceManager;
const DiagnosticEngine = @import("diagnostics/engine.zig").DiagnosticEngine;
const diagnostic_renderer = @import("diagnostics/renderer.zig");
const Lexer = @import("../frontend/lexer.zig").Lexer;
const Parser = @import("../frontend/parser.zig").Parser;

pub const LumaError = error{
    NotImplemented,
    // Source
    SourceNotFound,
    // Lexer
    InvalidCharacter,
    UnterminatedString,
    UnterminatedComment,
    // Parser
    UnexpectedToken,
    ExpectedFunctionBody,
    UnclosedDelimiter,
    // Compiler
    CodeGenerationNotImplemented,
} || std.Io.Dir.ReadFileAllocError || std.mem.Allocator.Error;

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
        var lexer = Lexer.init(self.allocator, source_id, self.sources.get(source_id).?.content, &self.diagnotics);
        defer lexer.deinit();

        const tokens = try lexer.tokenize();
        defer self.allocator.free(tokens);

        var parser = Parser.init(
            self.allocator,
            source_id,
            self.sources.get(source_id).?.content,
            tokens,
            &self.diagnotics,
        );

        var module = parser.parse() catch |err| {
            diagnostic_renderer.render(
                &self.diagnotics,
                &self.sources,
            );

            return err;
        };
        defer parser.deinitModule(&module);

        for (module.functions) |func| {
            std.debug.print("{s}\n", .{parser.source[func.name.start..func.name.end]});
        }

        for (module.structs) |str| {
            std.debug.print("{s}\n", .{parser.source[str.name.start..str.name.end]});
        }

        return "";
    }
};

test "Compiler Init" {
    var compiler = Compiler.init(std.testing.allocator);
    defer compiler.deinit();
    return std.testing.expect(true);
}
