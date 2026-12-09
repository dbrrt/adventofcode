const std = @import("std");

const part2_shift: u64 = 100_000_000_000_000;

const Puzzle = struct {
    seed: []const u8,
    start: u64,
    length: usize,
};

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();

    var buffer: [4096]u8 = undefined;
    var reader = std.Io.File.stdin().readerStreaming(init.io, &buffer);
    const input = try reader.interface.allocRemaining(allocator, .unlimited);

    const puzzle = try parse(input);
    const first = try password(allocator, puzzle.seed, puzzle.start, puzzle.length);
    const second = try password(allocator, puzzle.seed, puzzle.start + part2_shift, puzzle.length);
    const line = try std.fmt.allocPrint(allocator, "{s}\n{s}\n", .{ first, second });
    try std.Io.File.stdout().writeStreamingAll(init.io, line);
}

fn parse(input: []const u8) !Puzzle {
    var seed: ?[]const u8 = null;
    var start: ?u64 = null;
    var length: ?usize = null;

    var lines = std.mem.tokenizeScalar(u8, input, '\n');
    while (lines.next()) |raw| {
        const line = std.mem.trim(u8, raw, &std.ascii.whitespace);
        if (line.len == 0) continue;
        const colon = std.mem.indexOfScalar(u8, line, ':') orelse return error.BadLine;
        const key = std.mem.trim(u8, line[0..colon], &std.ascii.whitespace);
        const value = std.mem.trim(u8, line[colon + 1 ..], &std.ascii.whitespace);
        if (std.mem.eql(u8, key, "Seed")) {
            seed = value;
        } else if (std.mem.eql(u8, key, "Password start")) {
            start = try std.fmt.parseInt(u64, value, 10);
        } else if (std.mem.eql(u8, key, "Password length")) {
            length = try std.fmt.parseInt(usize, value, 10);
        } else return error.BadLine;
    }

    const puzzle = Puzzle{
        .seed = seed orelse return error.BadInput,
        .start = start orelse return error.BadInput,
        .length = length orelse return error.BadInput,
    };
    if (puzzle.seed.len == 0 or puzzle.start == 0 or puzzle.length == 0) return error.BadInput;
    return puzzle;
}

fn password(allocator: std.mem.Allocator, seed: []const u8, start: u64, length: usize) ![]u8 {
    const out = try allocator.alloc(u8, length);
    for (out, 0..) |*letter, i| {
        letter.* = try charAt(seed, start - 1 + @as(u64, i));
    }
    return out;
}

/// Step n appends the reverse of the n letters starting at index n - 1.
/// A letter past the seed was written by one such step, so follow that copy
/// back until the position lands in the seed.
fn charAt(seed: []const u8, pos: u64) !u8 {
    var p = pos;
    const seed_len: u64 = seed.len;
    var guard: u8 = 0;
    while (p >= seed_len) {
        guard += 1;
        if (guard > 64) return error.DidNotReachSeed;
        const need = p - seed_len + 1;
        const step = coveringSteps(need);
        const prev_len = seed_len + triangular(step - 1);
        const offset = p - prev_len;
        const source = 2 * step - 2 - offset;
        if (source >= p) return error.DidNotShrink;
        p = source;
    }
    return seed[@intCast(p)];
}

fn coveringSteps(count: u64) u64 {
    var lo: u64 = 1;
    var hi: u64 = 1;
    while (triangular(hi) < count) {
        hi *= 2;
    }
    while (lo < hi) {
        const mid = lo + (hi - lo) / 2;
        if (triangular(mid) < count) lo = mid + 1 else hi = mid;
    }
    return lo;
}

fn triangular(k: u64) u64 {
    const n: u128 = k;
    return @intCast(n * (n + 1) / 2);
}
