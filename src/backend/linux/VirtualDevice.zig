const Self = @This();
const std = @import("std");
const device = @import("InputDevice.zig");
const l = @import("libevdev");

const uinput_create_from_device = l.libevdev_uinput_create_from_device;
const uinput_destroy = l.libevdev_uinput_destroy;
const new = l.libevdev_new;
const free = l.libevdev_free;

const Io = std.Io;

name: []const u8,
path: []const u8,
uidev: ?*l.struct_libevdev_uinput,
file: ?Io.File = null,
kind: device.Kind = .unknown,

pub fn init() !Self {
    const dev: ?*l.struct_libevdev = new() orelse return error.LibevdevInitFailed;
    defer free(dev);

    const name: [*c]const u8 = "air-keyboard";
    l.libevdev_set_name(dev, name);
    var uidev: ?*l.struct_libevdev_uinput = null;

    _ = uinput_create_from_device(dev, l.LIBEVDEV_UINPUT_OPEN_MANAGED, &uidev);
    std.debug.print("device {s} initted\n", .{name});
    return .{
        .name = std.mem.span(name),
        .path = "",
        .uidev = uidev,
        .kind = .keyboard,
    };

}

pub fn deinit(this: *const Self) void {
    uinput_destroy(this.uidev);

    std.debug.print("device {s} destroyed\n", .{this.name});
}
