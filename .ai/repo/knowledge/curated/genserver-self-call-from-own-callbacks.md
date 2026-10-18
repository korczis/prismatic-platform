---
schema: knowledge/v1
id: genserver-self-call-from-own-callbacks
kind: knowledge
class: lesson
title: A GenServer that calls its own public API from its callbacks exits with a self-call
description: Mutate through internal apply functions and drain queued internal messages before replying.
status: verified
epistemics: observed
date: 2026-08-28
tags:
  - elixir
  - otp
  - genserver
provenance:
  origin: authored
  derived_from:
    - file:apps/prismatic/lib/prismatic/intelligence/fusion/session_coordinator.ex
    - file:apps/prismatic/lib/prismatic/intelligence/fusion/workflow_state.ex
relations:
  - type: documents
    target: file:apps/prismatic/lib/prismatic/intelligence/fusion/session_coordinator.ex
---

# GenServer self-call class

## What was observed

`SessionCoordinator` mutated sessions from `handle_cast`, `handle_info` and `terminate` by
calling its own public API, each function being `GenServer.call(__MODULE__, ...)`. A call to
self exits with `process attempted to call itself`, so the process died on every event (16
call sites). It stayed hidden because the test file that would reveal it could not compile.

Fix shape, in order of preference:

1. Extract the mutation into `apply_*(state, ...) :: {reply, new_state}`; `handle_call`
   delegates and callbacks use it directly.
2. Deep helpers without `state` use `send(self(), {:internal_*, ...})`.
3. Drain before returning (`receive ... after 0`) so a caller that casts then calls does not
   read state before the queued mutation.

Two latent defects hid underneath: metadata passed to a transition was filed only in history,
and retry escalation read a struct field but wrote the count into metadata, so it could never
trigger. ExUnit traps: `on_exit` runs after `start_supervised!` children stop (use guarded
cleanup); `GenServer.stop/2` leaves the child spec registered (use `stop_supervised!`).

## How to apply

When a GenServer module exposes `GenServer.call(__MODULE__, ...)` wrappers, grep its own
callbacks for calls to those wrappers.

## Verified

2026-10-18: in the worktree the module has `apply_session_state_update/4`,
`apply_session_metadata_update/3`, `apply_retry_record/4` and `drain_internal_mutations/1`
used from `handle_call` and the callbacks, so the fix shape is present. The original crash is
recorded as observed on 2026-08-28.
