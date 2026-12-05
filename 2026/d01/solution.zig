const std = @import("std");

const Tally = struct {
    id: u64,
    n: u64,
};

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();

    var buffer: [4096]u8 = undefined;
    var reader = std.Io.File.stdin().readerStreaming(init.io, &buffer);
    const input = try reader.interface.allocRemaining(allocator, .unlimited);

    var counts = std.AutoHashMap(u64, u64).init(allocator);
    defer counts.deinit();

    var lines = std.mem.tokenizeScalar(u8, input, '\n');
    while (lines.next()) |raw| {
        const line = std.mem.trim(u8, raw, &std.ascii.whitespace);
        if (line.len == 0) continue;
        const id = try std.fmt.parseInt(u64, line, 10);
        const entry = try counts.getOrPut(id);
        if (!entry.found_existing) entry.value_ptr.* = 0;
        entry.value_ptr.* += 1;
    }

    var ranked: std.ArrayList(Tally) = .empty;
    var it = counts.iterator();
    while (it.next()) |entry| {
        try ranked.append(allocator, .{ .id = entry.key_ptr.*, .n = entry.value_ptr.* });
    }
    if (ranked.items.len < 3) return error.NotEnoughIds;

    std.mem.sort(Tally, ranked.items, {}, struct {
        fn less(_: void, a: Tally, b: Tally) bool {
            if (a.n != b.n) return a.n > b.n;
            return a.id > b.id;
        }
    }.less);

    const most = productOf(ranked.items[0..3]);
    const least = productOf(ranked.items[ranked.items.len - 3 ..]);
    const line = try std.fmt.allocPrint(allocator, "{d}\n{d}\n", .{ most, least });
    try std.Io.File.stdout().writeStreamingAll(init.io, line);
}

fn productOf(tallies: []const Tally) u128 {
    var product: u128 = 1;
    for (tallies) |tally| product *= tally.id;
    return product;
}
