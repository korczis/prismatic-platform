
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

**MANDATORY FIRST ACTION** (binding for `/mycelialize`):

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


# /mycelialize - Mycelial Pattern Propagation Command

**Command**: `/mycelialize`
**Version**: 2.1.0 (NO MERCY, NO DOUBTS ENFORCEMENT)
**Authority**: SUPREME EVOLUTION
**Classification**: NETWORK EVOLUTION | PATTERN PROPAGATION | ORGANIC INTELLIGENCE
**Updated**: 2025-12-22
**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

## Command Specification

```yaml
command-spec:
  id: "mycelialize"
  name: "/mycelialize"
  version: "1.0.0"
  agent: "mycelial-network-coordinator"

  invocation:
    prefix: "/"
    argument_hint: "[ACTION] [SCOPE] [OPTIONS]"
    model: "claude-opus-4.5"
    tools: [Task, Read, Write, Edit, Bash, Grep, Glob]

  parameters:
    - name: action
      position: 1
      required: true
      type: enum
      values: ["propagate", "adapt", "discover", "network", "analyze", "status"]
      description: "Mycelial network evolution action to perform"

    - name: scope
      position: 2
      required: false
      type: string
      default: "platform"
      description: "Scope of operation (platform, domain-specific, or pattern-name)"

    - name: "--bidirectional"
      type: boolean
      required: false
      default: false
      description: "Enable bidirectional pattern flow between domains"

    - name: "--discover-emergence"
      type: boolean
      required: false
      default: false
      description: "Activate emergence detection algorithms"

    - name: "--generations"
      type: integer
      required: false
      default: 3
      description: "Number of evolution generations to run"

    - name: "--population-size"
      type: integer
      required: false
      default: 20
      description: "Population size for evolution"

    - name: "--fitness-threshold"
      type: float
      required: false
      default: 0.8
      description: "Minimum fitness threshold for propagation"

    - name: "--detailed"
      type: boolean
      required: false
      default: false
      description: "Show detailed network topology and metrics"

    - name: "--async"
      type: boolean
      required: false
      default: true
      description: "Use async event streaming for high throughput"

    - name: "--dry-run"
      type: boolean
      required: false
      default: false
      description: "Preview operations without executing"

  metadata:
    category: "evolution"
    priority: "supreme"
    source: ".claude/commands/mycelialize.cmd.md"
    aiad_version: "2.0.0"
    evolution_framework: "prismatic.evolution"
    evolution_mechanism: "Prismatic.Evolution.Mechanisms.Mycelial"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Overview

| Attribute | Value |
|-----------|-------|
| **Classification** | EVOLUTIONARY OPERATIONAL |
| **Operational Authority** | Mycelial Network Coordinator |
| **Mission Type** | Pattern Propagation & Emergence |
| **Auto-Routing** | INTELLIGENT PATTERN DISCOVERY |
| **Execution Model** | DISTRIBUTED MYCELIAL COORDINATION |

Central command for mycelial network operations enabling biological-inspired pattern propagation, emergent behavior detection, and cross-domain coordination across the Prismatic ecosystem.

## Evolution Actions (Framework Integration v2.0)

### propagate
Run mycelial network propagation evolution cycles using the abstract evolution framework.

```bash
/mycelialize propagate --scope platform --generations 5 --population-size 50
/mycelialize propagate quality-patterns --fitness-threshold 0.9 --bidirectional
```

### adapt
Adapt patterns to local network conditions using evolutionary pressure.

```bash
/mycelialize adapt osint-patterns --scope nabla,catch --generations 3
/mycelialize adapt --discover-emergence --detailed
```

### discover
Discover emergent network behaviors through evolutionary analysis.

```bash
/mycelialize discover --scope ecosystem --generations 10 --async
/mycelialize discover network-topology --fitness-threshold 0.85
```

### network
Analyze and optimize network topology using evolutionary algorithms.

```bash
/mycelialize network --scope platform --generations 7
/mycelialize network health-optimization --detailed --dry-run
```

### analyze
Comprehensive evolutionary analysis of mycelial network patterns.

```bash
/mycelialize analyze --scope all --discover-emergence --detailed
/mycelialize analyze propagation-effectiveness --generations 5
```

### status
Show mycelial network status with evolutionary metrics.

```bash
/mycelialize status
/mycelialize status --detailed --scope ecosystem
```

## Command Workflow

```
USER INPUT (/mycelialize [ACTION] [SCOPE] [OPTIONS])
    |
PHASE 1: MYCELIAL INITIALIZATION
    |-- Load Mycelium.Commander state
    |-- Validate action and scope
    |-- Initialize blackboard coordination session
    |-- Activate EventStreamingAdapter (500K events/sec)
    |
PHASE 2: PATTERN DISCOVERY (analyze/propagate)
    |-- Scan source domains for successful patterns
    |-- Encode patterns via PatternEncoder
    |-- Calculate cross-domain compatibility scores
    |-- Build pattern propagation graph
    |
PHASE 3: NETWORK COORDINATION (connect/heal)
    |-- Analyze network topology
    |-- Detect broken connections
    |-- Calculate optimal routing paths
    |-- Apply healing algorithms
    |
PHASE 4: PROPAGATION/EVOLUTION (propagate/evolve)
    |-- Stream patterns via PatternStreamingPropagator
    |-- Apply domain-specific adaptations
    |-- Emit mycelial chemical signals
    |-- Track propagation telemetry
    |
PHASE 5: VALIDATION & REPORTING
    |-- Validate quality gates
    |-- Generate network health report
    |-- Emit completion telemetry
    |-- Update blackboard with results
    |
OUTPUT (Structured results + progress reporting)
```

## Domain Compatibility Matrix

Patterns are routed based on cross-domain compatibility:

| Source Domain | Compatible Targets | Adaptation Type |
|---------------|-------------------|-----------------|
| OSINT         | Nabla, CATCH, Societies | Query optimization, Threat intel |
| Nabla         | OSINT, CATCH, Societies | Search optimization, Algorithmic defense |
| CATCH         | OSINT, Nabla, Societies | Security intel, Threat modeling |
| Societies     | ALL domains | Coordination patterns |
| Storage       | Web, Agents | Data flow optimization |
| Web           | Storage, Agents | UI pattern propagation |
| Agents        | ALL domains | Behavioral patterns |

## MCP Integration

### Blackboard Coordination
```elixir
# Create mycelial session
blackboard.create("mycelial_session:#{session_id}")

# Append pattern discoveries
blackboard.append("mycelial_session:#{session_id}", %{
  type: :pattern_discovered,
  pattern_id: "pattern-abc123",
  domain: :osint,
  confidence: 0.95
})

# Read network state
blackboard.get("mycelium_health")
```

### Telemetry Events
```elixir
[:prismatic, :mycelium, :pattern, :propagated]
[:prismatic, :mycelium, :network, :healed]
[:prismatic, :mycelium, :emergence, :detected]
[:prismatic, :mycelium, :evolution, :completed]
```

## Agent Coordination

### Mycelial Agent Ecosystem (8 Agents)

#### Supreme Coordinator
- **mycelial-network-coordinator**: Central brain of the mycelium. Orchestrates pattern propagation, emergence detection, cross-domain coordination. Routes tasks to specialized agents.

#### Specialist Agents
- **pattern-propagator-specialist**: High-throughput pattern distribution (500K/sec). Handles adaptation, transformation, conflict resolution during propagation.
- **emergence-detector-specialist**: Detects emergent patterns from agent interactions. Uses statistical analysis, swarm intelligence, and pattern recognition algorithms.
- **mycelial-healer-specialist**: Repairs broken connections, resolves conflicts, maintains network health. Critical for ecosystem stability with self-repair mechanisms.
- **cross-pollination-specialist**: Facilitates pattern sharing between domains (storage, web, agents, OSINT). Adapts patterns for different contexts and maintains domain bridges.
- **mycelial-evolution-specialist**: Drives evolutionary improvements through genetic algorithm-inspired approaches. Pattern mutations, crossover, and fitness-based selection.
- **network-health-monitor**: Real-time monitoring of mycelial network health. Tracks propagation success rates, connection stability, component health.
- **pattern-quality-analyst**: Analyzes pattern quality before/after propagation. Ensures only high-quality patterns spread. Multi-dimensional quality scoring.

### Chemical Signaling
```yaml
signals:
  nutrient_abundant: "Resource availability high"
  assembly_call: "Multi-agent coordination request"
  growth_opportunity: "Pattern success detected"
  network_stress: "System overload warning"
  pathway_blocked: "Connection failure"
```

## Performance Characteristics

- **Pattern Encoding**: <5ms per pattern
- **Propagation Throughput**: Up to 500,000 patterns/sec (async mode)
- **Network Healing**: <100ms for connection repair
- **Memory**: Constant with GenStage backpressure
- **End-to-End Latency**: <100ms propagation

## Usage Examples

### Example 1: Platform-Wide Pattern Propagation
```bash
/mycelialize propagate quality-patterns --scope platform --bidirectional

# Output:
MYCELIAL PROPAGATION INITIATED
Source Domains: [osint, nabla, catch, storage, web]
Target Coverage: 100%
Patterns Discovered: 47
Propagation Events: 235

PROPAGATION RESULTS:
  osint -> nabla: 12 patterns (0.94 avg confidence)
  osint -> catch: 8 patterns (0.91 avg confidence)
  nabla -> catch: 15 patterns (0.88 avg confidence)
  storage -> web: 7 patterns (0.92 avg confidence)
  societies -> all: 5 patterns (0.95 avg confidence)

Network Health: 94%
Emergence Detected: 3 collective behaviors
Duration: 1,247ms
```

### Example 2: Emergence Detection
```bash
/mycelialize analyze --discover-emergence --detailed

# Output:
EMERGENCE ANALYSIS COMPLETE

DETECTED PATTERNS:
  1. Collective Decision Making
     Participants: 12 agents
     Synchronization: 0.87
     Confidence: 0.92

  2. Swarm Coordination
     Density: 0.45
     Success Rate: 0.89
     Total Events: 156

  3. Self-Organization
     Coherence: 0.78
     Emergent Properties: 4
     Organization Events: 23

NETWORK TOPOLOGY:
  Nodes: 233 agents
  Connections: 1,847
  Clustering Coefficient: 0.72
  Average Path Length: 2.3
```

### Example 3: Network Healing
```bash
/mycelialize heal broken-links --detailed

# Output:
NETWORK HEALING INITIATED

DETECTED ISSUES:
  1. storage <-> meilisearch: Connection timeout
  2. osint -> breach-intel: Stale pattern cache
  3. web -> liveview: Degraded channel

HEALING ACTIONS:
  1. Reconnected storage adapter (12ms)
  2. Refreshed pattern cache (45ms)
  3. Restored channel connection (8ms)

NETWORK HEALTH:
  Before: 78%
  After: 96%
  Improvement: +18%
```

## Quality Gates

### Mandatory Gates
1. **Pattern Validity**: All patterns must have confidence >= 0.7
2. **Network Connectivity**: No orphaned domains
3. **Propagation Success**: >= 90% success rate
4. **Telemetry Capture**: All events logged
5. **Zero Regressions**: No pattern conflicts

### Success Criteria
- Network health score improvement
- All quality gates pass
- Pattern propagation success >= 95%
- Emergence detection sensitivity >= 0.8

## Integration Points

### Mix Tasks
```bash
mix mycelialize propagate osint nabla
mix mycelialize status --detailed
mix mycelialize heal --dry-run
```

### Elixir API
```elixir
alias Prismatic.Mycelium.Commander

{:ok, result} = Commander.propagate(:quality_patterns, scope: :platform)
{:ok, health} = Commander.get_network_health()
{:ok, patterns} = Commander.analyze_emergence()
```

---

**Authority**: STRATEGIC OPERATIONAL | **Domain**: Mycelial Network + Pattern Propagation
**Integration**: Complete | **Status**: Production Ready

*Biological-inspired coordination command enabling emergent intelligence behaviors through pattern propagation, network healing, and cross-domain evolution.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
