# Advent of Code

Each calendar year is a [moon](https://moonrepo.dev) project (`2025/`, `2026/`, …). Days are `d01` through `d25`, and `input.txt` is passed on stdin.

- `2025/` is Bun. Each day is `dNN/solution.ts`.
- `2026/` is Zig. Each day is `dNN/solution.zig`.

Runners live in `shared/`. Tool versions are pinned in `.prototools` (`moon`, `bun`, `zig`).

## Run

```bash
moon run aoc-2025:solve -- 1
moon run aoc-2025:all
moon run aoc-2026:solve -- 1
moon run :typecheck
```

`moon run solve -- 1` uses the default project (`aoc-2025`). The project id has an `aoc-` prefix because moon ids cannot start with a digit; the folder stays `2025/`.

## Add a year or a day

```bash
moon generate year-bun -- --year 2027
moon generate day-bun -- --year 2025 --day 01
moon generate year-zig -- --year 2028
moon generate day-zig -- --year 2026 --day 01
```

A new year is picked up from `20*/moon.yml`. The `bun` tag inherits `solve`, `all`, and `typecheck` for Bun, and the `zig` tag inherits the same tasks for Zig. A Bun year also needs to be added to `workspaces` in the root `package.json`.
