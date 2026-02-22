# Prismatic Ollama - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-07
**Status**: Active
**Domain**: Local AI Model Integration

---

## Navigation

| Level | Document | Description |
|-------|----------|-------------|
| **Platform Agents** | [AGENTS.md](../../AGENTS.md) | Complete agent ecosystem overview |
| **Knowledge Index** | [KNOWLEDGE_INDEX.md](../../.claude/KNOWLEDGE_INDEX.md) | Documentation cross-reference |
| **Agent Registry** | [AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md) | All agents with specifications |
| **Commands** | [COMMAND_REGISTRY.md](../../.claude/COMMAND_REGISTRY.md) | Slash commands |
| **Platform** | [CLAUDE.md](../../CLAUDE.md) | Platform documentation |

### App Documentation

| Document | Purpose |
|----------|---------|
| [README.md](./README.md) | User-facing overview |
| [CLAUDE.md](./CLAUDE.md) | Development guide |
| [AGENTS.md](./AGENTS.md) | Agent deployment (this file) |

---

## Overview

This document specifies agent deployment patterns for **prismatic_ollama**, the unified Elixir facade for local Ollama AI models providing chat, generation, embeddings, model management, and health checking with behaviour-based HTTP client injection and PrismaticLabs sandbox integration.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
Ollama Coordinator
       |
  +----+----+----+
  |    |    |    |
Chat   Model  Embed  Health
Engine Mgmt   Engine Check
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical Ollama failures | `/archer-supreme` |
| **Ollama Coordinator** | DOMAIN | Local AI model management | `/ollama` |
| **Elixir Architect** | TACTICAL | HttpClient behaviour design | `/code` |
| **API Introspector** | TACTICAL | Auto-discovery validation | `/prismatic-api` |

---

## Deployment Patterns

### Pattern 1: Chat and Generation

Deploy the Ollama coordinator for managing chat completions and text generation against local models (qwen3-coder, deepseek-coder) with configurable temperature and system prompts.

### Pattern 2: Labs Integration

Use the executor pattern for sandbox-safe Ollama operations within PrismaticLabs sessions, enabling local AI model usage in isolated development environments.

---

## Ollama-Specific Commands

| Command | Purpose |
|---------|---------|
| `/ollama status` | Check Ollama server health |
| `/ollama models` | List available local models |
| `/ollama install` | Pull new model |
| `/ollama config` | Configuration management |
| `/ollama test` | Run model tests |
| `/ollama optimize` | Optimize model performance |

---

## Integration with Platform Agents

| Platform Agent | Integration Point | Purpose |
|---------------|-------------------|---------|
| `orchestrate` | Multi-model coordination | Model selection and fallback |
| `ollama` | Direct model management | Model lifecycle operations |
| `code` | Client implementation | New Ollama API operations |
| `test` | Mock-based testing | HttpClient.Mock verification |

---

## Related Documentation

- [Platform AGENTS.md](../../AGENTS.md) - Complete agent ecosystem
- [CLAUDE.md](./CLAUDE.md) - Architecture details
- [Prismatic API](../prismatic_api/CLAUDE.md) - Auto-discovered REST endpoints
- [Prismatic Labs](../prismatic_labs/CLAUDE.md) - Sandbox integration

---

*Prismatic Ollama Agent Guide v1.0.0 | Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
