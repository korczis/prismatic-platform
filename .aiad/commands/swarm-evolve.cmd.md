# /swarm-evolve Command

```command-spec
id: swarm-evolve
name: Swarm Evolution
version: 1.0.0
category: autonomous-evolution
status: active

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Synopsis

```
/swarm-evolve [subcommand] [options]
```

## Description

Multi-agent swarm coordination for intelligent autonomous platform evolution. Orchestrates specialized evolution agents (Code Quality, Performance, Security, Architecture, Testing) working in parallel while maintaining harmony and avoiding conflicts.

## Subcommands

### start

Start a swarm evolution cycle.

```
/swarm-evolve start [--agents TYPES] [--target PATTERN] [--priority LEVEL]
```

**Options:**
- `--agents`: Comma-separated agent types (default: all)
- `--target`: Module pattern to target (default: "Prismatic.*")
- `--priority`: Evolution priority (low, normal, high, critical)
- `--max-changes`: Maximum changes per cycle (default: 10)
- `--quality-floor`: Minimum quality score (default: 100)

**Example:**
```
/swarm-evolve start --agents code_quality,performance --target "PrismaticStorage.*" --priority high
```

### status

Get current swarm status and metrics.

```
/swarm-evolve status [--verbose]
```

**Options:**
- `--verbose`: Show detailed agent metrics

**Example:**
```
/swarm-evolve status --verbose
```

### insights

Get collective intelligence insights from the swarm.

```
/swarm-evolve insights [--type TYPE]
```

**Options:**
- `--type`: Insight type (hot-spots, synergies, patterns, all)

**Example:**
```
/swarm-evolve insights --type synergies
```

### deposit

Deposit a pheromone trail to guide agent attention.

```
/swarm-evolve deposit LOCATION TYPE STRENGTH [--reason REASON]
```

**Arguments:**
- `LOCATION`: File or pattern to mark
- `TYPE`: Pheromone type (see types below)
- `STRENGTH`: Signal strength (0.0-1.0)

**Pheromone Types:**
- `high_priority` - Urgent improvement area
- `quality_issue` - Code quality problem
- `performance_bottleneck` - Speed/memory issue
- `security_concern` - Vulnerability alert
- `architecture_smell` - Structural problem
- `test_gap` - Coverage deficiency
- `synergy_opportunity` - Cross-agent opportunity
- `success_pattern` - Proven pattern

**Example:**
```
/swarm-evolve deposit "lib/prismatic/agents/*.ex" performance_bottleneck 0.8 --reason "Memory leak detected"
```

### conflicts

Manage proposal conflicts.

```
/swarm-evolve conflicts [--status STATUS] [--resolve ID VOTE]
```

**Options:**
- `--status`: Filter by status (pending, voting, resolved, deferred)
- `--resolve`: Vote on conflict (ID + approve/reject)

**Example:**
```
/swarm-evolve conflicts --status pending
/swarm-evolve conflicts --resolve conflict-abc123 approve
```

### proposals

View and manage improvement proposals.

```
/swarm-evolve proposals [--status STATUS] [--agent TYPE]
```

**Options:**
- `--status`: Filter by status (pending, applied)
- `--agent`: Filter by agent type

**Example:**
```
/swarm-evolve proposals --status pending --agent security
```

### agents

Manage evolution agents.

```
/swarm-evolve agents [--activate TYPES] [--deactivate TYPES] [--list]
```

**Options:**
- `--activate`: Activate agent types
- `--deactivate`: Deactivate agent types
- `--list`: List all agents with status

**Agent Types:**
- `code_quality` - Maintainability, readability, standards
- `performance` - Speed, memory, efficiency
- `security` - Vulnerabilities, hardening, compliance
- `architecture` - Patterns, structure, coupling
- `testing` - Coverage, quality, edge cases

**Example:**
```
/swarm-evolve agents --activate code_quality,security
/swarm-evolve agents --list
```

### knowledge

Access swarm knowledge base.

```
/swarm-evolve knowledge [--patterns] [--successes] [--graph]
```

**Options:**
- `--patterns`: Show pattern library
- `--successes`: Show success registry
- `--graph`: Show knowledge graph stats

**Example:**
```
/swarm-evolve knowledge --patterns
```

## Usage Examples

### Quick Start
```
/swarm-evolve start
```
Starts evolution with all agents on default configuration.

### Targeted Performance Improvement
```
/swarm-evolve deposit "apps/prismatic_storage/**/*.ex" performance_bottleneck 0.9
/swarm-evolve agents --activate performance,architecture
/swarm-evolve start --target "PrismaticStorage.*" --priority high
```

### Security Audit Cycle
```
/swarm-evolve agents --activate security,code_quality
/swarm-evolve start --target "Prismatic.Auth.*,Prismatic.Guard.*" --priority critical
/swarm-evolve insights --type hot-spots
```

### Monitor Active Evolution
```
/swarm-evolve status --verbose
/swarm-evolve proposals --status pending
/swarm-evolve conflicts --status pending
```

### Full Swarm Orchestration
```
# Activate all agents
/swarm-evolve agents --activate code_quality,performance,security,architecture,testing

# Mark priority areas
/swarm-evolve deposit "lib/prismatic/agents/*.ex" quality_issue 0.7
/swarm-evolve deposit "lib/prismatic/storage/*.ex" performance_bottleneck 0.8

# Start evolution
/swarm-evolve start --priority high --max-changes 20

# Monitor
/swarm-evolve status
/swarm-evolve insights --type all
```

## Output Format

### Status Output
```
SWARM EVOLUTION STATUS
======================
Swarm ID: swarm-evo-abc123
Uptime: 1h 23m 45s
Evolution Cycles: 7

AGENTS
------
Code Quality:   2 active (15 proposals, 12 applied)
Performance:    1 active (8 proposals, 6 applied)
Security:       1 idle (5 proposals, 5 applied)
Architecture:   1 active (10 proposals, 7 applied)
Testing:        1 idle (3 proposals, 2 applied)

COORDINATION
------------
Pheromone Trails: 23 active
Pending Proposals: 8
Active Conflicts: 2
Patterns Discovered: 15
```

### Insights Output
```
COLLECTIVE INSIGHTS
===================

HOT SPOTS (High Pheromone Concentration)
----------------------------------------
1. lib/prismatic/agents/memory.ex [performance] 0.92
2. lib/prismatic/auth/guard.ex [security] 0.85
3. lib/prismatic/storage/ecto.ex [architecture] 0.78

SYNERGY OPPORTUNITIES
---------------------
1. Code Quality + Testing
   Overlap: test/**/*.exs
   Benefit: 0.75
   Suggestion: Improve test coverage for quality-flagged modules

2. Performance + Architecture
   Overlap: lib/**/coordinator*.ex
   Benefit: 0.68
   Suggestion: Refactor architecture for performance bottlenecks
```

## Integration

### With /orchestrate
```
/orchestrate "Start swarm evolution focusing on performance"
```

### With /evolve
```
/evolve --mode swarm --agents performance,architecture
```

### With SEADF
```
mix seadf evolve swarm
```

## Constraints

### Quality Protection
- Maintains 100/100 quality score
- Zero compilation warnings
- All tests must pass
- No regressions allowed

### Safety Protocols
- All changes reversible
- Pre-commit validation required
- Rollback capability enabled
- Full audit trail maintained

## Related Commands

- `/evolve` - General evolution command
- `/orchestrate` - Supreme coordination
- `/seadf` - SEADF framework commands
- `/quality-guardian` - Quality monitoring

## See Also

- [Swarm Evolution Coordinator Agent](.aiad/agents/swarm-evolution-coordinator.agent.md)
- [SEADF Documentation](.claude/session-context/LATEST_SESSION.md)
- [Quality Enforcement Protocol](.claude/protocols/QUALITY_ENFORCEMENT.md)

---

**Version**: 1.0.0
**Last Updated**: 2025-12-16
**Status**: Production Ready

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
