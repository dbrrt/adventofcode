---
to: moon.yml
---
$schema: '../.moon/cache/schemas/project.json'

# Folder is the calendar year. Project ids must start with a letter.
id: aoc-{{ year }}

language: typescript
layer: application
stack: backend

tags:
  - aoc
  - bun

project:
  title: '{{ year }}'
  description: Advent of Code {{ year }}.

toolchains:
  default:
    - javascript
    - bun
