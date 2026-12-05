const std = @import("std");

const color_count = 6;

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();

    var buffer: [4096]u8 = undefined;
    var reader = std.Io.File.stdin().readerStreaming(init.io, &buffer);
    const input = try reader.interface.allocRemaining(allocator, .unlimited);

    const separate = try totalInstructions(allocator, input);
    const giant = try withoutWhitespace(allocator, input);
    const joined = try minInstructions(allocator, giant);
    const line = try std.fmt.allocPrint(allocator, "{d}\n{d}\n", .{ separate, joined });
    try std.Io.File.stdout().writeStreamingAll(init.io, line);
}

fn totalInstructions(allocator: std.mem.Allocator, input: []const u8) !u64 {
    var total: u64 = 0;
    var lines = std.mem.tokenizeScalar(u8, input, '\n');
    while (lines.next()) |raw| {
        const barcode = std.mem.trim(u8, raw, &std.ascii.whitespace);
        if (barcode.len == 0) continue;
        total += try minInstructions(allocator, barcode);
    }
    return total;
}

fn withoutWhitespace(allocator: std.mem.Allocator, input: []const u8) ![]u8 {
    var barcode: std.ArrayList(u8) = .empty;
    for (input) |cell| {
        if (!std.ascii.isWhitespace(cell)) try barcode.append(allocator, cell);
    }
    return barcode.items;
}

fn minInstructions(allocator: std.mem.Allocator, barcode: []const u8) !u64 {
    const n = barcode.len;
    if (n == 0) return 0;

    var positions = [color_count]std.ArrayList(usize){
        .empty, .empty, .empty, .empty, .empty, .empty,
    };
    for (barcode, 0..) |cell, i| {
        if (cell == '?') continue;
        try positions[colorIndex(cell)].append(allocator, i);
    }

    // A distance between two different known colors forbids every period that
    // divides it: those positions would share one instruction slot.
    const forbidden = try allocator.alloc(bool, n);
    @memset(forbidden, false);
    for (0..color_count) |a| {
        for (a + 1..color_count) |b| {
            for (positions[a].items) |i| {
                for (positions[b].items) |j| {
                    forbidden[if (i > j) i - j else j - i] = true;
                }
            }
        }
    }

    var period: usize = 1;
    while (period < n) : (period += 1) {
        var multiple = period;
        while (multiple < n) : (multiple += period) {
            if (forbidden[multiple]) break;
        } else return period;
    }
    return n;
}

fn colorIndex(cell: u8) usize {
    return switch (cell) {
        'r' => 0,
        'o' => 1,
        'y' => 2,
        'g' => 3,
        'b' => 4,
        'v' => 5,
        else => unreachable,
    };
}
