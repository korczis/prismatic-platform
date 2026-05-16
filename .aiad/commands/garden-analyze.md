
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/garden-analyze`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /garden-analyze - Command Specification

**Command**: `/garden-analyze` **Agent**: `garden-analyzer` **Category**: development **Priority**:
normal

## Description

Deep analysis of garden repositories with pattern detection, architecture assessment, dependency
mapping, and evolution tracking across 20+ years of development history.

## Command Specification

`command-spec yaml command-spec: id: "garden-analyze" name: "/garden-analyze" version: "1.0.0" agent: "garden-analyzer" invocation: prefix: "/" argument_hint: "[TARGET] [--type=TYPE] [--depth=DEPTH] [--output=FORMAT]" model: "claude-opus-4.5" tools: [Task, Read, Grep, Glob, Bash] parameters: - name: "target" position: 1 required: true type: "string" description: "Target (all, repo name, pattern name, or 'dependencies'/'evolution')" - name: "type" flag: "--type" required: false type: "string" description: "Analysis type (patterns, architecture, dependencies, evolution, metrics)" - name: "depth" flag: "--depth" required: false type: "string" default: "medium" description: "Analysis depth (shallow, medium, deep)" - name: "output" flag: "--output" required: false type: "string" default: "summary" description: "Output format (summary, detailed, json, graph)" metadata: category: "development" priority: "normal" source: ".aiad/commands/garden-analyze.cmd.md" created_at: "2025-12-15" aiad_version: "1.0.0"`

## Analysis Types

### Pattern Analysis (`--type=patterns`) Discover recurring code patterns across repositories.

### Architecture Analysis (`--type=architecture`) Understand high-level structure and design
decisions.

### Dependency Analysis (`--type=dependencies`) Map internal and external dependency relationships.

### Evolution Analysis (`--type=evolution`) Track how code evolved over 20+ years.

### Metrics Analysis (`--type=metrics`) Collect quantitative code metrics.

## Usage Examples

### Analyze All Repositories

```bash
/garden-analyze all --depth=medium

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

Output:

```
Garden Analysis Report
======================

Repositories Analyzed: 12
Total Elixir Files: ~2,900
Analysis Depth: medium

Repository Summary:
| Repository | Files | Status | Quality |
|------------|-------|--------|---------|
| sig | 770 | Production | A |
| prismatic-legacy | 1,302 | Archived | B |
| platform | 331 | Archived | B |
| prismatic | 179 | Production | A |
| crisstal | 114 | Beta | B+ |
| code-weaver | 87 | Beta | A- |
| hydra | 29 | Archived | C |
| prismatic-scrapper | ~20 | Alpha | B |
| simple_geocoder | ~15 | Complete | A |
| comtesse | Rust | Alpha | B+ |
| GHT | Legal | Complete | - |
| prismatic-platform-aiad | Ref | Active | - |

Top Patterns Found:
1. GenServer state management (12 repos)
2. Phoenix LiveView forms (8 repos)
3. Behaviour-based extensibility (6 repos)
4. Blackboard coordination (3 repos)
5. Multi-level caching (4 repos)

Recommendations:
- Extract blackboard from sig (highest value)
- Consolidate caching patterns
- Port OSINT providers to platform
```

### Analyze Specific Pattern

```bash
/garden-analyze pattern "GenServer" --depth=deep
```

Output:

```
Pattern Analysis: GenServer
===========================

Found in: 9 repositories
Total implementations: 47

Variants Identified:

1. Basic GenServer (15 occurrences)
   - Simple state container
   - Found in: all repos
   - Example: garden/hydra/lib/hydra/worker.ex

2. State Machine (8 occurrences)
   - FSM with transitions
   - Found in: sig, prismatic, code-weaver
   - Example: garden/sig/lib/sig/state_machine.ex

3. Registry-based (6 occurrences)
   - Dynamic process lookup
   - Found in: sig, code-weaver
   - Example: garden/sig/lib/sig/registry.ex

4. Pooled Worker (4 occurrences)
   - Worker pool pattern
   - Found in: prismatic-legacy, crisstal
   - Example: garden/prismatic-legacy/lib/prismatic/workers/

Best Practice Recommendation:
Use registry-based pattern from sig for new implementations.
```

### Analyze Dependencies

```bash
/garden-analyze dependencies --output=graph
```

Output:

```
Dependency Analysis
===================

External Dependencies (Common):
├── phoenix (8 repos)
│   └── 1.7.x - 1.8.x
├── ecto_sql (6 repos)
│   └── 3.x
├── nebulex (4 repos)
│   └── 2.x
├── cachex (4 repos)
│   └── 3.6.x
└── libcluster (4 repos)
    └── 3.x

Dependency Conflicts:
⚠️ phoenix: sig uses 1.8.0, others use 1.7.x
⚠️ phoenix_live_view: versions range 0.18 to 1.1

Internal Dependencies:
prismatic-platform
├── can extract from: sig, prismatic, code-weaver
├── compatible with: prismatic-legacy (with adaptation)
└── incompatible: hydra (too old)

Graph exported to: garden/DEPENDENCY_GRAPH.md
```

### Analyze Evolution

```bash
/garden-analyze evolution --timeline
```

Output:

```
Evolution Timeline: 2015-2025
=============================

2015-2017: Foundation Era
├── hydra: First distributed Elixir project
├── platform: Multi-app experiments
└── Technologies: Phoenix 1.2, Distillery

2018-2020: AI Exploration Era
├── prismatic-legacy: AI/LLM integration begins
├── Features: OpenAI, NLP, Browser automation
└── Technologies: Phoenix 1.4, LiveView 0.x

2021-2022: Specialization Era
├── code-weaver: LSP development
├── crisstal: Web scraping focus
└── Technologies: Bumblebee, Broadway

2023-2024: Consolidation Era
├── prismatic: Current umbrella architecture
├── sig: Comprehensive OSINT platform
└── Technologies: Phoenix 1.7-1.8, LiveView 1.x

2025: Unification Era
├── prismatic-platform: 47-app umbrella
├── garden: Legacy integration
└── AIAD: AI-Assisted Development standard

Key Evolution Patterns:
- GenServer: Basic → State machines → Blackboard
- Phoenix: 1.2 → 1.7 → 1.8 (all migrations)
- AI: OpenAI API → Middleware → Multi-agent
- Testing: ExUnit → Property-based → Contract
```

### Analyze Repository Metrics

```bash
/garden-analyze sig --type=metrics --depth=deep
```

Output:

```
Metrics Analysis: sig
=====================

Code Metrics:
├── Total files: 770 .ex
├── Total lines: ~45,000
├── Modules: 312
├── Functions: ~2,400
├── Avg module size: 145 lines
└── Test files: 89

Quality Metrics:
├── Dialyzer: Clean
├── Credo: 0 issues
├── Test coverage: ~85%
└── Documentation: 78% modules documented

Complexity Metrics:
├── Avg cyclomatic complexity: 4.2
├── Max complexity: 18 (negotiation module)
├── Coupling: Low-Medium
└── Cohesion: High

Dependencies:
├── External: 34
├── Internal modules: 312
└── Circular deps: 0

Architecture:
├── Layers: 4 (Web, Application, Domain, Infrastructure)
├── Bounded contexts: 8
└── Interface stability: High
```

## Output Formats

### Summary (Default) Concise overview with key findings.

### Detailed Full analysis with code examples.

### JSON Machine-readable structured output.

### Graph Visual dependency/evolution graphs.

## Related Commands

- `/garden-explore` - Interactive exploration - `/garden-extract` - Extract components -
`/garden-search` - Quick pattern search - `/garden-sync` - Update repositories

---

**Classification**: Development Analysis **Doctrine**: Prismatic Neuroevolution **Status**:
Production Ready **Last Updated**: 2025-12-15

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
