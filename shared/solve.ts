import { spawnSync } from "node:child_process";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import path from "node:path";

const root = process.cwd();

function fail(message: string): never {
  console.error(message);
  process.exit(1);
}

function usage(): never {
  fail("usage: moon run <year>:solve -- <day>\n       moon run <year>:all");
}

function padDay(spec: string): string {
  const raw = spec.trim().replace(/^d/i, "");
  if (!/^\d{1,2}$/.test(raw)) usage();
  const n = Number(raw);
  if (n < 1 || n > 25) fail(`day must be 1-25, got ${spec}`);
  return String(n).padStart(2, "0");
}

function inputPath(dir: string): string {
  const preferred = path.join(dir, "input.txt");
  if (existsSync(preferred)) return preferred;
  const legacy = path.join(dir, "index.txt");
  if (existsSync(legacy)) return legacy;
  fail(`missing ${path.relative(root, preferred)}`);
}

function runDay(day: string, label: boolean): number {
  const folder = path.join(root, `d${day}`);
  const solution = path.join(folder, "solution.ts");
  if (!existsSync(solution)) fail(`missing d${day}/solution.ts`);

  const result = spawnSync("bun", [solution], {
    cwd: root,
    input: readFileSync(inputPath(folder)),
    encoding: "utf8",
  });
  if (result.error) fail(result.error.message);
  if (result.stderr) process.stderr.write(result.stderr);
  if (label) process.stdout.write(`# d${day}\n`);
  if (result.stdout) process.stdout.write(result.stdout);
  return result.status ?? 1;
}

function solvedDays(): string[] {
  return readdirSync(root)
    .filter((name) => /^d\d{2}$/.test(name))
    .filter((name) => existsSync(path.join(root, name, "solution.ts")))
    .map((name) => name.slice(1))
    .sort();
}

const args = process.argv.slice(2);
if (args[0] === "--all") {
  const days = solvedDays();
  if (days.length === 0) fail("no days with solution.ts");
  let code = 0;
  for (const day of days) {
    const status = runDay(day, true);
    if (status !== 0) code = status;
  }
  process.exit(code);
}

if (args.length !== 1) usage();
process.exit(runDay(padDay(args[0]), false));
