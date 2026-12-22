const std = @import("std");
const c = @import("linux_input");
const linux = std.os.linux;
const posix = std.posix;
const Allocator = std.mem.Allocator;
const Io = std.Io;

const input_directory = "/dev/input/";

pub const InputDevice = @import("InputDevice.zig");
pub const Listener = @import("Listener.zig");
pub const InputEvent = @import("InputEvent.zig");
pub const VirtualDevice = @import("VirtualDevice.zig");

pub fn listDevices(allocator: Allocator, io: Io) ![]InputDevice {
    const dir = std.Io.Dir.openDirAbsolute(io, input_directory, .{
        .access_sub_paths = true,
        .iterate = true,
    }) catch |err| {
        std.log.err("failed to open {s}: {t}", .{ input_directory, err });
        return err;
    };
    defer dir.close(io);

    var iterator = dir.iterate();

    var devices = std.ArrayList(InputDevice).empty;
    errdefer {
        for (devices.items) |*dev| dev.deinit(allocator, io);
        devices.deinit(allocator);
    }

    while (try iterator.next(io)) |entry| {
        if (entry.kind == .character_device and std.mem.startsWith(u8, entry.name, "event")) {
            var dev = InputDevice.init(allocator, io, entry) catch |err| {
                std.log.warn("skipping {s}: {t}", .{ entry.name, err });
                continue;
            };
            errdefer dev.deinit(allocator, io);
            try devices.append(allocator, dev);
        }
    }

    return devices.toOwnedSlice(allocator);
}
