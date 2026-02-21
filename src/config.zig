const separators = @import("separators.zig");

/// Controls whether and where the separator is kept in the output chunks.
pub const KeepSeparator = enum {
    /// Remove separator from chunks (default).
    none,
    /// Prepend separator to the beginning of the next chunk.
    start,
    /// Append separator to the end of the current chunk.
    end,
};

/// Configuration for the text chunker.
/// Mirrors all LangChain `RecursiveCharacterTextSplitter` options.
///
/// All fields have sensible defaults, so you can use `.{}` for default behavior.
pub const ChunkerConfig = struct {
    /// Maximum number of units per chunk.
    chunk_size: u32 = 1000,

    /// Number of units that overlap between consecutive chunks.
    /// LangChain default is 200.
    chunk_overlap: u32 = 200,

    /// Ordered list of separators to try (highest priority first).
    /// Default mirrors LangChain: ["\n\n", "\n", " ", ""].
    separators: []const []const u8 = &separators.default_separators,

    /// Whether to keep the separator in the output and where to attach it.
    keep_separator: KeepSeparator = .none,

    /// Whether to strip leading/trailing whitespace from each chunk.
    strip_whitespace: bool = true,

    /// Custom length function pointer. Defaults to byte length (null).
    /// Users can provide a function that counts characters, tokens, etc.
    length_fn: ?*const fn ([]const u8) usize = null,

    /// If true, the result includes start indices (byte offsets) for each chunk.
    /// Useful for mapping chunks back to source positions.
    add_start_index: bool = false,

    /// Return a config with language-specific separators applied.
    pub fn forLanguage(self: ChunkerConfig, language: separators.Language) ChunkerConfig {
        var cfg = self;
        cfg.separators = separators.getSeparators(language);
        return cfg;
    }
};
