const w4 = @import("wasm4.zig");
const State = @import("State.zig");
const Menu = @import("Menu.zig");

var state: State = undefined;
var menu: Menu = .{ .cursor = 0, .screen = .title };
var static_error: ?anyerror = null;
var last_down: u8 = 0;

export fn start() void {
    w4.PALETTE.* = .{
        0x20202f,
        0x80808f,
        0xf0f0ff,
        0xd00040,
    };
    state.init();
}

export fn update() void {
    if (static_error) |e| {
        w4.DRAW_COLORS.* = 4;
        w4.text(@errorName(e), 0, 0);
    } else {
        const pressed = w4.GAMEPAD1.* & ~last_down;
        last_down = w4.GAMEPAD1.*;
        menu.update(&state, pressed);
    }
}
