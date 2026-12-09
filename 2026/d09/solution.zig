const std = @import("std");

// Bit 0 north, bit 1 east, bit 2 south, bit 3 west.
const Shape = struct {
    mask: u4,
    base: u64,
};

const shapes = [_]Shape{
    .{ .mask = 0b0101, .base = 2 }, // |
    .{ .mask = 0b1010, .base = 3 }, // -
    .{ .mask = 0b0110, .base = 5 }, // F
    .{ .mask = 0b1100, .base = 7 }, // 7
    .{ .mask = 0b0011, .base = 11 }, // L
    .{ .mask = 0b1001, .base = 13 }, // J
};

const all_shapes: u8 = 0b111111;
const opposite = [4]u2{ 2, 3, 0, 1 };
const delta = [4][2]isize{
    .{ -1, 0 },
    .{ 0, 1 },
    .{ 1, 0 },
    .{ 0, -1 },
};

const Summary = struct {
    must: u4,
    can: u4,
};

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();

    var buffer: [4096]u8 = undefined;
    var reader = std.Io.File.stdin().readerStreaming(init.io, &buffer);
    const input = try reader.interface.allocRemaining(allocator, .unlimited);

    const board = try parse(allocator, input);
    const total = printTime(board.possible, board.height, board.width);
    const line = try std.fmt.allocPrint(allocator, "{d}\n", .{total});
    try std.Io.File.stdout().writeStreamingAll(init.io, line);
}

const Board = struct {
    possible: []u8,
    height: usize,
    width: usize,
};

fn parse(allocator: std.mem.Allocator, input: []const u8) !Board {
    var tiles: std.ArrayList(u8) = .empty;
    var width: usize = 0;
    var height: usize = 0;

    var lines = std.mem.tokenizeScalar(u8, input, '\n');
    while (lines.next()) |raw| {
        const line = std.mem.trim(u8, raw, &std.ascii.whitespace);
        if (line.len == 0) continue;
        if (width == 0) {
            width = line.len;
        } else if (line.len != width) {
            return error.Jagged;
        }
        try tiles.appendSlice(allocator, line);
        height += 1;
    }
    if (height == 0 or width == 0) return error.Empty;

    const possible = try allocator.alloc(u8, tiles.items.len);
    for (tiles.items, possible) |tile, *cell| {
        cell.* = try initial(tile);
    }
    try deduce(possible, height, width);
    return .{ .possible = possible, .height = height, .width = width };
}

fn initial(tile: u8) !u8 {
    return switch (tile) {
        '#' => 0,
        '.' => all_shapes,
        '|' => shapeBit(0),
        '-' => shapeBit(1),
        'F' => shapeBit(2),
        '7' => shapeBit(3),
        'L' => shapeBit(4),
        'J' => shapeBit(5),
        else => error.BadTile,
    };
}

fn shapeBit(index: usize) u8 {
    return @as(u8, 1) << @as(u3, @intCast(index));
}

/// Drop every shape that cannot meet a neighbor, or that ignores a neighbor
/// already committed to connecting here. Repeat until nothing else is forced.
fn deduce(possible: []u8, height: usize, width: usize) !void {
    const limit = possible.len * shapes.len + 1;
    for (0..limit) |_| {
        var changed = false;
        for (0..height) |row| {
            for (0..width) |col| {
                const index = row * width + col;
                const before = possible[index];
                if (before == 0) continue;
                const after = kept(possible, height, width, row, col, before);
                if (after == 0) return error.Unsolvable;
                if (after != before) {
                    possible[index] = after;
                    changed = true;
                }
            }
        }
        if (!changed) return;
    }
    return error.DidNotSettle;
}

fn kept(possible: []const u8, height: usize, width: usize, row: usize, col: usize, before: u8) u8 {
    var after: u8 = 0;
    for (shapes, 0..) |shape, index| {
        const bit = shapeBit(index);
        if ((before & bit) == 0) continue;
        if (shapeFits(possible, height, width, row, col, shape.mask)) after |= bit;
    }
    return after;
}

fn shapeFits(possible: []const u8, height: usize, width: usize, row: usize, col: usize, mask: u4) bool {
    for (0..4) |dir| {
        const bit: u4 = @as(u4, 1) << @as(u2, @intCast(dir));
        const connects = (mask & bit) != 0;
        const nb = neighbor(height, width, row, col, dir) orelse {
            if (connects) return false;
            continue;
        };
        const summary = directionSummary(possible[nb.row * width + nb.col]);
        const back: u4 = @as(u4, 1) << opposite[dir];
        if ((summary.must & back) != 0 and !connects) return false;
        if (connects and (summary.can & back) == 0) return false;
    }
    return true;
}

fn directionSummary(possible: u8) Summary {
    if (possible == 0) return .{ .must = 0, .can = 0 };
    var must: u4 = 0b1111;
    var can: u4 = 0;
    for (shapes, 0..) |shape, index| {
        if ((possible & shapeBit(index)) == 0) continue;
        must &= shape.mask;
        can |= shape.mask;
    }
    return .{ .must = must, .can = can };
}

fn neighbor(height: usize, width: usize, row: usize, col: usize, dir: usize) ?struct { row: usize, col: usize } {
    const next_row = @as(isize, @intCast(row)) + delta[dir][0];
    const next_col = @as(isize, @intCast(col)) + delta[dir][1];
    if (next_row < 0 or next_col < 0) return null;
    const ur: usize = @intCast(next_row);
    const uc: usize = @intCast(next_col);
    if (ur >= height or uc >= width) return null;
    return .{ .row = ur, .col = uc };
}

fn printTime(possible: []const u8, height: usize, width: usize) u64 {
    var total: u64 = 0;
    for (0..height) |row| {
        for (0..width) |col| {
            const bits = possible[row * width + col];
            if (@popCount(bits) != 1) continue;
            var base: u64 = 0;
            for (shapes, 0..) |shape, index| {
                if ((bits & shapeBit(index)) != 0) base = shape.base;
            }
            const factor = 1 + @as(u64, row) + 1000 * @as(u64, col);
            total += base * factor;
        }
    }
    return total;
}
