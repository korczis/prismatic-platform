---
schema: knowledge/v1
id: nil-outranks-numbers-in-elixir-comparisons
kind: knowledge
class: fact
title: In Elixir nil compares greater than any number, so an unmeasured score reads as perfect
description: Replacing a fabricated value with nil relocates the lie unless every consumer guards with is_number/1.
status: verified
epistemics: observed
date: 2026-08-28
tags:
  - elixir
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

# nil outranks numbers

## What was observed

Elixir's term order is `number < atom < reference < function < port < pid < tuple < map < list
< bitstring`, and `nil` is an atom:

```
{nil >= 95, nil < 98, nil > 100.0}  # => {true, false, true}
```

When a fabricated score (100 when no gate ran) is correctly replaced by `nil`, consumers that
compare without `is_number/1` do not crash; they read the unmeasured value as the best one.
Found in about ten consumers: a gate layer sealed on `score >= 95`, an `at_risk?` check
answering "not at risk", a grade function mapping `nil` to the top grade. `Map.get(m, :key,
default)` does not help: the default applies only when the key is absent, not when it holds
`nil`.

## How to apply

Making an absent measurement honest has two steps: return `nil`, then grep every consumer for
comparisons, arithmetic and `cond` branches on it and handle the unmeasured case explicitly.
Check what a verdict atom does downstream: mapping "unmeasured" to `:warning` where the
aggregator blocks only on `:fail` and `:error` changes nothing.

## Verified

2026-10-18: ran `elixir -e` on the comparison tuple in the worktree; it printed
`{true, false, true}`. The consumer findings are recorded as observed on 2026-08-28.
