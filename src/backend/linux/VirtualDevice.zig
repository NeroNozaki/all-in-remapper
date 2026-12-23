const Self = @This();
const std = @import("std");
const device = @import("InputDevice.zig");
const l = @import("libevdev");

const uinput_create_from_device = l.libevdev_uinput_create_from_device;
const uinput_destroy = l.libevdev_uinput_destroy;
const uinput_get_syspath = l.libevdev_uinput_get_syspath;
const uinput_get_fd = l.libevdev_uinput_get_fd;
const uinput_get_devnode = l.libevdev_uinput_get_devnode;

const enable_event_type = l.libevdev_enable_event_type;
const enable_event_code = l.libevdev_enable_event_code;

const new = l.libevdev_new;
const free = l.libevdev_free;

const Io = std.Io;

name: []const u8,
path: []const u8,
uidev: ?*l.struct_libevdev_uinput,
file: ?Io.File = null,
devnode: []const u8,
fd: u32,
kind: device.Kind = .unknown,

pub fn init() !Self {
    const dev: ?*l.struct_libevdev = new() orelse return error.LibevdevInitFailed;
    defer free(dev);

    const name: [*c]const u8 = "air-keyboard";
    l.libevdev_set_name(dev, name);

    var result = enable_event_type(dev, l.EV_KEY);
    result = enable_event_code(dev, l.EV_KEY, l.KEY_A, null);
    result = enable_event_code(dev, l.EV_KEY, l.KEY_Z, null);

    if (result < 0) {
        std.debug.print("failed to set virtual device event type\n", .{});
        return error.LibdevInitFailed;
    }
    var uidev: ?*l.struct_libevdev_uinput = null;

    _ = uinput_create_from_device(dev, l.LIBEVDEV_UINPUT_OPEN_MANAGED, &uidev);
    const path = uinput_get_syspath(uidev);
    const fd = uinput_get_fd(uidev);
    const devnode = uinput_get_devnode(uidev);

    std.debug.print("device {s} initted\n", .{name});
    return .{
        .name = std.mem.span(name),
        .path = std.mem.span(path),
        .uidev = uidev,
        .devnode = std.mem.span(devnode),
        .fd = @intCast(fd),
        .kind = .keyboard,
    };
}

pub fn deinit(this: *const Self) void {
    uinput_destroy(this.uidev);

    std.debug.print("device {s} destroyed\n", .{this.name});
}

pub fn print_info(this: *const Self) void {
    const info =
        \\info:
        \\name    = {s}
        \\path    = {s}
        \\devnode = {s}
        \\fd      = {d}
        \\
    ;

    std.debug.print(info, .{this.name, this.path, this.devnode, this.fd});
}
