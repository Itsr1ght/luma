const std = @import("std");
const DiagnosticEngine = @import("engine.zig").DiagnosticEngine;
const SourceManager = @import("../../source/manager.zig").SourceManager;

pub fn render(
    diagnostics: *const DiagnosticEngine,
    sources: *SourceManager,
) void {
    for (diagnostics.items.items) |diagnostic| {
        const file = sources.get(diagnostic.span.source_id) orelse continue;

        const content = file.content;
        const start = @min(diagnostic.span.start, content.len);

        var line: usize = 1;
        var column: usize = 1;

        for (content[0..start]) |char| {
            if (char == '\n') {
                line += 1;
                column = 1;
            } else {
                column += 1;
            }
        }

        const severity = switch (diagnostic.severity) {
            .err => "error",
            .warning => "warning",
            .note => "note",
        };

        std.debug.print(
            "{s}:{d}:{d}: {s}[{s}]: {s}\n",
            .{
                file.name,
                line,
                column,
                severity,
                diagnostic.code,
                diagnostic.message,
            },
        );
    }
}
