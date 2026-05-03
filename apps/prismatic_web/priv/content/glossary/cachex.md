+++
title = "Cachex"
weight = 50
[extra]
category = "infrastructure"
description = "Elixir caching library with TTL, eviction policies, and distributed support."
related_terms = [
  "ets",
  "ets-table",
  "garbage-collection",
]
author = "Tomas Korcak (korczis)"
date_created = "2026-05-03"
date_modified = "2026-05-03"
tags = ["glossary", "infrastructure"]
quality_score = 75
status = "stub"
+++

## Definition

Cachex is the canonical Elixir caching library — built on top of [ETS](@/glossary/ets.md) with TTL semantics, eviction policies (LRU, LFU, time-based), warmer support, and optional distributed mode via Mnesia. Used across Prismatic platform as L2 cache layer above ETS for cross-process sharing with eviction guarantees. See [HierarchicalCache](@/architecture/_index.md) pattern.

## See Also

- [Glossary index](@/glossary/_index.md)
- [Ets](@/glossary/ets.md)
- [Ets Table](@/glossary/ets-table.md)
- [Garbage Collection](@/glossary/garbage-collection.md)

---

> **Stub status**: This entry is a structurally complete stub created during
> the 2026-05-03 NLLB content-completion sweep. The definition above is a
> minimum-viable scaffold; full treatment with worked examples, references,
> and cross-domain context is part of the ongoing knowledge-base buildout.
> See `<!-- NLLB:PLANNED_OK -->` doctrine marker.

<!-- NLLB:PLANNED_OK -->
