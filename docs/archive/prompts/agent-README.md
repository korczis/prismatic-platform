> **Status**: HISTORICAL (archived 2026-07-19, Phase 02B, ADR-026)
> **Provenance**: bulk import commit a98472df48 (2025-09-30, likely from prismatic-legacy)
> **Disclaimer**: design-intent record of the legacy "Cognitive OS" vision — describes modules,
> structs, DSLs and protocols that were NEVER implemented in this repository. Not current
> architecture. Checklist markers in this document are inert historical text, not status claims.


# Prismatic Agent System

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

