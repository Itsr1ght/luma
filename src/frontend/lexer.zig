const std = @import("std");

const Token = @import("token.zig").Token;
const TokenKind = @import("token.zig").TokenKind;

const SourceId = @import("../source/span.zig").SourceId;
const SourceSpan = @import("../source/span.zig").SourceSpan;

const DiagnosticEngine = @import("../compiler/diagnostics/engine.zig").DiagnosticEngine;
const Severity = @import("../compiler/diagnostics/diagnostic.zig").Severity;

pub const Lexer = struct {
    const Self = @This();

    allocator: std.mem.Allocator,
    source_id: SourceId,
    source: []const u8,

    index: usize = 0,
    tokens: std.ArrayList(Token) = .empty,

    diagnostics: *DiagnosticEngine,

    pub fn init(
        allocator: std.mem.Allocator,
        source_id: SourceId,
        source: []const u8,
        diagnostics: *DiagnosticEngine,
    ) Self {
        return .{
            .allocator = allocator,
            .source_id = source_id,
            .source = source,
            .diagnostics = diagnostics,
        };
    }

    pub fn deinit(self: *Self) void {
        self.tokens.deinit(self.allocator);
    }

    pub fn tokenize(self: *Self) ![]Token {
        while (!self.isAtEnd()) {
            try self.skipWhitespace();

            if (self.isAtEnd()) break;

            try self.scanToken();
        }

        try self.addToken(.eof, self.index, self.index);

        return try self.tokens.toOwnedSlice(self.allocator);
    }

    fn scanToken(self: *Self) !void {
        const start = self.index;
        const c = self.advance();

        // Identifiers
        if (isAlpha(c) or c == '_') {
            while (!self.isAtEnd()) {
                const next = self.peek();

                if (!isAlpha(next) and !isDigit(next) and next != '_') {
                    break;
                }

                _ = self.advance();
            }

            try self.addToken(.identifier, start, self.index);
            return;
        }

        // Numeric literals
        if (isDigit(c)) {
            try self.scanNumber(start);
            return;
        }

        // String literals
        if (c == '"') {
            try self.scanString(start);
            return;
        }

        // Operators and punctuation
        const kind: TokenKind = switch (c) {
            '@' => .at,

            '(' => .left_paren,
            ')' => .right_paren,
            '{' => .left_brace,
            '}' => .right_brace,
            '[' => .left_bracket,
            ']' => .right_bracket,

            ':' => .colon,
            ';' => .semicolon,
            ',' => .comma,
            '.' => .dot,

            '+' => if (self.match('=')) .plus_equal else .plus,

            '-' => if (self.match('>'))
                .arrow
            else if (self.match('='))
                .minus_equal
            else
                .minus,

            '*' => if (self.match('=')) .star_equal else .star,
            '/' => if (self.match('=')) .slash_equal else .slash,
            '%' => .percent,

            '=' => if (self.match('=')) .equal_equal else .equal,
            '!' => if (self.match('=')) .bang_equal else .bang,

            '<' => if (self.match('<'))
                .shift_left
            else if (self.match('='))
                .less_equal
            else
                .less,

            '>' => if (self.match('>'))
                .shift_right
            else if (self.match('='))
                .greater_equal
            else
                .greater,

            '&' => if (self.match('&')) .ampersand_ampersand else .ampersand,
            '|' => if (self.match('|')) .pipe_pipe else .pipe,
            '^' => .caret,
            '~' => .tilde,

            else => .invalid,
        };

        if (kind == .invalid) {
            try self.report(
                "L001",
                "Invalid character",
                start,
                self.index,
            );
        }

        try self.addToken(kind, start, self.index);
    }

    fn scanNumber(self: *Self, start: usize) !void {
        var kind: TokenKind = .integer;

        // Hexadecimal integer: 0x...
        if (self.source[start] == '0' and
            !self.isAtEnd() and
            (self.peek() == 'x' or self.peek() == 'X'))
        {
            _ = self.advance();

            const hex_start = self.index;

            while (!self.isAtEnd() and isHexDigit(self.peek())) {
                _ = self.advance();
            }

            if (self.index == hex_start) {
                try self.report(
                    "L002",
                    "Expected hexadecimal digits after '0x'",
                    start,
                    self.index,
                );

                try self.addToken(.invalid, start, self.index);
                return;
            }

            try self.addToken(.integer, start, self.index);
            return;
        }

        while (!self.isAtEnd() and isDigit(self.peek())) {
            _ = self.advance();
        }

        // Decimal fraction
        if (!self.isAtEnd() and self.peek() == '.' and
            self.index + 1 < self.source.len and
            isDigit(self.source[self.index + 1]))
        {
            kind = .float;

            _ = self.advance();

            while (!self.isAtEnd() and isDigit(self.peek())) {
                _ = self.advance();
            }
        }

        // Exponent: 1e10, 1.5e-2
        if (!self.isAtEnd() and
            (self.peek() == 'e' or self.peek() == 'E'))
        {
            kind = .float;
            _ = self.advance();

            if (!self.isAtEnd() and
                (self.peek() == '+' or self.peek() == '-'))
            {
                _ = self.advance();
            }

            const exponent_start = self.index;

            while (!self.isAtEnd() and isDigit(self.peek())) {
                _ = self.advance();
            }

            if (self.index == exponent_start) {
                try self.report(
                    "L003",
                    "Expected exponent digits",
                    start,
                    self.index,
                );

                try self.addToken(.invalid, start, self.index);
                return;
            }
        }

        try self.addToken(kind, start, self.index);
    }

    fn scanString(self: *Self, start: usize) !void {
        var terminated = false;

        while (!self.isAtEnd()) {
            const c = self.advance();

            if (c == '\\') {
                if (self.isAtEnd()) break;

                _ = self.advance();
                continue;
            }

            if (c == '"') {
                terminated = true;
                break;
            }
        }

        if (!terminated) {
            try self.report(
                "L004",
                "Unterminated string literal",
                start,
                self.index,
            );

            try self.addToken(.invalid, start, self.index);
            return;
        }

        try self.addToken(.string, start, self.index);
    }

    fn skipWhitespace(self: *Self) !void {
        while (!self.isAtEnd()) {
            const c = self.peek();

            // Whitespace
            if (c == ' ' or c == '\t' or c == '\n' or c == '\r') {
                _ = self.advance();
                continue;
            }

            // Line comment: //
            if (c == '/' and self.peekNext() == '/') {
                while (!self.isAtEnd() and self.peek() != '\n') {
                    _ = self.advance();
                }

                continue;
            }

            // Block comment: /* ... */
            if (c == '/' and self.peekNext() == '*') {
                const start = self.index;

                _ = self.advance();
                _ = self.advance();

                var terminated = false;

                while (!self.isAtEnd()) {
                    if (self.peek() == '*' and self.peekNext() == '/') {
                        _ = self.advance();
                        _ = self.advance();

                        terminated = true;
                        break;
                    }

                    _ = self.advance();
                }

                if (!terminated) {
                    try self.report(
                        "L005",
                        "Unterminated block comment",
                        start,
                        self.index,
                    );

                    return;
                }

                continue;
            }

            break;
        }
    }

    fn report(
        self: *Self,
        code: []const u8,
        message: []const u8,
        start: usize,
        end: usize,
    ) !void {
        try self.diagnostics.report(
            .err,
            code,
            message,
            SourceSpan{
                .source_id = self.source_id,
                .start = @intCast(start),
                .end = @intCast(end),
            },
        );
    }

    fn addToken(
        self: *Self,
        kind: TokenKind,
        start: usize,
        end: usize,
    ) !void {
        try self.tokens.append(self.allocator, .{
            .kind = kind,
            .span = SourceSpan{
                .source_id = self.source_id,
                .start = @intCast(start),
                .end = @intCast(end),
            },
        });
    }

    fn advance(self: *Self) u8 {
        const c = self.source[self.index];
        self.index += 1;
        return c;
    }

    fn match(self: *Self, expected: u8) bool {
        if (self.isAtEnd()) return false;
        if (self.peek() != expected) return false;

        _ = self.advance();
        return true;
    }

    fn peek(self: *const Self) u8 {
        return self.source[self.index];
    }

    fn peekNext(self: *const Self) u8 {
        if (self.index + 1 >= self.source.len) return 0;
        return self.source[self.index + 1];
    }

    fn isAtEnd(self: *const Self) bool {
        return self.index >= self.source.len;
    }
};

fn isAlpha(c: u8) bool {
    return (c >= 'a' and c <= 'z') or
        (c >= 'A' and c <= 'Z');
}

fn isDigit(c: u8) bool {
    return c >= '0' and c <= '9';
}

fn isHexDigit(c: u8) bool {
    return isDigit(c) or
        (c >= 'a' and c <= 'f') or
        (c >= 'A' and c <= 'F');
}

// Tests

test "tokenize WGSL fragment shader" {
    const allocator = std.testing.allocator;

    var diagnostics = DiagnosticEngine.init(allocator);
    defer diagnostics.deinit();

    const source =
        \\@fragment
        \\fn fs_main() -> @location(0) vec4f {
        \\    return vec4f(vec3f(0.3, 0.3, 0.3), 1.0);
        \\}
    ;

    var lexer = Lexer.init(allocator, 0, source, &diagnostics);
    defer lexer.deinit();

    const tokens = try lexer.tokenize();
    defer allocator.free(tokens);

    const expected = [_]TokenKind{
        .at,
        .identifier,
        .identifier,
        .identifier,
        .left_paren,
        .right_paren,
        .arrow,
        .at,
        .identifier,
        .left_paren,
        .integer,
        .right_paren,
        .identifier,
        .left_brace,
        .identifier,
        .identifier,
        .left_paren,
        .identifier,
        .left_paren,
        .float,
        .comma,
        .float,
        .comma,
        .float,
        .right_paren,
        .comma,
        .float,
        .right_paren,
        .semicolon,
        .right_brace,
        .eof,
    };

    try std.testing.expectEqual(expected.len, tokens.len);

    for (expected, tokens) |expected_kind, actual_token| {
        try std.testing.expectEqual(expected_kind, actual_token.kind);
    }

    try std.testing.expectEqual(@as(usize, 0), diagnostics.count());
}

test "token spans reference correct source text" {
    const allocator = std.testing.allocator;

    var diagnostics = DiagnosticEngine.init(allocator);
    defer diagnostics.deinit();

    const source = "let value = 10.5;";

    var lexer = Lexer.init(allocator, 0, source, &diagnostics);
    defer lexer.deinit();

    const tokens = try lexer.tokenize();
    defer allocator.free(tokens);

    try std.testing.expectEqual(TokenKind.identifier, tokens[0].kind);

    const token_text = source[tokens[1].span.start..tokens[1].span.end];

    try std.testing.expectEqualStrings("value", token_text);

    try std.testing.expectEqual(TokenKind.float, tokens[3].kind);
}

test "skip whitespace and comments" {
    const allocator = std.testing.allocator;

    var diagnostics = DiagnosticEngine.init(allocator);
    defer diagnostics.deinit();

    const source =
        \\// Line comment
        \\let /* block comment */ value = 10;
    ;

    var lexer = Lexer.init(allocator, 0, source, &diagnostics);
    defer lexer.deinit();

    const tokens = try lexer.tokenize();
    defer allocator.free(tokens);

    const expected = [_]TokenKind{
        .identifier,
        .identifier,
        .equal,
        .integer,
        .semicolon,
        .eof,
    };

    try std.testing.expectEqual(expected.len, tokens.len);

    for (expected, tokens) |expected_kind, actual_token| {
        try std.testing.expectEqual(expected_kind, actual_token.kind);
    }

    try std.testing.expectEqual(@as(usize, 0), diagnostics.count());
}

test "report invalid character" {
    const allocator = std.testing.allocator;

    var diagnostics = DiagnosticEngine.init(allocator);
    defer diagnostics.deinit();

    const source = "let value = $;";

    var lexer = Lexer.init(allocator, 0, source, &diagnostics);
    defer lexer.deinit();

    const tokens = try lexer.tokenize();
    defer allocator.free(tokens);

    try std.testing.expectEqual(TokenKind.invalid, tokens[3].kind);
    try std.testing.expectEqual(@as(usize, 1), diagnostics.count());
    try std.testing.expect(diagnostics.hasErrors());
}

test "report unterminated string" {
    const allocator = std.testing.allocator;

    var diagnostics = DiagnosticEngine.init(allocator);
    defer diagnostics.deinit();

    const source = "let value = \"hello";

    var lexer = Lexer.init(allocator, 0, source, &diagnostics);
    defer lexer.deinit();

    const tokens = try lexer.tokenize();
    defer allocator.free(tokens);

    try std.testing.expectEqual(TokenKind.invalid, tokens[3].kind);
    try std.testing.expectEqual(@as(usize, 1), diagnostics.count());
}

test "report unterminated block comment" {
    const allocator = std.testing.allocator;

    var diagnostics = DiagnosticEngine.init(allocator);
    defer diagnostics.deinit();

    const source = "let value = 10; /* comment";

    var lexer = Lexer.init(allocator, 0, source, &diagnostics);
    defer lexer.deinit();

    const tokens = try lexer.tokenize();
    defer allocator.free(tokens);

    try std.testing.expectEqual(TokenKind.eof, tokens[tokens.len - 1].kind);
    try std.testing.expectEqual(@as(usize, 1), diagnostics.count());
}
