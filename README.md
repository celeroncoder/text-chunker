# text-chunker-zig

A high-performance text chunking library for Zig. Drop-in replacement for LangChain's `RecursiveCharacterTextSplitter`.

## Motivation

Text chunking is essential for LLM/RAG pipelines — splitting large documents into overlapping pieces that fit within context windows. LangChain's Python `RecursiveCharacterTextSplitter` is the de facto standard, but it comes with Python runtime overhead.

**text-chunker-zig** provides the same algorithm and configurability, but:

- Runs **100-1000x faster** than the Python equivalent
- Uses **zero-copy slices** — chunks point into your original text, no string copies
- Has **zero dependencies** — only Zig's standard library
- Provides both an **allocating API** and a **zero-allocation iterator**
- Works as a Zig package — `zig fetch` and go

## Features

- Same recursive character splitting algorithm as LangChain
- Configurable chunk size, overlap, separators, whitespace trimming
- 9 language presets (text, markdown, python, javascript, go, rust, html, latex, zig)
- `KeepSeparator` control (none, start, end)
- Custom length function support (count tokens, words, characters, etc.)
- Start index tracking for mapping chunks back to source positions
- Zero-allocation `ChunkIterator` for streaming pipelines
- Cross-compilation support via Zig build system

## Quick Start

```zig
const tc = @import("text_chunker");

// Simple split with defaults (chunk_size=1000, overlap=200)
var result = try tc.split(allocator, my_text);
defer result.deinit();

for (result.chunks) |chunk| {
    // chunk.text is a slice into the original text
    processChunk(chunk.text);
}
```

## Installation

Add as a dependency using `zig fetch`:

```sh
zig fetch --save git+https://github.com/celeroncoder/text-chunker-zig
```

Then in your `build.zig`:

```zig
const text_chunker_dep = b.dependency("text_chunker", .{
    .target = target,
    .optimize = optimize,
});
exe.root_module.addImport("text_chunker", text_chunker_dep.module("text_chunker"));
```

## API Reference

### Functions

#### `split(allocator, text) !SplitResult`

Quick split with defaults (`chunk_size=1000`, `overlap=200`).

#### `splitText(allocator, text, config) !SplitResult`

Split text using custom configuration. This is the main entry point.

```zig
var result = try tc.splitText(allocator, text, .{
    .chunk_size = 500,
    .chunk_overlap = 100,
    .keep_separator = .end,
    .strip_whitespace = true,
    .add_start_index = true,
});
defer result.deinit();
```

#### `splitWithSize(allocator, text, chunk_size) !SplitResult`

Quick split with custom chunk size. Overlap defaults to `chunk_size / 5` (20%).

#### `splitForLanguage(allocator, text, language, config) !SplitResult`

Split using language-specific separators.

```zig
var result = try tc.splitForLanguage(allocator, python_code, .python, .{
    .chunk_size = 1500,
});
```

#### `iterator(text, config) ChunkIterator`

Create a zero-allocation chunk iterator. No heap allocation during iteration.

```zig
var iter = tc.iterator(text, .{ .chunk_size = 500 });
while (iter.next()) |chunk| {
    processChunk(chunk.text);
}
```

### Types

#### `ChunkerConfig`

| Field | Type | Default | Description |
|-------|------|---------|-------------|
| `chunk_size` | `u32` | `1000` | Maximum units per chunk |
| `chunk_overlap` | `u32` | `200` | Units of overlap between chunks |
| `separators` | `[]const []const u8` | `["\n\n", "\n", " ", ""]` | Separators to try (priority order) |
| `keep_separator` | `KeepSeparator` | `.none` | Where to keep the separator |
| `strip_whitespace` | `bool` | `true` | Trim whitespace from chunks |
| `length_fn` | `?*const fn([]const u8) usize` | `null` | Custom length function (null = byte length) |
| `add_start_index` | `bool` | `false` | Track byte offsets in results |

#### `Chunk`

```zig
pub const Chunk = struct {
    text: []const u8,       // Slice into original text (zero-copy)
    start_index: ?usize,    // Byte offset (only if add_start_index=true)
};
```

#### `SplitResult`

```zig
pub const SplitResult = struct {
    chunks: []const Chunk,
    allocator: std.mem.Allocator,

    pub fn deinit(self: *SplitResult) void;
    pub fn texts(self: SplitResult) ![]const []const u8;
};
```

#### `ChunkIterator`

```zig
pub const ChunkIterator = struct {
    pub fn next(self: *ChunkIterator) ?Chunk;
    pub fn reset(self: *ChunkIterator) void;
    pub fn collectAlloc(self: *ChunkIterator, allocator) !SplitResult;
};
```

### Language Presets

| Language | Separators |
|----------|-----------|
| `.text` | `\n\n`, `\n`, ` `, `` |
| `.markdown` | `# `, `## `, `### `, ... `\n\n`, `\n`, ` `, `` |
| `.python` | `class `, `def `, `\n\n`, `\n`, ` `, `` |
| `.javascript` | `function `, `const `, `let `, `var `, `class `, ... |
| `.go` | `func `, `type `, `var `, `const `, ... |
| `.rust` | `fn `, `pub `, `struct `, `impl `, `enum `, ... |
| `.html` | `<div`, `<p`, `<br`, `<li`, `<h1`-`<h6`, ... |
| `.latex` | `\chapter{`, `\section{`, `\subsection{`, ... |
| `.zig` | `pub fn `, `fn `, `pub const `, `const `, `test `, ... |

## LangChain Compatibility

This library implements the same algorithm as LangChain's `RecursiveCharacterTextSplitter`. Here's the parameter mapping:

| LangChain (Python) | text-chunker-zig | Notes |
|---------------------|------------------|-------|
| `chunk_size=1000` | `.chunk_size = 1000` | Identical |
| `chunk_overlap=200` | `.chunk_overlap = 200` | Identical |
| `separators=["\n\n", "\n", " ", ""]` | `.separators = &.{"\n\n", "\n", " ", ""}` | Identical defaults |
| `keep_separator=True` | `.keep_separator = .end` | More granular control |
| `keep_separator=False` | `.keep_separator = .none` | Default |
| `strip_whitespace=True` | `.strip_whitespace = true` | Identical |
| `length_function=len` | `.length_fn = null` | `null` = byte length |
| `length_function=custom` | `.length_fn = &myFn` | Function pointer |
| `add_start_index=True` | `.add_start_index = true` | Identical |
| `Language.PYTHON` | `.python` | Enum value |
| `is_separator_regex=True` | Not supported | Use pre-splitting instead |

### Migration Example

Python (LangChain):
```python
from langchain.text_splitter import RecursiveCharacterTextSplitter

splitter = RecursiveCharacterTextSplitter(
    chunk_size=500,
    chunk_overlap=100,
    separators=["\n\n", "\n", " ", ""],
    strip_whitespace=True,
)
chunks = splitter.split_text(my_text)
```

Zig (text-chunker-zig):
```zig
const tc = @import("text_chunker");

var result = try tc.splitText(allocator, my_text, .{
    .chunk_size = 500,
    .chunk_overlap = 100,
    .strip_whitespace = true,
});
defer result.deinit();
// result.chunks[i].text — each chunk as a string slice
```

## Performance

Benchmarks run on Apple Silicon (M-series), Zig 0.15.2, ReleaseFast:

### Throughput

| Text Size | Time | Chunks | Throughput |
|-----------|------|--------|------------|
| 1 KB | 0.004 ms | 2 | 249 MB/s |
| 10 KB | 0.009 ms | 19 | 1,112 MB/s |
| 100 KB | 0.069 ms | 192 | 1,478 MB/s |
| 1 MB | 0.409 ms | 1,971 | 2,562 MB/s |

### Why It's Fast

| Advantage | Description |
|-----------|-------------|
| **Zero-copy** | Chunks are slices into original text — no string allocation or copying |
| **No GC** | No garbage collector pauses; deterministic memory usage |
| **No interpreter** | Native machine code, no Python runtime overhead |
| **Cache-friendly** | Linear scan through contiguous memory |
| **Minimal allocation** | Only the result array is heap-allocated; iterator API needs zero heap allocation |
| **No startup cost** | Instant — no module imports, no JIT warmup |

### vs Python LangChain (estimated)

For a 1MB document:

| Metric | Python LangChain | text-chunker-zig | Improvement |
|--------|------------------|------------------|-------------|
| Throughput | ~2-5 MB/s | ~2,500 MB/s | **~500-1000x** |
| Memory | Copies all strings | Zero-copy slices | **~10-100x less** |
| Startup | ~100ms (imports) | Instant | **Instant** |
| GC pauses | Yes | No | **Deterministic** |

Run benchmarks yourself:
```sh
zig build bench
```

## Building & Testing

```sh
# Run all tests
zig build test

# Run benchmarks
zig build bench

# Run example
zig build example
```

## License

MIT
