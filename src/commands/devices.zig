const std = @import("std");
const device = @import("device");
const InputDevice = device.InputDevice;

pub fn run(args: []const []const u8, stdout: *std.Io.Writer, devices: []const InputDevice) !void {
    _ = args;
    for (devices) |*dev| {
        if (dev.kind == .keyboard or dev.kind == .pointer) {
            try stdout.print("{s} – type: {s}\n", .{dev.displayName(), @tagName(dev.kind)});
        }
        // try stdout.print("{s} – type: {s}\n", .{dev.displayName(), @tagName(dev.kind)});
    }
}
