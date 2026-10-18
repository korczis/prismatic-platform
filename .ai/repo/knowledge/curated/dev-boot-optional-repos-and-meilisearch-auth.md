---
schema: knowledge/v1
id: dev-boot-optional-repos-and-meilisearch-auth
kind: knowledge
class: fact
title: Hawkeye starts only on an explicit flag, so its dev database is not created; Meilisearch 401 and 403 differ
description: Dev boot ground truth for optional repos and the Meilisearch key rule.
status: verified
epistemics: observed
date: 2026-08-28
tags:
  - dev-environment
  - boot
  - meilisearch
provenance:
  origin: authored
  derived_from:
    - file:apps/prismatic_hawkeye/lib/prismatic_hawkeye/application.ex
    - file:config/test.auto_start.exs
    - file:config/dev.exs
relations:
  - type: documents
    target: file:apps/prismatic_hawkeye/lib/prismatic_hawkeye/application.ex
---

# Dev boot: optional repos and Meilisearch auth

## What was observed

- `PrismaticHawkeye.Application` skips its supervision tree unless
  `START_PRISMATIC_HAWKEYE=true` or `config :prismatic_hawkeye, :auto_start` is true (set only
  in `config/test.auto_start.exs`). `config/dev.exs` still names a `hawkeye_dev` database, but
  the repo is not supervised in dev, so the absent database is correct. Do not create it to
  silence a missing-database message; a boot that is healthy without it needs no database.
- Meilisearch answers 401 for a MISSING Authorization header and 403 for a WRONG key. A 401
  means the client sent no header; do not hunt for a key mismatch.
- Never rotate the Meilisearch master key to fix a client: rotation re-derives every API key and
  orphans live indexes. The dev configuration reads the key from `MEILISEARCH_API_KEY`, falling
  back to the legacy `MEILISEARCH_MASTER_KEY`.
- A repo-not-started error from Ecto is a bare `raise` (RuntimeError), not `Postgrex.Error`;
  a rescue list that names only database exception types misses it.

## How to apply

Before creating a database or touching a key, check whether the owning application is gated
and which environment variable gates it.

## Verified

2026-10-18: the Hawkeye gate (`START_PRISMATIC_HAWKEYE` or `:auto_start`), the `hawkeye_dev`
entry in `config/dev.exs` and `config/test.auto_start.exs` exist in the worktree, and
`config/dev.exs` reads `MEILISEARCH_API_KEY` then `MEILISEARCH_MASTER_KEY`. The 401/403
behaviour and rotation effect are not re-checkable without a running service; recorded as
observed on 2026-08-28. The Sparkline part of the original note is not included because that
app no longer exists in this tree.
