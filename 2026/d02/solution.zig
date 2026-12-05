const std = @import("std");

const colors = "roygbv";

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();

    var buffer: [4096]u8 = undefined;
    var reader = std.Io.File.stdin().readerStreaming(init.io, &buffer);
    const input = try reader.interface.allocRemaining(allocator, .unlimited);

    const straight = try travel(input);
    const rearranged = try travelFurthest(input);
    const line = try std.fmt.allocPrint(allocator, "{d}\n{d}\n", .{ straight, rearranged });
    try std.Io.File.stdout().writeStreamingAll(init.io, line);
}

fn travel(program: []const u8) !u64 {
    var color: u8 = 0;
    var total: u64 = 0;
    for (program) |byte| {
        if (std.ascii.isWhitespace(byte)) continue;
        const next: u8 = @intCast(std.mem.indexOfScalar(u8, colors, byte) orelse return error.BadColor);
        const cycle: u8 = colors.len;
        const raw: u8 = (next + cycle - color) % cycle;
        const step: u8 = if (raw == 0) cycle else raw;
        total += step;
        color = next;
    }
    return total;
}

fn travelFurthest(program: []const u8) !u64 {
    const cycle: u8 = colors.len;
    var counts = [_]u32{ 0, 0, 0, 0, 0, 0 };
    var steps: u32 = 0;
    for (program) |byte| {
        if (std.ascii.isWhitespace(byte)) continue;
        const next: u8 = @intCast(std.mem.indexOfScalar(u8, colors, byte) orelse return error.BadColor);
        counts[next] += 1;
        steps += 1;
    }

    var color: u8 = 0;
    var total: u64 = 0;
    for (0..steps) |_| {
        const choice = furthestRemaining(color, counts);
        counts[choice] -= 1;
        const raw: u8 = (choice + cycle - color) % cycle;
        total += if (raw == 0) cycle else raw;
        color = choice;
    }
    return total;
}

fn furthestRemaining(color: u8, counts: [colors.len]u32) u8 {
    const cycle: u8 = colors.len;
    var offset: u8 = 0;
    while (offset < cycle) : (offset += 1) {
        const candidate = (color + cycle - offset) % cycle;
        if (counts[candidate] > 0) return candidate;
    }
    unreachable;
}
