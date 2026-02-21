const std = @import("std");
const config_mod = @import("config.zig");
const sep_mod = @import("separators.zig");
const utils = @import("utils.zig");

pub const ChunkerConfig = config_mod.ChunkerConfig;
pub const KeepSeparator = config_mod.KeepSeparator;

/// A single chunk of text produced by the splitter.
pub const Chunk = struct {
    /// Slice into the original text (zero-copy).
    text: []const u8,
    /// Byte offset in the original text. Only populated when `add_start_index` is true.
    start_index: ?usize = null,
};

/// Result of an allocating split operation.
/// Caller must call `deinit()` to free the allocated chunk array.
pub const SplitResult = struct {
    /// Array of chunks. Each chunk's `text` field is a slice into the original text.
    chunks: []const Chunk,
    allocator: std.mem.Allocator,

    /// Free the allocated chunk array. Does NOT free the original text.
    pub fn deinit(self: *SplitResult) void {
        self.allocator.free(self.chunks);
        self.* = undefined;
    }

    /// Convenience: get just the text slices.
    /// Caller owns the returned slice and must free it.
    pub fn texts(self: SplitResult) ![]const []const u8 {
        const result = try self.allocator.alloc([]const u8, self.chunks.len);
        for (self.chunks, 0..) |c, i| {
            result[i] = c.text;
        }
        return result;
    }
};

/// Split text into chunks using the provided configuration.
///
/// Returns a `SplitResult` containing an array of `Chunk` values.
/// Each chunk's `text` is a slice into the original text (zero-copy).
/// Caller must call `result.deinit()` when done.
pub fn splitText(
    allocator: std.mem.Allocator,
    text: []const u8,
    cfg: ChunkerConfig,
) !SplitResult {
    if (text.len == 0) {
        return .{ .chunks = &.{}, .allocator = allocator };
    }

    const chunk_size: usize = @intCast(cfg.chunk_size);
    const overlap: usize = @intCast(cfg.chunk_overlap);
    const measure = cfg.length_fn;

    // If entire text fits in one chunk, return it directly
    const text_len = utils.measureLength(text, measure);
    if (text_len <= chunk_size) {
        const final_text = if (cfg.strip_whitespace) std.mem.trim(u8, text, " \t\n\r") else text;
        if (final_text.len == 0) {
            return .{ .chunks = &.{}, .allocator = allocator };
        }
        const result = try allocator.alloc(Chunk, 1);
        result[0] = .{
            .text = final_text,
            .start_index = if (cfg.add_start_index) @as(?usize, 0) else null,
        };
        return .{ .chunks = result, .allocator = allocator };
    }

    var chunks: std.ArrayList(Chunk) = .empty;
    errdefer chunks.deinit(allocator);

    var start: usize = 0;

    while (start < text.len) {
        // Determine the end of the current chunk window
        var end = findEndPosition(text, start, chunk_size, measure);

        // If we haven't reached the end of text, try to break at a separator
        if (end < text.len) {
            const break_result = findBestBreak(text, start, end, chunk_size, cfg.separators, cfg.keep_separator);
            end = break_result.end;
        }

        // Extract and optionally trim the chunk
        var chunk_text = text[start..end];
        var chunk_start_index: usize = start;

        if (cfg.strip_whitespace) {
            // Track how many bytes we trim from the start for accurate start_index
            const trimmed = std.mem.trim(u8, chunk_text, " \t\n\r");
            if (trimmed.len > 0) {
                // Find offset of trimmed text within the chunk
                const trim_offset = @intFromPtr(trimmed.ptr) - @intFromPtr(chunk_text.ptr);
                chunk_start_index += trim_offset;
                chunk_text = trimmed;
            } else {
                chunk_text = trimmed;
            }
        }

        if (chunk_text.len > 0) {
            try chunks.append(allocator, .{
                .text = chunk_text,
                .start_index = if (cfg.add_start_index) @as(?usize, chunk_start_index) else null,
            });
        }

        // Stop if we've reached the end
        if (end >= text.len) break;

        // Move start forward, accounting for overlap
        if (overlap > 0 and end > overlap) {
            // Walk back `overlap` units from end
            const new_start = walkBackUnits(text, end, overlap, measure);
            if (new_start > start) {
                start = new_start;
            } else {
                start = end;
            }
        } else {
            start = end;
        }
    }

    return .{
        .chunks = try chunks.toOwnedSlice(allocator),
        .allocator = allocator,
    };
}

/// Quick split with defaults (chunk_size=1000, overlap=200).
pub fn split(allocator: std.mem.Allocator, text: []const u8) !SplitResult {
    return splitText(allocator, text, .{});
}

/// Quick split with just chunk_size. Overlap defaults to chunk_size / 5 (20%).
pub fn splitWithSize(allocator: std.mem.Allocator, text: []const u8, chunk_size: u32) !SplitResult {
    return splitText(allocator, text, .{
        .chunk_size = chunk_size,
        .chunk_overlap = chunk_size / 5,
    });
}

/// Split using language-specific separators.
pub fn splitForLanguage(
    allocator: std.mem.Allocator,
    text: []const u8,
    language: sep_mod.Language,
    cfg: ChunkerConfig,
) !SplitResult {
    return splitText(allocator, text, cfg.forLanguage(language));
}

// -- Internal helpers --

/// Find the byte position that corresponds to `chunk_size` units from `start`.
fn findEndPosition(text: []const u8, start: usize, chunk_size: usize, measure: ?*const fn ([]const u8) usize) usize {
    if (measure == null) {
        // Byte-length mode: simple arithmetic
        return @min(start + chunk_size, text.len);
    }

    // Custom length function: walk forward until we've accumulated chunk_size units
    var pos = start;
    var accumulated: usize = 0;
    while (pos < text.len and accumulated < chunk_size) {
        pos += 1;
        accumulated = measure.?(text[start..pos]);
    }
    return pos;
}

/// Walk back `units` from `pos` using the length function.
fn walkBackUnits(text: []const u8, pos: usize, units: usize, measure: ?*const fn ([]const u8) usize) usize {
    if (measure == null) {
        // Byte-length: simple subtraction
        return if (pos > units) pos - units else 0;
    }

    // Custom: walk backwards
    var p = pos;
    while (p > 0) {
        p -= 1;
        const len = measure.?(text[p..pos]);
        if (len >= units) return p;
    }
    return 0;
}

/// Find the best break point in the text within the chunk window.
fn findBestBreak(
    text: []const u8,
    start: usize,
    end: usize,
    chunk_size: usize,
    seps: []const []const u8,
    keep_sep: KeepSeparator,
) struct { end: usize } {
    _ = keep_sep; // Separator positioning is handled by the caller's slice boundaries

    // Search for separator in the second half of the chunk (to avoid tiny chunks)
    const search_start = start + chunk_size / 2;
    const actual_search_start = if (search_start > start and search_start < end) search_start else start;

    for (seps) |sep| {
        if (sep.len == 0) continue; // Empty separator means "split at any position" - last resort

        const search_region = text[actual_search_start..end];
        if (utils.lastIndexOf(search_region, sep)) |idx| {
            const absolute_pos = actual_search_start + idx + sep.len;
            if (absolute_pos > start) {
                return .{ .end = absolute_pos };
            }
        }
    }

    return .{ .end = end };
}
