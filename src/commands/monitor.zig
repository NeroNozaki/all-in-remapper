const std = @import("std");
const device = @import("device");
const InputDevice = device.InputDevice;
const Allocator = std.mem.Allocator;
const Io = std.Io;

pub fn run(
    args: []const []const u8,
    stdout: *std.Io.Writer,
    allocator: Allocator,
    io: Io,
    devices: []InputDevice,
) !void {
    _ = args;
    device.Monitor.listenAll(stdout, allocator, io, devices) catch |err| {
        if (err == error.NoDevices) {
            try stdout.writeAll("no input devices available\n");
            return;
        }
        return err;
    };
}
