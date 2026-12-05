const Self = @This();
const std = @import("std");
const State = @import("State.zig");
const w4 = @import("wasm4.zig");

const MenuButton = struct {
    name: []const u8,
    to: Screen,
    fn init(name: []const u8, to: Screen) Button {
        return Button{ .menu_button = MenuButton{ .name = name, .to = to } };
    }
};

const Slider = struct {
    name: []const u8,

    fn init(name: []const u8) Button {
        return Button{ .slider = Slider{ .name = name } };
    }
};

const Button = union(enum) {
    menu_button: MenuButton,
    slider: Slider,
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
    palette,
    color_picker,
};

const screen_types: std.EnumArray(Screen, ScreenDisplayType) = .init(.{
    .title = ScreenDisplayType{ .buttons = .{
        .back = Screen.title,
        .buttons = &.{
            MenuButton.init("start", Screen.game),
            MenuButton.init("how to play", Screen.how_to_play),
            MenuButton.init("palette", Screen.palette),
        },
    } },
    .game = ScreenDisplayType.gameplay,
    .how_to_play = ScreenDisplayType{ .text = .{
        .back = Screen.title,
        .text = "Press \x80 to melee.",
    } },
    .palette = ScreenDisplayType{
        .buttons = .{ .back = .title, .buttons = &.{
            MenuButton.init("color 1", Screen.color_picker),
            MenuButton.init("color 2", Screen.color_picker),
            MenuButton.init("color 3", Screen.color_picker),
            MenuButton.init("color 4", Screen.color_picker),
        } },
    },
    .color_picker = ScreenDisplayType{ .buttons = .{
        .back = Screen.palette,
        .buttons = &.{
            Slider.init("red"),
            Slider.init("green"),
            Slider.init("blue"),
        },
    } },
});
const ColorComponent = enum(u2) {
    r,
    g,
    b,
};
fn getPaletteColor(color: u2, component: ColorComponent) u8 {
    const current_color = w4.PALETTE[color];
    return @truncate(current_color >> (@as(u5, 2 - @intFromEnum(component)) * 8));
}
fn setPaletteColor(color: u2, component: ColorComponent, new_color: u8) void {
    var current_color = w4.PALETTE[color];
    const shift = (@as(u5, 2 - @intFromEnum(component)) * 8);
    const mask = ~(@as(u32, 0xff) << shift);
    current_color &= mask;
    current_color |= @as(u32, new_color) << shift;
    w4.PALETTE[color] = current_color;
}

cursor: u8,
screen: Screen,
selected_color: u2 = undefined,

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
                switch (button) {
                    .menu_button => |menu_button| {
                        w4.text(
                            menu_button.name,
                            centerText(menu_button.name.len),
                            @intCast(i * w4.FONT_SIZE + button_offset),
                        );
                    },
                    .slider => |slider| {
                        const value = switch (self.screen) {
                            Screen.color_picker => blk: {
                                break :blk getPaletteColor(self.selected_color, @enumFromInt(i));
                            },
                            else => @panic("unexpected slider"),
                        };
                        var buf: [w4.SCREEN_SIZE / w4.FONT_SIZE]u8 = undefined;
                        const new_name = std.fmt.bufPrint(&buf, "\x84 {s}:{x} \x85", .{ slider.name, value }) catch "[DBG]No Space Left!";
                        w4.text(
                            new_name,
                            centerText(new_name.len),
                            @intCast(i * w4.FONT_SIZE + button_offset),
                        );
                    },
                }
            }
            if (pressed & w4.BUTTON_1 != 0) {
                const button = menu.buttons[self.cursor];
                if (button == .menu_button) {
                    if (self.screen == Screen.palette) {
                        self.selected_color = @truncate(self.cursor);
                    }
                    self.screen = button.menu_button.to;
                    self.cursor = 0;
                }
            }
            if (pressed & w4.BUTTON_2 != 0) {
                self.screen = menu.back;
                self.cursor = 0;
            }
            if (pressed & w4.BUTTON_LEFT != 0) {
                const button = menu.buttons[self.cursor];
                if (button == .slider) {
                    if (self.screen == .color_picker) {
                        setPaletteColor(
                            self.selected_color,
                            @enumFromInt(self.cursor),
                            getPaletteColor(
                                self.selected_color,
                                @enumFromInt(self.cursor),
                            ) -% 1,
                        );
                    }
                }
            }
            if (pressed & w4.BUTTON_RIGHT != 0) {
                const button = menu.buttons[self.cursor];
                if (button == .slider) {
                    if (self.screen == .color_picker) {
                        setPaletteColor(
                            self.selected_color,
                            @enumFromInt(self.cursor),
                            getPaletteColor(
                                self.selected_color,
                                @enumFromInt(self.cursor),
                            ) +% 1,
                        );
                    }
                }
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
