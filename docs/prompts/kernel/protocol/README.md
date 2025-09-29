# Kernel Protocols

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
