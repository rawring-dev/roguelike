const collision = @import("collision.zig");

pub fn Health(T: type) type {
    return struct {
        const Self = @This();
        health: f32,
        invincibility: f32 = 0,

        const invincibility_max = 60;

        pub const Aliveness = enum(u1) {
            alive = 1,
            dead = 0,
        };

        pub fn tick(self: *Self) void {
            if (self.invincibility > 0) {
                self.invincibility -= 1;
            }
        }

        pub fn damageFromRect(self: *Self, rect: collision.Rect, damage_points: f32) Aliveness {
            const parent: *T = @fieldParentPtr("health", self);
            if (parent.getCollisionRect().overlaps(rect)) {
                return self.damage(damage_points);
            }
            return .alive;
        }

        pub fn damage(self: *Self, points: f32) Aliveness {
            if (self.invincibility == 0) {
                self.health -= points;
                self.invincibility = invincibility_max;
                return @enumFromInt(@intFromBool(self.health > 0));
            } else return .alive;
        }
    };
}
