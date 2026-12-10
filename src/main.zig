const w4 = @import("wasm4.zig");
const State = @import("State.zig");
const Menu = @import("Menu.zig");

const Screen = enum(u8) {
    title,
    game,
    how_to_play,
    palette,
};

var state: State = undefined;

const MenuType = Menu.Menu(Screen, "Dungeon Game", 4);
var menu: MenuType = undefined;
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
    MenuType.init(
        &menu,
        .init(.{
            .title = MenuType.ScreenDisplayType{ .menu_list = .{
                .back = Screen.title,
                .menu_items = &struct {
                    const buttons = [_]MenuType.MenuItem{
                        MenuType.ScreenButton.init("start", Screen.game),
                        MenuType.ScreenButton.init("how to play", Screen.how_to_play),
                        MenuType.ScreenButton.init("palette", Screen.palette),
                    };
                }.buttons,
            } },
            .game = MenuType.ScreenDisplayType.gameplay,
            .how_to_play = MenuType.ScreenDisplayType{ .text = .{
                .back = Screen.title,
                .text = "Press \x80 to melee.",
            } },
            .palette = MenuType.ScreenDisplayType{ .paletteChanger = .{ .back = .title } },
        }),
        0,
        .title,
    );
    // menu.screen_types = .;
}

export fn update() void {
    if (static_error) |e| {
        w4.DRAW_COLORS.* = 4;
        w4.text(@errorName(e), 0, 0);
    } else {
        const pressed = w4.GAMEPAD1.* & ~last_down;
        last_down = w4.GAMEPAD1.*;
        if (menu.update(pressed, w4.GAMEPAD1.*)) state.update();
    }
}
