const std = @import("std");

const Pos = struct { x: i64, y: i64 };

const Clause = union(enum) {
    at: struct { name: usize, pos: Pos },
    from: struct { name: usize, base: usize, dx: i64, dy: i64 },
    between: struct { name: usize, left: usize, right: usize },
};

const Sparse = struct {
    cols: [3]usize = .{ 0, 0, 0 },
    coeffs: [3]i64 = .{ 0, 0, 0 },
    n: u8 = 0,
    rhs: i64 = 0,
};

const primes = [_]i64{ 1_000_000_007, 1_000_000_009 };

const Names = struct {
    ids: std.StringHashMap(usize),
    labels: std.ArrayList([]const u8),

    fn init(allocator: std.mem.Allocator) Names {
        return .{
            .ids = std.StringHashMap(usize).init(allocator),
            .labels = .empty,
        };
    }

    fn deinit(self: *Names) void {
        self.ids.deinit();
    }

    fn intern(self: *Names, allocator: std.mem.Allocator, name: []const u8) !usize {
        if (!isName(name)) return error.BadName;
        const entry = try self.ids.getOrPut(name);
        if (entry.found_existing) return entry.value_ptr.*;
        const id = self.labels.items.len;
        entry.value_ptr.* = id;
        try self.labels.append(allocator, name);
        return id;
    }
};

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();

    var buffer: [4096]u8 = undefined;
    var reader = std.Io.File.stdin().readerStreaming(init.io, &buffer);
    const input = try reader.interface.allocRemaining(allocator, .unlimited);

    var names = Names.init(allocator);
    defer names.deinit();
    const clauses = try parse(allocator, &names, input);
    const known = try settle(allocator, names.labels.items.len, clauses);

    const shovel_id = names.ids.get("SHOVEL") orelse return error.NoShovel;
    const x_id = names.ids.get("X") orelse return error.NoX;
    const shovel = known[shovel_id] orelse return error.Unsolved;
    const buried = known[x_id] orelse return error.Unsolved;

    const line = try std.fmt.allocPrint(allocator, "{d},{d}\n{d},{d}\n", .{
        shovel.x, shovel.y, buried.x, buried.y,
    });
    try std.Io.File.stdout().writeStreamingAll(init.io, line);
}

fn settle(allocator: std.mem.Allocator, count: usize, clauses: []const Clause) ![]?Pos {
    const known = try allocator.alloc(?Pos, count);
    @memset(known, null);
    try propagate(known, clauses);
    try pinIntegers(allocator, known, clauses);
    try propagate(known, clauses);
    return known;
}

fn propagate(known: []?Pos, clauses: []const Clause) !void {
    for (clauses) |clause| {
        switch (clause) {
            .at => |spot| _ = try learn(known, spot.name, spot.pos),
            else => {},
        }
    }
    while (true) {
        var changed = false;
        for (clauses) |clause| {
            switch (clause) {
                .at => {},
                .from => |step| {
                    if (try applyFrom(known, step.name, step.base, step.dx, step.dy)) changed = true;
                },
                .between => |mid| {
                    if (try applyBetween(known, mid.name, mid.left, mid.right)) changed = true;
                },
            }
        }
        if (!changed) break;
    }
}

fn pinIntegers(allocator: std.mem.Allocator, known: []?Pos, clauses: []const Clause) !void {
    const col_of = try allocator.alloc(i32, known.len);
    @memset(col_of, -1);
    var ids: std.ArrayList(usize) = .empty;

    for (clauses) |clause| {
        var parts: [3]usize = undefined;
        const part_count = involved(clause, &parts);
        var pending = false;
        for (parts[0..part_count]) |id| {
            if (known[id] == null) pending = true;
        }
        if (!pending) continue;
        for (parts[0..part_count]) |id| {
            if (known[id] != null or col_of[id] >= 0) continue;
            col_of[id] = @intCast(ids.items.len);
            try ids.append(allocator, id);
        }
    }
    if (ids.items.len == 0) return;

    var axes: [2][]Sparse = undefined;
    for (0..2) |axis| {
        axes[axis] = try equations(allocator, clauses, known, col_of, @intCast(axis));
    }

    var xs: [2][]?i64 = undefined;
    var ys: [2][]?i64 = undefined;
    for (primes, 0..) |prime, round| {
        xs[round] = try uniqueResidues(allocator, axes[0], ids.items.len, prime);
        ys[round] = try uniqueResidues(allocator, axes[1], ids.items.len, prime);
    }

    for (ids.items, 0..) |id, col| {
        const x = agree(xs[0][col], xs[1][col]) orelse continue;
        const y = agree(ys[0][col], ys[1][col]) orelse continue;
        _ = try learn(known, id, .{ .x = x, .y = y });
    }
}

fn agree(a: ?i64, b: ?i64) ?i64 {
    if (a == null or b == null or a.? != b.?) return null;
    return a;
}

fn equations(
    allocator: std.mem.Allocator,
    clauses: []const Clause,
    known: []const ?Pos,
    col_of: []const i32,
    axis: u8,
) ![]Sparse {
    var rows: std.ArrayList(Sparse) = .empty;
    for (clauses) |clause| {
        var eq = Sparse{};
        switch (clause) {
            .at => |spot| {
                eq.rhs = if (axis == 0) spot.pos.x else spot.pos.y;
                contribute(&eq, known, col_of, spot.name, 1, axis);
            },
            .from => |step| {
                eq.rhs = if (axis == 0) step.dx else step.dy;
                contribute(&eq, known, col_of, step.name, 1, axis);
                contribute(&eq, known, col_of, step.base, -1, axis);
            },
            .between => |mid| {
                contribute(&eq, known, col_of, mid.name, 2, axis);
                contribute(&eq, known, col_of, mid.left, -1, axis);
                contribute(&eq, known, col_of, mid.right, -1, axis);
            },
        }
        compact(&eq);
        if (eq.n == 0) {
            if (eq.rhs != 0) return error.Conflict;
            continue;
        }
        try rows.append(allocator, eq);
    }
    return rows.items;
}

fn contribute(eq: *Sparse, known: []const ?Pos, col_of: []const i32, id: usize, coeff: i64, axis: u8) void {
    if (col_of[id] >= 0) {
        const col: usize = @intCast(col_of[id]);
        for (0..eq.n) |i| {
            if (eq.cols[i] != col) continue;
            eq.coeffs[i] += coeff;
            return;
        }
        eq.cols[eq.n] = col;
        eq.coeffs[eq.n] = coeff;
        eq.n += 1;
        return;
    }
    const pos = known[id].?;
    const value = if (axis == 0) pos.x else pos.y;
    eq.rhs -= coeff * value;
}

fn compact(eq: *Sparse) void {
    var n: u8 = 0;
    for (0..eq.n) |i| {
        if (eq.coeffs[i] == 0) continue;
        eq.cols[n] = eq.cols[i];
        eq.coeffs[n] = eq.coeffs[i];
        n += 1;
    }
    eq.n = n;
}

fn uniqueResidues(allocator: std.mem.Allocator, eqs: []const Sparse, n: usize, p: i64) ![]?i64 {
    const values = try allocator.alloc(?i64, n);
    @memset(values, null);
    if (eqs.len == 0 or n == 0) return values;

    const m = eqs.len;
    const cols = n + 1;
    const A = try allocator.alloc(i64, m * cols);
    @memset(A, 0);
    for (eqs, 0..) |eq, row| {
        A[row * cols + n] = modp(eq.rhs, p);
        for (0..eq.n) |t| A[row * cols + eq.cols[t]] = modp(eq.coeffs[t], p);
    }

    const pivot_of = try allocator.alloc(i32, n);
    @memset(pivot_of, -1);
    var h: usize = 0;
    var col: usize = 0;
    while (col < n) : (col += 1) {
        var sel: ?usize = null;
        var r: usize = h;
        while (r < m) : (r += 1) {
            if (A[r * cols + col] != 0) {
                sel = r;
                break;
            }
        }
        const pivot = sel orelse continue;
        if (pivot != h) {
            var j: usize = 0;
            while (j < cols) : (j += 1) {
                const tmp = A[h * cols + j];
                A[h * cols + j] = A[pivot * cols + j];
                A[pivot * cols + j] = tmp;
            }
        }
        const scale = inv(A[h * cols + col], p);
        var j: usize = 0;
        while (j < cols) : (j += 1) A[h * cols + j] = mul(A[h * cols + j], scale, p);
        r = 0;
        while (r < m) : (r += 1) {
            if (r == h) continue;
            const factor = A[r * cols + col];
            if (factor == 0) continue;
            j = 0;
            while (j < cols) : (j += 1) {
                const prod = mul(factor, A[h * cols + j], p);
                A[r * cols + j] = modp(A[r * cols + j] - prod, p);
            }
        }
        pivot_of[col] = @intCast(h);
        h += 1;
    }

    var r: usize = h;
    while (r < m) : (r += 1) {
        if (A[r * cols + n] != 0) return error.Conflict;
    }

    const free = try allocator.alloc(bool, n);
    for (pivot_of, 0..) |pivot, index| free[index] = pivot < 0;

    for (pivot_of, 0..) |pivot, index| {
        if (pivot < 0) continue;
        const row: usize = @intCast(pivot);
        var tied = false;
        for (free, 0..) |is_free, j| {
            if (is_free and A[row * cols + j] != 0) tied = true;
        }
        if (tied) continue;
        var value = A[row * cols + n];
        if (value > @divTrunc(p, 2)) value -= p;
        values[index] = value;
    }
    return values;
}

fn modp(a: i64, p: i64) i64 {
    return @mod(a, p);
}

fn mul(a: i64, b: i64, p: i64) i64 {
    return @intCast(@mod(@as(i128, a) * @as(i128, b), p));
}

fn inv(a: i64, p: i64) i64 {
    var old_r = p;
    var r = modp(a, p);
    var old_s: i64 = 0;
    var s: i64 = 1;
    while (r != 0) {
        const q = @divTrunc(old_r, r);
        const next_r = old_r - q * r;
        old_r = r;
        r = next_r;
        const next_s = old_s - q * s;
        old_s = s;
        s = next_s;
    }
    return modp(old_s, p);
}

fn parse(allocator: std.mem.Allocator, names: *Names, input: []const u8) ![]Clause {
    var clauses: std.ArrayList(Clause) = .empty;
    var lines = std.mem.tokenizeScalar(u8, input, '\n');
    while (lines.next()) |raw| {
        const line = std.mem.trim(u8, raw, &std.ascii.whitespace);
        if (line.len == 0) continue;
        try clauses.append(allocator, try parseClause(allocator, names, line));
    }
    return clauses.items;
}

fn parseClause(allocator: std.mem.Allocator, names: *Names, line: []const u8) !Clause {
    const split = splitAt(line, " is ") orelse return error.BadLine;
    const name = try names.intern(allocator, split.head);
    const rest = split.tail;

    if (std.mem.startsWith(u8, rest, "at ")) {
        const x = try parseSigned(rest[3..]);
        if (x.tail.len == 0 or x.tail[0] != ',') return error.BadLine;
        const y = try parseSigned(x.tail[1..]);
        if (y.tail.len != 0) return error.BadLine;
        return .{ .at = .{ .name = name, .pos = .{ .x = x.value, .y = y.value } } };
    }

    if (std.mem.startsWith(u8, rest, "between ")) {
        const ends = splitAt(rest["between ".len..], " and ") orelse return error.BadLine;
        if (ends.tail.len == 0) return error.BadLine;
        return .{ .between = .{
            .name = name,
            .left = try names.intern(allocator, ends.head),
            .right = try names.intern(allocator, ends.tail),
        } };
    }

    const dx = try parseSigned(rest);
    if (dx.tail.len == 0 or dx.tail[0] != ',') return error.BadLine;
    const dy = try parseSigned(dx.tail[1..]);
    if (!std.mem.startsWith(u8, dy.tail, " from ")) return error.BadLine;
    return .{ .from = .{
        .name = name,
        .base = try names.intern(allocator, dy.tail[" from ".len..]),
        .dx = dx.value,
        .dy = dy.value,
    } };
}

const Split = struct { head: []const u8, tail: []const u8 };

fn splitAt(text: []const u8, marker: []const u8) ?Split {
    var i: usize = 0;
    while (i + marker.len <= text.len) : (i += 1) {
        if (std.mem.eql(u8, text[i..][0..marker.len], marker)) {
            return .{ .head = text[0..i], .tail = text[i + marker.len ..] };
        }
    }
    return null;
}

const Signed = struct { value: i64, tail: []const u8 };

fn parseSigned(text: []const u8) !Signed {
    var i: usize = 0;
    if (i < text.len and (text[i] == '+' or text[i] == '-')) i += 1;
    const digits = i;
    while (i < text.len and text[i] >= '0' and text[i] <= '9') i += 1;
    if (i == digits) return error.BadLine;
    return .{
        .value = try std.fmt.parseInt(i64, text[0..i], 10),
        .tail = text[i..],
    };
}

fn isName(name: []const u8) bool {
    if (name.len == 0) return false;
    for (name) |letter| if (letter < 'A' or letter > 'Z') return false;
    return true;
}

fn involved(clause: Clause, out: *[3]usize) usize {
    switch (clause) {
        .at => |spot| {
            out[0] = spot.name;
            return 1;
        },
        .from => |step| {
            out[0] = step.name;
            out[1] = step.base;
            return 2;
        },
        .between => |mid| {
            out[0] = mid.name;
            out[1] = mid.left;
            out[2] = mid.right;
            return 3;
        },
    }
}

fn learn(known: []?Pos, id: usize, pos: Pos) !bool {
    if (known[id]) |have| {
        if (have.x != pos.x or have.y != pos.y) return error.Conflict;
        return false;
    }
    known[id] = pos;
    return true;
}

fn applyFrom(known: []?Pos, name: usize, base: usize, dx: i64, dy: i64) !bool {
    var changed = false;
    if (known[base]) |origin| {
        if (try learn(known, name, .{ .x = origin.x + dx, .y = origin.y + dy })) changed = true;
    }
    if (known[name]) |spot| {
        if (try learn(known, base, .{ .x = spot.x - dx, .y = spot.y - dy })) changed = true;
    }
    return changed;
}

fn applyBetween(known: []?Pos, name: usize, left: usize, right: usize) !bool {
    var changed = false;
    if (known[left] != null and known[right] != null) {
        const a = known[left].?;
        const b = known[right].?;
        if (half(a.x, b.x)) |x| {
            if (half(a.y, b.y)) |y| {
                if (try learn(known, name, .{ .x = x, .y = y })) changed = true;
            } else if (known[name] != null) return error.Conflict;
        } else if (known[name] != null) return error.Conflict;
    }
    if (known[name] != null and known[left] != null) {
        const mid = known[name].?;
        const a = known[left].?;
        if (try learn(known, right, .{ .x = 2 * mid.x - a.x, .y = 2 * mid.y - a.y })) changed = true;
    }
    if (known[name] != null and known[right] != null) {
        const mid = known[name].?;
        const b = known[right].?;
        if (try learn(known, left, .{ .x = 2 * mid.x - b.x, .y = 2 * mid.y - b.y })) changed = true;
    }
    return changed;
}

fn half(a: i64, b: i64) ?i64 {
    const sum = a + b;
    if (@mod(sum, 2) != 0) return null;
    return @divExact(sum, 2);
}
