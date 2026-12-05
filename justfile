# Forwards to moon. Task definitions live in .moon/tasks.

default:
    @just --list

# Run one day. just solve 2025 7
solve year day:
    moon run "aoc-{{year}}:solve" -- "{{day}}"

# Run every solved day in a year. just all 2025
all year:
    moon run "aoc-{{year}}:all"

# Typecheck every project
typecheck:
    moon run :typecheck

# Typecheck one year. just check 2025
check year:
    moon run "aoc-{{year}}:typecheck"

# Scaffold a Bun year. just year-bun 2027
year-bun year:
    moon generate year-bun -- --year "{{year}}"

# Scaffold a Zig year. just year-zig 2028
year-zig year:
    moon generate year-zig -- --year "{{year}}"

# Scaffold a Bun day. just day-bun 2025 08
day-bun year day:
    moon generate day-bun -- --year "{{year}}" --day "{{day}}"

# Scaffold a Zig day. just day-zig 2026 01
day-zig year day:
    moon generate day-zig -- --year "{{year}}" --day "{{day}}"
