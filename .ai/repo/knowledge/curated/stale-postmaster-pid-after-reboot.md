---
schema: knowledge/v1
id: stale-postmaster-pid-after-reboot
kind: knowledge
class: lesson
title: After a reboot the local Postgres can stay down on a stale postmaster.pid, and the push gate blames page performance
description: A pid file naming a recycled process id keeps brew's postgresql@18 from starting; DB-starved pages then fail the pre-push performance check.
status: verified
epistemics: observed
date: 2026-10-18
tags:
  - dev-environment
  - postgres
  - push-gate
  - performance
provenance:
  origin: authored
  derived_from:
    - file:config/dev.exs
    - file:.githooks/pre-push
relations:
  - type: relates_to
    target: file:docs/development/local-services-setup.md
---

# A stale postmaster.pid after a reboot

## What was observed

2026-10-18: a push was refused by the pre-push page performance check (`/` at 152 ms and
`/labs` at 361 ms against a 100 ms budget). The application log showed
`DBConnection.ConnectionError ... connection not available and request was dropped from
queue` and `SLOW QUERY (3927ms): SELECT 1`. Postgres was not running at all:
`connection refused` on 5432, and `brew services list` showed `postgresql@18 error`.

The Postgres log repeated `FATAL: lock file "postmaster.pid" already exists` and `HINT: Is
another postmaster (PID 1135) running` every ten seconds since the machine had been
rebooted. The pid file was days old and PID 1135 had been recycled by an unrelated
process (a geocoding server), so Postgres believed it was already running.

## Why it matters

Nothing in the push output names the database. The performance gate reports slow pages,
the obvious reading is a code regression, and the TEAM doctrine forbids the bypass, so the
time goes into profiling routes that are only waiting for a connection pool.

## How to apply

When the performance gate fails on pages your change does not touch, check the database
before the code:

```bash
pg_isready -h localhost -p 5432
brew services list | grep postgres
tail -5 "$(brew --prefix)/var/log/postgresql@18.log"
```

If the log shows the lock-file loop, confirm no Postgres process exists
(`pgrep -fl postgres`) and the PID in the pid file belongs to something else, then move the
pid file aside (do not delete the data directory) and restart:

```bash
mv "$(brew --prefix)/var/postgresql@18/postmaster.pid" /tmp/postmaster.pid.stale
brew services restart postgresql@18
pg_isready -h localhost -p 5432        # accepting connections
```

## Verified

2026-10-18: after the pid file was moved aside and the service restarted, `pg_isready`
answered `accepting connections`, and the same push passed the performance check ("all
routes within budget") with no code change.
