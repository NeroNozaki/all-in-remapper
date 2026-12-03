const Self = @This();

const std = @import("std");
const c = @import("linux_input");

const linux = std.os.linux;
const posix = std.posix;
const Allocator = std.mem.Allocator;
const Io = std.Io;

const input_directory = "/dev/input/";

const EV_SYN: u16 = @intCast(c.EV_SYN);
const EV_KEY: u16 = @intCast(c.EV_KEY);
const EV_REL: u16 = @intCast(c.EV_REL);
const EV_ABS: u16 = @intCast(c.EV_ABS);

device_index: usize,
kind: Kind,
code: u16,
value: i32,

pub fn get_key_state(this: Self) KeyState {
    return switch(this.value) {
        0 => .release,
        1 => .press,
        2 => .repeat,
        else => .unknown,
    };
}

pub fn from_ram(raw: c.struct_input_event, device_index: usize) Self {
    return .{
        .device_index = device_index,
        .kind = switch(raw.type) {
            EV_SYN => .sync,
            EV_KEY => .key,
            EV_REL => .relative,
            EV_ABS => .absolute,
            else => .unknown,
        },

        .code = raw.code,
        .value = raw.value,
    };
}

pub const Kind = enum {
    unknown,
    sync,
    key,
    relative,
    absolute,
};

pub const KeyState = enum {
    unknown,
    press,
    release,
    repeat,
};

