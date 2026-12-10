const std = @import("std");
const w4 = @import("wasm4.zig");

const SELECTED_COLOR = 3;
const UNSELECTED_COLOR = 2;
const SELECT_BUTTON = w4.BUTTON_1;
const BACK_BUTTON = w4.BUTTON_2;
const SLIDER_MODIFER_BUTTON = w4.BUTTON_1;

pub const ColorComponent = enum(u2) {
    r,
    g,
    b,
};
pub fn getPaletteColor(color: u2, component: ColorComponent) u8 {
    const current_color = w4.PALETTE[color];
    return @truncate(current_color >> (@as(u5, 2 - @intFromEnum(component)) * 8));
}
pub fn setPaletteColor(color: u2, component: ColorComponent, new_color: u8) void {
    var current_color = w4.PALETTE[color];
    const shift = (@as(u5, 2 - @intFromEnum(component)) * 8);
    const mask = ~(@as(u32, 0xff) << shift);
    current_color &= mask;
    current_color |= @as(u32, new_color) << shift;
    w4.PALETTE[color] = current_color;
}

/// Returns an x position
pub fn centerText(text_len: usize) i32 {
    return @intCast(@divFloor(@as(i32, w4.SCREEN_SIZE) - @as(i32, @intCast(text_len * w4.FONT_SIZE)), 2));
}

pub fn Menu(Screen: type, title_text: []const u8, title_color: u4) type {
    return struct {
        const Self = @This();
        screen_types: std.EnumArray(Screen, ScreenDisplayType),
        cursor: u8,
        screen: Screen,
        /// intended for internal use only
        private_screen: ?PrivateScreens = null,
        selected_color: u2 = undefined,
        /// initialize in `init`
        color_picker_items: [3]MenuItem,

        /// This function needs to know the final destination of Self (ie. the address of Self won't change)
        pub fn init(
            self: *Self,
            screen_types: std.EnumArray(Screen, ScreenDisplayType),
            cursor: u8,
            screen: Screen,
        ) void {
            self.* = Self{
                .screen_types = screen_types,
                .cursor = cursor,
                .screen = screen,
                .color_picker_items = undefined,
            };
            self.color_picker_items = [_]MenuItem{
                Slider.init("red", .{ .custom = .{ .handler = rgbSliderHandler, .user_data = &self.selected_color } }),
                Slider.init("green", .{ .custom = .{ .handler = rgbSliderHandler, .user_data = &self.selected_color } }),
                Slider.init("blue", .{ .custom = .{ .handler = rgbSliderHandler, .user_data = &self.selected_color } }),
            };
        }

        fn rgbSliderHandler(selected_color_opaque: ?*anyopaque, button_index: usize, action: SliderAction) FormatValue {
            const selected_color: *u2 = @ptrCast(@alignCast(selected_color_opaque));
            var color = getPaletteColor(selected_color.*, @enumFromInt(button_index));
            switch (action) {
                .none => {},
                .increment => color +%= 1,
                .decrement => color -%= 1,
            }
            setPaletteColor(selected_color.*, @enumFromInt(button_index), color);
            return .{ .byte = .{
                .base = 16,
                .value = color,
            } };
        }

        const PaletteScreens = enum {
            palette,
            color_picker,
        };
        const PrivateScreens = union(enum) {
            palette: PaletteScreens,
        };

        pub const ScreenButton = struct {
            name: []const u8,
            to: Screen,
            pub fn init(name: []const u8, to: Screen) MenuItem {
                return MenuItem{ .screen_button = ScreenButton{ .name = name, .to = to } };
            }
        };

        fn IntFormatValue(T: type) type {
            return struct {
                value: T,
                base: u8 = 10,
                case: std.fmt.Case = .lower,
                options: std.fmt.Options = .{},
            };
        }
        fn FloatFormatValue(T: type) type {
            return struct {
                value: T,
                options: std.fmt.Number,
            };
        }
        pub const BoolFormat = enum {
            true_false,
            yes_no,
            on_off,
            one_zero,
        };
        fn BoolFormatValue(T: type) type {
            return struct {
                value: T,
                options: BoolFormat,
            };
        }
        pub const FormatValuePointer = union(enum) {
            int: struct { value: IntFormatValue(*i32), min: i32 = std.math.minInt(i32), max: i32 = std.math.maxInt(i32) },
            byte: struct { value: IntFormatValue(*u8), min: u8 = 0, max: u8 = std.math.maxInt(u8) },
            float: struct { value: FloatFormatValue(*f32), min: f32, max: f32 },
            boolean: BoolFormatValue(*bool),

            fn handleSliderAction(value: *const FormatValuePointer, action: SliderAction) void {
                switch (value.*) {
                    .int => |int| switch (action) {
                        .increment => if (int.value.value.* >= int.max) {
                            int.value.value.* = int.min;
                        } else {
                            int.value.value.* +%= 1;
                        },
                        .decrement => if (int.value.value.* <= int.min) {
                            int.value.value.* = int.max;
                        } else {
                            int.value.value.* -%= 1;
                        },
                        .none => {},
                    },
                    .byte => |byte| switch (action) {
                        .increment => if (byte.value.value.* >= byte.max) {
                            byte.value.value.* = byte.min;
                        } else {
                            byte.value.value.* +%= 1;
                        },
                        .decrement => if (byte.value.value.* <= byte.min) {
                            byte.value.value.* = byte.max;
                        } else {
                            byte.value.value.* -%= 1;
                        },
                        .none => {},
                    },
                    .float => |float| switch (action) {
                        .increment => if (float.value.value.* >= float.max) {
                            float.value.value.* = float.min;
                        } else {
                            float.value.value.* += 1;
                        },
                        .decrement => if (float.value.value.* <= float.min) {
                            float.value.value.* = float.max;
                        } else {
                            float.value.value.* -= 1;
                        },
                        .none => {},
                    },
                    .boolean => |boolean| switch (action) {
                        .increment => boolean.value.* = !boolean.value.*,
                        .decrement => boolean.value.* = !boolean.value.*,
                        .none => {},
                    },
                }
            }
        };
        pub const FormatValue = union(enum) {
            int: IntFormatValue(i32),
            byte: IntFormatValue(u8),
            float: FloatFormatValue(f32),
            boolean: BoolFormatValue(bool),
            fn fromPointerValue(value: FormatValuePointer) FormatValue {
                switch (value) {
                    .int => |int| return .{ .int = formatValueFromPointer(i32, IntFormatValue, int.value) },
                    .byte => |byte| return .{ .byte = formatValueFromPointer(u8, IntFormatValue, byte.value) },
                    .float => |float| return .{ .float = formatValueFromPointer(f32, FloatFormatValue, float.value) },
                    .boolean => |boolean| return .{ .boolean = formatValueFromPointer(bool, BoolFormatValue, boolean) },
                }
            }
            fn formatValueFromPointer(T: type, comptime TypeFn: *const fn (type) type, pointer_value: TypeFn(*T)) TypeFn(T) {
                const FormatValueType = TypeFn(T);
                const names = comptime std.meta.fieldNames(FormatValueType);
                var out: FormatValueType = undefined;
                inline for (names) |field_name| {
                    if (@typeInfo(@TypeOf(@field(pointer_value, field_name))) == std.meta.Tag(std.builtin.Type).pointer) {
                        out.value = pointer_value.value.*;
                    } else {
                        @field(out, field_name) = @field(pointer_value, field_name);
                    }
                }
                return out;
            }
        };
        fn printSlider(buf: []u8, slider_name: []const u8, value: FormatValue) []const u8 {
            switch (value) {
                .int => |int| {
                    var w = std.Io.Writer.fixed(buf);
                    w.print("\x84 {s}:", .{slider_name}) catch {};
                    w.printInt(int.value, int.base, int.case, int.options) catch {};
                    w.print(" \x85", .{}) catch {};
                    return w.buffered();
                },
                .byte => |byte| {
                    var w = std.Io.Writer.fixed(buf);
                    w.print("\x84 {s}:", .{slider_name}) catch {};
                    w.printInt(byte.value, byte.base, byte.case, byte.options) catch {};
                    w.print(" \x85", .{}) catch {};
                    return w.buffered();
                },
                .float => |float| {
                    var w = std.Io.Writer.fixed(buf);
                    w.print("\x84 {s}:", .{slider_name}) catch {};
                    w.printFloat(float.value, float.options) catch {};
                    w.print(" \x85", .{}) catch {};
                    return w.buffered();
                },
                .boolean => |boolean| {
                    var w = std.Io.Writer.fixed(buf);
                    const text = switch (boolean.options) {
                        .yes_no => if (boolean.value) "yes" else "no",
                        .true_false => if (boolean.value) "true" else "false",
                        .on_off => if (boolean.value) "on" else "off",
                        .one_zero => if (boolean.value) "1" else "0",
                    };
                    w.print("\x84 {s}:{s} \x85", .{ slider_name, text }) catch {};
                    return w.buffered();
                },
            }
        }

        pub const SliderAction = enum {
            none,
            increment,
            decrement,
            fn get(pressed: u8, down: u8) SliderAction {
                const gamepad = if (down & SLIDER_MODIFER_BUTTON != 0) down else pressed;
                return if (gamepad & w4.BUTTON_LEFT != 0) .decrement else if (gamepad & w4.BUTTON_RIGHT != 0) .increment else .none;
            }
        };
        pub const SliderHandler = struct {
            user_data: ?*anyopaque,
            handler: *const fn (user_data: ?*anyopaque, button_index: usize, action: SliderAction) FormatValue,
        };
        pub const SliderValue = union(enum) {
            normal: FormatValuePointer,
            custom: SliderHandler,
        };
        pub const Slider = struct {
            name: []const u8,
            value: SliderValue,

            fn init(name: []const u8, value: SliderValue) MenuItem {
                return MenuItem{ .slider = Slider{ .name = name, .value = value } };
            }
        };

        pub const ActionButton = struct {
            name: []const u8,
            handler: *const fn (button_index: usize) void,
        };

        pub const MenuItem = union(enum) {
            screen_button: ScreenButton,
            slider: Slider,
            action_button: ActionButton,
        };

        pub const ScreenDisplayType = union(enum) {
            menu_list: struct { menu_items: []const MenuItem, back: Screen },
            text: struct { text: []const u8, back: Screen },
            gameplay,
            paletteChanger: struct { back: Screen },
        };

        pub fn update(self: *Self, pressed: u8, down: u8) bool {
            switch (self.screen_types.get(self.screen)) {
                .gameplay => {
                    return true;
                },
                .text => |menu| {
                    //TODO: make this scrollable if needed. Use self.cursor for a line counter
                    w4.text(menu.text, 0, 0);
                    if (pressed & w4.BUTTON_2 != 0) {
                        self.screen = menu.back;
                        self.cursor = 0;
                    }
                },
                .menu_list => |menu| {
                    const on_title = self.screen == Screen.title;
                    const button_offset = if (on_title) 2 * w4.FONT_SIZE else 0;
                    if (on_title) {
                        w4.DRAW_COLORS.* = title_color;
                        w4.text(
                            title_text,
                            centerText(title_text.len),
                            0,
                        );
                    }

                    self.handleMenuItems(menu.menu_items, button_offset, pressed, down);

                    if (pressed & SELECT_BUTTON != 0) {
                        const menu_item = menu.menu_items[self.cursor];
                        if (menu_item == .screen_button) {
                            self.screen = menu_item.screen_button.to;
                            self.cursor = 0;
                        } else if (menu_item == .action_button) {
                            menu_item.action_button.handler(self.cursor);
                        }
                    }
                    if (pressed & BACK_BUTTON != 0) {
                        self.screen = menu.back;
                        self.cursor = 0;
                    }
                },
                // Uses Custom Submenu aka `self.private_screen`
                .paletteChanger => |palette_screen| {
                    const Static = struct {
                        const palette_items = [_]MenuItem{
                            // undefined because unused (always leads to .color_picker)
                            ScreenButton.init("color 1", undefined),
                            ScreenButton.init("color 2", undefined),
                            ScreenButton.init("color 3", undefined),
                            ScreenButton.init("color 4", undefined),
                        };
                    };
                    const palette_screen_types = std.EnumArray(PaletteScreens, ScreenDisplayType).init(.{
                        .palette = ScreenDisplayType{
                            .menu_list = .{
                                .back = undefined,
                                .menu_items = &Static.palette_items,
                            },
                        },
                        .color_picker = ScreenDisplayType{ .menu_list = .{
                            .back = undefined,
                            .menu_items = &self.color_picker_items,
                        } },
                    });

                    if (self.private_screen == null or self.private_screen.? != .palette) self.private_screen = .{ .palette = .palette };
                    const palette_private_screen = self.private_screen.?.palette;

                    switch (palette_private_screen) {
                        .palette => {
                            if (pressed & SELECT_BUTTON != 0) {
                                self.private_screen = .{ .palette = .color_picker };
                                self.selected_color = @truncate(self.cursor);
                                self.cursor = 0;
                            }
                            if (pressed & BACK_BUTTON != 0) {
                                self.private_screen = null;
                                self.screen = palette_screen.back;
                                self.cursor = 0;
                            }
                        },
                        .color_picker => {
                            if (pressed & BACK_BUTTON != 0) {
                                self.private_screen = .{ .palette = .palette };
                                self.cursor = self.selected_color;
                            }
                        },
                    }

                    const menu = palette_screen_types.get(palette_private_screen).menu_list;
                    self.handleMenuItems(menu.menu_items, 0, pressed, down);

                    // draw sample colors at the bottom of the screen
                    const rect_size = w4.SCREEN_SIZE / 4;
                    const urect_size: i32 = @intCast(w4.SCREEN_SIZE / 4);
                    const distance_from_top: i32 = @intCast(w4.SCREEN_SIZE - rect_size);
                    for (0..4) |i| {
                        w4.DRAW_COLORS.* = @truncate(i + 1);
                        w4.rect(@as(i32, @intCast(i)) * urect_size, distance_from_top, rect_size, rect_size);
                    }
                },
            }
            return false;
        }

        /// NOTE: doesn't handle BUTTON_1 or BUTTON_2
        fn handleMenuItems(self: *Self, menu_items: []const MenuItem, item_offset: u32, pressed: u8, down: u8) void {
            if (pressed & w4.BUTTON_DOWN != 0) {
                self.cursor += 1;
                if (self.cursor >= menu_items.len) {
                    self.cursor = 0;
                }
            }
            if (pressed & w4.BUTTON_UP != 0) {
                if (self.cursor == 0) {
                    if (menu_items.len > 0) {
                        self.cursor = @intCast(menu_items.len - 1);
                    }
                } else {
                    self.cursor -= 1;
                }
            }
            for (menu_items, 0..) |item, i| {
                if (self.cursor == i) {
                    w4.DRAW_COLORS.* = SELECTED_COLOR;
                } else {
                    w4.DRAW_COLORS.* = UNSELECTED_COLOR;
                }
                switch (item) {
                    .screen_button => |screen_button| {
                        w4.text(
                            screen_button.name,
                            centerText(screen_button.name.len),
                            @intCast(i * w4.FONT_SIZE + item_offset),
                        );
                    },
                    .action_button => |action_button| {
                        w4.text(
                            action_button.name,
                            centerText(action_button.name.len),
                            @intCast(i * w4.FONT_SIZE + item_offset),
                        );
                    },
                    .slider => |slider| {
                        var buf: [w4.SCREEN_SIZE / w4.FONT_SIZE]u8 = undefined;
                        const text = switch (slider.value) {
                            .custom => |custom| custom: {
                                const action: SliderAction = if (self.cursor == i) .get(pressed, down) else .none;
                                const value = custom.handler(custom.user_data, i, action);
                                break :custom printSlider(&buf, slider.name, value);
                            },
                            .normal => |value| normal: {
                                const action: SliderAction = if (self.cursor == i) .get(pressed, down) else .none;
                                value.handleSliderAction(action);
                                break :normal printSlider(&buf, slider.name, FormatValue.fromPointerValue(value));
                            },
                        };

                        w4.text(
                            text,
                            centerText(text.len),
                            @intCast(i * w4.FONT_SIZE + item_offset),
                        );
                    },
                }
            }
        }
    };
}
