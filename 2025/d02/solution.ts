import * as fs from "node:fs";

type Range = [bigint, bigint];

function parseRanges(raw: string): Range[] {
  const ranges: Range[] = [];
  let token = "";

  const flush = (tok: string) => {
    const cleaned = tok.replace(/\s+/g, "");
    if (!cleaned) return;
    const dash = cleaned.indexOf("-");
    if (dash === -1) return;
    let lo = BigInt(cleaned.slice(0, dash));
    let hi = BigInt(cleaned.slice(dash + 1));
    if (lo > hi) [lo, hi] = [hi, lo];
    ranges.push([lo, hi]);
  };

  for (const ch of raw) {
    if (ch === ",") {
      flush(token);
      token = "";
    } else {
      token += ch;
    }
  }
  flush(token);
  return ranges;
}

function mergeRanges(ranges: Range[]): Range[] {
  if (ranges.length === 0) return [];
  ranges.sort((a, b) => (a[0] < b[0] ? -1 : a[0] > b[0] ? 1 : 0));
  const merged: Range[] = [ranges[0]];
  for (let i = 1; i < ranges.length; i++) {
    const [lo, hi] = ranges[i];
    const last = merged[merged.length - 1];
    if (lo <= last[1] + 1n) {
      if (hi > last[1]) last[1] = hi;
    } else {
      merged.push([lo, hi]);
    }
  }
  return merged;
}

function contains(merged: Range[], value: bigint): boolean {
  // find last range with start <= value
  let lo = 0;
  let hi = merged.length; // exclusive
  while (lo < hi) {
    const mid = (lo + hi) >> 1;
    if (merged[mid][0] <= value) lo = mid + 1;
    else hi = mid;
  }
  const idx = lo - 1;
  if (idx < 0) return false;
  return merged[idx][0] <= value && value <= merged[idx][1];
}

const input = fs.readFileSync(0, "utf8");
const merged = mergeRanges(parseRanges(input));

if (merged.length === 0) {
  process.stdout.write("0\n");
  process.exit(0);
}

const maxHigh = merged[merged.length - 1][1];
const maxDigits = maxHigh === 0n ? 1 : maxHigh.toString().length;

const pow10: bigint[] = Array.from({ length: maxDigits + 1 }, () => 1n);
for (let i = 1; i <= maxDigits; i++) pow10[i] = pow10[i - 1] * 10n;

let total = 0n;
const added = new Set<bigint>();

for (let patLen = 1; patLen <= maxDigits; patLen++) {
  // With `noUncheckedIndexedAccess`, `pow10[i]` is typed as `bigint | undefined`.
  // Here indices are guaranteed in-range because `patLen` is 1..maxDigits and `pow10.length = maxDigits + 1`.
  const start = pow10[patLen - 1]!;
  const end = pow10[patLen]! - 1n;
  const maxRep = Math.floor(maxDigits / patLen);
  if (maxRep < 2) continue;

  for (let base = start; base <= end; base++) {
    const chunk = base.toString();
    let built = chunk;
    for (let rep = 2; rep <= maxRep; rep++) {
      built += chunk;
      const candidate = BigInt(built);
      if (candidate > maxHigh) break;
      if (contains(merged, candidate) && !added.has(candidate)) {
        added.add(candidate);
        total += candidate;
      }
    }
  }
}

process.stdout.write(`${total}\n`);


