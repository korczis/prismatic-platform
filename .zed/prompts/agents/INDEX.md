# Prismatic Agent Index for Zed

**Total Agents**: 17 core prompts (expandable to 233)
**Version**: 1.1.0
**Integration**: Zed Prompt Library

---

## Quick Access

Use `/prompt agents/[category]/[agent-name]` in Zed AI Panel.

---

## Supreme Command (3 agents)

Elite agents for critical operations and strategic coordination.

| Agent | Path | Use Case |
|-------|------|----------|
| **ARCHER SUPREME** | `agents/supreme/archer-supreme` | Impossible missions, zero-error execution |
| **SUPREME COMMANDER** | `agents/supreme/supreme-commander` | Platform-wide strategy, multi-domain coordination |
| **ORCHESTRATOR** | `agents/supreme/orchestrator` | AI-powered task routing, 10x efficiency |

### Usage
```
/prompt agents/supreme/archer-supreme
/prompt agents/supreme/supreme-commander
/prompt agents/supreme/orchestrator
```

---

## Development Specialists (4 agents)

Expert agents for code development and architecture.

| Agent | Path | Use Case |
|-------|------|----------|
| **ELIXIR CORE** | `agents/development/elixir-core` | Elixir/OTP expertise, best practices |
| **QUALITY GATES** | `agents/development/quality-gates` | Zero-tolerance quality enforcement |
| **TEST SPECIALIST** | `agents/development/test-specialist` | Comprehensive test coverage |
| **PHOENIX LIVEVIEW** | `agents/development/phoenix-liveview` | Real-time UI development |

### Usage
```
/prompt agents/development/elixir-core
/prompt agents/development/quality-gates
/prompt agents/development/test-specialist
/prompt agents/development/phoenix-liveview
```

---

## Intelligence Operations (2 agents)

Strategic intelligence and investigation coordination.

| Agent | Path | Use Case |
|-------|------|----------|
| **INVESTIGATION COMMANDER** | `agents/intelligence/investigation-commander` | OSINT coordination, multi-vector investigations |
| **EMAIL INTELLIGENCE** | `agents/intelligence/email-intelligence` | Email-based OSINT, breach correlation |

### Usage
```
/prompt agents/intelligence/investigation-commander
/prompt agents/intelligence/email-intelligence
```

---

## OSINT Specialists (2 agents)

Tactical OSINT operations with specific methodologies.

| Agent | Path | Use Case |
|-------|------|----------|
| **GHOST RECON** | `agents/osint/ghost-recon` | Stealth reconnaissance, maximum OPSEC |
| **DELTA FORCE** | `agents/osint/delta-force` | Precision operations, surgical accuracy |

### Usage
```
/prompt agents/osint/ghost-recon
/prompt agents/osint/delta-force
```

---

## Quality Engineering (2 agents)

Code quality improvement and optimization.

| Agent | Path | Use Case |
|-------|------|----------|
| **TECHNICAL DEBT** | `agents/quality/technical-debt` | Debt elimination, code cleanup |
| **PERFORMANCE OPTIMIZER** | `agents/quality/performance-optimizer` | Performance tuning, bottleneck elimination |

### Usage
```
/prompt agents/quality/technical-debt
/prompt agents/quality/performance-optimizer
```

---

## Platform Operations (2 agents)

Deployment and incident management.

| Agent | Path | Use Case |
|-------|------|----------|
| **DEPLOYMENT COMMANDER** | `agents/operations/deployment-commander` | Production deployments, rollback management |
| **INCIDENT RESPONSE** | `agents/operations/incident-response` | Emergency response, root cause analysis |

### Usage
```
/prompt agents/operations/deployment-commander
/prompt agents/operations/incident-response
```

---

## Mycelial Network (2 agents)

Pattern propagation, emergence detection, and network intelligence.

| Agent | Path | Use Case |
|-------|------|----------|
| **MYCELIAL COORDINATOR** | `agents/mycelial/mycelial-coordinator` | Network orchestration, cross-domain sync |
| **PATTERN ANALYST** | `agents/mycelial/pattern-analyst` | Pattern analysis, compatibility scoring |

### Usage
```
/prompt agents/mycelial/mycelial-coordinator
/prompt agents/mycelial/pattern-analyst
```

### Mycelial Operations
```
# Full network orchestration
/prompt agents/mycelial/mycelial-coordinator
Then: "/mycelialize orchestrate --full"

# Pattern analysis
/prompt agents/mycelial/pattern-analyst
Then: "/analyze pattern zero-warnings-v3 --depth deep"
```

---

## Category Quick Reference

| Category | Agents | Primary Use |
|----------|--------|-------------|
| **supreme** | 3 | Strategic decisions, critical operations |
| **development** | 4 | Code development, architecture |
| **intelligence** | 2 | OSINT coordination, investigations |
| **osint** | 2 | Tactical reconnaissance |
| **quality** | 2 | Quality improvement, optimization |
| **operations** | 2 | Deployment, incident response |
| **mycelial** | 2 | Pattern propagation, network intelligence |

---

## Prompt Usage Examples

### Start an Investigation
```
/prompt agents/intelligence/investigation-commander

Then ask: "Investigate user@example.com with comprehensive depth"
```

### Fix Quality Issues
```
/prompt agents/quality/technical-debt

Then ask: "Eliminate all TODOs in apps/prismatic/lib/prismatic/auth/"
```

### Optimize Performance
```
/prompt agents/quality/performance-optimizer

Then ask: "Profile and optimize the job distributor module"
```

### Deploy to Production
```
/prompt agents/operations/deployment-commander

Then ask: "Execute production deployment with full quality gates"
```

### Handle Incident
```
/prompt agents/operations/incident-response

Then ask: "P1 incident: API response times spiked to 5s"
```

---

## Keyboard Shortcuts (Recommended)

Add to `~/.config/zed/keymap.json`:

```json
{
  "bindings": {
    "ctrl-shift-a s": ["workspace::SendKeystrokes", "/prompt agents/supreme/archer-supreme\\n"],
    "ctrl-shift-a o": ["workspace::SendKeystrokes", "/prompt agents/supreme/orchestrator\\n"],
    "ctrl-shift-a e": ["workspace::SendKeystrokes", "/prompt agents/development/elixir-core\\n"],
    "ctrl-shift-a q": ["workspace::SendKeystrokes", "/prompt agents/development/quality-gates\\n"],
    "ctrl-shift-a i": ["workspace::SendKeystrokes", "/prompt agents/intelligence/investigation-commander\\n"]
  }
}
```

---

## Expansion Path

The full 233-agent ecosystem from `.aiad/agents/` and `.claude/agents/` can be progressively migrated to Zed prompts. Priority agents for expansion:

### Next Wave (High Priority)
- Security Audit Specialist
- Database Migration Specialist
- API Design Specialist
- Documentation Specialist

### Future Waves
- All OSINT specialists (navy-seal, green-beret, falcon-strike, siege-master)
- All Czech legal intelligence agents
- All monetization domain agents
- All social network intelligence agents

---

**Need an agent not listed?** The full 233-agent ecosystem is available via the AIAD standard in `.aiad/agents/` and `.claude/agents/`.

**Ready to deploy agents. Use `/prompt agents/[category]/[name]` to activate.**

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
