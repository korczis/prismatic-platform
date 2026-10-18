---
schema: knowledge/v1
id: test-suite-compile-blindspot
kind: knowledge
class: lesson
title: A green warnings-as-errors compile does not compile test/, so a suite can be uncompilable unnoticed
description: Dropping a dependency can break struct expansion in tests while every compile gate stays green.
status: verified
epistemics: observed
date: 2026-08-28
tags:
  - testing
  - compile
  - dependencies
provenance:
  origin: authored
  derived_from:
    - file:mix.exs
relations:
  - type: documents
    target: file:mix.exs
---

# The test-suite compile blindspot

## What was observed

Removing a dependency from an app's `mix.exs` removed its only transitive path to `:phoenix`.
Tests pattern-matching `%Phoenix.Socket.Broadcast{}` could not compile (struct expansion is
compile-time): `mix test` aborted with `__struct__/1 is undefined` before running any test,
while `mix compile --warnings-as-errors` exited 0 in dev and test. The commit gate compiles
`lib/`, not `test/`, so the domain core had no test coverage and nothing said so.

Related traps from the same pass:

- A module reference is not a dependency: `Process.whereis(SomeWeb.Endpoint)` is a plain atom,
  no warning and no compile edge. Only calls warn, so grep overstates coupling and a clean
  compile understates it.
- A built app is not recompiled, so its warnings never re-emit; remove
  `_build/<env>/lib/<app>/ebin` before trusting a green compile.
- `mix format --check-formatted` runs in `check.common` and so blocks commits; run it repo-wide.

## How to apply

After changing dependencies, compile tests per app: `MIX_ENV=test mix cmd --app <app> mix test
<file>`. A compile alone is not evidence that the suite builds.

## Verified

2026-10-18: `check.common` in `mix.exs` holds `format --check-formatted` and `compile
--warnings-as-errors --force` and no test compilation step. The failure itself is not
re-checkable without running mix; recorded as observed on 2026-08-28.
