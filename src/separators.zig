/// Default separators matching LangChain's RecursiveCharacterTextSplitter.
pub const default_separators = [_][]const u8{ "\n\n", "\n", " ", "" };

/// Supported languages for language-specific separator presets.
/// Mirrors LangChain's `Language` enum / `from_language()` class method.
pub const Language = enum {
    /// Default plain text separators: ["\n\n", "\n", " ", ""]
    text,
    /// Markdown headings and structure
    markdown,
    /// Python class/function boundaries
    python,
    /// JavaScript/TypeScript function/variable boundaries
    javascript,
    /// Go func/type boundaries
    go,
    /// Rust fn/pub/struct/impl boundaries
    rust,
    /// HTML tag boundaries
    html,
    /// LaTeX section boundaries
    latex,
    /// Zig function/struct/const boundaries
    zig,
};

/// Returns the separator list for a given language.
pub fn getSeparators(language: Language) []const []const u8 {
    return switch (language) {
        .text => &default_separators,
        .markdown => &markdown_separators,
        .python => &python_separators,
        .javascript => &javascript_separators,
        .go => &go_separators,
        .rust => &rust_separators,
        .html => &html_separators,
        .latex => &latex_separators,
        .zig => &zig_separators,
    };
}

const markdown_separators = [_][]const u8{
    "\n# ",
    "\n## ",
    "\n### ",
    "\n#### ",
    "\n##### ",
    "\n###### ",
    "```\n",
    "\n\n",
    "\n",
    " ",
    "",
};

const python_separators = [_][]const u8{
    "\nclass ",
    "\ndef ",
    "\n\tdef ",
    "\n\n",
    "\n",
    " ",
    "",
};

const javascript_separators = [_][]const u8{
    "\nfunction ",
    "\nconst ",
    "\nlet ",
    "\nvar ",
    "\nclass ",
    "\nexport ",
    "\n\n",
    "\n",
    " ",
    "",
};

const go_separators = [_][]const u8{
    "\nfunc ",
    "\ntype ",
    "\nvar ",
    "\nconst ",
    "\n\n",
    "\n",
    " ",
    "",
};

const rust_separators = [_][]const u8{
    "\nfn ",
    "\npub ",
    "\nstruct ",
    "\nimpl ",
    "\nenum ",
    "\ntrait ",
    "\nmod ",
    "\n\n",
    "\n",
    " ",
    "",
};

const html_separators = [_][]const u8{
    "<div",
    "<p",
    "<br",
    "<li",
    "<h1",
    "<h2",
    "<h3",
    "<h4",
    "<h5",
    "<h6",
    "<span",
    "<table",
    "<tr",
    "<td",
    "<th",
    "<ul",
    "<ol",
    "<header",
    "<footer",
    "<nav",
    "<section",
    "<article",
    "\n\n",
    "\n",
    " ",
    "",
};

const latex_separators = [_][]const u8{
    "\n\\chapter{",
    "\n\\section{",
    "\n\\subsection{",
    "\n\\subsubsection{",
    "\n\\begin{",
    "\n\\end{",
    "\n\n",
    "\n",
    " ",
    "",
};

const zig_separators = [_][]const u8{
    "\npub fn ",
    "\nfn ",
    "\npub const ",
    "\nconst ",
    "\npub var ",
    "\nvar ",
    "\ntest ",
    "\n\n",
    "\n",
    " ",
    "",
};
