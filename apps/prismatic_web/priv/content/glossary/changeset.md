+++
title = "Changeset"
weight = 100

[extra]
category = "infrastructure"
description = "Data structure tracking mutations and validations in database operations."
related_terms = ["transaction", "serialization", "acid-transactions", "audit-trail", "integrity"]
author = "Tomas Korcak (korczis)"
date_created = "2026-05-03"
date_modified = "2026-05-03"
tags = ["glossary", "infrastructure"]
quality_score = 35
status = "stub"
+++

## Definition

**Changeset** is a data structure used in database operation frameworks (notably Ecto in Elixir) to track and validate proposed mutations before persistence. It captures the delta between the original state and proposed changes, applies validation rules, and provides a structured way to handle errors and side effects.

In the Prismatic Platform, changesets provide the foundation for transactional integrity within [audit trails](@/glossary/audit-trail.md). Each data mutation through the storage layer is wrapped in a changeset that:
- Validates input against schema constraints
- Applies field transformations
- Tracks which fields changed and why
- Produces a structured error response if validation fails

See [transactions](@/glossary/transaction.md) and [serialization](@/glossary/serialization.md) for related concepts.

## See Also

- [Glossary index](@/glossary/_index.md)

---

> **Stub status**: This entry is a structurally complete stub created during
> the 2026-05-03 NLLB content-completion sweep. The definition above is a
> minimum-viable scaffold; full treatment with worked examples, references,
> and cross-domain context is part of the ongoing knowledge-base buildout.
> See `<!-- NLLB:PLANNED_OK -->` doctrine marker.

<!-- NLLB:PLANNED_OK -->
