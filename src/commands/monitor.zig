const std = @import("std");
const device = @import("device");
const InputDevice = device.InputDevice;
const InputEvent = device.InputEvent;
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
    var listener = device.Listener.init(allocator, io, devices) catch |err| {
        if (err == error.NoDevices) {
            try stdout.writeAll("no input devices available\n");
            return;
        }
        return err;
    };

    defer listener.deinit(allocator, io);


    while (true) {
        const event = listener.next(io) catch |err| {
            if (err == error.NoDevices) {
                try stdout.writeAll("no input devices available\n");
                return;
            }
            return err;
        };

        const dev = &devices[event.device_index];

        try stdout.print(
        "{s}: key code={d} {s}\n",
        .{ dev.displayName(), event.code, @tagName(event.get_key_state())});
    }
}
