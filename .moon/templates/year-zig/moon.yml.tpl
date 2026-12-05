---
to: moon.yml
---
$schema: '../.moon/cache/schemas/project.json'

# Folder is the calendar year. Project ids must start with a letter.
id: aoc-{{ year }}

language: zig
layer: application
stack: backend

tags:
  - aoc
  - zig

project:
  title: '{{ year }}'
  description: Advent of Code {{ year }}.
