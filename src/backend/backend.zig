const builtin = @import("builtin");

const backend = switch (builtin.os.tag) {
    .linux => @import("linux/linux.zig"),
    .windows => @import("windows.zig"),
    else => @compileError("unsupported os."),
};

pub const InputDevice = backend.InputDevice;
pub const Monitor = backend.Monitor;
pub const listDevices = backend.listDevices;
pub const Kind = backend.Kind;
