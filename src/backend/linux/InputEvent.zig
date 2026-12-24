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

device_index: ?usize = null,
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

fn value_from_key_state(state: KeyState) i32 {
    return switch(state) {
        .release => 0,
        .press => 1,
        .repeat => 2,
        else => -1,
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

pub fn create(kind: Kind, key: Keys, state: KeyState) Self {
    return .{
        .kind = kind,
        .code = match(key),
        .value = value_from_key_state(state),
    };
}

pub fn set_state(this: *Self, state: KeyState) void {
    this.value = value_from_key_state(state);
}

pub fn set_key(this: *Self, key: Keys) void {
    this.code = match(key);
}

pub fn change(this:* Self, key: Keys, state: KeyState) void {
    set_key(this, key);
    set_state(this, state);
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

pub const Keys = enum {
    a, b, c, d, e, f, g, h, i, j, k, l, m,
    n, o, p, q, r, s, t, u, v, w, x, y, z,

    space,
    enter,
};

fn match(key: Keys) u16 {
    return switch (key) {
        .a => c.KEY_A, .b => c.KEY_B, .c => c.KEY_C, .d => c.KEY_D, .e => c.KEY_E,
        .f => c.KEY_F, .g => c.KEY_G, .h => c.KEY_H, .i => c.KEY_I, .j => c.KEY_J,
        .k => c.KEY_K, .l => c.KEY_L, .m => c.KEY_M, .n => c.KEY_N, .o => c.KEY_O,
        .p => c.KEY_P, .q => c.KEY_Q, .r => c.KEY_R, .s => c.KEY_S, .t => c.KEY_T,
        .u => c.KEY_U, .v => c.KEY_V, .w => c.KEY_W, .x => c.KEY_X, .y => c.KEY_Y,
        .z => c.KEY_Z,

        .space => c.KEY_SPACE,
        .enter => c.KEY_ENTER,
    };
}
