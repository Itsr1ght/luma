pub const Target = enum {
    spirv,
    glsl,
};

pub const CompileOptions = struct {
    target: Target = .spirv,
    output_path: ?[]const u8 = null,
    debug_info: bool = false,
    optimize: bool = false,
};
