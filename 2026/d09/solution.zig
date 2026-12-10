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
    const partial = printTime(board.possible, board.height, board.width);
    try closeLoop(allocator, board.possible, board.height, board.width);
    const full = printTime(board.possible, board.height, board.width);
    const line = try std.fmt.allocPrint(allocator, "{d}\n{d}\n", .{ partial, full });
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
                const after = localShapes(possible, height, width, row, col, before);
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

fn localShapes(possible: []const u8, height: usize, width: usize, row: usize, col: usize, before: u8) u8 {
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

/// Continue from the partial deduction. A shape is impossible when its two
/// neighbors already lie on one forced path and that path is not the whole
/// board, because the shape would close a circuit that leaves traces out.
/// At the fixed point every trace is known and belongs to one loop.
fn closeLoop(allocator: std.mem.Allocator, possible: []u8, height: usize, width: usize) !void {
    var trace_count: usize = 0;
    for (possible) |bits| {
        if (bits != 0) trace_count += 1;
    }

    const near = try traceNeighbors(allocator, possible, height, width);
    const must = try allocator.alloc(u8, possible.len);
    const can = try allocator.alloc(u8, possible.len);
    const degree = try allocator.alloc(u8, possible.len);
    const adj = try allocator.alloc([2]i32, possible.len);
    const next = try allocator.alloc(u8, possible.len);

    const limit = trace_count * shapes.len + 1;
    for (0..limit) |_| {
        summarizeAll(possible, must, can);
        connectForced(must, near, degree, adj);

        var changed = false;
        for (possible, 0..) |bits, index| {
            if (@popCount(bits) <= 1) {
                next[index] = bits;
                continue;
            }
            const kept = shapesOnLoop(bits, index, must, can, near, degree, adj, trace_count);
            if (kept == 0) return error.Unsolvable;
            next[index] = kept;
            if (kept != bits) changed = true;
        }
        std.mem.copyForwards(u8, possible, next);
        if (!changed) {
            for (possible) |bits| {
                if (bits != 0 and @popCount(bits) != 1) return error.Ambiguous;
            }
            try assertOneLoop(possible, height, width, trace_count);
            return;
        }
    }
    return error.DidNotSettle;
}

fn traceNeighbors(allocator: std.mem.Allocator, possible: []const u8, height: usize, width: usize) ![][4]i32 {
    const table = try allocator.alloc([4]i32, possible.len);
    for (0..height) |row| {
        for (0..width) |col| {
            const index = row * width + col;
            var dirs = [4]i32{ -1, -1, -1, -1 };
            if (possible[index] != 0) {
                for (0..4) |dir| {
                    const nb = neighbor(height, width, row, col, dir) orelse continue;
                    const nb_index = nb.row * width + nb.col;
                    if (possible[nb_index] == 0) continue;
                    dirs[dir] = @intCast(nb_index);
                }
            }
            table[index] = dirs;
        }
    }
    return table;
}

fn summarizeAll(possible: []const u8, must: []u8, can: []u8) void {
    for (possible, must, can) |bits, *must_cell, *can_cell| {
        const summary = directionSummary(bits);
        must_cell.* = summary.must;
        can_cell.* = summary.can;
    }
}

fn connectForced(must: []const u8, near: []const [4]i32, degree: []u8, adj: [][2]i32) void {
    @memset(degree, 0);
    for (must, 0..) |mask, index| {
        if (mask == 0) continue;
        for (0..4) |dir| {
            const bit: u8 = @as(u8, 1) << @as(u3, @intCast(dir));
            if ((mask & bit) == 0) continue;
            const nb = near[index][dir];
            if (nb < 0) continue;
            const other: usize = @intCast(nb);
            const back: u8 = @as(u8, 1) << opposite[dir];
            if ((must[other] & back) == 0) continue;
            const slot = degree[index];
            if (slot < 2) adj[index][slot] = nb;
            degree[index] = slot + 1;
        }
    }
}

fn shapesOnLoop(
    bits: u8,
    index: usize,
    must: []const u8,
    can: []const u8,
    near: []const [4]i32,
    degree: []const u8,
    adj: []const [2]i32,
    trace_count: usize,
) u8 {
    var kept: u8 = 0;
    for (shapes, 0..) |shape, shape_index| {
        const bit = shapeBit(shape_index);
        if ((bits & bit) == 0) continue;
        if (!shapeFitsSnapshot(shape.mask, index, must, can, near)) continue;
        const ends = shapeEnds(shape.mask, index, near) orelse continue;
        if (pathLen(degree, adj, ends[0], ends[1], index, trace_count)) |dist| {
            if (dist + 1 < trace_count) continue;
        }
        kept |= bit;
    }
    return kept;
}

fn shapeFitsSnapshot(mask: u4, index: usize, must: []const u8, can: []const u8, near: []const [4]i32) bool {
    for (0..4) |dir| {
        const bit: u4 = @as(u4, 1) << @as(u2, @intCast(dir));
        const connects = (mask & bit) != 0;
        const nb = near[index][dir];
        if (nb < 0) {
            if (connects) return false;
            continue;
        }
        const other: usize = @intCast(nb);
        const back: u8 = @as(u8, 1) << opposite[dir];
        if ((must[other] & back) != 0 and !connects) return false;
        if (connects and (can[other] & back) == 0) return false;
    }
    return true;
}

fn shapeEnds(mask: u4, index: usize, near: []const [4]i32) ?[2]usize {
    var ends: [2]usize = undefined;
    var count: usize = 0;
    for (0..4) |dir| {
        const bit: u4 = @as(u4, 1) << @as(u2, @intCast(dir));
        if ((mask & bit) == 0) continue;
        const nb = near[index][dir];
        if (nb < 0 or count == 2) return null;
        ends[count] = @intCast(nb);
        count += 1;
    }
    if (count != 2) return null;
    return ends;
}

/// Node count of the forced path from `start` to `target` that does not enter
/// `blocked`, or null when no such path exists.
fn pathLen(
    degree: []const u8,
    adj: []const [2]i32,
    start: usize,
    target: usize,
    blocked: usize,
    limit: usize,
) ?usize {
    var prev: i32 = @intCast(blocked);
    var cur: usize = start;
    var count: usize = 1;
    if (cur == target) return 1;
    while (count < limit) {
        const links = degree[cur];
        if (links > 2) return null;
        var nxt: i32 = -1;
        for (adj[cur][0..links]) |cand| {
            if (cand == prev) continue;
            if (nxt != -1) return null;
            nxt = cand;
        }
        if (nxt < 0) return null;
        prev = @intCast(cur);
        cur = @intCast(nxt);
        count += 1;
        if (cur == target) return count;
    }
    return null;
}

fn assertOneLoop(possible: []const u8, height: usize, width: usize, trace_count: usize) !void {
    const start = std.mem.indexOfNone(u8, possible, &.{0}) orelse return error.Empty;
    const start_row = start / width;
    const start_col = start % width;
    const first = firstLink(possible, height, width, start_row, start_col) orelse return error.Loop;

    var prev = start;
    var cur = first;
    var count: usize = 0;
    while (count <= trace_count) {
        count += 1;
        if (cur == start) break;
        const cur_row = cur / width;
        const cur_col = cur % width;
        const mask = onlyMask(possible[cur]);
        var nxt: ?usize = null;
        var saw_prev = false;
        for (0..4) |dir| {
            const bit: u4 = @as(u4, 1) << @as(u2, @intCast(dir));
            if ((mask & bit) == 0) continue;
            const nb = neighbor(height, width, cur_row, cur_col, dir) orelse return error.Loop;
            const nb_index = nb.row * width + nb.col;
            if (nb_index == prev) {
                saw_prev = true;
            } else {
                nxt = nb_index;
            }
        }
        if (!saw_prev) return error.Loop;
        prev = cur;
        cur = nxt orelse return error.Loop;
    }
    if (count != trace_count) return error.Loop;
}

fn firstLink(possible: []const u8, height: usize, width: usize, row: usize, col: usize) ?usize {
    const mask = onlyMask(possible[row * width + col]);
    for (0..4) |dir| {
        const bit: u4 = @as(u4, 1) << @as(u2, @intCast(dir));
        if ((mask & bit) == 0) continue;
        const nb = neighbor(height, width, row, col, dir) orelse return null;
        return nb.row * width + nb.col;
    }
    return null;
}

fn onlyMask(bits: u8) u4 {
    for (shapes, 0..) |shape, index| {
        if ((bits & shapeBit(index)) != 0) return shape.mask;
    }
    unreachable;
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
