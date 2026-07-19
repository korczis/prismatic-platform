> **Status**: HISTORICAL (archived 2026-07-19, Phase 02B, ADR-026)
> **Provenance**: bulk import commit a98472df48 (2025-09-30, likely from prismatic-legacy)
> **Disclaimer**: design-intent record of the legacy "Cognitive OS" vision — describes modules,
> structs, DSLs and protocols that were NEVER implemented in this repository. Not current
> architecture. Checklist markers in this document are inert historical text, not status claims.


# Prismatic Kernel

## Responsibilities

- Define the `%Plan{}`, `%Flow{}`, `%Thought{}`, `%Context{}` structs
- Establish composability, execution flow, and protocol-based abstraction
- Support transformation via functional lenses and AST reflection
- Provide standardized macro DSLs (e.g., `defplan`, `defthought`, `defflow`)
- Enable interoperability across all higher-order modules

## Core Principles

- Functional purity
- Immutable state management
- AST introspection and quoting
- Reusability via protocols
- Lenses for deep structural access (`~>`, `~>>`)

## Features

- Plan and thought orchestration engine
- Dataflow and logic composition primitives
- Native macro extensions for cognitive construction
- Protocols for flow, composition, scoring, observability

See `kernel/protocol/` for protocol definitions.

---

