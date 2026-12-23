const std = @import("std");
const backend = @import("backend");
const VirtualDevice = backend.VirtualDevice;

pub fn run(args: []const []const u8,
           stdout: *std.Io.Writer) !void {

    _ = args;
    _ = stdout;
    const uidev = try VirtualDevice.init();
    defer uidev.deinit();
}
