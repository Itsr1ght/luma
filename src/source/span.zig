pub const SourceId = u32;

pub const SourceSpan = struct {
    source_id: SourceId,
    start: u32,
    end: u32,
};
