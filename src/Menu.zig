const Self = @This();
const std = @import("std");
const State = @import("State.zig");
const w4 = @import("wasm4.zig");

const Button = struct {
    name: []const u8,
    to: Screen,
    fn init(name: []const u8, to: Screen) Button {
        return Button{ .name = name, .to = to };
    }
};

const ScreenDisplayType = union(enum) {
    buttons: struct { buttons: []const Button, back: Screen },
    text: struct { text: []const u8, back: Screen },
    gameplay,
};

const Screen = enum(u8) {
    title,
    game,
    how_to_play,
};

const screen_types: std.EnumArray(Screen, ScreenDisplayType) = .init(.{
    .title = ScreenDisplayType{ .buttons = .{
        .back = Screen.title,
        .buttons = &.{
            Button.init("start", Screen.game),
            Button.init("how to play", Screen.how_to_play),
        },
    } },
    .game = ScreenDisplayType.gameplay,
    .how_to_play = ScreenDisplayType{ .text = .{
        .back = Screen.title,
        .text = "Press \x80 to melee.",
    } },
});

cursor: u8,
screen: Screen,

pub fn update(self: *Self, state: *State, pressed: u8) void {
    switch (screen_types.get(self.screen)) {
        .gameplay => {
            state.update();
        },
        .text => |menu| {
            //TODO: make this scrollable if needed. Use self.cursor for a line counter
            w4.text(menu.text, 0, 0);
            if (pressed & w4.BUTTON_2 != 0) {
                self.screen = menu.back;
                self.cursor = 0;
            }
        },
        .buttons => |menu| {
            const on_title = self.screen == Screen.title;
            const button_offset = if (on_title) 2 * w4.FONT_SIZE else 0;
            if (on_title) {
                const title_text = "Dungeon Game";
                w4.DRAW_COLORS.* = 4;
                w4.text(
                    title_text,
                    centerText(title_text.len),
                    0,
                );
            }

            for (menu.buttons, 0..) |button, i| {
                const selected_color = 3;
                const unselected_color = 2;

                if (self.cursor == i) {
                    w4.DRAW_COLORS.* = selected_color;
                } else {
                    w4.DRAW_COLORS.* = unselected_color;
                }
                w4.text(
                    button.name,
                    centerText(button.name.len),
                    @intCast(i * w4.FONT_SIZE + button_offset),
                );
            }
            if (pressed & w4.BUTTON_1 != 0) {
                self.screen = menu.buttons[self.cursor].to;
                self.cursor = 0;
            }
            if (pressed & w4.BUTTON_2 != 0) {
                self.screen = menu.back;
                self.cursor = 0;
            }
            if (pressed & w4.BUTTON_DOWN != 0) {
                self.cursor += 1;
                if (self.cursor >= menu.buttons.len) {
                    self.cursor = 0;
                }
            }
            if (pressed & w4.BUTTON_UP != 0) {
                if (self.cursor == 0) {
                    if (menu.buttons.len > 0) {
                        self.cursor = @intCast(menu.buttons.len - 1);
                    }
                } else {
                    self.cursor -= 1;
                }
            }
        },
    }
}

fn centerText(text_len: usize) i32 {
    return @intCast(@divFloor(@as(i32, w4.SCREEN_SIZE) - @as(i32, @intCast(text_len * w4.FONT_SIZE)), 2));
}
