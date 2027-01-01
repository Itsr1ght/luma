const SourceSpan = @import("../source/span.zig").SourceSpan;

pub const Module = struct {
    structs: []StructDecl,
    functions: []FunctionDecl,
};

pub const StructDecl = struct {
    name: SourceSpan,
    attributes: []SourceSpan,
    members: []StructMember,
    span: SourceSpan,
};

pub const StructMember = struct {
    name: SourceSpan,
    type_span: SourceSpan,
    attributes: []SourceSpan,
    span: SourceSpan,
};

pub const FunctionDecl = struct {
    name: SourceSpan,
    attributes: []SourceSpan,
    parameters: SourceSpan,
    return_type: ?SourceSpan,
    body: SourceSpan,
    span: SourceSpan,
};
