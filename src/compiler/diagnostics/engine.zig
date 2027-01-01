const std = @import("std");
const Diagnostic = @import("diagnostic.zig").Diagnostics;
const Severity = @import("diagnostic.zig").Severity;
const SourceSpan = @import("../../source/span.zig").SourceSpan;

pub const DiagnosticEngine = struct {
    allocator: std.mem.Allocator,
    items: std.ArrayList(Diagnostic) = .empty,

    pub fn init(allocator: std.mem.Allocator) DiagnosticEngine {
        return .{
            .allocator = allocator,
        };
    }

    pub fn deinit(self: *DiagnosticEngine) void {
        for (self.items.items) |diagnostic| {
            self.allocator.free(diagnostic.code);
            self.allocator.free(diagnostic.message);
        }

        self.items.deinit(self.allocator);
    }

    pub fn report(
        self: *DiagnosticEngine,
        severity: Severity,
        code: []const u8,
        message: []const u8,
        span: SourceSpan,
    ) !void {
        const owned_code = try self.allocator.dupe(u8, code);
        errdefer self.allocator.free(owned_code);

        const owned_message = try self.allocator.dupe(u8, message);
        errdefer self.allocator.free(owned_message);

        try self.items.append(self.allocator, .{
            .severity = severity,
            .code = owned_code,
            .message = owned_message,
            .span = span,
        });
    }

    pub fn hasErrors(self: *const DiagnosticEngine) bool {
        for (self.items.items) |diagnostic| {
            if (diagnostic.severity == .err) return true;
        }

        return false;
    }

    pub fn count(self: *const DiagnosticEngine) usize {
        return self.items.items.len;
    }

    pub fn clear(self: *DiagnosticEngine) void {
        for (self.items.items) |diagnostic| {
            self.allocator.free(diagnostic.code);
            self.allocator.free(diagnostic.message);
        }

        self.items.clearRetainingCapacity();
    }
};
