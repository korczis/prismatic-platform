+++
title = "Integration Agents"
weight = 7
[extra]
icon = "plug"
color = "amber"
agent_count = 35
commands = ["/integrate", "/mcp", "/inject", "/garden-sync"]
description = "Cross-system integration, MCP servers, and legacy migration"
+++

## Overview

Integration agents manage connections between Prismatic and external systems, MCP (Model Context [Protocol](@/glossary/protocol.md)) servers, and legacy codebase migration. They ensure seamless data flow and system interoperability.

## Agent Roster

| Agent | Level | Role | Specialization |
|-------|-------|------|----------------|
| **integration-architect** | L3 | Integration Design | Cross-system architecture |
| **mcp-coordinator** | L3 | MCP Management | MCP server orchestration |
| **gardener** | L3 | [GARDEN](@/glossary/garden.md) Sync | Legacy knowledge integration |
| **inject-specialist** | L2 | Code Injection | Cross-platform adaptation |
| **migrate-expert** | L2 | Migration | Legacy system migration |

## Key Capabilities

### MCP Server Integration

14+ integrated MCP servers:

| Server | Priority | Tools | Function |
|--------|----------|-------|----------|
| **prismatic-mcp** | P1 | 27 | Native Prismatic tools |
| **context7** | P2 | 5 | Context management |
| **filesystem** | P2 | 8 | File operations |
| **github** | P2 | 15 | GitHub integration |
| **postgres** | P2 | 6 | Database operations |
| **memory** | P3 | 4 | Persistent memory |
| **[meilisearch](@/glossary/meilisearch.md)** | P3 | 5 | Search integration |

### GARDEN Legacy Integration

GARDEN manages 116 legacy repositories with 20+ years of accumulated knowledge:

| Tier | Repos | Example | Value |
|------|-------|---------|-------|
| T1 Production | 8 | sig, prismatic | Core [OSINT](@/glossary/osint.md), AI |
| T2 Active | 12 | kuzu-ex, crisstal | Graph DB, ML |
| T3 Libraries | 25 | simple_geocoder | Utilities |
| T4 Archive | 45 | prismatic-legacy | 1,302 files |
| T5 R&D | 26 | comtesse | Rust prototypes |

### Pattern Extraction

```
Legacy Repo → Analysis → Pattern ID → Adaptation → Integration
     ↓           ↓          ↓            ↓           ↓
  Source     AST Parse   55+ Known   Modernize    Prismatic
  Code       Semantic    Patterns    to Elixir    Native
             Index
```

### Injection Pipeline

```elixir
# Inject pattern from legacy codebase
{:ok, module} = Prismatic.Inject.from_garden(
  source: "sig/providers/breached.ex",
  target: "apps/prismatic_osint/lib/providers/",
  adapt: [:elixir_1_19, :otp_27, :phoenix_1_7]
)
```

## Integration Points

- **External APIs**: [Rate limiting](@/glossary/rate-limiting.md), retry logic
- **Databases**: [PostgreSQL](@/glossary/postgresql.md), [KuzuDB](@/glossary/kuzudb.md), Meilisearch
- **Message Queues**: [Broadway](@/glossary/broadway.md), [GenStage](@/glossary/genstage.md)
- **Cache**: [ETS](@/glossary/ets.md), [Redis](@/glossary/redis.md)

## Commands

| Command | Description | Authority |
|---------|-------------|-----------|
| `/integrate` | Plan integration architecture | L3 |
| `/mcp` | MCP server management | L2+ |
| `/inject` | Legacy code adaptation | L3 |
| `/garden-sync` | Sync GARDEN repositories | L2+ |
| `/gardener` | GARDEN orchestration | L3 |
| `/migrate` | System migration | L3 |
