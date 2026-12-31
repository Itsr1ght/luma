const std = @import("std");
const luma = @import("luma");
const args = @import("args");

const VERSION = "0.1.0";

pub fn main(init: std.process.Init) !void {
    var parser = try args.ArgumentParser.init(init.gpa, .{
        .name = "luma",
        .version = VERSION,
        .description = "Native WGSL shader compiler written in Zig",
    });
    defer parser.deinit();

    try parser.addPositional("input", .{
        .help = "Input WGSL shader file",
        .required = true,
    });

    try parser.addOption("target", .{
        .short = 't',
        .help = "Output target: spirv or glsl",
        .default = "spirv",
        .choices = &.{ "spirv", "glsl" },
    });

    try parser.addOption("output", .{
        .short = 'o',
        .help = "Output file path",
    });

    try parser.addFlag("verbose", .{
        .short = 'v',
        .help = "Enable verbose output",
    });

    var current_args = try parser.parseProcess(init);
    defer current_args.deinit();

    const input = current_args.getString("input") orelse "";
    const target = current_args.getString("target") orelse "spirv";
    const output = current_args.getString("output");
    const verbose = current_args.getBool("verbose") orelse false;

    var compiler = luma.Compiler.init(init.gpa);
    defer compiler.deinit();

    const result = try compiler.compile(init.io, input, .{
        .target = std.meta.stringToEnum(luma.Target, target) orelse .spirv,
        .debug_info = verbose,
        .output_path = output,
    });

    _ = result;
}
