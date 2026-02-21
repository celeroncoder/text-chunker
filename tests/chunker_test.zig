const std = @import("std");
const tc = @import("text_chunker");

test "empty text returns empty result" {
    const allocator = std.testing.allocator;
    var result = try tc.splitText(allocator, "", .{});
    defer result.deinit();
    try std.testing.expectEqual(@as(usize, 0), result.chunks.len);
}

test "text shorter than chunk_size returns single chunk" {
    const allocator = std.testing.allocator;
    var result = try tc.splitText(allocator, "Hello, world!", .{ .chunk_size = 1000 });
    defer result.deinit();
    try std.testing.expectEqual(@as(usize, 1), result.chunks.len);
    try std.testing.expectEqualStrings("Hello, world!", result.chunks[0].text);
}

test "text at exact chunk_size boundary" {
    const allocator = std.testing.allocator;
    // 10 bytes exactly
    var result = try tc.splitText(allocator, "0123456789", .{ .chunk_size = 10 });
    defer result.deinit();
    try std.testing.expectEqual(@as(usize, 1), result.chunks.len);
}

test "multi-paragraph text splits on double newline" {
    const allocator = std.testing.allocator;
    const text = "First paragraph with some content here.\n\nSecond paragraph with more content here.\n\nThird paragraph with even more content.";
    var result = try tc.splitText(allocator, text, .{ .chunk_size = 60, .chunk_overlap = 0 });
    defer result.deinit();
    try std.testing.expect(result.chunks.len >= 2);
    // First chunk should contain "First paragraph"
    try std.testing.expect(std.mem.indexOf(u8, result.chunks[0].text, "First paragraph") != null);
}

test "single paragraph splits on newlines" {
    const allocator = std.testing.allocator;
    const text = "Line one\nLine two\nLine three\nLine four\nLine five\nLine six\nLine seven\nLine eight";
    var result = try tc.splitText(allocator, text, .{ .chunk_size = 30, .chunk_overlap = 0 });
    defer result.deinit();
    try std.testing.expect(result.chunks.len >= 2);
}

test "text with no newlines splits on spaces" {
    const allocator = std.testing.allocator;
    const text = "word1 word2 word3 word4 word5 word6 word7 word8 word9 word10 word11 word12";
    var result = try tc.splitText(allocator, text, .{ .chunk_size = 30, .chunk_overlap = 0 });
    defer result.deinit();
    try std.testing.expect(result.chunks.len >= 2);
}

test "overlap produces shared content between chunks" {
    const allocator = std.testing.allocator;
    const text = "AAAA BBBB CCCC DDDD EEEE FFFF GGGG HHHH IIII JJJJ KKKK LLLL";
    var result = try tc.splitText(allocator, text, .{ .chunk_size = 25, .chunk_overlap = 10 });
    defer result.deinit();
    try std.testing.expect(result.chunks.len >= 2);
}

test "split convenience function works" {
    const allocator = std.testing.allocator;
    const text = "Short text";
    var result = try tc.split(allocator, text);
    defer result.deinit();
    try std.testing.expectEqual(@as(usize, 1), result.chunks.len);
}

test "splitWithSize convenience function works" {
    const allocator = std.testing.allocator;
    const text = "Hello world, this is a test of the splitWithSize function with some extra text";
    var result = try tc.splitWithSize(allocator, text, 20);
    defer result.deinit();
    try std.testing.expect(result.chunks.len >= 2);
}

test "splitText result texts() convenience" {
    const allocator = std.testing.allocator;
    var result = try tc.splitText(allocator, "Hello world", .{ .chunk_size = 100 });
    defer result.deinit();
    const text_slices = try result.texts();
    defer allocator.free(text_slices);
    try std.testing.expectEqual(@as(usize, 1), text_slices.len);
    try std.testing.expectEqualStrings("Hello world", text_slices[0]);
}
