const std = @import("std");
const config_mod = @import("config.zig");
const utils = @import("utils.zig");
const chunker = @import("chunker.zig");

pub const ChunkerConfig = config_mod.ChunkerConfig;
pub const Chunk = chunker.Chunk;
pub const SplitResult = chunker.SplitResult;

/// A lazy, zero-allocation iterator that yields chunks one at a time.
///
/// No heap allocation is performed during iteration — all state is on the stack.
/// Ideal for streaming pipelines or when you don't need all chunks in memory.
///
/// Usage:
/// ```
/// var iter = ChunkIterator.init(text, .{ .chunk_size = 500 });
/// while (iter.next()) |chunk| {
///     processChunk(chunk.text);
/// }
/// ```
pub const ChunkIterator = struct {
    text: []const u8,
    config: ChunkerConfig,
    pos: usize,
    done: bool,
    chunk_index: usize,

    /// Create a new chunk iterator over the given text.
    pub fn init(text: []const u8, cfg: ChunkerConfig) ChunkIterator {
        return .{
            .text = text,
            .config = cfg,
            .pos = 0,
            .done = text.len == 0,
            .chunk_index = 0,
        };
    }

    /// Return the next chunk, or null when iteration is complete.
    pub fn next(self: *ChunkIterator) ?Chunk {
        if (self.done) return null;

        const chunk_size: usize = @intCast(self.config.chunk_size);
        const overlap: usize = @intCast(self.config.chunk_overlap);
        const measure = self.config.length_fn;

        while (self.pos < self.text.len) {
            // Find end of chunk window
            var end = findEndPos(self.text, self.pos, chunk_size, measure);

            // Try to break at separator if not at text end
            if (end < self.text.len) {
                end = findBreak(self.text, self.pos, end, chunk_size, self.config.separators);
            }

            // Extract chunk
            var chunk_text = self.text[self.pos..end];
            var chunk_start: usize = self.pos;

            if (self.config.strip_whitespace) {
                const trimmed = std.mem.trim(u8, chunk_text, " \t\n\r");
                if (trimmed.len > 0) {
                    const trim_offset = @intFromPtr(trimmed.ptr) - @intFromPtr(chunk_text.ptr);
                    chunk_start += trim_offset;
                    chunk_text = trimmed;
                } else {
                    chunk_text = trimmed;
                }
            }

            // Advance position
            if (end >= self.text.len) {
                self.done = true;
            } else if (overlap > 0 and end > overlap) {
                const new_pos = if (measure == null)
                    (if (end > overlap) end - overlap else 0)
                else
                    walkBack(self.text, end, overlap, measure);
                if (new_pos > self.pos) {
                    self.pos = new_pos;
                } else {
                    self.pos = end;
                }
            } else {
                self.pos = end;
            }

            // Skip empty chunks
            if (chunk_text.len == 0) continue;

            self.chunk_index += 1;
            return .{
                .text = chunk_text,
                .start_index = if (self.config.add_start_index) @as(?usize, chunk_start) else null,
            };
        }

        self.done = true;
        return null;
    }

    /// Reset the iterator to the beginning of the text.
    pub fn reset(self: *ChunkIterator) void {
        self.pos = 0;
        self.done = self.text.len == 0;
        self.chunk_index = 0;
    }

    /// Collect all remaining chunks into an allocated slice.
    /// Provides a bridge from the iterator API to the allocating API.
    pub fn collectAlloc(self: *ChunkIterator, allocator: std.mem.Allocator) !SplitResult {
        var chunks: std.ArrayList(Chunk) = .empty;
        errdefer chunks.deinit(allocator);

        while (self.next()) |c| {
            try chunks.append(allocator, c);
        }

        return .{
            .chunks = try chunks.toOwnedSlice(allocator),
            .allocator = allocator,
        };
    }
};

/// Create a chunk iterator over the given text.
pub fn iterator(text: []const u8, cfg: ChunkerConfig) ChunkIterator {
    return ChunkIterator.init(text, cfg);
}

// -- Internal helpers (duplicated from chunker.zig to avoid circular deps) --

fn findEndPos(text: []const u8, start: usize, chunk_size: usize, measure: ?*const fn ([]const u8) usize) usize {
    if (measure == null) {
        return @min(start + chunk_size, text.len);
    }
    var pos = start;
    var accumulated: usize = 0;
    while (pos < text.len and accumulated < chunk_size) {
        pos += 1;
        accumulated = measure.?(text[start..pos]);
    }
    return pos;
}

fn findBreak(text: []const u8, start: usize, end: usize, chunk_size: usize, seps: []const []const u8) usize {
    const search_start = start + chunk_size / 2;
    const actual_start = if (search_start > start and search_start < end) search_start else start;

    for (seps) |sep| {
        if (sep.len == 0) continue;
        const region = text[actual_start..end];
        if (utils.lastIndexOf(region, sep)) |idx| {
            const abs = actual_start + idx + sep.len;
            if (abs > start) return abs;
        }
    }
    return end;
}

fn walkBack(text: []const u8, pos: usize, units: usize, measure: ?*const fn ([]const u8) usize) usize {
    if (measure == null) return if (pos > units) pos - units else 0;
    var p = pos;
    while (p > 0) {
        p -= 1;
        const len = measure.?(text[p..pos]);
        if (len >= units) return p;
    }
    return 0;
}
