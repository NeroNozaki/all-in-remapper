const Self = @This();
const std = @import("std");
const InputDevice = @import("InputDevice.zig");
const InputEvent = @import("InputEvent.zig");
const l = @import("libevdev");

const uinput_create_from_device = l.libevdev_uinput_create_from_device;
const uinput_destroy = l.libevdev_uinput_destroy;
const uinput_get_syspath = l.libevdev_uinput_get_syspath;
const uinput_get_fd = l.libevdev_uinput_get_fd;
const uinput_get_devnode = l.libevdev_uinput_get_devnode;

const enable_event_type = l.libevdev_enable_event_type;
const enable_event_code = l.libevdev_enable_event_code;

const new = l.libevdev_new;
const new_from_fd = l.libevdev_new_from_fd;
const free = l.libevdev_free;

const Io = std.Io;

name: []const u8,
path: []const u8,
uidev: ?*l.struct_libevdev_uinput,
devnode: []const u8,
fd: u32,
parent: ?*InputDevice,
kind: InputDevice.Kind = .unknown,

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

    return create_virtual_device(uidev, name, null);
}

pub fn init_kanata_copy(io: std.Io, devices: []InputDevice) !Self {
    const device: ?*InputDevice = for (devices) |*dev| {
        if (std.mem.eql(u8, dev.displayName(), "kanata")) break dev;
    } else null;

    if (device == null) {
        std.debug.print("couldn't find kanata device\n", .{});
        return error.NoDevice;
    }

    const kanata = device.?;
    try kanata.open(io);
    defer kanata.close(io);

    var dev: ?*l.struct_libevdev = new() orelse return error.LibevdevInitFailed;
    defer free(dev);

    var uidev: ?*l.struct_libevdev_uinput = null;

    _ = new_from_fd(kanata.file.?.handle, &dev);

    const name: [*c]const u8 = "air (copy)";
    l.libevdev_set_name(dev, name);

    _ = uinput_create_from_device(
        dev,
        l.LIBEVDEV_UINPUT_OPEN_MANAGED,
        &uidev);

    return create_virtual_device(uidev, name, kanata);
}

pub fn deinit(this: *const Self, io: std.Io) void {
    uinput_destroy(this.uidev);
    if (this.parent != null) this.parent.?.close(io);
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

pub fn emit(this: *const Self, event: InputEvent) !void {
    var err = l.libevdev_uinput_write_event(this.uidev, l.EV_KEY, event.code, event.value);
    if (err != 0)
        return error.InvalidEvent;
    err = l.libevdev_uinput_write_event(this.uidev, l.EV_SYN, l.SYN_REPORT, 0);
    if (err != 0)
        return error.InvalidEvent;
}

pub fn press_and_release(this: *const Self, key: InputEvent.Keys) !void {
    var event = InputEvent.create(.key, key, .press);
    try this.emit(event);
    event.set_state(.release);
    try this.emit(event);
}

fn create_virtual_device(uidev: ?*l.struct_libevdev_uinput,
                         name: [*c]const u8,
                         parent: ?*InputDevice) !Self {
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
        .parent = parent,
        .kind = .keyboard,
    };
}
