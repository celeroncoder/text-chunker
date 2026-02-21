//! # text_chunker
//!
//! A high-performance text chunking library for Zig.
//! Drop-in replacement for LangChain's `RecursiveCharacterTextSplitter`.
//!
//! ## Quick Start
//!
//! ```zig
//! const tc = @import("text_chunker");
//!
//! // Simple split with defaults
//! var result = try tc.split(allocator, my_text);
//! defer result.deinit();
//!
//! for (result.chunks) |chunk| {
//!     // process chunk.text
//! }
//! ```

const chunker = @import("chunker.zig");
const config = @import("config.zig");
const seps = @import("separators.zig");
const iter = @import("iterator.zig");

// -- Types --

/// Configuration for the text chunker.
pub const ChunkerConfig = config.ChunkerConfig;

/// Controls separator retention behavior.
pub const KeepSeparator = config.KeepSeparator;

/// Language presets for language-specific separators.
pub const Language = seps.Language;

/// A single chunk of text.
pub const Chunk = chunker.Chunk;

/// Result of an allocating split operation.
pub const SplitResult = chunker.SplitResult;

/// Lazy, zero-allocation chunk iterator.
pub const ChunkIterator = iter.ChunkIterator;

// -- Functions --

/// Split text into chunks using the provided configuration.
pub const splitText = chunker.splitText;

/// Quick split with defaults (chunk_size=1000, overlap=200).
pub const split = chunker.split;

/// Quick split with custom chunk_size (overlap = chunk_size / 5).
pub const splitWithSize = chunker.splitWithSize;

/// Split using language-specific separators.
pub const splitForLanguage = chunker.splitForLanguage;

/// Create a zero-allocation chunk iterator.
pub const iterator = iter.iterator;

/// Get separators for a specific language.
pub const getSeparators = seps.getSeparators;

// -- Re-export tests --

comptime {
    _ = @import("utils.zig");
    _ = chunker;
    _ = iter;
}
