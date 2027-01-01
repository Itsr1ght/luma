const std = @import("std");

const Token = @import("token.zig").Token;
const TokenKind = @import("token.zig").TokenKind;

const ast = @import("ast.zig");
const Module = ast.Module;
const FunctionDecl = ast.FunctionDecl;

const SourceId = @import("../source/span.zig").SourceId;
const SourceSpan = @import("../source/span.zig").SourceSpan;

const DiagnosticEngine = @import("../compiler/diagnostics/engine.zig").DiagnosticEngine;

pub const Parser = struct {
    const Self = @This();

    allocator: std.mem.Allocator,
    source_id: SourceId,
    source: []const u8,
    tokens: []const Token,
    diagnostics: *DiagnosticEngine,

    current: usize = 0,

    pub fn init(
        allocator: std.mem.Allocator,
        source_id: SourceId,
        source: []const u8,
        tokens: []const Token,
        diagnostics: *DiagnosticEngine,
    ) Self {
        return .{
            .allocator = allocator,
            .source_id = source_id,
            .source = source,
            .tokens = tokens,
            .diagnostics = diagnostics,
        };
    }

    // --------------------------------------------------
    // Public API
    // --------------------------------------------------

    pub fn parse(self: *Self) !Module {
        var functions: std.ArrayList(FunctionDecl) = .empty;

        errdefer {
            for (functions.items) |function| {
                self.deinitFunction(function);
            }

            functions.deinit(self.allocator);
        }

        while (!self.isAtEnd()) {
            const previous_index = self.current;

            const function = try self.parseFunction();

            if (function) |declaration| {
                functions.append(
                    self.allocator,
                    declaration,
                ) catch |err| {
                    self.deinitFunction(declaration);
                    return err;
                };
            }

            if (self.current == previous_index) {
                _ = self.advance();
            }
        }

        return .{
            .structs = &.{},
            .functions = try functions.toOwnedSlice(self.allocator),
        };
    }

    pub fn deinitModule(
        self: *Self,
        module: *Module,
    ) void {
        for (module.functions) |function| {
            self.deinitFunction(function);
        }

        self.allocator.free(module.functions);

        // Struct parsing is not implemented yet.
        // The empty slice is static and must not be freed.
    }

    fn deinitFunction(
        self: *Self,
        function: FunctionDecl,
    ) void {
        self.allocator.free(function.attributes);
    }

    // --------------------------------------------------
    // Function declaration
    // --------------------------------------------------

    fn parseFunction(self: *Self) !?FunctionDecl {
        const start = self.peek().span.start;

        const attributes = try self.parseAttributes();
        var attributes_transferred = false;

        defer {
            if (!attributes_transferred) {
                self.allocator.free(attributes);
            }
        }

        if (self.isAtEnd()) {
            try self.report(
                "P015",
                "Unexpected end of file. Expected a function declaration.",
                self.peek().span,
            );

            return null;
        }

        if (!self.checkIdentifier("fn")) {
            try self.report(
                "P016",
                "Unexpected top-level declaration. Expected 'fn'.",
                self.peek().span,
            );

            self.synchronizeTopLevel();
            return null;
        }

        _ = self.advance();

        if (!self.check(.identifier)) {
            try self.report(
                "P005",
                "Expected a function name after 'fn'.",
                self.peek().span,
            );

            self.synchronizeTopLevel();
            return null;
        }

        const name = self.advance();

        if (!self.check(.left_paren)) {
            try self.report(
                "P006",
                "Expected '(' after function name.",
                self.peek().span,
            );

            self.synchronizeTopLevel();
            return null;
        }

        const opening = self.advance();
        const parameters_start = opening.span.end;

        try self.parseParameters();

        const parameters_end = if (self.current > 0)
            self.previous().span.start
        else
            parameters_start;

        var return_type: ?SourceSpan = null;

        if (self.match(.arrow)) {
            const return_start = self.peek().span.start;

            const return_attributes = try self.parseAttributes();
            defer self.allocator.free(return_attributes);

            if (self.isAtEnd() or self.check(.left_brace)) {
                try self.report(
                    "P012",
                    "Expected a return type after '->'.",
                    self.peek().span,
                );

                self.synchronizeTopLevel();
                return null;
            }

            const type_start = if (return_attributes.len > 0)
                return_attributes[0].start
            else
                return_start;

            const type_end = try self.parseType(.left_brace);

            if (type_end <= type_start) {
                try self.report(
                    "P009",
                    "Expected a valid return type.",
                    self.peek().span,
                );

                self.synchronizeTopLevel();
                return null;
            }

            return_type = self.makeSpan(
                type_start,
                type_end,
            );
        }

        if (!self.check(.left_brace)) {
            try self.report(
                "P007",
                "Expected function body '{'.",
                self.peek().span,
            );

            self.synchronizeTopLevel();
            return null;
        }

        const body = try self.parseBlock();

        attributes_transferred = true;

        return .{
            .name = name.span,
            .attributes = attributes,
            .parameters = self.makeSpan(
                parameters_start,
                parameters_end,
            ),
            .return_type = return_type,
            .body = body,
            .span = self.makeSpan(
                start,
                body.end,
            ),
        };
    }

    // --------------------------------------------------
    // Parameters
    // --------------------------------------------------

    fn parseParameters(self: *Self) !void {
        if (self.match(.right_paren)) {
            return;
        }

        while (!self.isAtEnd()) {
            const previous_index = self.current;

            const attributes = try self.parseAttributes();
            defer self.allocator.free(attributes);

            if (!self.check(.identifier)) {
                try self.report(
                    "P003",
                    "Expected a parameter name.",
                    self.peek().span,
                );

                self.synchronizeParameter();

                if (self.match(.right_paren)) return;
                if (self.match(.comma)) continue;

                return;
            }

            _ = self.advance();

            if (!self.match(.colon)) {
                try self.report(
                    "P008",
                    "Expected ':' after parameter name.",
                    self.peek().span,
                );

                self.synchronizeParameter();

                if (self.match(.right_paren)) return;
                if (self.match(.comma)) continue;

                return;
            }

            const type_end = try self.parseType(.comma);

            if (type_end == 0) {
                try self.report(
                    "P009",
                    "Expected a parameter type.",
                    self.peek().span,
                );

                self.synchronizeParameter();
            }

            if (self.match(.right_paren)) return;

            if (self.match(.comma)) {
                if (self.match(.right_paren)) return;
                continue;
            }

            try self.report(
                "P010",
                "Expected ',' between function parameters or ')'.",
                self.peek().span,
            );

            self.synchronizeParameter();

            if (self.match(.right_paren)) return;
            if (self.match(.comma)) continue;

            if (self.current == previous_index) {
                _ = self.advance();
            }
        }

        try self.report(
            "P011",
            "Expected ')' to close function parameters.",
            self.peek().span,
        );
    }

    // --------------------------------------------------
    // Type parsing
    // --------------------------------------------------

    fn parseType(
        self: *Self,
        terminator: TokenKind,
    ) !u32 {
        var angle_depth: usize = 0;
        var bracket_depth: usize = 0;
        var paren_depth: usize = 0;

        const start = self.peek().span.start;
        var end = start;

        while (!self.isAtEnd()) {
            const kind = self.peek().kind;

            if (angle_depth == 0 and
                bracket_depth == 0 and
                paren_depth == 0 and
                (kind == terminator or
                    kind == .right_paren or
                    kind == .right_brace or
                    kind == .semicolon or
                    kind == .at))
            {
                break;
            }

            const token = self.advance();

            switch (token.kind) {
                .less => angle_depth += 1,

                .greater => {
                    if (angle_depth == 0) {
                        try self.report(
                            "P001",
                            "Unexpected '>' in type declaration.",
                            token.span,
                        );

                        return end;
                    }

                    angle_depth -= 1;
                },

                .left_bracket => bracket_depth += 1,

                .right_bracket => {
                    if (bracket_depth == 0) {
                        try self.report(
                            "P001",
                            "Unexpected ']'.",
                            token.span,
                        );

                        return end;
                    }

                    bracket_depth -= 1;
                },

                .left_paren => paren_depth += 1,

                .right_paren => {
                    if (paren_depth == 0) break;
                    paren_depth -= 1;
                },

                else => {},
            }

            end = token.span.end;
        }

        if (angle_depth != 0 or
            bracket_depth != 0 or
            paren_depth != 0)
        {
            try self.report(
                "P002",
                "Unclosed delimiter in type declaration.",
                self.peek().span,
            );
        }

        return end;
    }

    // --------------------------------------------------
    // Attributes
    // --------------------------------------------------

    fn parseAttributes(self: *Self) ![]SourceSpan {
        var attributes: std.ArrayList(SourceSpan) = .empty;

        errdefer attributes.deinit(self.allocator);

        while (self.match(.at)) {
            const start = self.previous().span.start;

            if (!self.check(.identifier)) {
                try self.report(
                    "P013",
                    "Expected an attribute name after '@'.",
                    self.peek().span,
                );

                break;
            }

            _ = self.advance();

            if (self.match(.left_paren)) {
                try self.skipBalanced(
                    .left_paren,
                    .right_paren,
                );
            }

            try attributes.append(
                self.allocator,
                self.makeSpan(
                    start,
                    self.previous().span.end,
                ),
            );
        }

        return try attributes.toOwnedSlice(self.allocator);
    }

    // --------------------------------------------------
    // Function body
    // --------------------------------------------------

    fn parseBlock(self: *Self) !SourceSpan {
        const opening = self.advance();

        try self.skipMixedBalanced();

        const closing = self.previous();

        return self.makeSpan(
            opening.span.start,
            closing.span.end,
        );
    }

    // --------------------------------------------------
    // Delimiter validation
    // --------------------------------------------------

    fn skipMixedBalanced(self: *Self) !void {
        var stack: std.ArrayList(TokenKind) = .empty;
        defer stack.deinit(self.allocator);

        try stack.append(
            self.allocator,
            .left_brace,
        );

        while (!self.isAtEnd()) {
            const token = self.advance();

            switch (token.kind) {
                .left_paren, .left_brace, .left_bracket => {
                    try stack.append(
                        self.allocator,
                        token.kind,
                    );
                },

                .right_paren, .right_brace, .right_bracket => {
                    if (stack.items.len == 0) {
                        try self.report(
                            "P001",
                            "Unexpected closing delimiter.",
                            token.span,
                        );

                        continue;
                    }

                    const expected = matchingClose(
                        stack.items[stack.items.len - 1],
                    );

                    if (token.kind != expected) {
                        try self.report(
                            "P002",
                            "Mismatched closing delimiter.",
                            token.span,
                        );

                        continue;
                    }

                    _ = stack.pop();

                    if (stack.items.len == 0) return;
                },

                else => {},
            }
        }

        try self.report(
            "P014",
            "Expected '}' to close function body.",
            self.peek().span,
        );
    }

    fn skipBalanced(
        self: *Self,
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

        try self.report(
            "P002",
            "Unclosed delimiter.",
            self.peek().span,
        );
    }

    // --------------------------------------------------
    // Error recovery
    // --------------------------------------------------

    fn synchronizeTopLevel(self: *Self) void {
        while (!self.isAtEnd()) {
            if (self.check(.at) or
                self.checkIdentifier("fn"))
            {
                return;
            }

            if (self.match(.semicolon)) return;

            _ = self.advance();
        }
    }

    fn synchronizeParameter(self: *Self) void {
        while (!self.isAtEnd()) {
            if (self.check(.comma) or
                self.check(.right_paren))
            {
                return;
            }

            _ = self.advance();
        }
    }

    // --------------------------------------------------
    // Diagnostics
    // --------------------------------------------------

    fn report(
        self: *Self,
        code: []const u8,
        message: []const u8,
        span: SourceSpan,
    ) !void {
        try self.diagnostics.report(
            .err,
            code,
            message,
            span,
        );
    }

    // --------------------------------------------------
    // Token navigation
    // --------------------------------------------------

    fn peek(self: *const Self) Token {
        return self.tokens[
            @min(
                self.current,
                self.tokens.len - 1,
            )
        ];
    }

    fn previous(self: *const Self) Token {
        return self.tokens[self.current - 1];
    }

    fn advance(self: *Self) Token {
        const token = self.peek();

        if (!self.isAtEnd()) {
            self.current += 1;
        }

        return token;
    }

    fn isAtEnd(self: *const Self) bool {
        return self.peek().kind == .eof;
    }

    fn check(self: *const Self, kind: TokenKind) bool {
        return self.peek().kind == kind;
    }

    fn match(self: *Self, kind: TokenKind) bool {
        if (!self.check(kind)) return false;

        _ = self.advance();
        return true;
    }

    fn checkIdentifier(
        self: *const Self,
        expected: []const u8,
    ) bool {
        if (!self.check(.identifier)) return false;

        return std.mem.eql(
            u8,
            self.tokenText(self.peek()),
            expected,
        );
    }

    // --------------------------------------------------
    // Helpers
    // --------------------------------------------------

    fn tokenText(
        self: *const Self,
        token: Token,
    ) []const u8 {
        const start: usize = token.span.start;
        const end: usize = token.span.end;

        if (start > self.source.len or
            end > self.source.len or
            start > end)
        {
            return "";
        }

        return self.source[start..end];
    }

    fn makeSpan(
        self: *const Self,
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

fn matchingClose(opening: TokenKind) TokenKind {
    return switch (opening) {
        .left_paren => .right_paren,
        .left_brace => .right_brace,
        .left_bracket => .right_bracket,
        else => unreachable,
    };
}
