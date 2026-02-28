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

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
