const std = @import("std");
const backend = @import("backend");
const device = @import("device");
const help = @import("build_options").help_text;
const cmd = @import("cmd");

var debug_allocator = std.heap.DebugAllocator(.{}){};
const dba = debug_allocator.allocator();
const InputDevice = backend.InputDevice;

const CommandType = enum {
    devices,
    monitor,
    unknown,
    @"test",
};

pub fn main(init: std.process.Init) !void {
    defer _ = debug_allocator.deinit();
    const arena = init.arena.allocator();
    const io = init.io;
    var stdout_writer = std.Io.File.stdout().writer(io, &.{});
    const stdout = &stdout_writer.interface;

    var args = try init.minimal.args.toSlice(arena);
    args = args[1..];

    if (args.len < 1 or std.mem.eql(u8, args[0], "-h") or std.mem.eql(u8, args[0], "--help")) {
        stdout.print("{s}\n", .{help}) catch |err| {
            if (err == error.WriteFailed) return;
            return err;
        };
        return;
    }

    var command: CommandType = .unknown;
    if (std.mem.eql(u8, args[0], "devices")) {
        command = .devices;
    } else if (std.mem.eql(u8, args[0], "monitor")) {
        command = .monitor;
    } else if (std.mem.eql(u8, args[0], "test")) {
        command = .@"test";
    }

    if (command == .unknown) {
        std.debug.print("unknown command: {s}\n", .{args[0]});
        std.debug.print("run \"air -h\" for help\n", .{});
        return;
    }

    const command_args = args[1..];

    const devices = try device.list(dba, io);
    defer {
        for (devices) |*dev| dev.deinit(dba, io);
        dba.free(devices);
    }

    switch (command) {
        .devices => cmd.devices.run(command_args, stdout, devices) catch |err| {
            if (err == error.WriteFailed) return;
            return err;
        },
        .monitor => cmd.monitor.run(command_args, stdout, dba, io, devices) catch |err| {
            if (err == error.WriteFailed) return;
            return err;
        },
        .@"test" => @"test"(devices),
        .unknown => unreachable,
    }
}

fn @"test"(devices: []InputDevice) void {
    for (devices) |*dev| {
        std.debug.print("{s}:\n", .{dev.displayName()});
        std.debug.print("  path: {s}\n", .{dev.path});
        if (dev.id) |id| {
            std.debug.print("  id:\n", .{});
            std.debug.print("    bustype: {d}\n", .{id.bustype});
            std.debug.print("    vendor: {d}\n", .{id.vendor});
            std.debug.print("    product: {d}\n", .{id.product});
            std.debug.print("    version: {d}\n", .{id.version});
        } else {
            std.debug.print("  id: unknown\n", .{});
        }
        std.debug.print("  physical location: {s}\n", .{dev.phys orelse "unknown"});
        std.debug.print("\n", .{});
    }
}
