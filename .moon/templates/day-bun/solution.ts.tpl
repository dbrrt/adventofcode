---
to: solution.ts
---
import * as fs from "node:fs";

const input = fs.readFileSync(0, "utf8");

process.stdout.write(`${input.length}\n`);
