const SourceSpan = @import("../source/span.zig").SourceSpan;

pub const Module = struct {
    functions: []FunctionDecl,
};

pub const FunctionDecl = struct {
    name: SourceSpan,
    attributes: []SourceSpan,
    parameters: SourceSpan,
    return_type: ?SourceSpan,
    body: SourceSpan,
    span: SourceSpan,
};
