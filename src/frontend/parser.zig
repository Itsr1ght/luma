const std = @import("std");

const Token = @import("token.zig").Token;
const TokenKind = @import("token.zig").TokenKind;

const ast = @import("ast.zig");
const Module = ast.Module;
const FunctionDecl = ast.FunctionDecl;

const SourceId = @import("../source/span.zig").SourceId;
const SourceSpan = @import("../source/span.zig").SourceSpan;

pub const Parser = struct {
    const This = @This();

    allocator: std.mem.Allocator,
    source_id: SourceId,
    source: []const u8,
    tokens: []const Token,

    current: usize = 0,

    pub fn init(
        allocator: std.mem.Allocator,
        source_id: SourceId,
        source: []const u8,
        tokens: []const Token,
    ) This {
        return .{
            .allocator = allocator,
            .source_id = source_id,
            .source = source,
            .tokens = tokens,
        };
    }

    pub fn parse(self: *This) !Module {
        var functions: std.ArrayList(FunctionDecl) = .empty;
        errdefer functions.deinit(self.allocator);

        while (!self.isAtEnd()) {
            try functions.append(
                self.allocator,
                try self.parseFunction(),
            );
        }

        return .{
            .functions = try functions.toOwnedSlice(self.allocator),
        };
    }

    pub fn deinitModule(
        self: *This,
        module: *Module,
    ) void {
        for (module.functions) |function| {
            self.allocator.free(function.attributes);
        }

        self.allocator.free(module.functions);
    }

    // --------------------------------------------------
    // Function declaration
    // --------------------------------------------------

    fn parseFunction(self: *This) !FunctionDecl {
        const start = self.peek().span.start;

        const attributes = try self.parseAttributes();
        errdefer self.allocator.free(attributes);

        try self.expectIdentifier("fn");

        const name = try self.expect(.identifier);

        _ = try self.expect(.left_paren);

        const parameters_start = self.peek().span.start;

        try self.skipBalanced(
            .left_paren,
            .right_paren,
        );

        const parameters_end = self.previous().span.end;

        var return_type: ?SourceSpan = null;

        if (self.match(.arrow)) {
            const return_start = self.peek().span.start;

            while (!self.isAtEnd() and
                self.peek().kind != .left_brace)
            {
                _ = self.advance();
            }

            if (self.isAtEnd()) {
                return error.ExpectedFunctionBody;
            }

            return_type = self.makeSpan(
                return_start,
                self.previous().span.end,
            );
        }

        const body = try self.parseBlock();

        return .{
            .name = name.span,
            .attributes = attributes,
            .parameters = self.makeSpan(
                parameters_start,
                parameters_end,
            ),
            .return_type = return_type,
            .body = body,
            .span = self.makeSpan(start, body.end),
        };
    }

    // --------------------------------------------------
    // Attributes
    // --------------------------------------------------

    fn parseAttributes(self: *This) ![]SourceSpan {
        var attributes: std.ArrayList(SourceSpan) = .empty;
        errdefer attributes.deinit(self.allocator);

        while (self.match(.at)) {
            const start = self.previous().span.start;

            _ = try self.expect(.identifier);

            if (self.match(.left_paren)) {
                try self.skipBalanced(
                    .left_paren,
                    .right_paren,
                );
            }

            try attributes.append(
                self.allocator,
                self.makeSpan(start, self.previous().span.end),
            );
        }

        return try attributes.toOwnedSlice(self.allocator);
    }

    // --------------------------------------------------
    // Function body
    // --------------------------------------------------

    fn parseBlock(self: *This) !SourceSpan {
        const opening = try self.expect(.left_brace);

        try self.skipBalanced(
            .left_brace,
            .right_brace,
        );

        return self.makeSpan(
            opening.span.start,
            self.previous().span.end,
        );
    }

    // --------------------------------------------------
    // Token navigation
    // --------------------------------------------------

    fn peek(self: *const This) Token {
        return self.tokens[self.current];
    }

    fn previous(self: *const This) Token {
        return self.tokens[self.current - 1];
    }

    fn advance(self: *This) Token {
        const token = self.peek();

        if (!self.isAtEnd()) {
            self.current += 1;
        }

        return token;
    }

    fn isAtEnd(self: *const This) bool {
        return self.peek().kind == .eof;
    }

    fn match(self: *This, kind: TokenKind) bool {
        if (self.isAtEnd()) return false;
        if (self.peek().kind != kind) return false;

        _ = self.advance();
        return true;
    }

    fn expect(self: *This, kind: TokenKind) !Token {
        if (self.isAtEnd() or self.peek().kind != kind) {
            return error.UnexpectedToken;
        }

        return self.advance();
    }

    fn expectIdentifier(
        self: *This,
        expected: []const u8,
    ) !void {
        if (self.isAtEnd()) {
            return error.UnexpectedToken;
        }

        const token = self.peek();

        if (token.kind != .identifier) {
            return error.UnexpectedToken;
        }

        const text = self.tokenText(token);

        if (!std.mem.eql(u8, text, expected)) {
            return error.UnexpectedToken;
        }

        _ = self.advance();
    }

    // --------------------------------------------------
    // Balanced delimiters
    // --------------------------------------------------

    fn skipBalanced(
        self: *This,
        opening: TokenKind,
        closing: TokenKind,
    ) !void {
        var depth: usize = 1;

        while (!self.isAtEnd()) {
            const token = self.advance();

            if (token.kind == opening) {
                depth += 1;
            } else if (token.kind == closing) {
                depth -= 1;

                if (depth == 0) return;
            }
        }

        return error.UnclosedDelimiter;
    }

    // --------------------------------------------------
    // Helpers
    // --------------------------------------------------

    fn tokenText(
        self: *const This,
        token: Token,
    ) []const u8 {
        return self.source[token.span.start..token.span.end];
    }

    fn makeSpan(
        self: *const This,
        start: u32,
        end: u32,
    ) SourceSpan {
        return .{
            .source_id = self.source_id,
            .start = start,
            .end = end,
        };
    }
};

test "parse fragment shader function" {
    const allocator = std.testing.allocator;

    const Lexer = @import("lexer.zig").Lexer;

    const source =
        \\@fragment
        \\fn fs_main() -> @location(0) vec4f {
        \\   return vec4f(vec3f(0.3, 0.3, 0.3), 1.0);
        \\}
    ;

    var lexer = Lexer.init(
        allocator,
        0,
        source,
    );
    defer lexer.deinit();

    const tokens = try lexer.tokenize();
    defer allocator.free(tokens);

    var parser = Parser.init(
        allocator,
        0,
        source,
        tokens,
    );

    var module = try parser.parse();
    defer parser.deinitModule(&module);

    try std.testing.expectEqual(
        @as(usize, 1),
        module.functions.len,
    );

    const function = module.functions[0];

    const function_name = source[function.name.start..function.name.end];

    try std.testing.expectEqualStrings(
        "fs_main",
        function_name,
    );

    try std.testing.expectEqual(
        @as(usize, 1),
        function.attributes.len,
    );

    try std.testing.expect(function.return_type != null);
}
