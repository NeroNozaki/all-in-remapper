const std = @import("std");
const help_text = @embedFile("docs/help.txt");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const libevdev = b.addTranslateC(.{
        .root_source_file = b.path("src/include/libevdev.h"),
        .target = target,
        .optimize = optimize,
    });
    libevdev.linkSystemLibrary("libevdev", .{});
    const libevdev_module = libevdev.addModule("libevdev");

    const linux_input = b.addTranslateC(.{
        .root_source_file = b.path("src/include/linux_input.h"),
        .target = target,
        .optimize = optimize,
    });
    const linux_input_module = linux_input.addModule("linux_input");

    const backend_module = b.createModule(.{
        .root_source_file = b.path("src/backend/backend.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{
                .name = "linux_input",
                .module = linux_input_module,
            },

            .{
                .name = "libevdev",
                .module = libevdev_module,
            },
        },
    });

    const device_module = b.createModule(.{
        .root_source_file = b.path("src/input/device.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{
            .name = "backend",
            .module = backend_module,
            },
        },
    });

    const devices_cmd_module = b.createModule(.{
        .root_source_file = b.path("src/commands/devices.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{
                .name = "device",
                .module = device_module,
            },
        },
    });

    const monitor_cmd_module = b.createModule(.{
        .root_source_file = b.path("src/commands/monitor.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{
                .name = "device",
                .module = device_module,
            },
        },
    });

    const cmd_module = b.createModule(.{
        .root_source_file = b.path("src/commands/cmd.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{
                .name = "devices",
                .module = devices_cmd_module,
            },

            .{
                .name = "monitor",
                .module = monitor_cmd_module,
            },
        },
    });

    const exe_module = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
    });

    exe_module.addImport("backend", backend_module);
    exe_module.addImport("device", device_module);
    exe_module.addImport("cmd", cmd_module);
    exe_module.addImport("libevdev", libevdev_module);

    const exe = b.addExecutable(.{
        .name = "air",
        .root_module = exe_module,
    });

    const options = b.addOptions();
    options.addOption([]const u8, "help_text", help_text);

    exe.root_module.addOptions("build_options", options);

    const install = b.addInstallArtifact(exe, .{});
    b.getInstallStep().dependOn(&install.step);

    const run_step = b.step("run", "Run the program");

    const run_cmd = b.addRunArtifact(exe);
    run_step.dependOn(&run_cmd.step);
    run_cmd.step.dependOn(b.getInstallStep());
    run_cmd.addPassthruArgs();

    const message = b.addSystemCommand(&.{"echo", "program compiled sucessfully ^_^"});

    message.step.dependOn(&install.step);

    b.getInstallStep().dependOn(&message.step);
}
