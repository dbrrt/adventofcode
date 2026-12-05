const std = @import("std");

const Io = std.Io;

pub fn main(init: std.process.Init) !u8 {
    const io = init.io;
    const arena = init.arena.allocator();

    var args = try std.process.Args.Iterator.initAllocator(init.minimal.args, arena);
    defer args.deinit();
    _ = args.skip();

    const arg = args.next() orelse return usage(io);
    if (args.next() != null) return usage(io);

    if (std.mem.eql(u8, arg, "--all")) return runAll(io, arena, false);
    if (std.mem.eql(u8, arg, "--check")) return runAll(io, arena, true);

    switch (padDay(arg)) {
        .usage => return usage(io),
        .range => {
            const message = try std.fmt.allocPrint(arena, "day must be 1-25, got {s}\n", .{arg});
            try writeErr(io, message);
            return 1;
        },
        .day => |day| return runDay(io, arena, &day, false, false),
    }
}

fn usage(io: Io) !u8 {
    try writeErr(io, "usage: moon run <year>:solve -- <day>\n       moon run <year>:all\n");
    return 1;
}

const DaySpec = union(enum) {
    day: [2]u8,
    usage,
    range,
};

fn padDay(spec: []const u8) DaySpec {
    const raw = std.mem.trim(u8, spec, &std.ascii.whitespace);
    const digits = if (raw.len > 0 and (raw[0] == 'd' or raw[0] == 'D')) raw[1..] else raw;
    if (digits.len == 0 or digits.len > 2) return .usage;
    for (digits) |c| if (c < '0' or c > '9') return .usage;
    const n = std.fmt.parseInt(u8, digits, 10) catch return .usage;
    if (n < 1 or n > 25) return .range;
    var out: [2]u8 = undefined;
    _ = std.fmt.bufPrint(&out, "{d:0>2}", .{n}) catch return .usage;
    return .{ .day = out };
}

fn runAll(io: Io, arena: std.mem.Allocator, check: bool) !u8 {
    const days = try solvedDays(io, arena);
    if (days.len == 0) {
        if (check) return 0;
        try writeErr(io, "no days with solution.zig\n");
        return 1;
    }
    var code: u8 = 0;
    for (days) |day| {
        const status = try runDay(io, arena, day, !check, check);
        if (status != 0) code = status;
    }
    return code;
}

fn runDay(io: Io, arena: std.mem.Allocator, day: []const u8, label: bool, check: bool) !u8 {
    const solution = try std.fmt.allocPrint(arena, "d{s}/solution.zig", .{day});
    const cwd = Io.Dir.cwd();
    cwd.access(io, solution, .{ .read = true }) catch |err| switch (err) {
        error.FileNotFound => {
            const message = try std.fmt.allocPrint(arena, "missing d{s}/solution.zig\n", .{day});
            try writeErr(io, message);
            return 1;
        },
        else => return err,
    };

    if (label) {
        const line = try std.fmt.allocPrint(arena, "# d{s}\n", .{day});
        try Io.File.stdout().writeStreamingAll(io, line);
    }

    if (check) {
        return spawn(io, &.{ "zig", "build-exe", "-fno-emit-bin", solution }, null);
    }

    const input = try inputPath(io, arena, day) orelse {
        const message = try std.fmt.allocPrint(arena, "missing d{s}/input.txt\n", .{day});
        try writeErr(io, message);
        return 1;
    };
    const file = try cwd.openFile(io, input, .{});
    defer file.close(io);
    return spawn(io, &.{ "zig", "run", solution }, file);
}

fn inputPath(io: Io, arena: std.mem.Allocator, day: []const u8) !?[]const u8 {
    const cwd = Io.Dir.cwd();
    const preferred = try std.fmt.allocPrint(arena, "d{s}/input.txt", .{day});
    cwd.access(io, preferred, .{ .read = true }) catch |err| switch (err) {
        error.FileNotFound => {
            const legacy = try std.fmt.allocPrint(arena, "d{s}/index.txt", .{day});
            cwd.access(io, legacy, .{ .read = true }) catch |legacy_err| switch (legacy_err) {
                error.FileNotFound => return null,
                else => return legacy_err,
            };
            return legacy;
        },
        else => return err,
    };
    return preferred;
}

fn solvedDays(io: Io, arena: std.mem.Allocator) ![]const []const u8 {
    var dir = try Io.Dir.cwd().openDir(io, ".", .{ .iterate = true });
    defer dir.close(io);

    var days: std.ArrayList([]const u8) = .empty;
    var it = dir.iterate();
    while (try it.next(io)) |entry| {
        if (entry.kind != .directory or entry.name.len != 3 or entry.name[0] != 'd') continue;
        if (!std.ascii.isDigit(entry.name[1]) or !std.ascii.isDigit(entry.name[2])) continue;
        const solution = try std.fmt.allocPrint(arena, "{s}/solution.zig", .{entry.name});
        dir.access(io, solution, .{ .read = true }) catch |err| switch (err) {
            error.FileNotFound => continue,
            else => return err,
        };
        try days.append(arena, try arena.dupe(u8, entry.name[1..]));
    }

    std.mem.sort([]const u8, days.items, {}, struct {
        fn less(_: void, a: []const u8, b: []const u8) bool {
            return std.mem.order(u8, a, b) == .lt;
        }
    }.less);
    return days.items;
}

fn spawn(io: Io, argv: []const []const u8, stdin: ?Io.File) !u8 {
    var child = try std.process.spawn(io, .{
        .argv = argv,
        .expand_arg0 = .expand,
        .stdin = if (stdin) |file| .{ .file = file } else .ignore,
        .stdout = .inherit,
        .stderr = .inherit,
    });
    const term = try child.wait(io);
    return switch (term) {
        .exited => |code| code,
        else => 1,
    };
}

fn writeErr(io: Io, message: []const u8) !void {
    try Io.File.stderr().writeStreamingAll(io, message);
}
