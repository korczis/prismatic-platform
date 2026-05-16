---
"name": "mycelialize"
"description": "Mycelial pattern propagation and network management for cross-domain coordination"
"argument-hint": "[ACTION] [SCOPE] [OPTIONS]"
"allowed-tools": "Agent, Task, Read, Write, Edit, Bash, Grep, Glob"
"model": "claude-opus-4-5-20251101"
---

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

| Attribute | Value |
|-----------|-------|
| **Classification** | EVOLUTIONARY OPERATIONAL |
| **Operational Authority** | Mycelial Network Coordinator |
| **Mission Type** | Pattern Propagation & Emergence |
| **Auto-Routing** | INTELLIGENT PATTERN DISCOVERY |
| **Execution Model** | DISTRIBUTED MYCELIAL COORDINATION |

Biological-inspired command for mycelial network operations enabling pattern propagation, emergent behavior detection, network healing, and cross-domain coordination across the Prismatic ecosystem.

## Mission Parameters

| Parameter | Value |
|-----------|-------|
| **Action** | $1 (propagate, analyze, connect, heal, evolve, status) |
| **Scope** | $2 (platform, domain-specific, or pattern-name) |
| **Coordination Model** | DISTRIBUTED MYCELIAL NETWORK |
| **Execution Tracking** | REAL-TIME TELEMETRY DASHBOARD |

## Actions

### propagate
Spread successful patterns across the ecosystem domains.

**Workflow**:
1. Discover successful patterns in source domains
2. Encode patterns via PatternEncoder
3. Calculate cross-domain compatibility
4. Stream patterns via EventStreamingAdapter (500K/sec)
5. Emit mycelial signals for coordination
6. Track propagation telemetry

```bash
/mycelialize propagate quality-patterns --scope platform
/mycelialize propagate osint-success --scope nabla,catch --bidirectional
```

### analyze
Discover emergent patterns in the codebase and agent network.

**Detects**:
- Collective decision making patterns
- Swarm coordination behaviors
- Self-organization phenomena
- Network clustering patterns

```bash
/mycelialize analyze --discover-emergence
/mycelialize analyze osint-domain --detailed
```

### connect
Establish mycelial network connections between domains.

```bash
/mycelialize connect storage web --bidirectional
/mycelialize connect osint nabla catch
```

### heal
Repair broken pattern connections and optimize network health.

```bash
/mycelialize heal broken-links
/mycelialize heal network-topology --dry-run
```

### evolve
Trigger evolutionary pattern improvements across generations.

```bash
/mycelialize evolve --generation 3
/mycelialize evolve osint-patterns --scope platform
```

### status
Show mycelial network health and topology.

```bash
/mycelialize status
/mycelialize status --detailed
```

## Command Workflow

```
USER INPUT (/mycelialize [ACTION] [SCOPE] [OPTIONS])
    |
PHASE 1: MYCELIAL INITIALIZATION
    |-- Parse action: $1 (propagate|analyze|connect|heal|evolve|status)
    |-- Parse scope: $2 (platform|domain|pattern-name)
    |-- Load Mycelium.Commander state
    |-- Initialize blackboard coordination session
    |-- Activate EventStreamingAdapter (500K events/sec)
    |
PHASE 2: PATTERN DISCOVERY (analyze/propagate)
    |-- Scan source domains for successful patterns
    |-- Encode patterns via PatternEncoder
    |   |-- Generate fingerprint
    |   |-- Extract success metrics
    |   |-- Build context map
    |-- Calculate cross-domain compatibility scores
    |-- Build pattern propagation graph
    |
PHASE 3: NETWORK COORDINATION (connect/heal)
    |-- Analyze network topology
    |   |-- Node count and connections
    |   |-- Clustering coefficient
    |   |-- Average path length
    |-- Detect broken connections
    |-- Calculate optimal routing paths
    |-- Apply healing algorithms
    |
PHASE 4: PROPAGATION/EVOLUTION (propagate/evolve)
    |-- Stream patterns via PatternStreamingPropagator
    |-- Apply domain-specific adaptations
    |   |-- Query optimization (osint -> nabla)
    |   |-- Threat intelligence (osint -> catch)
    |   |-- Coordination patterns (societies -> all)
    |-- Emit mycelial chemical signals
    |   |-- nutrient_abundant, assembly_call
    |   |-- growth_opportunity, network_stress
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

## Implementation Routing

When `/mycelialize` is invoked:

### Action: propagate
```elixir
# Execute pattern propagation
{:ok, result} = Prismatic.Mycelium.Commander.propagate(scope, opts)

# Result structure
%{
  patterns_discovered: 47,
  patterns_propagated: 235,
  domains_affected: [:osint, :nabla, :catch],
  success_rate: 0.97,
  duration_ms: 1247
}
```

### Action: analyze
```elixir
# Execute emergence analysis
{:ok, patterns} = Prismatic.Mycelium.Commander.analyze_emergence(opts)

# Result structure
%{
  emergent_patterns: [
    %{type: :collective_decision_making, confidence: 0.92, participants: 12},
    %{type: :swarm_coordination, confidence: 0.89, density: 0.45},
    %{type: :self_organization, confidence: 0.78, coherence: 0.78}
  ],
  network_topology: %{nodes: 233, connections: 1847}
}
```

### Action: connect
```elixir
# Establish domain connections
:ok = Prismatic.Mycelium.Commander.connect_domains(domains, opts)
```

### Action: heal
```elixir
# Execute network healing
{:ok, healing_result} = Prismatic.Mycelium.Commander.heal_network(opts)

# Result structure
%{
  issues_detected: 3,
  issues_healed: 3,
  health_before: 0.78,
  health_after: 0.96
}
```

### Action: evolve
```elixir
# Trigger evolutionary improvements
{:ok, evolution_result} = Prismatic.Mycelium.Commander.evolve(generation, opts)
```

### Action: status
```elixir
# Get network status
{:ok, status} = Prismatic.Mycelium.Commander.get_network_health()

# Result structure
%{
  overall_health: 0.94,
  component_health: %{
    mcp_servers: :healthy,
    blackboard_substrate: :healthy,
    agent_organisms: :healthy,
    signal_propagation: :healthy
  },
  active_signals: 12,
  emergent_patterns: 3
}
```

## Mix Task Integration

```bash
# Direct mix task execution
mix mycelialize propagate osint nabla
mix mycelialize status --detailed
mix mycelialize analyze --discover-emergence
mix mycelialize heal --dry-run
mix mycelialize evolve --generation 2
```

## Domain Compatibility Matrix

| Source Domain | Compatible Targets | Adaptation Type |
|---------------|-------------------|-----------------|
| OSINT | Nabla, CATCH, Societies | Query optimization, Threat intel |
| Nabla | OSINT, CATCH, Societies | Search optimization, Algorithmic defense |
| CATCH | OSINT, Nabla, Societies | Security intel, Threat modeling |
| Societies | ALL domains | Coordination patterns |
| Storage | Web, Agents | Data flow optimization |
| Web | Storage, Agents | UI pattern propagation |
| Agents | ALL domains | Behavioral patterns |

## Output Format

### Propagation Results
```
MYCELIAL PROPAGATION COMPLETE

PATTERN FLOW:
  osint -> nabla: 12 patterns (0.94 avg confidence)
  osint -> catch: 8 patterns (0.91 avg confidence)
  nabla -> catch: 15 patterns (0.88 avg confidence)
  storage -> web: 7 patterns (0.92 avg confidence)

METRICS:
  Patterns Discovered: 47
  Propagation Events: 235
  Success Rate: 97.4%
  Duration: 1,247ms

NETWORK HEALTH: 94%
EMERGENCE DETECTED: 3 collective behaviors

Next Steps:
  [A] Analyze emergence patterns
  [E] Evolve to next generation
  [S] Show detailed status
```

### Status Report
```
MYCELIAL NETWORK STATUS

NETWORK TOPOLOGY:
  Nodes: 233 agents
  Connections: 1,847
  Clustering: 0.72
  Avg Path: 2.3

COMPONENT HEALTH:
  MCP Servers: HEALTHY (14 active)
  Blackboard: HEALTHY (27 frames)
  Agents: HEALTHY (233 active)
  Signals: HEALTHY (12 propagating)

ACTIVE SIGNALS:
  growth_opportunity: 5 (strong)
  nutrient_abundant: 4 (moderate)
  assembly_call: 3 (subtle)

EMERGENT PATTERNS:
  1. Collective Decision Making (0.92)
  2. Swarm Coordination (0.89)
  3. Self-Organization (0.78)

Overall Health Score: 94/100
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

## Performance Characteristics

- **Pattern Encoding**: <5ms per pattern
- **Propagation Throughput**: Up to 500,000 patterns/sec (async mode)
- **Network Healing**: <100ms for connection repair
- **Memory**: Constant with GenStage backpressure
- **End-to-End Latency**: <100ms propagation

## MCP Blackboard Integration

```elixir
# Mycelial session coordination
blackboard.create("mycelial_session:#{session_id}")
blackboard.append("mycelial_session:#{session_id}", %{
  type: :propagation_started,
  source_domains: [:osint, :nabla],
  timestamp: DateTime.utc_now()
})

# Pattern discovery logging
blackboard.append("mycelial_session:#{session_id}", %{
  type: :pattern_discovered,
  pattern_id: "pattern-abc123",
  domain: :osint,
  confidence: 0.95
})

# Network health monitoring
blackboard.get("mycelium_health")
```

## Telemetry Events

```elixir
# Pattern propagation
:telemetry.execute(
  [:prismatic, :mycelium, :pattern, :propagated],
  %{events_count: 235, duration_ms: 1247},
  %{source_domain: :osint, target_domains: [:nabla, :catch]}
)

# Network healing
:telemetry.execute(
  [:prismatic, :mycelium, :network, :healed],
  %{issues_fixed: 3, health_improvement: 0.18},
  %{healing_type: :connection_repair}
)

# Emergence detection
:telemetry.execute(
  [:prismatic, :mycelium, :emergence, :detected],
  %{patterns_count: 3},
  %{types: [:collective_decision, :swarm_coordination, :self_organization]}
)
```

---

**MYCELIAL COORDINATION NOTE**: This command provides biological-inspired pattern propagation enabling emergent intelligence behaviors across the Prismatic ecosystem. Through chemical signaling, growth adaptation, and cross-domain coordination, the mycelial network achieves collective intelligence that transcends individual agent capabilities.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
