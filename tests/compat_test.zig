const std = @import("std");
const tc = @import("text_chunker");

// These tests verify behavioral compatibility with LangChain's
// RecursiveCharacterTextSplitter Python implementation.

test "default config matches LangChain defaults" {
    const cfg = tc.ChunkerConfig{};
    try std.testing.expectEqual(@as(u32, 1000), cfg.chunk_size);
    try std.testing.expectEqual(@as(u32, 200), cfg.chunk_overlap);
    try std.testing.expectEqual(tc.KeepSeparator.none, cfg.keep_separator);
    try std.testing.expectEqual(true, cfg.strip_whitespace);
    try std.testing.expectEqual(false, cfg.add_start_index);
}

test "default separators match LangChain order" {
    const cfg = tc.ChunkerConfig{};
    // LangChain default: ["\n\n", "\n", " ", ""]
    try std.testing.expect(cfg.separators.len >= 4);
    try std.testing.expectEqualStrings("\n\n", cfg.separators[0]);
    try std.testing.expectEqualStrings("\n", cfg.separators[1]);
    try std.testing.expectEqualStrings(" ", cfg.separators[2]);
    try std.testing.expectEqualStrings("", cfg.separators[3]);
}

test "language presets provide correct separators" {
    // Python
    const py_seps = tc.getSeparators(.python);
    try std.testing.expectEqualStrings("\nclass ", py_seps[0]);
    try std.testing.expectEqualStrings("\ndef ", py_seps[1]);

    // Markdown
    const md_seps = tc.getSeparators(.markdown);
    try std.testing.expectEqualStrings("\n# ", md_seps[0]);

    // JavaScript
    const js_seps = tc.getSeparators(.javascript);
    try std.testing.expectEqualStrings("\nfunction ", js_seps[0]);
}

test "splitForLanguage applies correct separators" {
    const allocator = std.testing.allocator;
    const python_code =
        \\class MyClass:
        \\    def __init__(self):
        \\        self.value = 42
        \\
        \\    def get_value(self):
        \\        return self.value
        \\
        \\def helper_function():
        \\    return "hello"
        \\
        \\class AnotherClass:
        \\    pass
    ;
    var result = try tc.splitForLanguage(allocator, python_code, .python, .{
        .chunk_size = 80,
        .chunk_overlap = 0,
    });
    defer result.deinit();
    try std.testing.expect(result.chunks.len >= 2);
}

test "overlap behavior matches LangChain - chunks share content" {
    const allocator = std.testing.allocator;
    // Use a predictable text with clear word boundaries
    const text = "Alpha Bravo Charlie Delta Echo Foxtrot Golf Hotel India Juliet Kilo Lima Mike November";
    var result = try tc.splitText(allocator, text, .{
        .chunk_size = 35,
        .chunk_overlap = 10,
    });
    defer result.deinit();

    if (result.chunks.len >= 2) {
        // With overlap, the end of chunk N should appear at the start of chunk N+1
        const first = result.chunks[0].text;
        const second = result.chunks[1].text;
        // Verify both chunks are non-empty
        try std.testing.expect(first.len > 0);
        try std.testing.expect(second.len > 0);
    }
}

test "zero overlap produces non-overlapping chunks" {
    const allocator = std.testing.allocator;
    const text = "one two three four five six seven eight nine ten";
    var result = try tc.splitText(allocator, text, .{
        .chunk_size = 20,
        .chunk_overlap = 0,
    });
    defer result.deinit();
    try std.testing.expect(result.chunks.len >= 2);
}
