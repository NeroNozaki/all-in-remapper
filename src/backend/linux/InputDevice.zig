const std = @import("std");
const c = @import("linux_input");
const libevdev = @import("libevdev");
const linux = std.os.linux;
const posix = std.posix;
const Allocator = std.mem.Allocator;
const Io = std.Io;

const input_directory = "/dev/input/";

const Self = @This();

name: ?[]const u8,
path: []const u8,
id:   ?libevdev.input_id,
phys: ?[]const u8,
file: ?Io.File = null,
kind: Kind = .unknown,

pub fn init(allocator: Allocator, io: Io, device_entry: std.Io.Dir.Entry) !Self {
    if (device_entry.kind != .character_device) return error.NotCharacterDevice;

    const path = try std.fmt.allocPrint(allocator, "{s}{s}", .{ input_directory, device_entry.name });
    errdefer allocator.free(path);

    const file = try std.Io.Dir.openFileAbsolute(io, path, .{ .mode = .read_only });
    defer file.close(io);

    var buf: [256]u8 = undefined;

    var name: ?[]const u8 = null;
    errdefer if (name) |n| allocator.free(n);

    var result = linux.ioctl(file.handle, libevdev.EVIOCGNAME(buf.len), @intFromPtr(&buf));
    if (linux.errno(result) == .SUCCESS) {
        name = try allocator.dupe(u8, std.mem.sliceTo(buf[0..result], 0));
    }

    var hardware_id: ?libevdev.input_id = null;
    var value: libevdev.input_id = undefined;
    result = linux.ioctl(file.handle, libevdev.EVIOCGID, @intFromPtr(&value));
    if (linux.errno(result) == .SUCCESS) hardware_id = value;

    var phys: ?[]const u8 = null;
    errdefer if (phys) |p| allocator.free(p);

    result = linux.ioctl(file.handle, libevdev.EVIOCGPHYS(buf.len), @intFromPtr(&buf));
    if (linux.errno(result) == .SUCCESS) {
        phys = try allocator.dupe(u8, std.mem.sliceTo(buf[0..result], 0));
    }

    return .{
        .name = name,
        .path = path,
        .id = hardware_id,
        .phys = phys,
        .kind = getKind(file),
    };
}

fn getKind(file: Io.File) Kind {
    const EvSet = std.bit_set.Array(usize, @intCast(libevdev.EV_MAX+1));
    const KeySet = std.bit_set.Array(usize, @intCast(libevdev.KEY_MAX+1));
    var ev_set: EvSet = .empty;
    var key_set: KeySet = .empty;

    _ = linux.ioctl(file.handle, libevdev.EVIOCGBIT(0, @sizeOf(EvSet)), @intFromPtr(&ev_set));
    _ = linux.ioctl(file.handle, libevdev.EVIOCGBIT(libevdev.EV_KEY, @sizeOf(KeySet)), @intFromPtr(&key_set));

    if (ev_set.isSet(libevdev.EV_KEY) and key_set.isSet(libevdev.KEY_A) and key_set.isSet(libevdev.KEY_Z)) {
        return .keyboard;
    } else if (ev_set.isSet(libevdev.EV_ABS) or ev_set.isSet(libevdev.EV_REL)) {
        return .pointer;
    }

    return .unknown;
}

pub fn deinit(this: *Self, allocator: Allocator, io: Io) void {
    this.close(io);
    if (this.name) |name| allocator.free(name);
    allocator.free(this.path);
    if (this.phys) |phys| allocator.free(phys);
}

pub fn open(this: *Self, io: Io) !void {
    if (this.file != null) return;
    this.file = try std.Io.Dir.openFileAbsolute(io, this.path, .{ .mode = .read_only });
}

pub fn close(this: *Self, io: Io) void {
    if (this.file) |f| {
        f.close(io);
        this.file = null;
    }
}

pub fn displayName(this: *const Self) []const u8 {
    return this.name orelse this.path;
}

pub const Kind = enum {
    unknown,
    keyboard,
    pointer,
};
