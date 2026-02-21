const std = @import("std");
const tc = @import("text_chunker");

const print = std.debug.print;

pub fn main() !void {
    const allocator = std.heap.page_allocator;

    const sample_text =
        \\The quick brown fox jumps over the lazy dog. This is a classic
        \\pangram that contains every letter of the English alphabet.
        \\
        \\In natural language processing, text chunking is essential for
        \\breaking large documents into manageable pieces. This is
        \\particularly important for LLM applications where context
        \\windows have finite limits.
        \\
        \\The RecursiveCharacterTextSplitter is one of the most popular
        \\approaches. It tries separators in priority order: paragraph
        \\breaks first, then line breaks, then spaces.
        \\
        \\This Zig implementation provides the same functionality as
        \\LangChain's Python version, but runs orders of magnitude
        \\faster with zero garbage collection overhead.
    ;

    // --- Example 1: Simple split with defaults ---
    print("=== Example 1: Default split ===\n\n", .{});
    {
        var result = try tc.split(allocator, sample_text);
        defer result.deinit();
        print("Chunks: {d}\n", .{result.chunks.len});
        for (result.chunks, 0..) |chunk, i| {
            print("  [{d}] ({d} bytes): \"{s}...\"\n", .{
                i,
                chunk.text.len,
                chunk.text[0..@min(50, chunk.text.len)],
            });
        }
    }

    // --- Example 2: Custom configuration ---
    print("\n=== Example 2: Custom config (chunk_size=100, overlap=20) ===\n\n", .{});
    {
        var result = try tc.splitText(allocator, sample_text, .{
            .chunk_size = 100,
            .chunk_overlap = 20,
            .strip_whitespace = true,
            .add_start_index = true,
        });
        defer result.deinit();
        for (result.chunks, 0..) |chunk, i| {
            print("  [{d}] @byte {d}: \"{s}\"\n", .{
                i,
                chunk.start_index.?,
                chunk.text[0..@min(60, chunk.text.len)],
            });
        }
    }

    // --- Example 3: Iterator (zero allocation) ---
    print("\n=== Example 3: Iterator ===\n\n", .{});
    {
        var iter = tc.iterator(sample_text, .{ .chunk_size = 150, .chunk_overlap = 30 });
        var i: usize = 0;
        while (iter.next()) |chunk| {
            print("  [{d}] {d} bytes\n", .{ i, chunk.text.len });
            i += 1;
        }
    }

    // --- Example 4: Language-specific splitting ---
    print("\n=== Example 4: Python code splitting ===\n\n", .{});
    {
        const python_code =
            \\class TextProcessor:
            \\    def __init__(self, text):
            \\        self.text = text
            \\        self.chunks = []
            \\
            \\    def process(self):
            \\        for line in self.text.split('\n'):
            \\            self.chunks.append(line.strip())
            \\        return self.chunks
            \\
            \\def main():
            \\    processor = TextProcessor("hello world")
            \\    result = processor.process()
            \\    print(result)
        ;

        var result = try tc.splitForLanguage(allocator, python_code, .python, .{
            .chunk_size = 120,
            .chunk_overlap = 0,
        });
        defer result.deinit();
        for (result.chunks, 0..) |chunk, i| {
            print("  [{d}]: \"{s}\"\n", .{ i, chunk.text });
        }
    }

    print("\nDone!\n", .{});
}
