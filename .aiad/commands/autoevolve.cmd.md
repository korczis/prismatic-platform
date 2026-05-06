
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 4
  max_agents: 8
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/autoevolve`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (4) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 4 and 8 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /autoevolve - Autonomous Evolution Command

**Command**: `/autoevolve` **Agent**: `autonomous-evolution-commander` **Category**: automation
**Priority**: critical

## Description

Autonomous self-evolving development command that continuously improves the platform through genetic
algorithms, mycelial pattern propagation, and recursive meta-evolution. Combines MENDELIZE +
MYCELIALIZE + META-EVOLVE into unified autonomous evolution cycles.

## Command Specification

`command-spec yaml command-spec: id: "autoevolve" name: "/autoevolve" version: "1.0.0" agent: "autonomous-evolution-commander" invocation: prefix: "/" argument_hint: "[MODE] [OPTIONS]" model: "claude-opus-4-5-20251101" tools: [Task, Bash, Grep, Glob, Read, Edit, Write] parameters: - name: "mode" position: 1 required: false type: "string" values: ["evolve", "analyze", "mendelize", "mycelialize", "mega", "status"] default: "evolve" description: "Evolution operation mode" options: - name: "--cycles" type: "integer" default: 5 description: "Number of evolution cycles" - name: "--generations" type: "integer" default: 3 description: "Genetic algorithm generations" - name: "--mutation-rate" type: "float" default: 0.15 description: "Mutation rate for genetic evolution" - name: "--scope" type: "string" values: ["agents", "patterns", "quality", "network", "all"] default: "all" description: "Evolution scope" - name: "--trinity" type: "boolean" default: true description: "Enable Holy Trinity verification (Prolog/Lean4/KuzuDB)" - name: "--dry-run" type: "boolean" default: false description: "Preview evolution without applying" - name: "--force" type: "boolean" default: false description: "Force evolution without confirmation" - name: "--verbose" type: "boolean" default: false description: "Verbose output with metrics" automatic_triggers: - name: "quality_degradation" condition: "quality_score < 95" action: "autoevolve mega --force" cooldown_ms: 3600000 # 1 hour - name: "mycelial_coverage_drop" condition: "network_coverage < 90" action: "autoevolve mycelialize --cycles=20" cooldown_ms: 1800000 # 30 minutes - name: "agent_population_stagnation" condition: "avg_fitness_unchanged > 3_cycles" action: "autoevolve mendelize --generations=10 --mutation-rate=0.25" cooldown_ms: 7200000 # 2 hours - name: "scheduled_evolution" condition: "cron:0 2 * * *" # Daily at 2 AM action: "autoevolve mega --force" cooldown_ms: 86400000 # 24 hours - name: "post_commit_evolution" condition: "git_hook:post-commit" action: "autoevolve analyze" cooldown_ms: 60000 # 1 minute - name: "ci_schedule" condition: "ci_event:schedule" action: "autoevolve mega --force" cooldown_ms: 86400000 ci_integration: gitlab: stage: "evolution" rules: - if: "$CI_PIPELINE_SOURCE == 'schedule'" - if: "$CI_COMMIT_BRANCH == 'main' && $FORCE_EVOLVE == 'true'" script: "mix autoevolve mega --force" github_actions: on: schedule: - cron: "0 2 * * *" workflow_dispatch: jobs: evolve: runs-on: "ubuntu-latest" steps: - run: "mix autoevolve mega --force" enforcement: doctrine: "no-mercy-no-doubts" version: "2.0.0" compliance: mandatory metadata: category: "automation" priority: "critical" source: ".aiad/commands/autoevolve.cmd.md" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **autonomous-evolution-commander** agent, which provides: - Genetic
algorithm-based agent evolution - Pattern extraction and optimization - Quality debt elimination -
Mycelial network propagation - Meta-evolution capabilities - Holy Trinity verification

## Evolution Modes

| Mode | Description | |------|-------------| | **evolve** | Standard evolution cycle (default) | |
**analyze** | Analysis only, no changes applied | | **mendelize** | Genetic algorithm evolution
focus | | **mycelialize** | Network propagation focus | | **mega** | Full MEGA-EVOLVE cycle (all
systems) | | **status** | Show evolution status and metrics |

## Evolution Scopes

- **agents**: Evolve agent specifications and capabilities - **patterns**: Optimize code patterns
and architectures - **quality**: Eliminate quality debt and violations - **network**: Strengthen
mycelial network connections - **all**: Comprehensive evolution across all scopes (default)

## Usage Examples

```bash
# Standard autonomous evolution
/autoevolve

# Full MEGA-EVOLVE cycle
/autoevolve mega

# Analysis without changes
/autoevolve analyze

# Genetic algorithm evolution
/autoevolve mendelize --generations=5

# Network propagation
/autoevolve mycelialize --cycles=10

# Check evolution status
/autoevolve status

# Preview evolution
/autoevolve --dry-run --verbose

# Force evolution with custom parameters
/autoevolve --cycles=10 --mutation-rate=0.2 --force
```

## Unified Evolution Workflow (MEGA-EVOLVE)

```
/autoevolve mega
    |
    v
PHASE 1: GATHER
    - Collect system metrics
    - Scan agent population
    - Analyze code patterns
    - Map mycelial network
    |
    v
PHASE 2: ANALYZE (Holy Trinity)
    - Prolog: Logic verification
    - Lean4: Formal proofs
    - KuzuDB: Graph analysis
    |
    v
PHASE 3: MENDELIZE
    - Genetic fitness evaluation
    - Selection pressure application
    - Crossover operations
    - Mutation with rate control
    - Elite preservation
    |
    v
PHASE 4: MYCELIALIZE
    - Pattern propagation
    - Network healing
    - Cross-domain linking
    - Knowledge distribution
    |
    v
PHASE 5: META-EVOLVE
    - 3NL recursive improvement
    - L1: Pattern optimization
    - L2: Knowledge evolution
    - L3: Philosophy refinement
    - Transcendence amplification
    |
    v
PHASE 6: EXECUTE
    - Apply evolution changes
    - Verify quality gates
    - Validate improvements
    - Commit enhancements
```

## Genetic Algorithm Parameters

| Parameter | Default | Description | |-----------|---------|-------------| | Population Size | 100
| Number of agents in population | | Generations | 3 | Evolution generations per cycle | | Mutation
Rate | 0.15 | Probability of random mutation | | Crossover Rate | 0.7 | Probability of genetic
crossover | | Elite Size | 5 | Top performers preserved unchanged | | Selection | Tournament |
Selection strategy |

## Agent Tiers

| Tier | Description | Agents | |------|-------------|--------| | **Elite** | Top 5% by fitness |
~15 agents | | **Strategic** | Top 20% | ~30 agents | | **Tactical** | Top 50% | ~75 agents | |
**Domain** | Remaining | ~200+ agents |

## Integration Points

- **MENDELIZE Engine**: Genetic algorithm core - **MYCELIALIZE Network**: Pattern propagation -
**META-EVOLVE System**: Recursive improvement - **Holy Trinity**: Formal verification
(Prolog/Lean4/KuzuDB) - **SEADF**: Self-Evolving Framework - **Quality Gates**: Evolution validation

## Quality Guarantees

- Maintains 100/100 quality score - Zero regression policy - Automatic rollback on failures - Holy
Trinity verification - Comprehensive test coverage

## Mix Task

The command is backed by `mix autoevolve`:

```bash
mix autoevolve                  # Standard evolution
mix autoevolve mega             # Full MEGA-EVOLVE
mix autoevolve --status         # Evolution status
mix autoevolve --dry-run        # Preview mode
mix autoevolve --generations=5  # Custom generations
```

## Metrics and Reporting

Evolution metrics tracked: - **Fitness Scores**: Agent and pattern fitness - **Transcendence
Score**: Meta-evolution progress (0-1.0) - **Network Coverage**: Mycelial connection percentage -
**Amplification Factor**: Evolution improvement multiplier - **Quality Preservation**: 100/100 score
maintenance

---

**Migration Information**: - **Source**: .aiad/commands/autoevolve.cmd.md - **AIAD Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
