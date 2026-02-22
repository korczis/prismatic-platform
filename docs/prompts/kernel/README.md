# Prismatic Kernel

## 📑 Navigation

- **[← Back to Documentation](../../README.md)** - Parent documentation
- **[← Docs Home](../../../docs/README.md)** - Documentation root
- **[← Project Root](../../../README.md)** - Project documentation
- **[Architecture Guide](../../../CLAUDE.md)** - System architecture

The `kernel` module provides the foundational building blocks of the Prismatic Cognitive Operating
System. All logic, memory, flows, simulation, and reasoning emerge from primitives defined here.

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

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
