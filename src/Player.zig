const Self = @This();
const w4 = @import("wasm4.zig");
const collision = @import("collision.zig");
const BitMap = @import("dungeon_generation.zig").BitMap;
const Helath = @import("health.zig").Health;

pub const max_health: f32 = 100;

const w = 8;
const h = 8;
const sprite = [8]u8{ 0x00, 0x24, 0x24, 0x00, 0x24, 0x18, 0x00, 0x00 };
const sword_up = [16]u8{ 0x03, 0x00, 0x03, 0x00, 0x03, 0x00, 0x03, 0x00, 0x03, 0x00, 0x0a, 0x80, 0x02, 0x00, 0x00, 0x00 };
const sword_diagonal = [16]u8{ 0x00, 0x03, 0x00, 0x0c, 0x00, 0x30, 0x00, 0xc0, 0x23, 0x00, 0x08, 0x00, 0x22, 0x00, 0x00, 0x00 };
const half_width: i32 = w4.SCREEN_SIZE / 2 - (w / 2);
const half_height: i32 = w4.SCREEN_SIZE / 2 - (h / 2);
const melee_timer_full = 30;
pub const damage: f32 = 1;

x: f32,
y: f32,
camera_x: i32,
camera_y: i32,
health: Helath(Self) = .{ .health = max_health },
melee_timer: u32 = 0,
last_gamepad: u8 = 0,

pub fn init() Self {
    return .{
        .x = half_width,
        .y = half_height,
        .camera_x = 0,
        .camera_y = 0,
    };
}

pub fn place_centered(self: *Self, center_x: f32, center_y: f32) void {
    self.x = center_x - @as(f32, @floatFromInt(w)) / 2.0;
    self.y = center_y - @as(f32, @floatFromInt(h)) / 2.0;
    self.update_camera();
}

pub fn update(self: *Self, blockers: *const BitMap, tile_size: f32) void {
    var dx: f32 = 0;
    var dy: f32 = 0;

    self.health.tick();
    self.melee_timer -|= 1;

    const down = w4.GAMEPAD1.*;
    const pressed = down & ~self.last_gamepad;
    self.last_gamepad = down;

    if ((down & w4.BUTTON_LEFT) != 0) dx -= 1;
    if ((down & w4.BUTTON_RIGHT) != 0) dx += 1;
    if ((down & w4.BUTTON_UP) != 0) dy -= 1;
    if ((down & w4.BUTTON_DOWN) != 0) dy += 1;
    if ((pressed & w4.BUTTON_1) != 0) self.melee_timer = melee_timer_full;
    self.move(dx, dy, blockers, tile_size);
    self.update_camera();
}

fn move(self: *Self, dx: f32, dy: f32, blockers: *const BitMap, tile_size: f32) void {
    const rect = collision.Rect{
        .x = self.x,
        .y = self.y,
        .w = @floatFromInt(w),
        .h = @floatFromInt(h),
    };
    const moved = collision.move_rect(blockers, tile_size, rect, dx, dy);
    self.x = moved.x;
    self.y = moved.y;
}

fn update_camera(self: *Self) void {
    self.camera_x = @as(i32, @trunc(self.x)) - half_width;
    self.camera_y = @as(i32, @trunc(self.y)) - half_height;
}
pub fn draw(self: *const Self) void {
    w4.DRAW_COLORS.* = 4;
    const x = @as(i32, @trunc(self.x)) - self.camera_x;
    const y = @as(i32, @trunc(self.y)) - self.camera_y;
    w4.blit(&sprite, x, y, w, h, w4.BLIT_1BPP);
    if (self.melee_timer > 0) {
        w4.DRAW_COLORS.* = 0x4320;
        w4.blit(&sword_diagonal, x + 8, y - 8, 8, 8, w4.BLIT_2BPP);
        w4.blit(&sword_diagonal, x - 8, y - 8, 8, 8, w4.BLIT_2BPP | w4.BLIT_FLIP_X);
        w4.blit(&sword_diagonal, x - 8, y + 8, 8, 8, w4.BLIT_2BPP | w4.BLIT_FLIP_X | w4.BLIT_ROTATE);
        w4.blit(&sword_diagonal, x + 8, y + 8, 8, 8, w4.BLIT_2BPP | w4.BLIT_FLIP_Y);
        w4.blit(&sword_up, x, y - 10, 8, 8, w4.BLIT_2BPP);
        w4.blit(&sword_up, x - 10, y, 8, 8, w4.BLIT_2BPP | w4.BLIT_ROTATE);
        w4.blit(&sword_up, x + 10, y, 8, 8, w4.BLIT_2BPP | w4.BLIT_ROTATE | w4.BLIT_FLIP_Y);
        w4.blit(&sword_up, x, y + 10, 8, 8, w4.BLIT_2BPP | w4.BLIT_FLIP_Y);
    }
}

pub fn getCollisionRect(self: *const Self) collision.Rect {
    return collision.Rect{
        .x = self.x,
        .y = self.y,
        .w = 8,
        .h = 8,
    };
}

pub fn drawHealth(self: *const Self) void {
    const health_dist: u32 = if (self.health.health >= 0) @intFromFloat(@as(f32, @floatFromInt(w4.SCREEN_SIZE)) * (self.health.health / max_health)) else 0;
    w4.DRAW_COLORS.* = 4; // red
    w4.rect(0, 0, health_dist, 4);
    w4.DRAW_COLORS.* = 1;
    w4.rect(@intCast(health_dist), 0, w4.SCREEN_SIZE - health_dist, 4);
}

pub fn getDamageRect(self: *const Self) ?collision.Rect {
    if (self.melee_timer == 0) return null;
    return collision.Rect{
        .x = self.x - 10 - 8,
        .y = self.y - 10 - 8,
        .w = 10 + 8 + 10,
        .h = 10 + 8 + 10,
    };
}
