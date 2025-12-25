import * as fs from "node:fs";

type Grid = {
  rows: string[];
  width: number;
  height: number;
  startX: number;
  startY: number;
};

function parseGrid(input: string): Grid {
  const rawLines = input.split(/\r?\n/).filter((l) => l.length > 0);
  if (rawLines.length === 0) throw new Error("Empty input");

  const height = rawLines.length;
  const width = rawLines.reduce((m, l) => Math.max(m, l.length), 0);
  const rows = rawLines.map((l) => l.padEnd(width, "."));

  let startX = -1;
  let startY = -1;
  for (let y = 0; y < height; y++) {
    const x = rows[y].indexOf("S");
    if (x !== -1) {
      startX = x;
      startY = y;
      break;
    }
  }
  if (startX === -1) throw new Error("No start 'S' found");

  return { rows, width, height, startX, startY };
}

function countSplits(grid: Grid): bigint {
  const { rows, width, height, startX, startY } = grid;

  // The beam begins at S and moves downward; the first row it occupies is startY + 1.
  if (startY + 1 >= height) return 0n;

  let active = new Set<number>([startX]);
  let splits = 0n;

  for (let y = startY + 1; y < height && active.size > 0; y++) {
    const row = rows[y];

    // Resolve any splitter cascades within this same row (a split emits beams at x-1 and x+1 on the same row).
    for (let iter = 0; ; iter++) {
      const toSplit: number[] = [];
      for (const x of active) {
        if (row[x] === "^") toSplit.push(x);
      }
      if (toSplit.length === 0) break;

      splits += BigInt(toSplit.length);

      for (const x of toSplit) active.delete(x);
      for (const x of toSplit) {
        const left = x - 1;
        const right = x + 1;
        if (left >= 0) active.add(left);
        if (right < width) active.add(right);
      }

      // Defensive guard against malformed inputs that would create an infinite in-row split loop.
      if (iter > width + 5) {
        throw new Error(`Non-terminating split cascade at row ${y}`);
      }
    }

    // Beams continue straight downward; `active` is the set of columns occupied in the next row.
  }

  return splits;
}

function countTimelines(grid: Grid): bigint {
  const { rows, width, height, startX, startY } = grid;

  // If the particle would immediately leave the manifold (no rows below S), it stays on 1 timeline.
  if (startY + 1 >= height) return 1n;

  let exited = 0n;
  let counts = new Map<number, bigint>();
  counts.set(startX, 1n);

  for (let y = startY + 1; y < height && counts.size > 0; y++) {
    const row = rows[y];

    // Resolve splitter cascades on this row. Any timelines that land on a splitter immediately branch.
    for (let iter = 0; ; iter++) {
      let hadSplit = false;
      const next = new Map<number, bigint>();

      for (const [x, c] of counts) {
        if (c === 0n) continue;
        if (row[x] === "^") {
          hadSplit = true;
          const left = x - 1;
          const right = x + 1;
          if (left >= 0) next.set(left, (next.get(left) ?? 0n) + c);
          else exited += c;
          if (right < width) next.set(right, (next.get(right) ?? 0n) + c);
          else exited += c;
        } else {
          next.set(x, (next.get(x) ?? 0n) + c);
        }
      }

      counts = next;
      if (!hadSplit) break;

      // Same guard as part 1; if this triggers, the input likely allows in-row loops (infinite timelines).
      if (iter > width + 5) {
        throw new Error(`Non-terminating split cascade at row ${y}`);
      }
    }

    // Move downward: columns stay the same; we just proceed to next y.
  }

  // Any remaining timelines exit the bottom.
  for (const c of counts.values()) exited += c;
  return exited;
}

const input = fs.readFileSync(0, "utf8");
const grid = parseGrid(input);
const part1 = countSplits(grid);
const part2 = countTimelines(grid);
process.stdout.write(`${part1}\n${part2}\n`);


