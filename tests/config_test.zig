const std = @import("std");
const tc = @import("text_chunker");

test "default config produces expected results" {
    const allocator = std.testing.allocator;
    var result = try tc.splitText(allocator, "Short text", .{});
    defer result.deinit();
    try std.testing.expectEqual(@as(usize, 1), result.chunks.len);
}

test "custom separators override defaults" {
    const allocator = std.testing.allocator;
    const custom_seps = [_][]const u8{ "|", " " };
    const text = "part1|part2|part3|part4|part5|part6|part7|part8";
    var result = try tc.splitText(allocator, text, .{
        .chunk_size = 20,
        .chunk_overlap = 0,
        .separators = &custom_seps,
    });
    defer result.deinit();
    try std.testing.expect(result.chunks.len >= 2);
}

test "strip_whitespace = false preserves whitespace" {
    const allocator = std.testing.allocator;
    const text = "  hello  \n\n  world  ";
    var result = try tc.splitText(allocator, text, .{
        .chunk_size = 100,
        .strip_whitespace = false,
    });
    defer result.deinit();
    try std.testing.expectEqual(@as(usize, 1), result.chunks.len);
    // Should preserve leading/trailing whitespace
    try std.testing.expectEqualStrings("  hello  \n\n  world  ", result.chunks[0].text);
}

test "strip_whitespace = true trims chunks" {
    const allocator = std.testing.allocator;
    const text = "  hello  ";
    var result = try tc.splitText(allocator, text, .{
        .chunk_size = 100,
        .strip_whitespace = true,
    });
    defer result.deinit();
    try std.testing.expectEqual(@as(usize, 1), result.chunks.len);
    try std.testing.expectEqualStrings("hello", result.chunks[0].text);
}

test "add_start_index produces correct offsets" {
    const allocator = std.testing.allocator;
    const text = "Hello world foo bar baz qux";
    var result = try tc.splitText(allocator, text, .{
        .chunk_size = 15,
        .chunk_overlap = 0,
        .add_start_index = true,
    });
    defer result.deinit();
    // All chunks should have start_index set
    for (result.chunks) |chunk| {
        try std.testing.expect(chunk.start_index != null);
    }
    // First chunk should start at 0 (or close to it after trimming)
    try std.testing.expectEqual(@as(?usize, 0), result.chunks[0].start_index);
}

test "custom length_fn is used" {
    const allocator = std.testing.allocator;
    // A length function that counts words
    const word_counter = struct {
        fn count(text: []const u8) usize {
            var words: usize = 0;
            var in_word = false;
            for (text) |c| {
                if (c == ' ' or c == '\n' or c == '\t') {
                    in_word = false;
                } else {
                    if (!in_word) words += 1;
                    in_word = true;
                }
            }
            return words;
        }
    };
    const text = "one two three four five six seven eight nine ten";
    var result = try tc.splitText(allocator, text, .{
        .chunk_size = 4, // 4 words per chunk
        .chunk_overlap = 1,
        .length_fn = &word_counter.count,
    });
    defer result.deinit();
    try std.testing.expect(result.chunks.len >= 2);
}

test "forLanguage applies language separators" {
    const allocator = std.testing.allocator;
    const cfg = (tc.ChunkerConfig{}).forLanguage(.python);
    // Should have python separators now
    try std.testing.expect(cfg.separators.len > 0);
    // The first separator should be class-related
    try std.testing.expectEqualStrings("\nclass ", cfg.separators[0]);
    _ = allocator;
}
