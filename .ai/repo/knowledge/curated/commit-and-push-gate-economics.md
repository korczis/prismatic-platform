---
schema: knowledge/v1
id: commit-and-push-gate-economics
kind: knowledge
class: lesson
title: A commit costs 15-25 minutes and a push 25-40; run one or two gates at a time, in the background
description: Gate duration, why parallel gates starve each other, how to tell starvation from a hang, and the HTTPS transport for long pre-push runs.
status: verified
epistemics: observed
date: 2026-08-16
tags:
  - gates
  - git
  - hooks
  - performance
provenance:
  origin: authored
  derived_from:
    - file:.githooks/pre-commit
    - file:.githooks/commit-msg
    - file:.githooks/pre-push
    - file:scripts/ci/quality-merge-result.sh
    - file:mix.exs
relations:
  - type: documents
    target: file:scripts/ci/quality-merge-result.sh
---

# Commit and push gate economics

## What was observed

- `git commit` runs `mix check.precommit`, which includes `compile --warnings-as-errors
  --force`, then the AI review. Measured cost: 15-25 minutes per attempt (2026-08-15/16), and
  it fails one reason at a time with the cheapest checks last: a 73-character subject (limit
  72) was reported after about 10 minutes of compilation.
- The pre-push merge-result validation (`scripts/ci/quality-merge-result.sh`) builds a fresh
  worktree and recompiles from cold on every run, so a retry costs full price. A run lasted
  2h13m on 2026-08-30.
- Five concurrent gates (2026-08-18) gave load average 26-34; the main gate ran 49 minutes with
  its BEAM at 8.6 percent CPU. It was starving, not deadlocked. Later (2026-08-19) 3 of 5
  gates were truly stuck (0.0 percent CPU for over 20 minutes).
- Over ssh the session opens before pre-push runs and sits idle for the whole gate; on
  2026-08-30 a passed 2h13m gate ended in SIGPIPE (exit 141) and the branch was not on the
  remote. Keepalive settings did not help. Over HTTPS git completes a short request for the
  hook's input, the hook runs, and the pack goes out on a fresh POST.
- HTTPS has its own clock (2026-10-07): the credential helper returns an OAuth token with a
  2-hour life, asked once at push start. A push started with less life left than the gate's
  duration passed every gate and then failed with HTTP 401.

## Why it matters

Parallel pushes slow every gate proportionally and look identical to a deadlock from outside.
A dead transport throws away hours of gate work.

## How to apply

- Before committing: `mix format --check-formatted`, `bash -n` on shell scripts, subject at most
  72 characters. Run the commit in the background and write output to a file, never through
  `| tail` (a pipe buffers everything and hides the phase).
- Keep at most 1-2 gates alive: `ps aux | grep -c '[q]uality-merge-result.sh'` and `uptime`.
  Never kill gates that belong to other worktrees (the worktree path is visible in `ps`).
- Tell starvation from a hang by CPU over the WHOLE process tree, not two levels: starved is
  3-10 percent with no writes; compute phases (credo, tests, dialyzer) are 100+ percent with no
  writes; stuck is 0.0 percent for more than 15 minutes. Zero writes alone proves nothing.
  Do not delete `compile.lock` files while a gate may be starved.
- For a long push use HTTPS with the CLI credential helper and verify with `git ls-remote`, not
  the exit code. Check the token expiry first; refresh if under about 90 minutes remain.
  Never print the helper's full output (it contains a refresh token).

## Verified

2026-10-18: `check.common` (format check, forced warnings-as-errors compile) is part of
`check.precommit` in `mix.exs`; the 72-character subject limit is in `.githooks/commit-msg`;
`scripts/ci/quality-merge-result.sh` exists and is invoked from `.githooks/pre-push`; the script
contains no `MIX_BUILD_PATH`. The durations, loads and transport behaviour are not re-checkable
without running a gate; recorded as observed on 2026-08-16 through 2026-10-07.
