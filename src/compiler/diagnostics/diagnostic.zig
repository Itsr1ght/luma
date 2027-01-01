const SourceSpan = @import("../../source/span.zig").SourceSpan;

pub const Severity = enum {
    err,
    warn,
    debug,
};

pub const Diagnostics = struct {
    severity: Severity,
    code: []const u8,
    message: []const u8,
    span: SourceSpan,
};
