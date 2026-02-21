const std = @import("std");

/// Find the last occurrence of `needle` in `haystack`.
/// Returns the byte index of the start of the match, or null if not found.
pub fn lastIndexOf(haystack: []const u8, needle: []const u8) ?usize {
    if (needle.len == 0) return haystack.len;
    if (needle.len > haystack.len) return null;
    var i: usize = haystack.len - needle.len;
    while (true) {
        if (std.mem.eql(u8, haystack[i .. i + needle.len], needle)) {
            return i;
        }
        if (i == 0) break;
        i -= 1;
    }
    return null;
}

/// Measure text length using a custom function or byte length.
pub inline fn measureLength(text: []const u8, length_fn: ?*const fn ([]const u8) usize) usize {
    if (length_fn) |f| {
        return f(text);
    }
    return text.len;
}

test "lastIndexOf - basic" {
    try std.testing.expectEqual(@as(?usize, 7), lastIndexOf("hello, world", "world"));
    try std.testing.expectEqual(@as(?usize, 0), lastIndexOf("hello", "hello"));
    try std.testing.expectEqual(@as(?usize, null), lastIndexOf("hello", "xyz"));
}

test "lastIndexOf - finds last occurrence" {
    try std.testing.expectEqual(@as(?usize, 6), lastIndexOf("ab ab ab", "ab"));
}

test "lastIndexOf - empty needle" {
    try std.testing.expectEqual(@as(?usize, 5), lastIndexOf("hello", ""));
}

test "lastIndexOf - needle longer than haystack" {
    try std.testing.expectEqual(@as(?usize, null), lastIndexOf("hi", "hello"));
}

test "measureLength - default (byte length)" {
    try std.testing.expectEqual(@as(usize, 5), measureLength("hello", null));
}

test "measureLength - custom function" {
    const counter = struct {
        fn count(text: []const u8) usize {
            // Count words (simplified)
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
    try std.testing.expectEqual(@as(usize, 2), measureLength("hello world", &counter.count));
}
