---
tags: [skill-creator]
max_turns: 40
timeout_seconds: 900
allowed_tools: [Read, Glob, Grep, Skill, Write, Edit, Bash]
---

I want to do this one ATDD-style. Story for our link shortener (Python project, nothing implemented yet):

As a user I want to shorten a long URL so I can share it. I can optionally pick my own short code, but it has to be unique. Links can have an expiry date, after which they stop redirecting. Each redirect counts as a click and I can see the click count for my links, but not for other people's links.

Can you set up the acceptance tests + the DSL for them? Use whatever structure makes sense.

Input files: pyproject.toml, src/shortly/__init__.py
