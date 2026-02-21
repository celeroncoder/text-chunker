const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // -- Library module (consumable by other Zig projects) --
    const mod = b.addModule("text_chunker", .{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
    });

    // -- Tests --
    const test_step = b.step("test", "Run all tests");

    const test_files = [_][]const u8{
        "src/root.zig",
        "tests/chunker_test.zig",
        "tests/config_test.zig",
        "tests/iterator_test.zig",
        "tests/compat_test.zig",
        "tests/edge_cases_test.zig",
    };

    for (test_files) |test_file| {
        const t = b.addTest(.{
            .root_module = b.createModule(.{
                .root_source_file = b.path(test_file),
                .target = target,
                .optimize = optimize,
                .imports = &.{
                    .{ .name = "text_chunker", .module = mod },
                },
            }),
        });
        const run_test = b.addRunArtifact(t);
        test_step.dependOn(&run_test.step);
    }

    // -- Benchmark --
    const bench_exe = b.addExecutable(.{
        .name = "bench",
        .root_module = b.createModule(.{
            .root_source_file = b.path("bench/bench.zig"),
            .target = target,
            .optimize = .ReleaseFast,
            .imports = &.{
                .{ .name = "text_chunker", .module = mod },
            },
        }),
    });

    const bench_step = b.step("bench", "Run benchmarks");
    const run_bench = b.addRunArtifact(bench_exe);
    bench_step.dependOn(&run_bench.step);

    // -- Example --
    const example_exe = b.addExecutable(.{
        .name = "basic_example",
        .root_module = b.createModule(.{
            .root_source_file = b.path("examples/basic.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{
                .{ .name = "text_chunker", .module = mod },
            },
        }),
    });

    const example_step = b.step("example", "Run the basic example");
    const run_example = b.addRunArtifact(example_exe);
    example_step.dependOn(&run_example.step);
}
