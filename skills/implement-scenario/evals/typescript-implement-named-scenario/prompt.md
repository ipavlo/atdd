---
tags: [skill-creator]
max_turns: 60
timeout_seconds: 1500
allowed_tools: [Read, Glob, Grep, Skill, Write, Edit, Bash]
---

acceptance tests and DSL for expense splitting are in place (all red). let's start implementing: make R2.E1 (uneven cents) pass. nothing exists in src/ yet

Input files: package.json, package-lock.json, tsconfig.json, vitest.config.ts, vitest.acceptance.config.ts, src/index.ts, docs/acceptance/expense-splitting.md, acceptance/
