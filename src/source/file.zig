const span = @import("span.zig");

pub const SourceFile = struct {
    id: span.SourceId,
    name: []const u8,
    content: []const u8,
};
