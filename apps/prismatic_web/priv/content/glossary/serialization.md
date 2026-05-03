+++
title = "Serialization"
weight = 100

[extra]
category = "infrastructure"
description = "Process of converting data structures into byte sequences for storage or transmission."
related_terms = ["deserialization", "json", "protobuf", "data-format", "encoding"]
author = "Tomas Korcak (korczis)"
date_created = "2026-05-03"
date_modified = "2026-05-03"
tags = ["glossary", "infrastructure"]
quality_score = 35
status = "stub"
+++

## Definition

**Serialization** is the process of converting in-memory data structures into a format (typically bytes) suitable for storage or network transmission. Common serialization formats include JSON, Protocol Buffers, MessagePack, and CBOR. Deserialization reverses the process, reconstructing objects from serialized data.

In the Prismatic Platform, serialization choices affect performance, compatibility, and security. JSON provides human readability; Protocol Buffers offer efficiency. Unsafe deserialization of untrusted data is a critical security vulnerability (see [sql-injection](@/glossary/sql-injection.md) for analogous risks). The platform enforces strict schema validation on all deserialization operations.

## See Also

- [Glossary index](@/glossary/_index.md)

---

> **Stub status**: This entry is a structurally complete stub created during
> the 2026-05-03 NLLB content-completion sweep. The definition above is a
> minimum-viable scaffold; full treatment with worked examples, references,
> and cross-domain context is part of the ongoing knowledge-base buildout.
> See `<!-- NLLB:PLANNED_OK -->` doctrine marker.

<!-- NLLB:PLANNED_OK -->
