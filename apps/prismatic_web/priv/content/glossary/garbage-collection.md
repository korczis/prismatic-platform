+++
title = "Garbage Collection"
weight = 50
[extra]
category = "infrastructure"
description = "Automatic memory reclamation; in BEAM, per-process generational GC."
related_terms = [
  "beam",
  "ets",
  "process-isolation",
]
author = "Tomas Korcak (korczis)"
date_created = "2026-05-03"
date_modified = "2026-05-03"
tags = ["glossary", "infrastructure"]
quality_score = 75
status = "stub"
+++

## Definition

Garbage collection (GC) is automatic memory reclamation. In the [BEAM VM](@/glossary/beam.md), each process has its own generational GC with no global stop-the-world pause — pause time is bounded by per-process heap size, not total system memory. Critical property for soft-real-time systems. Combined with [process isolation](@/glossary/process-isolation.md), enables BEAM's signature low-tail-latency profile.

## See Also

- [Glossary index](@/glossary/_index.md)
- [Beam](@/glossary/beam.md)
- [Ets](@/glossary/ets.md)
- [Process Isolation](@/glossary/process-isolation.md)

---

> **Stub status**: This entry is a structurally complete stub created during
> the 2026-05-03 NLLB content-completion sweep. The definition above is a
> minimum-viable scaffold; full treatment with worked examples, references,
> and cross-domain context is part of the ongoing knowledge-base buildout.
> See `<!-- NLLB:PLANNED_OK -->` doctrine marker.

<!-- NLLB:PLANNED_OK -->
