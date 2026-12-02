const std = @import("std");
const c = @import("linux_input");
const linux = std.os.linux;
const posix = std.posix;
const Allocator = std.mem.Allocator;
const Io = std.Io;

const input_directory = "/dev/input/";

pub const InputDevice = struct {
    const Self = @This();

    name: ?[]const u8,
    path: []const u8,
    id: ?c.input_id,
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

        var result = linux.ioctl(file.handle, c.EVIOCGNAME(buf.len), @intFromPtr(&buf));
        if (linux.errno(result) == .SUCCESS) {
            name = try allocator.dupe(u8, std.mem.sliceTo(buf[0..result], 0));
        }

        var id: ?c.input_id = null;
        var value: c.input_id = undefined;
        result = linux.ioctl(file.handle, c.EVIOCGID, @intFromPtr(&value));
        if (linux.errno(result) == .SUCCESS) id = value;

        var phys: ?[]const u8 = null;
        errdefer if (phys) |p| allocator.free(p);

        result = linux.ioctl(file.handle, c.EVIOCGPHYS(buf.len), @intFromPtr(&buf));
        if (linux.errno(result) == .SUCCESS) {
            phys = try allocator.dupe(u8, std.mem.sliceTo(buf[0..result], 0));
        }

        return .{
            .name = name,
            .path = path,
            .id = id,
            .phys = phys,
            .kind = getKind(file),
        };
    }

    fn getKind(file: Io.File) Kind {
        const EvSet = std.bit_set.Array(usize, @intCast(c.EV_MAX+1));
        const KeySet = std.bit_set.Array(usize, @intCast(c.KEY_MAX+1));
        var ev_set: EvSet = .empty;
        var key_set: KeySet = .empty;

        _ = linux.ioctl(file.handle, c.EVIOCGBIT(0, @sizeOf(EvSet)), @intFromPtr(&ev_set));
        _ = linux.ioctl(file.handle, c.EVIOCGBIT(c.EV_KEY, @sizeOf(KeySet)), @intFromPtr(&key_set));

        if (ev_set.isSet(c.EV_KEY) and key_set.isSet(c.KEY_A) and key_set.isSet(c.KEY_Z)) {
            return .keyboard;
        } else if (ev_set.isSet(c.EV_ABS) or ev_set.isSet(c.EV_REL)) {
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
};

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

pub const Monitor = struct {

    pub fn listenAll(stdout: *std.Io.Writer, allocator: Allocator, io: Io, devices: []InputDevice) !void {
        if (devices.len == 0) return error.NoDevices;

        const pollfds = try allocator.alloc(std.posix.pollfd, devices.len);
        defer allocator.free(pollfds);

        var open_count: usize = 0;

        for (devices, pollfds) |*dev, *pfd| {
            dev.open(io) catch {
                std.debug.print("couldn't open device {s}\n", .{dev.displayName()});
                pfd.* = .{ .fd = -1, .events = 0, .revents = 0 };
                continue;
            };

            open_count += 1;
            pfd.* = .{
                .fd = dev.file.?.handle,
                .events = posix.POLL.IN,
                .revents = 0,
            };
        }

        if (open_count == 0) return error.NoDevices;

        var buf: [64]c.struct_input_event = undefined;
        var prev_index: ?usize = null;

        while (true) {
            _ = try posix.poll(pollfds, -1);

            for (devices, pollfds, 0..) |*dev, *pfd, i| {
                if ((pfd.revents & (posix.POLL.ERR | posix.POLL.HUP | posix.POLL.NVAL)) != 0) {
                    dev.close(io);
                    pfd.* = .{ .fd = -1, .events = 0, .revents = 0 };
                    open_count -= 1;
                    if (open_count == 0) return error.NoDevices;
                    continue;
                }

                if ((pfd.revents & posix.POLL.IN) == 0) {
                    pfd.revents = 0;
                    continue;
                }

                const bytes = posix.read(pfd.fd, std.mem.sliceAsBytes(buf[0..])) catch {
                    dev.close(io);
                    pfd.* = .{ .fd = -1, .events = 0, .revents = 0 };
                    open_count -= 1;
                    if (open_count == 0) return error.NoDevices;
                    continue;
                };
                const count = bytes / @sizeOf(c.struct_input_event);

                for (buf[0..count]) |ev| {
                    if (ev.type == c.EV_KEY or ev.type == c.EV_REL or ev.type == c.EV_ABS) {
                        const changed = prev_index == null or prev_index.? != i;
                        if (changed) {
                            try stdout.print("{s}\n", .{dev.displayName()});
                            prev_index = i;
                        }
                    }
                }

                pfd.revents = 0;
            }
        }
    }
};

pub const Kind = enum {
    unknown,
    keyboard,
    pointer,
};
