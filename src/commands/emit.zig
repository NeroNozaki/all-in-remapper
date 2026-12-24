const std = @import("std");
const backend = @import("backend");
const InputDevice = backend.InputDevice;
const VirtualDevice = backend.VirtualDevice;
const InputEvent = backend.InputEvent;

pub fn run(args: []const []const u8,
           io: std.Io,
           stdout: *std.Io.Writer,
           devices: []InputDevice) !void {

    _ = args;
    _ = stdout;
    const uidev = try VirtualDevice.init_kanata_copy(io, devices);
    defer uidev.deinit(io);
    try std.Io.sleep(io, std.Io.Duration.fromSeconds(2), .real);

    try uidev.press_and_release(.i);
    try uidev.press_and_release(.space);
    try uidev.press_and_release(.l);
    try uidev.press_and_release(.o);
    try uidev.press_and_release(.v);
    try uidev.press_and_release(.e);
    try uidev.press_and_release(.space);
    try uidev.press_and_release(.y);
    try uidev.press_and_release(.o);
    try uidev.press_and_release(.u);
    try uidev.press_and_release(.enter);
}
