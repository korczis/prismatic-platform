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

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../ghl/README.md)
