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

    var event = InputEvent.create(.key, .i, .press);
    try uidev.emit(event);
    event.set_state(.release);
    try uidev.emit(event);
}
