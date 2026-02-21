const std = @import("std");
const tc = @import("text_chunker");

const print = std.debug.print;

pub fn main() !void {
    const allocator = std.heap.page_allocator;

    print("\n", .{});
    print("=== text_chunker Benchmark Suite ===\n", .{});
    print("\n", .{});

    // Generate test texts of various sizes
    const sizes = [_]struct { name: []const u8, size: usize }{
        .{ .name = "1 KB", .size = 1024 },
        .{ .name = "10 KB", .size = 10 * 1024 },
        .{ .name = "100 KB", .size = 100 * 1024 },
        .{ .name = "1 MB", .size = 1024 * 1024 },
    };

    // -- Throughput benchmark --
    print("--- Throughput (splitText, chunk_size=1000, overlap=200) ---\n", .{});
    print("{s:<12} {s:>12} {s:>12} {s:>10}\n", .{ "Size", "Time (ms)", "Chunks", "MB/s" });
    print("{s:<12} {s:>12} {s:>12} {s:>10}\n", .{ "----", "---------", "------", "----" });

    for (sizes) |s| {
        const text = try generateText(allocator, s.size);
        defer allocator.free(text);

        const iterations: usize = 100;
        var total_ns: u64 = 0;
        var chunk_count: usize = 0;

        for (0..iterations) |_| {
            var timer = try std.time.Timer.start();
            var result = try tc.splitText(allocator, text, .{
                .chunk_size = 1000,
                .chunk_overlap = 200,
            });
            total_ns += timer.read();
            chunk_count = result.chunks.len;
            result.deinit();
        }

        const avg_ns = total_ns / iterations;
        const avg_ms = @as(f64, @floatFromInt(avg_ns)) / 1_000_000.0;
        const mb_per_sec = (@as(f64, @floatFromInt(s.size)) / 1_000_000.0) / (@as(f64, @floatFromInt(avg_ns)) / 1_000_000_000.0);

        print("{s:<12} {d:>12.3} {d:>12} {d:>10.1}\n", .{ s.name, avg_ms, chunk_count, mb_per_sec });
    }

    // -- Iterator vs Allocating comparison --
    print("\n--- Iterator vs Allocating (100 KB, chunk_size=1000) ---\n", .{});
    {
        const text = try generateText(allocator, 100 * 1024);
        defer allocator.free(text);
        const cfg = tc.ChunkerConfig{ .chunk_size = 1000, .chunk_overlap = 200 };
        const iterations: usize = 200;

        // Allocating
        var alloc_ns: u64 = 0;
        for (0..iterations) |_| {
            var timer = try std.time.Timer.start();
            var result = try tc.splitText(allocator, text, cfg);
            alloc_ns += timer.read();
            result.deinit();
        }

        // Iterator
        var iter_ns: u64 = 0;
        for (0..iterations) |_| {
            var timer = try std.time.Timer.start();
            var iter = tc.iterator(text, cfg);
            while (iter.next()) |_| {}
            iter_ns += timer.read();
        }

        const alloc_avg = @as(f64, @floatFromInt(alloc_ns / iterations)) / 1_000_000.0;
        const iter_avg = @as(f64, @floatFromInt(iter_ns / iterations)) / 1_000_000.0;

        print("  Allocating: {d:.3} ms/op\n", .{alloc_avg});
        print("  Iterator:   {d:.3} ms/op\n", .{iter_avg});
        print("  Speedup:    {d:.1}x\n", .{alloc_avg / iter_avg});
    }

    // -- Language preset benchmark --
    print("\n--- Language Preset Splitting (10 KB Python code) ---\n", .{});
    {
        const code = try generatePythonCode(allocator, 10 * 1024);
        defer allocator.free(code);
        const iterations: usize = 500;

        var total_ns: u64 = 0;
        var chunk_count: usize = 0;
        for (0..iterations) |_| {
            var timer = try std.time.Timer.start();
            var result = try tc.splitForLanguage(allocator, code, .python, .{
                .chunk_size = 500,
                .chunk_overlap = 50,
            });
            total_ns += timer.read();
            chunk_count = result.chunks.len;
            result.deinit();
        }

        const avg_ms = @as(f64, @floatFromInt(total_ns / iterations)) / 1_000_000.0;
        print("  Time:   {d:.3} ms/op\n", .{avg_ms});
        print("  Chunks: {d}\n", .{chunk_count});
    }

    print("\n=== Benchmark complete ===\n\n", .{});
}

fn generateText(allocator: std.mem.Allocator, size: usize) ![]u8 {
    var buf = try allocator.alloc(u8, size);
    const words = [_][]const u8{
        "the",    "quick", "brown", "fox",   "jumps", "over", "lazy",
        "dog",    "and",   "then",  "runs",  "away",  "into", "forest",
        "while",  "birds", "sing",  "their", "songs", "above",
    };

    var pos: usize = 0;
    var word_idx: usize = 0;
    var word_count: usize = 0;

    while (pos < size) {
        const word = words[word_idx % words.len];
        word_idx += 1;

        // Copy word
        const remaining = size - pos;
        const copy_len = @min(word.len, remaining);
        @memcpy(buf[pos .. pos + copy_len], word[0..copy_len]);
        pos += copy_len;
        word_count += 1;

        if (pos >= size) break;

        // Add separator
        if (word_count % 50 == 0) {
            // Paragraph break every ~50 words
            const sep = "\n\n";
            const sep_len = @min(sep.len, size - pos);
            @memcpy(buf[pos .. pos + sep_len], sep[0..sep_len]);
            pos += sep_len;
        } else if (word_count % 12 == 0) {
            // Line break every ~12 words
            if (pos < size) {
                buf[pos] = '\n';
                pos += 1;
            }
        } else {
            // Space between words
            if (pos < size) {
                buf[pos] = ' ';
                pos += 1;
            }
        }
    }

    return buf;
}

fn generatePythonCode(allocator: std.mem.Allocator, size: usize) ![]u8 {
    var buf = try allocator.alloc(u8, size);
    const snippets = [_][]const u8{
        "class MyClass:\n    def __init__(self):\n        self.value = 0\n\n",
        "def process_data(data):\n    result = []\n    for item in data:\n        result.append(item * 2)\n    return result\n\n",
        "class Handler:\n    def handle(self, request):\n        if request.method == 'GET':\n            return self.get(request)\n        return self.post(request)\n\n",
        "def calculate(x, y):\n    return x + y\n\n",
        "# This is a comment\n",
    };

    var pos: usize = 0;
    var snippet_idx: usize = 0;
    while (pos < size) {
        const snippet = snippets[snippet_idx % snippets.len];
        snippet_idx += 1;
        const copy_len = @min(snippet.len, size - pos);
        @memcpy(buf[pos .. pos + copy_len], snippet[0..copy_len]);
        pos += copy_len;
    }

    return buf;
}
