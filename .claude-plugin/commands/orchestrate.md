---
description: AI-powered task orchestration with 10x efficiency - routes to optimal agents
---

# /orchestrate Command

**Supreme Coordinator** - Intelligent task routing to 335 specialized agents.

## Usage

```
/orchestrate <task_description>
```

## What It Does

1. **Analyzes** your task using NLP classification
2. **Routes** to optimal agent(s) from 14 domains
3. **Coordinates** multi-agent workflows when needed
4. **Reports** progress with real-time updates

## Available Domains

| Domain | Agents | Description |
|--------|--------|-------------|
| Architecture | 24 | System design, patterns |
| Code | 45 | Implementation, refactoring |
| Testing | 18 | Unit, integration, E2E |
| Quality | 32 | Credo, Dialyzer, gates |
| Security | 15 | OSINT, scanning, audit |
| DevOps | 22 | CI/CD, deployment |
| Documentation | 12 | Docs, ADRs, guides |
| Performance | 16 | Profiling, optimization |
| Intelligence | 28 | OSINT, reconnaissance |
| GARDEN | 8 | Legacy code cultivation |

## Examples

```
/orchestrate fix the failing tests in prismatic_web
/orchestrate implement visitor tracking with KuzuDB
/orchestrate optimize database queries in storage adapter
/orchestrate investigate the authentication flow
```

## Priority Routing

- **P0 Emergency**: Direct to emergency response
- **P1 Critical**: Immediate specialized agent
- **P2 High**: Standard orchestration
- **P3 Normal**: Queue-based processing

## Integration

Works with:
- AIAD agents (`.aiad/agents/`)
- MCP servers (14+ active)
- Quality gates (`mix quality.gates`)
- Session context preservation

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
