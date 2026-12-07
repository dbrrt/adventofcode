const std = @import("std");

const Graph = std.AutoHashMap(u32, std.ArrayList(u32));
const Distances = std.AutoHashMap(u32, [4]u32);

const unset = std.math.maxInt(u32);

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();

    var buffer: [4096]u8 = undefined;
    var reader = std.Io.File.stdin().readerStreaming(init.io, &buffer);
    const input = try reader.interface.allocRemaining(allocator, .unlimited);

    var graph = Graph.init(allocator);
    defer graph.deinit();
    try parse(allocator, &graph, input);

    const middle = try middleLight(allocator, &graph);
    var grid = try layOut(allocator, &graph);
    defer grid.deinit();
    if (try centerLight(&grid) != middle) return error.Inconsistent;

    const spot = try orient(&grid, 2026);
    const line = try std.fmt.allocPrint(allocator, "{d}\n{d},{d}\n", .{ middle, spot.x, spot.y });
    try std.Io.File.stdout().writeStreamingAll(init.io, line);
}

fn parse(allocator: std.mem.Allocator, graph: *Graph, input: []const u8) !void {
    var lines = std.mem.tokenizeScalar(u8, input, '\n');
    while (lines.next()) |raw| {
        const line = std.mem.trim(u8, raw, &std.ascii.whitespace);
        if (line.len == 0) continue;
        const dash = std.mem.indexOfScalar(u8, line, '-') orelse return error.BadLine;
        const id = try std.fmt.parseInt(u32, line[0..dash], 10);
        var neighbors = std.mem.tokenizeScalar(u8, line[dash + 1 ..], ',');
        while (neighbors.next()) |neighbor| {
            const other = try std.fmt.parseInt(u32, neighbor, 10);
            try addUndirected(allocator, graph, id, other);
        }
        // A light listed with no neighbors is still part of the grid.
        const entry = try graph.getOrPut(id);
        if (!entry.found_existing) entry.value_ptr.* = .empty;
    }
}

fn addUndirected(allocator: std.mem.Allocator, graph: *Graph, a: u32, b: u32) !void {
    try addNeighbor(allocator, graph, a, b);
    try addNeighbor(allocator, graph, b, a);
}

fn addNeighbor(allocator: std.mem.Allocator, graph: *Graph, from: u32, to: u32) !void {
    const entry = try graph.getOrPut(from);
    if (!entry.found_existing) entry.value_ptr.* = .empty;
    for (entry.value_ptr.items) |neighbor| {
        if (neighbor == to) return;
    }
    try entry.value_ptr.append(allocator, to);
}

fn middleLight(allocator: std.mem.Allocator, graph: *const Graph) !u32 {
    var nodes: std.ArrayList(u32) = .empty;
    var corners: std.ArrayList(u32) = .empty;
    var distances = Distances.init(allocator);
    defer distances.deinit();

    const blank = [4]u32{ unset, unset, unset, unset };
    var lights = graph.iterator();
    while (lights.next()) |entry| {
        const id = entry.key_ptr.*;
        try nodes.append(allocator, id);
        if (entry.value_ptr.items.len == 2) try corners.append(allocator, id);
        try distances.put(id, blank);
    }
    if (corners.items.len != 4) return error.NotASquare;

    for (corners.items, 0..) |corner, index| {
        try distancesFromCorner(allocator, graph, &distances, corner, index);
    }

    var middle: u32 = undefined;
    var best: u32 = unset;
    var ties: usize = 0;
    for (nodes.items) |id| {
        const hop = distances.get(id) orelse return error.Disconnected;
        for (hop) |hop_distance| {
            if (hop_distance == unset) return error.Disconnected;
        }
        const eccentricity = @max(hop[0], hop[1], hop[2], hop[3]);
        if (eccentricity < best) {
            best = eccentricity;
            middle = id;
            ties = 1;
        } else if (eccentricity == best) {
            ties += 1;
        }
    }
    if (ties != 1) return error.AmbiguousCenter;
    return middle;
}

fn distancesFromCorner(
    allocator: std.mem.Allocator,
    graph: *const Graph,
    distances: *Distances,
    start: u32,
    corner: usize,
) !void {
    var queue: std.ArrayList(u32) = .empty;
    try queue.append(allocator, start);
    distances.getPtr(start).?[corner] = 0;

    var head: usize = 0;
    while (head < queue.items.len) {
        const node = queue.items[head];
        head += 1;
        const base = distances.get(node).?[corner];
        const neighbors = graph.get(node) orelse return error.MissingNode;
        for (neighbors.items) |neighbor| {
            const slot = distances.getPtr(neighbor) orelse return error.MissingNode;
            if (slot[corner] != unset) continue;
            slot[corner] = base + 1;
            try queue.append(allocator, neighbor);
        }
    }
}

const Pos = struct { x: i32, y: i32 };
const Dir = struct { x: i32, y: i32 };

const Grid = struct {
    positions: std.AutoHashMap(u32, Pos),
    cells: std.AutoHashMap(Pos, u32),

    fn deinit(self: *Grid) void {
        self.positions.deinit();
        self.cells.deinit();
    }
};

const Bounds = struct {
    min_x: i32,
    max_x: i32,
    min_y: i32,
    max_y: i32,

    fn include(self: *Bounds, p: Pos) void {
        self.min_x = @min(self.min_x, p.x);
        self.max_x = @max(self.max_x, p.x);
        self.min_y = @min(self.min_y, p.y);
        self.max_y = @max(self.max_y, p.y);
    }

    fn contains(self: Bounds, p: Pos) bool {
        return p.x >= self.min_x and p.x <= self.max_x and p.y >= self.min_y and p.y <= self.max_y;
    }
};

const Anchor = struct { id: u32, at: Pos };

// These three lights fix the rotation, reflection, and translation.
const anchors = [_]Anchor{
    .{ .id = 1, .at = .{ .x = 47, .y = 30 } },
    .{ .id = 2, .at = .{ .x = 29, .y = 59 } },
    .{ .id = 3, .at = .{ .x = 56, .y = 35 } },
};

const directions = [_]Dir{
    .{ .x = 1, .y = 0 },
    .{ .x = -1, .y = 0 },
    .{ .x = 0, .y = 1 },
    .{ .x = 0, .y = -1 },
};

fn layOut(allocator: std.mem.Allocator, graph: *const Graph) !Grid {
    var grid = Grid{
        .positions = std.AutoHashMap(u32, Pos).init(allocator),
        .cells = std.AutoHashMap(Pos, u32).init(allocator),
    };
    errdefer grid.deinit();

    const total: usize = graph.count();
    const start = try smallestCorner(graph);
    try walkPerimeter(graph, &grid, start, total);
    const bounds = try boundsOf(&grid);
    try fillInterior(allocator, graph, &grid, bounds, total);
    try validateLayout(graph, &grid);
    return grid;
}

fn smallestCorner(graph: *const Graph) !u32 {
    var best: ?u32 = null;
    var lights = graph.iterator();
    while (lights.next()) |entry| {
        if (entry.value_ptr.items.len != 2) continue;
        const id = entry.key_ptr.*;
        if (best == null or id < best.?) best = id;
    }
    return best orelse error.NotASquare;
}

fn walkPerimeter(graph: *const Graph, grid: *Grid, start: u32, total: usize) !void {
    var prev: ?u32 = null;
    var current = start;
    var dir = Dir{ .x = 1, .y = 0 };
    var x: i32 = 0;
    var y: i32 = 0;
    var closed = false;
    var steps: usize = 0;
    while (steps < total + 5) : (steps += 1) {
        try putLight(grid, current, .{ .x = x, .y = y });
        const nxt = try nextBorder(graph, current, prev);
        if (try degree(graph, current) == 2 and prev != null) dir = turnLeft(dir);
        if (nxt == start) {
            closed = true;
            break;
        }
        x += dir.x;
        y += dir.y;
        prev = current;
        current = nxt;
    }
    if (!closed) return error.OpenPerimeter;
}

fn nextBorder(graph: *const Graph, current: u32, prev: ?u32) !u32 {
    const neighbors = graph.get(current) orelse return error.MissingNode;
    if (prev == null) {
        if (neighbors.items.len == 0) return error.BadBorder;
        var best = neighbors.items[0];
        for (neighbors.items[1..]) |neighbor| best = @min(best, neighbor);
        return best;
    }
    var only: ?u32 = null;
    var count: usize = 0;
    var border: ?u32 = null;
    var border_count: usize = 0;
    for (neighbors.items) |neighbor| {
        if (neighbor == prev.?) continue;
        count += 1;
        only = neighbor;
        if (try degree(graph, neighbor) < 4) {
            border = neighbor;
            border_count += 1;
        }
    }
    if (count == 1) return only.?;
    if (border_count == 1) return border.?;
    return error.BadBorder;
}

fn degree(graph: *const Graph, id: u32) !usize {
    const neighbors = graph.get(id) orelse return error.MissingNode;
    return neighbors.items.len;
}

fn turnLeft(dir: Dir) Dir {
    return .{ .x = -dir.y, .y = dir.x };
}

fn fillInterior(
    allocator: std.mem.Allocator,
    graph: *const Graph,
    grid: *Grid,
    bounds: Bounds,
    total: usize,
) !void {
    var guard: usize = 0;
    while (@as(usize, grid.positions.count()) < total) {
        guard += 1;
        if (guard > total) return error.Stuck;

        var placed: std.ArrayList(u32) = .empty;
        var lights = grid.positions.iterator();
        while (lights.next()) |entry| try placed.append(allocator, entry.key_ptr.*);

        var progress = false;
        for (placed.items) |id| {
            const here = grid.positions.get(id) orelse return error.MissingNode;
            var unplaced: [4]u32 = undefined;
            var unplaced_count: usize = 0;
            var occupied: [4]Dir = undefined;
            var occupied_count: usize = 0;
            const neighbors = graph.get(id) orelse return error.MissingNode;
            if (neighbors.items.len > 4) return error.BadLayout;
            for (neighbors.items) |neighbor| {
                if (grid.positions.get(neighbor)) |at| {
                    occupied[occupied_count] = .{ .x = at.x - here.x, .y = at.y - here.y };
                    occupied_count += 1;
                } else {
                    unplaced[unplaced_count] = neighbor;
                    unplaced_count += 1;
                }
            }
            if (unplaced_count != 1) continue;

            var empty: [4]Dir = undefined;
            var empty_count: usize = 0;
            for (directions) |dir| {
                if (containsDir(occupied[0..occupied_count], dir)) continue;
                const nxt = Pos{ .x = here.x + dir.x, .y = here.y + dir.y };
                if (grid.cells.contains(nxt)) continue;
                if (!bounds.contains(nxt)) continue;
                empty[empty_count] = dir;
                empty_count += 1;
            }
            if (empty_count != 1) continue;

            const nxt = Pos{ .x = here.x + empty[0].x, .y = here.y + empty[0].y };
            try putLight(grid, unplaced[0], nxt);
            progress = true;
        }
        if (!progress) return error.Stuck;
    }
}

fn containsDir(dirs: []const Dir, dir: Dir) bool {
    for (dirs) |candidate| {
        if (candidate.x == dir.x and candidate.y == dir.y) return true;
    }
    return false;
}

fn putLight(grid: *Grid, id: u32, at: Pos) !void {
    if (grid.positions.contains(id) or grid.cells.contains(at)) return error.BadLayout;
    try grid.positions.put(id, at);
    try grid.cells.put(at, id);
}

fn boundsOf(grid: *const Grid) !Bounds {
    var lights = grid.positions.iterator();
    const first = lights.next() orelse return error.Empty;
    var bounds = Bounds{
        .min_x = first.value_ptr.x,
        .max_x = first.value_ptr.x,
        .min_y = first.value_ptr.y,
        .max_y = first.value_ptr.y,
    };
    while (lights.next()) |entry| bounds.include(entry.value_ptr.*);
    return bounds;
}

fn centerLight(grid: *const Grid) !u32 {
    const bounds = try boundsOf(grid);
    if (@mod(bounds.max_x - bounds.min_x, 2) != 0 or @mod(bounds.max_y - bounds.min_y, 2) != 0) {
        return error.NotASquare;
    }
    const mid = Pos{
        .x = bounds.min_x + @divExact(bounds.max_x - bounds.min_x, 2),
        .y = bounds.min_y + @divExact(bounds.max_y - bounds.min_y, 2),
    };
    return grid.cells.get(mid) orelse error.BadLayout;
}

fn validateLayout(graph: *const Graph, grid: *const Grid) !void {
    var lights = grid.positions.iterator();
    while (lights.next()) |entry| {
        const here = entry.value_ptr.*;
        const neighbors = graph.get(entry.key_ptr.*) orelse return error.MissingNode;
        for (neighbors.items) |neighbor| {
            const there = grid.positions.get(neighbor) orelse return error.BadLayout;
            if (distance(here, there) != 1) return error.BadLayout;
        }
    }
}

fn distance(a: Pos, b: Pos) i32 {
    return absDiff(a.x, b.x) + absDiff(a.y, b.y);
}

fn absDiff(a: i32, b: i32) i32 {
    return if (a >= b) a - b else b - a;
}

fn orient(grid: *const Grid, id: u32) !Pos {
    const local = grid.positions.get(id) orelse return error.MissingNode;
    var found: ?Pos = null;
    var kind: usize = 0;
    while (kind < 8) : (kind += 1) {
        const orient_id: u3 = @intCast(kind);
        const origin = try placedAnchor(grid, orient_id, anchors[0]);
        const shift = Pos{
            .x = anchors[0].at.x - origin.x,
            .y = anchors[0].at.y - origin.y,
        };
        var aligned = true;
        for (anchors[1..]) |anchor| {
            const placed = try placedAnchor(grid, orient_id, anchor);
            if (placed.x + shift.x != anchor.at.x or placed.y + shift.y != anchor.at.y) {
                aligned = false;
                break;
            }
        }
        if (!aligned) continue;
        if (found != null) return error.AmbiguousOrientation;
        const turned = turn(orient_id, local);
        found = .{ .x = turned.x + shift.x, .y = turned.y + shift.y };
    }
    return found orelse error.NoOrientation;
}

fn placedAnchor(grid: *const Grid, kind: u3, anchor: Anchor) !Pos {
    const local = grid.positions.get(anchor.id) orelse return error.MissingNode;
    return turn(kind, local);
}

fn turn(kind: u3, p: Pos) Pos {
    return switch (kind) {
        0 => .{ .x = p.x, .y = p.y },
        1 => .{ .x = -p.y, .y = p.x },
        2 => .{ .x = -p.x, .y = -p.y },
        3 => .{ .x = p.y, .y = -p.x },
        4 => .{ .x = -p.x, .y = p.y },
        5 => .{ .x = p.x, .y = -p.y },
        6 => .{ .x = p.y, .y = p.x },
        7 => .{ .x = -p.y, .y = -p.x },
    };
}
