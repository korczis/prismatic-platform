---
schema: knowledge/v1
id: credo-file-arguments-analyse-nothing
kind: knowledge
class: lesson
title: mix credo with file arguments can report "0 mods/funs" and no issues, which proves nothing
description: Read the analysed-module count before trusting a Credo pass; run the whole app and filter by path.
status: verified
epistemics: observed
date: 2026-09-24
tags:
  - credo
  - quality-gates
  - false-negative
provenance:
  origin: authored
  derived_from:
    - file:mix.exs
relations:
  - type: relates_to
    target: file:mix.exs
---

# Credo file arguments can analyse nothing

## What was observed

`mix credo --strict path/a.ex path/b.ex`, run at the umbrella root and inside `apps/<app>`,
printed `0 mods/funs, found no issues.` for files that do have issues. The same files taken
from a whole-app run showed real findings.

## Why it matters

A "no issues" line reads as a pass. With zero modules analysed it is a false negative, the
same class as an empty search result without a positive control.

## How to apply

Read the `N mods/funs` count first. For changed-file checks run the whole app and filter:

```bash
cd apps/<app> && mix credo --strict --format oneline | grep -F <path>
git diff -U0 -- <path>   # is the finding in a line you touched?
```

## Verified

Not re-checkable without running mix credo; recorded as observed on 2026-09-24.
