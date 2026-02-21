const std = @import("std");
const tc = @import("text_chunker");

test "iterator produces same results as allocating API" {
    const allocator = std.testing.allocator;
    const text = "Hello world. This is a test of the iterator. Let's see if it matches the allocating API with enough text to split.";
    const cfg = tc.ChunkerConfig{ .chunk_size = 40, .chunk_overlap = 10 };

    // Allocating API
    var alloc_result = try tc.splitText(allocator, text, cfg);
    defer alloc_result.deinit();

    // Iterator API
    var iter = tc.iterator(text, cfg);
    var iter_chunks: std.ArrayList(tc.Chunk) = .empty;
    defer iter_chunks.deinit(allocator);

    while (iter.next()) |chunk| {
        try iter_chunks.append(allocator, chunk);
    }

    try std.testing.expectEqual(alloc_result.chunks.len, iter_chunks.items.len);
    for (alloc_result.chunks, iter_chunks.items) |a, b| {
        try std.testing.expectEqualStrings(a.text, b.text);
    }
}

test "iterator reset works" {
    const text = "First chunk here.\n\nSecond chunk here.\n\nThird chunk here.";
    var iter = tc.iterator(text, .{ .chunk_size = 25, .chunk_overlap = 0 });

    // First pass
    var count1: usize = 0;
    while (iter.next()) |_| {
        count1 += 1;
    }

    // Reset
    iter.reset();

    // Second pass
    var count2: usize = 0;
    while (iter.next()) |_| {
        count2 += 1;
    }

    try std.testing.expectEqual(count1, count2);
}

test "iterator collectAlloc matches splitText" {
    const allocator = std.testing.allocator;
    const text = "A B C D E F G H I J K L M N O P Q R S T U V W X Y Z";
    const cfg = tc.ChunkerConfig{ .chunk_size = 15, .chunk_overlap = 5 };

    var iter = tc.iterator(text, cfg);
    var collected = try iter.collectAlloc(allocator);
    defer collected.deinit();

    var direct = try tc.splitText(allocator, text, cfg);
    defer direct.deinit();

    try std.testing.expectEqual(direct.chunks.len, collected.chunks.len);
}

test "iterator on empty text" {
    var iter = tc.iterator("", .{});
    try std.testing.expectEqual(@as(?tc.Chunk, null), iter.next());
}

test "iterator on short text returns single chunk" {
    var iter = tc.iterator("Hi", .{ .chunk_size = 100 });
    const chunk = iter.next();
    try std.testing.expect(chunk != null);
    try std.testing.expectEqualStrings("Hi", chunk.?.text);
    try std.testing.expectEqual(@as(?tc.Chunk, null), iter.next());
}
