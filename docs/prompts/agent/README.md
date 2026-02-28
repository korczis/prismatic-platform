# Prismatic Agent System

## 📑 Navigation

- **[← Back to Documentation](../../README.md)** - Parent documentation
- **[← Docs Home](../../../docs/README.md)** - Documentation root
- **[← Project Root](../../../README.md)** - Project documentation
- **[Architecture Guide](../../../CLAUDE.md)** - System architecture

This module wraps LLM clients in GenServer-based stateful agents, enabling persistent identity,
memory, conversation context, and strategic reasoning.

## Responsibilities

- Represent persistent personas (traits, memory, prompts)
- Manage conversation state across time
- Store traits, scoring metrics, memory links, and blackboard refs
- Provide lifecycle commands (`start_link`, `ask`, `reset`, `update_traits`, etc.)

## Architecture

- Built using `GenServer`
- Each agent includes:
  - ID and registry entry
  - Persona traits
  - Strategy module
  - LLM client
  - Middleware stack
  - Blackboard link

## Features

- Registry-based identification and orchestration
- Live trait and scoring introspection
- LLM-integrated responses and simulations
- Streamable actions
- Dynamic behavior updates

## Integration

Agents connect with:

- `blackboard/` for memory
- `llm/` for text generation
- `scoring/` for real-time evaluation
- `simulation/` for training flows

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
