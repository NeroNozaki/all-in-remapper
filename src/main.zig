const std = @import("std");
const backend = @import("backend");
const help = @import("build_options").help_text;
const cmd = @import("cmd");

var debug_allocator = std.heap.DebugAllocator(.{}){};
const dba = debug_allocator.allocator();
const InputDevice = backend.InputDevice;
const VirtualDevice = backend.VirtualDevice;

const CommandType = enum {
    devices,
    monitor,
    unknown,
    emit,
    @"test",
};

pub fn main(init: std.process.Init) !void {
    defer _ = debug_allocator.deinit();
    const arena = init.arena.allocator();
    const io = init.io;
    var stdin_reader = std.Io.File.stdin().reader(io, &.{});
    var stdout_writer = std.Io.File.stdout().writer(io, &.{});
    const stdin = &stdin_reader.interface;
    const stdout = &stdout_writer.interface;
    _ = stdin;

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
    } else if (std.mem.eql(u8, args[0], "emit")) {
        command = .emit;
    }

    if (command == .unknown) {
        std.debug.print("unknown command: {s}\n", .{args[0]});
        std.debug.print("run \"air -h\" for help\n", .{});
        return;
    }

    const command_args = args[1..];

    const devices = try backend.listDevices(dba, io);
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
        .emit => cmd.emit.run(command_args, io, stdout, devices) catch |err| {
            if (err == error.WriteFailed) return;
            return err;
        },
        .@"test" => @"test"(io, devices) catch |err| {
            if (err == error.WriteFailed) return;
            return err;
        },
        .unknown => unreachable,
    }
}

fn @"test"(io: std.Io, devices: []InputDevice) !void {
    const kanata_copy = try VirtualDevice.init_kanata_copy(io, devices);
    defer kanata_copy.deinit(io);
    kanata_copy.print_info();
}
