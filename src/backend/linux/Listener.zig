const Self = @This();

const std = @import("std");
const c = @import("linux_input");
const linux = std.os.linux;
const posix = std.posix;
const Allocator = std.mem.Allocator;
const Io = std.Io;
const InputDevice = @import("InputDevice.zig");
const InputEvent = @import("InputEvent.zig");

const input_directory = "/dev/input/";

devices:    []InputDevice,
pollfds:    []std.posix.pollfd,
open_count: usize,

pub fn init(allocator: Allocator, io: Io, devices: []InputDevice) !Self {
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


    return .{
        .devices = devices,
        .pollfds = try allocator.dupe(std.posix.pollfd, pollfds),
        .open_count = open_count,
    };
}

pub fn deinit(this: *Self, allocator: Allocator, io: Io) void {
    for (this.devices) |*dev| {
        dev.close(io);
    }

    this.open_count = 0;
    allocator.free(this.pollfds);
}

pub fn next(this: *Self, io: Io) !InputEvent {
    var buf: [64]c.struct_input_event = undefined;

    while (true) {
        _ = try posix.poll(this.pollfds, -1);

        for (this.devices, this.pollfds, 0..) |*dev, *pfd, i| {
            if ((pfd.revents & (posix.POLL.ERR | posix.POLL.HUP | posix.POLL.NVAL)) != 0) {
                dev.close(io);
                pfd.* = .{ .fd = -1, .events = 0, .revents = 0 };
                this.open_count -= 1;
                if (this.open_count == 0) return error.NoDevices;
                continue;
            }

            if ((pfd.revents & posix.POLL.IN) == 0) {
                pfd.revents = 0;
                continue;
            }

            const bytes = posix.read(pfd.fd, std.mem.sliceAsBytes(buf[0..])) catch {
                dev.close(io);
                pfd.* = .{ .fd = -1, .events = 0, .revents = 0 };
                this.open_count -= 1;
                if (this.open_count == 0) return error.NoDevices;
                continue;
            };

            const count = bytes / @sizeOf(c.struct_input_event);

            for (buf[0..count]) |ev| {
                if (dev.kind != .keyboard) continue;
                if (ev.type == c.EV_KEY) {
                    const event = InputEvent.from_ram(ev, i);
                    return event;
                }
            }

            pfd.revents = 0;
        }
    }
}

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
                if (ev.type == c.EV_KEY) {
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
