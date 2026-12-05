const std = @import("std");

const Point = struct { x: i32, y: i32 };

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();

    var buffer: [4096]u8 = undefined;
    var reader = std.Io.File.stdin().readerStreaming(init.io, &buffer);
    const input = try reader.interface.allocRemaining(allocator, .unlimited);

    const aligned, const rotated = try countSquares(allocator, input);
    const line = try std.fmt.allocPrint(allocator, "{d}\n{d}\n", .{ aligned, rotated });
    try std.Io.File.stdout().writeStreamingAll(init.io, line);
}

fn countSquares(allocator: std.mem.Allocator, input: []const u8) !struct { u64, u64 } {
    var rows: std.ArrayList([]const u8) = .empty;
    var width: usize = 0;
    var lines = std.mem.tokenizeScalar(u8, input, '\n');
    while (lines.next()) |raw| {
        const line = std.mem.trim(u8, raw, &std.ascii.whitespace);
        if (line.len == 0) continue;
        try rows.append(allocator, line);
        width = @max(width, line.len);
    }
    if (rows.items.len == 0 or width == 0) return .{ 0, 0 };

    const height = rows.items.len;
    const trees = try allocator.alloc(bool, width * height);
    @memset(trees, false);

    var points: std.ArrayList(Point) = .empty;
    for (rows.items, 0..) |row, y| {
        for (row, 0..) |cell, x| {
            if (cell != '#') continue;
            trees[y * width + x] = true;
            try points.append(allocator, .{ .x = @intCast(x), .y = @intCast(y) });
        }
    }

    var cols: std.ArrayList(usize) = .empty;
    var aligned: u64 = 0;
    for (0..height) |y| {
        cols.clearRetainingCapacity();
        for (0..width) |x| {
            if (trees[y * width + x]) try cols.append(allocator, x);
        }
        for (cols.items, 0..) |x1, i| {
            for (cols.items[i + 1 ..]) |x2| {
                const side = x2 - x1;
                if (y + side >= height) break;
                const y2 = y + side;
                if (trees[y2 * width + x1] and trees[y2 * width + x2]) aligned += 1;
            }
        }
    }

    const grid_w: i32 = @intCast(width);
    const grid_h: i32 = @intCast(height);
    var hits: u64 = 0;
    for (points.items) |a| {
        for (points.items) |b| {
            const dx = b.x - a.x;
            const dy = b.y - a.y;
            if (dx == 0 and dy == 0) continue;
            // One right-angle turn of side a -> b. Each square has four such sides.
            if (isTree(trees, grid_w, grid_h, b.x - dy, b.y + dx) and
                isTree(trees, grid_w, grid_h, a.x - dy, a.y + dx))
            {
                hits += 1;
            }
        }
    }
    return .{ aligned, hits / 4 };
}

fn isTree(trees: []const bool, width: i32, height: i32, x: i32, y: i32) bool {
    if (x < 0 or y < 0 or x >= width or y >= height) return false;
    const stride: usize = @intCast(width);
    return trees[@as(usize, @intCast(y)) * stride + @as(usize, @intCast(x))];
}
