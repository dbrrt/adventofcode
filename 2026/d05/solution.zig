const std = @import("std");

const Button = union(enum) {
    append: []const u8,
    mul: u64,
    div: u64,
    replace: struct { from: []const u8, to: []const u8 },
    oct,
    bksp,
};

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();

    var buffer: [4096]u8 = undefined;
    var reader = std.Io.File.stdin().readerStreaming(init.io, &buffer);
    const input = try reader.interface.allocRemaining(allocator, .unlimited);

    const buttons = try parseButtons(allocator, input);
    const limited = try reachableSum(allocator, buttons, 3, null);
    const capped = try reachableSum(allocator, buttons, null, 9999);
    const line = try std.fmt.allocPrint(allocator, "{d}\n{d}\n", .{ limited, capped });
    try std.Io.File.stdout().writeStreamingAll(init.io, line);
}

fn parseButtons(allocator: std.mem.Allocator, input: []const u8) ![]Button {
    var buttons: std.ArrayList(Button) = .empty;
    var i: usize = 0;
    while (i < input.len) {
        while (i < input.len and std.ascii.isWhitespace(input[i])) i += 1;
        if (i >= input.len) break;
        if (input[i] != '[') return error.BadButton;
        i += 1;
        const start = i;
        while (i < input.len and input[i] != ']') i += 1;
        if (i >= input.len) return error.BadButton;
        try buttons.append(allocator, try parseButton(input[start..i]));
        i += 1;
    }
    return buttons.items;
}

fn parseButton(body: []const u8) !Button {
    if (std.mem.eql(u8, body, "oct")) return .oct;
    if (std.mem.eql(u8, body, "bksp")) return .bksp;
    if (body.len > 1 and body[0] == '*') {
        return .{ .mul = try std.fmt.parseInt(u64, body[1..], 10) };
    }
    if (body.len > 1 and body[0] == '/') {
        const divisor = try std.fmt.parseInt(u64, body[1..], 10);
        if (divisor == 0) return error.DivByZero;
        return .{ .div = divisor };
    }
    if (std.mem.indexOf(u8, body, "->")) |arrow| {
        const from = body[0..arrow];
        const to = body[arrow + 2 ..];
        if (from.len == 0 or to.len == 0) return error.BadButton;
        return .{ .replace = .{ .from = from, .to = to } };
    }
    if (body.len == 0) return error.BadButton;
    for (body) |digit| {
        if (digit < '0' or digit > '9') return error.BadButton;
    }
    return .{ .append = body };
}

fn reachableSum(allocator: std.mem.Allocator, buttons: []const Button, presses: ?usize, max_value: ?u64) !u64 {
    var seen = std.AutoHashMap(u64, void).init(allocator);
    defer seen.deinit();

    var layer: std.ArrayList(u64) = .empty;
    try layer.append(allocator, 0);
    try seen.put(0, {});

    var depth: usize = 0;
    while (layer.items.len > 0) {
        if (presses) |limit| if (depth == limit) break;
        var next: std.ArrayList(u64) = .empty;
        for (layer.items) |value| {
            for (buttons) |button| {
                const produced = try apply(button, value);
                if (max_value) |max| if (produced > max) continue;
                const entry = try seen.getOrPut(produced);
                if (!entry.found_existing) try next.append(allocator, produced);
            }
        }
        layer = next;
        depth += 1;
    }

    var sum: u64 = 0;
    var keys = seen.keyIterator();
    while (keys.next()) |key| sum += key.*;
    return sum;
}

fn apply(button: Button, value: u64) !u64 {
    return switch (button) {
        .append => |digits| appendDigits(value, digits),
        .mul => |factor| std.math.mul(u64, value, factor),
        .div => |divisor| value / divisor,
        .replace => |rule| replaceDigits(value, rule.from, rule.to),
        .oct => octalAsDecimal(value),
        .bksp => value / 10,
    };
}

fn appendDigits(value: u64, digits: []const u8) !u64 {
    var result = value;
    for (digits) |digit| {
        result = try std.math.mul(u64, result, 10);
        result = try std.math.add(u64, result, digit - '0');
    }
    return result;
}

fn replaceDigits(value: u64, from: []const u8, to: []const u8) !u64 {
    var text_buf: [32]u8 = undefined;
    const text = try std.fmt.bufPrint(&text_buf, "{d}", .{value});

    var out: [256]u8 = undefined;
    var written: usize = 0;
    var index: usize = 0;
    while (index < text.len) {
        if (std.mem.startsWith(u8, text[index..], from)) {
            if (written + to.len > out.len) return error.Overflow;
            @memcpy(out[written..][0..to.len], to);
            written += to.len;
            index += from.len;
        } else {
            if (written >= out.len) return error.Overflow;
            out[written] = text[index];
            written += 1;
            index += 1;
        }
    }
    if (written == 0) return 0;
    return std.fmt.parseInt(u64, out[0..written], 10);
}

fn octalAsDecimal(value: u64) !u64 {
    if (value == 0) return 0;
    var digits: [64]u8 = undefined;
    var remaining = value;
    var len: usize = 0;
    while (remaining > 0) {
        digits[len] = @intCast(remaining % 8);
        remaining /= 8;
        len += 1;
    }

    var result: u64 = 0;
    var index = len;
    while (index > 0) {
        index -= 1;
        result = try std.math.mul(u64, result, 10);
        result = try std.math.add(u64, result, digits[index]);
    }
    return result;
}
