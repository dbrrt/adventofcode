import * as fs from "node:fs";

const input = fs.readFileSync(0, "utf8");
const lines = input.split(/\r?\n/);

let position = 50; // 0..99
let zeroHits = 0n;

for (const raw of lines) {
  const line = raw.trim();
  if (!line) continue;

  const direction = line[0];
  const distanceStr = line.slice(1).trim();
  if (!distanceStr) continue;
  const distance = BigInt(distanceStr);

  let firstHit: bigint;
  if (direction === "L") {
    firstHit = position === 0 ? 100n : BigInt(position);
  } else if (direction === "R") {
    firstHit = position === 0 ? 100n : BigInt(100 - position);
  } else {
    throw new Error(`Unexpected direction: ${direction}`);
  }

  if (distance >= firstHit) {
    zeroHits += 1n + (distance - firstHit) / 100n;
  }

  const distMod = Number(distance % 100n); // 0..99
  if (direction === "L") {
    position = (position - distMod) % 100;
    if (position < 0) position += 100;
  } else {
    position = (position + distMod) % 100;
  }
}

process.stdout.write(`${zeroHits}\n`);


