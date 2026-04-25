const std = @import("std");
const Target = std.Target;
const TargetQuery = Target.Query;

fn addTests(
    b: *std.Build,
    test_step: *std.Build.Step,
    dir_path: []const u8,
) !void {
    _ = b;
    _ = test_step;
    _ = dir_path;
}

pub fn build(b: *std.Build) void {
    const targetQuery = TargetQuery{
        .cpu_arch = Target.Cpu.Arch.x86_64,
        .os_tag = Target.Os.Tag.freestanding,
    };

    const target = b.resolveTargetQuery(targetQuery);
    const optimize = b.standardOptimizeOption(.{});

    const kernel_mod = b.addModule("kernel", .{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
    });

    kernel_mod.addAssemblyFile(b.path("src/start.S"));

    const kernel = b.addExecutable(.{
        .name = "zig-os",
        .root_module = kernel_mod,
    });
    kernel.linker_script = b.path("src/linker.ld");
    kernel.pie = false;
    kernel.entry = .{ .symbol_name = "_start32" };

    b.installArtifact(kernel);

    const run_cmd = b.addSystemCommand(&.{
        "sh",
        "qemu.sh",
    });
    run_cmd.step.dependOn(b.getInstallStep());

    if (b.args) |args| {
        run_cmd.addArgs(args);
    }

    const run_step = b.step("run", "Run the OS in QEMU (with GRUB boot disk)");
    run_step.dependOn(&run_cmd.step);

    const test_step = b.step("test", "Run all tests");

    addTests(b, test_step, "src/") catch |err| {
        std.debug.print("Error adding tests: {}\n", .{err});
        return;
    };
}
