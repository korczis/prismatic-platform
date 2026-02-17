# Kernel Protocols

## 📑 Navigation

- **[← Back to Documentation](../../../README.md)** - Parent documentation
- **[← Docs Home](../../../../docs/README.md)** - Documentation root
- **[← Project Root](../../../../README.md)** - Project documentation
- **[Architecture Guide](../../../../CLAUDE.md)** - System architecture

This folder defines the core typeclass-style protocols used throughout Prismatic.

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

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../ghl/README.md)
