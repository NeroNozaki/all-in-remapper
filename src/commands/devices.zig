const std = @import("std");
const device = @import("device");
const InputDevice = device.InputDevice;

pub fn run(args: []const []const u8, stdout: *std.Io.Writer, devices: []const InputDevice) !void {
    _ = args;
    for (devices) |*dev| {
        try stdout.print("{s}\n", .{dev.displayName()});
    }
}
