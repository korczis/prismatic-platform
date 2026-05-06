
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

**MANDATORY FIRST ACTION** (binding for `/gardener`):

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


# /gardener - Supreme Garden Orchestration Command

**Command**: `/gardener` **Agent**: `gardener-supreme` **Category**: supreme-coordination
**Priority**: critical

## Description

Supreme orchestration command for all garden-related operations across 12 repositories representing
20+ years of programming history. Central command for sync, explore, extract, analyze, consolidate,
and cultivate operations.

## Command Specification

`command-spec yaml command-spec: id: "gardener" name: "/gardener" version: "1.0.0" agent: "gardener-supreme" invocation: prefix: "/" argument_hint: "[ACTION] [TARGET] [OPTIONS]" model: "claude-opus-4.5" tools: [Task, WebFetch, Read, Write, Edit, Bash, Grep, Glob] parameters: - name: "action" position: 1 required: true type: "string" description: "Action (sync|explore|extract|analyze|consolidate|cultivate|status)" - name: "target" position: 2 required: false type: "string" description: "Target repository, component, or pattern" - name: "from" flag: "--from" required: false type: "string" description: "Source repository for extraction" - name: "to" flag: "--to" required: false type: "string" description: "Target app for integration" - name: "depth" flag: "--depth" required: false type: "string" default: "medium" description: "Analysis depth (shallow, medium, deep)" - name: "scope" flag: "--scope" required: false type: "string" default: "all" description: "Operation scope" metadata: category: "supreme-coordination" priority: "critical" source: ".aiad/commands/gardener.cmd.md" created_at: "2025-12-15" aiad_version: "1.0.0"`

## Actions

### SYNC - Repository Synchronization

```bash
/gardener sync                    # Status of all repos
/gardener sync all               # Sync all repositories
/gardener sync sig               # Sync specific repo

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

### EXPLORE - Deep Exploration

```bash
/gardener explore "GenServer"    # Explore pattern
/gardener explore authentication # Explore topic
/gardener explore --depth=deep   # Deep exploration
```

### EXTRACT - Component Extraction

```bash
/gardener extract blackboard     # Auto-detect source
/gardener extract llm_middleware --from=prismatic
/gardener extract osint_providers --from=sig --to=apps/prismatic_osint
```

### ANALYZE - Deep Analysis

```bash
/gardener analyze all            # Full analysis
/gardener analyze sig            # Specific repo
/gardener analyze patterns       # Pattern analysis
/gardener analyze evolution      # Evolution tracking
/gardener analyze dependencies   # Dependency mapping
```

### CONSOLIDATE - Pattern Consolidation

```bash
/gardener consolidate caching    # Unify caching patterns
/gardener consolidate genserver  # Standardize GenServer
```

### CULTIVATE - Continuous Improvement

```bash
/gardener cultivate              # Full cycle
/gardener cultivate --scope=extraction
```

### STATUS - Garden Status

```bash
/gardener status                 # Overall status
/gardener status components      # Extractable components
/gardener status knowledge       # Knowledge base status
```

## Garden Portfolio

```
Repository          Files   Status      Value
─────────────────────────────────────────────
sig                 770     Production  ★★★★★
prismatic-legacy    1,302   Archive     ★★★★☆
platform            331     Archive     ★★★☆☆
prismatic           179     Production  ★★★★☆
crisstal            114     Beta        ★★★☆☆
code-weaver         87      Beta        ★★★★☆
hydra               29      Archive     ★★☆☆☆
prismatic-scrapper  ~20     Alpha       ★★☆☆☆
simple_geocoder     ~15     Complete    ★★★☆☆
comtesse            Rust    Alpha       ★★★☆☆
GHT                 Legal   Published   ★☆☆☆☆
prismatic-platform-aiad  Ref Active    ★★★★☆
─────────────────────────────────────────────
TOTAL               ~2,900  12 repos    20+ years
```

## Extractable Components

### Ready (Tier 1) | Component | Source | Complexity | |-----------|--------|------------| |
blackboard | sig | Medium | | llm_middleware | prismatic | Low | | osint_providers | sig | High | |
adr_management | sig | Low | | multi_level_cache | platform | Low |

### Adaptation Required (Tier 2) | Component | Source | Complexity |
|-----------|--------|------------| | hugging_face_client | prismatic-legacy | Medium | |
nlp_framework | prismatic-legacy | Medium | | lsp_server | code-weaver | High | | chat_commands |
prismatic-legacy | Medium |

## Usage Examples

### Weekly Maintenance

```bash
/gardener sync all
/gardener analyze all --type=metrics
/gardener status knowledge
```

### Component Extraction Flow

```bash
/gardener explore "blackboard architecture"
/gardener extract blackboard --preview
/gardener extract blackboard --from=sig --to=apps/prismatic_agents
/gardener analyze dependencies
```

### Full Cultivation Cycle

```bash
/gardener cultivate --scope=all
```

This executes: 1. Sync all repositories 2. Analyze for new patterns 3. Identify extraction
opportunities 4. Execute pending extractions 5. Validate quality gates 6. Update knowledge base 7.
Generate cultivation report

### Discovery Session

```bash
/gardener status
/gardener explore "what patterns exist for rate limiting"
/gardener analyze patterns --depth=deep
```

## Subordinate Commands

The gardener orchestrates these specialized commands:

| Command | Purpose | Agent | |---------|---------|-------| | `/garden-explore` | Deep exploration |
garden-explorer | | `/garden-extract` | Code extraction | garden-extractor | | `/garden-analyze` |
Pattern analysis | garden-analyzer | | `/garden-search` | Quick search | garden-explorer | |
`/garden-sync` | Repository sync | garden-explorer | | `/garden-inspire` | Inspiration |
garden-explorer |

## Output Formats

### Status Report

```
Garden Status Report
====================
Repositories: 12 (2 production, 4 beta, 4 archive, 2 other)
Last Sync: 2025-12-15 01:45 UTC
Patterns Identified: 47
Components Extracted: 0/9
Knowledge Coverage: 85%

Pending Actions:
- [ ] Extract blackboard (high priority)
- [ ] Consolidate caching patterns
- [ ] Update evolution timeline
```

### Cultivation Report

```
Cultivation Cycle Complete
==========================
Duration: 45 minutes
Repositories Synced: 12/12
Patterns Analyzed: 47
New Patterns Found: 3
Components Extracted: 2
Quality Gates: PASS

Extracted:
- blackboard → apps/prismatic_agents ✓
- llm_middleware → apps/prismatic_llm ✓

Knowledge Base Updated: Yes
Next Cycle Recommended: 7 days
```

---

**Classification**: Supreme Command **Doctrine**: Prismatic Neuroevolution **Status**: Production
Ready **Last Updated**: 2025-12-15

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
