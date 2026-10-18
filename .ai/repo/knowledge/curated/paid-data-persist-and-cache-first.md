---
schema: knowledge/v1
id: paid-data-persist-and-cache-first
kind: knowledge
class: convention
title: Store every paid-source document durably and check the cache before buying again
description: Metered sources such as the cadastre remote-access service are billed per fetch; reuse what was already paid for.
status: verified
epistemics: observed
date: 2026-10-08
tags:
  - osint
  - paid-data
  - cache
  - due-diligence
provenance:
  origin: authored
  derived_from:
    - file:.gitignore
relations:
  - type: relates_to
    target: file:.gitignore
---

# Paid data: persist and cache first

## Rule

Every document bought from a paid source (for example title-sheet extracts from the ČÚZK WSDP
cadastre remote-access service) is stored durably and reused. Never pay for the same extract
twice. This was an explicit instruction from the repository owner on 2026-10-08.

## Why it matters

Each extract is billed per fetch. A case directory is gitignored and per case, so a later case
or session does not see it and would buy the extract again.

## How to apply

1. Before ordering, look in the shared cadastre cache (its manifest records cadastral area,
   title-sheet number and id, validity timestamp, report id, price, hash and file) and in the
   service account's own list of past reports, which is free to query.
2. After fetching, write the raw response and the decoded file to the shared cache first, then
   copy into the case's evidence directory.
3. Show the price before fetching when the service exposes it.
4. Credentials live in untracked local environment files, never in the repository.
5. By inference the same rule applies to any other metered source.

## Verified

2026-10-18: the repository `.gitignore` excludes case data directories, which is why per-case
storage alone is not a cache. The cache layout and the billing behaviour are not re-checkable
without access to the service; recorded as observed on 2026-10-08.
