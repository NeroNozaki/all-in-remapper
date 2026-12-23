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
        .emit => cmd.emit.run(command_args, stdout) catch |err| {
            if (err == error.WriteFailed) return;
            return err;
        },
        .@"test" => @"test"(command_args, io, stdout, stdin, devices) catch |err| {
            if (err == error.WriteFailed) return;
            return err;
        },
        .unknown => unreachable,
    }
}

fn @"test"(args: []const []const u8,
           io: std.Io,
           stdout: *std.Io.Writer,
           stdin: *std.Io.Reader,
           devices: []InputDevice) !void {

    const uidev = try VirtualDevice.init();
    defer uidev.deinit();
    if (args.len == 0) {
        const time: i64 = 5;
        std.debug.print("waiting {d} seconds\n", .{time});
        try std.Io.sleep(io, std.Io.Duration.fromSeconds(time), .real);
        try cmd.devices.run(args, stdout, devices);
    } else if (std.mem.eql(u8, args[0], "wait")) {
        var buf: [1]u8 = undefined;
        std.debug.print("waiting for input", .{});
        _ = try stdin.readSliceAll(&buf);
    }
}
