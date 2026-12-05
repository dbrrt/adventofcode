---
to: solution.zig
---
const std = @import("std");

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var reader = std.Io.File.stdin().readerStreaming(init.io, &buffer);
    const input = try reader.interface.allocRemaining(init.arena.allocator(), .unlimited);
    const line = try std.fmt.allocPrint(init.arena.allocator(), "{d}\n", .{input.len});
    try std.Io.File.stdout().writeStreamingAll(init.io, line);
}
