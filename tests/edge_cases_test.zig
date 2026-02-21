const std = @import("std");
const tc = @import("text_chunker");

test "all whitespace text produces empty result" {
    const allocator = std.testing.allocator;
    var result = try tc.splitText(allocator, "   \t\t\n\n   ", .{});
    defer result.deinit();
    try std.testing.expectEqual(@as(usize, 0), result.chunks.len);
}

test "single very long line with no separators" {
    const allocator = std.testing.allocator;
    // Create a long string with no whitespace
    var buf: [500]u8 = undefined;
    @memset(&buf, 'x');
    var result = try tc.splitText(allocator, &buf, .{
        .chunk_size = 100,
        .chunk_overlap = 20,
    });
    defer result.deinit();
    try std.testing.expect(result.chunks.len >= 4);
}

test "chunk_size = 1" {
    const allocator = std.testing.allocator;
    var result = try tc.splitText(allocator, "abc", .{
        .chunk_size = 1,
        .chunk_overlap = 0,
    });
    defer result.deinit();
    try std.testing.expect(result.chunks.len >= 1);
}

test "chunk_overlap = 0" {
    const allocator = std.testing.allocator;
    var result = try tc.splitText(allocator, "Hello world test", .{
        .chunk_size = 8,
        .chunk_overlap = 0,
    });
    defer result.deinit();
    try std.testing.expect(result.chunks.len >= 1);
}

test "separator at start of text" {
    const allocator = std.testing.allocator;
    var result = try tc.splitText(allocator, "\n\nHello world\n\nGoodbye world", .{
        .chunk_size = 15,
        .chunk_overlap = 0,
    });
    defer result.deinit();
    try std.testing.expect(result.chunks.len >= 1);
    // First chunk should not be empty (stripped leading whitespace)
}

test "separator at end of text" {
    const allocator = std.testing.allocator;
    var result = try tc.splitText(allocator, "Hello world\n\n", .{
        .chunk_size = 100,
        .chunk_overlap = 0,
    });
    defer result.deinit();
    try std.testing.expect(result.chunks.len >= 1);
    try std.testing.expectEqualStrings("Hello world", result.chunks[0].text);
}

test "unicode text handling" {
    const allocator = std.testing.allocator;
    const text = "Hello 世界! 你好世界。\n\n这是一段中文文本。\n\n更多的中文内容在这里。";
    var result = try tc.splitText(allocator, text, .{
        .chunk_size = 30,
        .chunk_overlap = 5,
    });
    defer result.deinit();
    try std.testing.expect(result.chunks.len >= 1);
}

test "large text performance" {
    const allocator = std.testing.allocator;
    // Create ~100KB of text
    const size = 100 * 1024;
    var buf = try allocator.alloc(u8, size);
    defer allocator.free(buf);
    for (0..size) |i| {
        buf[i] = switch (i % 100) {
            0 => '\n',
            50 => ' ',
            else => 'a' + @as(u8, @intCast(i % 26)),
        };
    }
    var result = try tc.splitText(allocator, buf, .{
        .chunk_size = 1000,
        .chunk_overlap = 200,
    });
    defer result.deinit();
    try std.testing.expect(result.chunks.len > 50);
}

test "repeated separators" {
    const allocator = std.testing.allocator;
    var result = try tc.splitText(allocator, "a\n\n\n\n\n\nb", .{
        .chunk_size = 5,
        .chunk_overlap = 0,
    });
    defer result.deinit();
    try std.testing.expect(result.chunks.len >= 1);
}
