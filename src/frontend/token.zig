const SourceSpan = @import("../source/span.zig").SourceSpan;

pub const TokenKind = enum {
    // main token
    identifier,
    integer,
    float,
    string,

    at,
    left_paren,
    right_paren,
    left_brace,
    right_brace,
    left_bracket,
    right_bracket,

    colon,
    semicolon,
    comma,
    dot,
    arrow,

    // file end
    eof,
    invalid,

    // Arithmetic
    plus,
    minus,
    star,
    slash,
    percent,

    // Assignment
    equal,

    plus_equal,
    minus_equal,
    star_equal,
    slash_equal,

    // Comparison
    equal_equal,
    bang_equal,
    less,
    less_equal,
    greater,
    greater_equal,

    // Logical
    ampersand,
    pipe,
    caret,
    tilde,
    bang,
    ampersand_ampersand,
    pipe_pipe,

    // Other
    shift_left,
    shift_right,
};

pub const Token = struct {
    kind: TokenKind,
    span: SourceSpan,
};
