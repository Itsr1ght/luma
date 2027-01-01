const std = @import("std");

const Token = @import("token.zig").Token;
const TokenKind = @import("token.zig").TokenKind;
const SourceId = @import("../source/span.zig").SourceId;
const SourceSpan = @import("../source/span.zig").SourceSpan;

pub const Lexer = struct {
    const Self = @This();

    allocator: std.mem.Allocator,
    source_id: SourceId,
    source: []const u8,

    index: usize = 0,
    tokens: std.ArrayList(Token) = .empty,

    pub fn init(
        allocator: std.mem.Allocator,
        source_id: SourceId,
        source: []const u8,
    ) Self {
        return .{
            .allocator = allocator,
            .source_id = source_id,
            .source = source,
        };
    }

    pub fn deinit(self: *Self) void {
        self.tokens.deinit(self.allocator);
    }

    pub fn tokenize(self: *Self) ![]Token {
        while (!self.isAtEnd()) {
            self.skipWhitespace();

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

        try self.addToken(kind, start, self.index);
    }

    fn scanNumber(self: *Self, start: usize) !void {
        while (!self.isAtEnd() and isDigit(self.peek())) {
            _ = self.advance();
        }

        var kind: TokenKind = .integer;

        // Decimal fraction, e.g. 12.34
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

        try self.addToken(kind, start, self.index);
    }

    fn scanString(self: *Self, start: usize) !void {
        var terminated = false;

        while (!self.isAtEnd()) {
            const c = self.advance();

            if (c == '\\') {
                // Skip escaped character.
                if (!self.isAtEnd()) {
                    _ = self.advance();
                }
                continue;
            }

            if (c == '"') {
                terminated = true;
                break;
            }
        }

        try self.addToken(
            if (terminated) .string else .invalid,
            start,
            self.index,
        );
    }

    fn skipWhitespace(self: *Self) void {
        while (!self.isAtEnd()) {
            const c = self.peek();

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
                _ = self.advance();
                _ = self.advance();

                while (!self.isAtEnd()) {
                    if (self.peek() == '*' and self.peekNext() == '/') {
                        _ = self.advance();
                        _ = self.advance();
                        break;
                    }

                    _ = self.advance();
                }

                continue;
            }

            break;
        }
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

test "Init Lexer" {
    const allocator = std.testing.allocator;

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
    return std.testing.expect(true);
}

test "tokenize WGSL fragment shader" {
    const allocator = std.testing.allocator;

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

    const expected = [_]TokenKind{
        .at,
        .identifier, // fragment
        .identifier, // fn
        .identifier, // fs_main
        .left_paren,
        .right_paren,
        .arrow,
        .at,
        .identifier, // location
        .left_paren,
        .integer, // 0
        .right_paren,
        .identifier, // vec4f
        .left_brace,
        .identifier, // return
        .identifier, // vec4f
        .left_paren,
        .identifier, // vec3f
        .left_paren,
        .float, // 0.3
        .comma,
        .float, // 0.3
        .comma,
        .float, // 0.3
        .right_paren,
        .comma,
        .float, // 1.0
        .right_paren,
        .semicolon,
        .right_brace,
        .eof,
    };

    try std.testing.expectEqual(expected.len, tokens.len);

    for (expected, tokens) |expected_kind, actual_token| {
        try std.testing.expectEqual(
            expected_kind,
            actual_token.kind,
        );
    }
}

test "token spans reference correct source text" {
    const allocator = std.testing.allocator;

    const source = "let value = 10.5;";

    var lexer = Lexer.init(allocator, 0, source);
    defer lexer.deinit();

    const tokens = try lexer.tokenize();
    defer allocator.free(tokens);

    try std.testing.expectEqual(
        TokenKind.identifier,
        tokens[0].kind,
    );

    const token_text = source[tokens[1].span.start..tokens[1].span.end];

    try std.testing.expectEqualStrings("value", token_text);

    try std.testing.expectEqual(
        TokenKind.float,
        tokens[3].kind,
    );
}

test "skip whitespace and comments" {
    const allocator = std.testing.allocator;

    const source =
        \\// Line comment
        \\let /* block comment */ value = 10;
    ;

    var lexer = Lexer.init(allocator, 0, source);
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
        try std.testing.expectEqual(
            expected_kind,
            actual_token.kind,
        );
    }
}
