> **Status**: HISTORICAL (archived 2026-07-19, Phase 02B, ADR-026)
> **Provenance**: bulk import commit a98472df48 (2025-09-30, likely from prismatic-legacy)
> **Disclaimer**: design-intent record of the legacy "Cognitive OS" vision — describes modules,
> structs, DSLs and protocols that were NEVER implemented in this repository. Not current
> architecture. Checklist markers in this document are inert historical text, not status claims.


# Kernel Protocols

## Purpose

Allow all modules to be:

- Executable (`Flowable`)
- Composable (`Composable`)
- Reflectable as AST (`Reflectable`)
- Scoreable by traits (`Scoreable`)
- Mutable / rewritable (`Mutable`)
- Observable over time (`Observable`)
- Patchable or live-editable (`Injectable`)
- Navigable with lenses (`Lensable`)
- Logic-enabled (`Inferable`)

## Key Protocols

- `Prismatic.Protocol.Flowable`
- `Prismatic.Protocol.Composable`
- `Prismatic.Protocol.Reflectable`
- `Prismatic.Protocol.Mutable`
- `Prismatic.Protocol.Scoreable`
- `Prismatic.Protocol.Observable`
- `Prismatic.Protocol.Injectable`
- `Prismatic.Protocol.Inferable`

## Integration

These protocols are automatically used by:

- Kernel types (Thought, Plan, Flow)
- NLP Annotations
- Agent Behavior
- Simulation environments
- Code mutators / reflectors

---

