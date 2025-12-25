import * as fs from "node:fs";

type Grid = {
  rows: string[];
  width: number;
  height: number;
};

function parseGrid(input: string): Grid {
  const rawLines = input.split(/\r?\n/).filter((l) => l.length > 0);
  if (rawLines.length === 0) throw new Error("Empty input");

  const height = rawLines.length;
  const width = rawLines.reduce((m, l) => Math.max(m, l.length), 0);
  const rows = rawLines.map((l) => l.padEnd(width, "."));

  return { rows, width, height };
}

function buildRollsAndDegrees(grid: Grid): { rolls: Uint8Array; degrees: Uint8Array } {
  const { rows, width, height } = grid;
  const n = width * height;
  const rolls = new Uint8Array(n);
  const degrees = new Uint8Array(n);

  for (let y = 0; y < height; y++) {
    const row = rows[y]!;
    for (let x = 0; x < width; x++) {
      if (row[x] === "@") rolls[y * width + x] = 1;
    }
  }

  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      const idx = y * width + x;
      if (rolls[idx] !== 1) continue;

      let adjacent = 0;
      for (let dy = -1; dy <= 1; dy++) {
        const ny = y + dy;
        if (ny < 0 || ny >= height) continue;
        for (let dx = -1; dx <= 1; dx++) {
          if (dx === 0 && dy === 0) continue;
          const nx = x + dx;
          if (nx < 0 || nx >= width) continue;
          const nidx = ny * width + nx;
          if (rolls[nidx] === 1) adjacent++;
        }
      }
      degrees[idx] = adjacent;
    }
  }

  return { rolls, degrees };
}

function countAccessibleRolls(rolls: Uint8Array, degrees: Uint8Array): number {
  let count = 0;
  for (let i = 0; i < rolls.length; i++) {
    if (rolls[i] === 1 && degrees[i] < 4) count++;
  }
  return count;
}

function countTotalRemovable(grid: Grid): number {
  const { width, height } = grid;
  const { rolls, degrees } = buildRollsAndDegrees(grid);

  const queue: number[] = [];
  for (let i = 0; i < rolls.length; i++) {
    if (rolls[i] === 1 && degrees[i] < 4) queue.push(i);
  }

  let removed = 0;
  while (queue.length > 0) {
    const idx = queue.pop()!;
    if (rolls[idx] !== 1) continue;
    // Degree only decreases, but we may have enqueued duplicates; keep this defensive check.
    if (degrees[idx] >= 4) continue;

    rolls[idx] = 0;
    removed++;

    const x = idx % width;
    const y = (idx / width) | 0;
    for (let dy = -1; dy <= 1; dy++) {
      const ny = y + dy;
      if (ny < 0 || ny >= height) continue;
      for (let dx = -1; dx <= 1; dx++) {
        if (dx === 0 && dy === 0) continue;
        const nx = x + dx;
        if (nx < 0 || nx >= width) continue;
        const nidx = ny * width + nx;
        if (rolls[nidx] !== 1) continue;

        const prev = degrees[nidx]!;
        degrees[nidx] = prev - 1;
        // Only enqueue when we cross from 4 -> 3 (becomes newly accessible).
        if (prev === 4) queue.push(nidx);
      }
    }
  }

  return removed;
}

const input = process.stdin.isTTY
  ? fs.readFileSync(new URL("./input.txt", import.meta.url), "utf8")
  : fs.readFileSync(0, "utf8");
const grid = parseGrid(input);
const { rolls, degrees } = buildRollsAndDegrees(grid);
const part1 = countAccessibleRolls(rolls, degrees);
const part2 = countTotalRemovable(grid);
process.stdout.write(`${part1}\n${part2}\n`);


