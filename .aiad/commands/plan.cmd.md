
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

**MANDATORY FIRST ACTION** (binding for `/plan`):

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


# /plan Command

**Version**: 2.0.0 (FULL AIAD ECOSYSTEM INTEGRATION)
**Classification**: STRATEGIC COMMAND - Complete Ecosystem Planning
**Last Updated**: 2025-12-13
**Revolutionary**: First command with integration across EVERY AIAD feature

---

## Overview

Generate comprehensive project roadmaps, dependency graphs, sprint plans, and execution workflows with **complete integration across EVERY AIAD feature**.

## Machine-Readable Specification

```command-spec yaml
id: "plan"
version: "2.0.0"
name: "/plan"
description: "Strategic project planning with complete AIAD ecosystem integration"
authority: "strategic"
classification: ["planning", "ecosystem-integration", "meta-evolution"]

# Command Usage
usage: "/plan <estimate_path> [options]"

# Complete AIAD Ecosystem Integration
aiad_integration:
  version: "2.0.0"
  full_ecosystem: true

  # 1. Meta-Evolution (SPEC.md Section 2-4)
  meta_evolution:
    self_evolution: true
    session_learning: true
    recursive_improvement: true
    emergence_detection: true
    predictive_modeling: true

  # 2. Quality Enforcement (policies/quality.md)
  quality_enforcement:
    qdp_tracking: true
    adaptive_scaling: true
    phase_aware_quotas: true
    zero_regression: true

  # 3. Network Coordination (network/NETWORK-SPEC.md)
  network_coordination:
    agent_communication: true
    task_delegation: true
    load_balancing: true
    circuit_breaker: true

  # 4. IR/PVM Pipeline (ir-pvm/README.md)
  ir_pvm:
    dag_generation: true
    workflow_validation: true
    pvm_compilation: true
    deterministic_execution: true

  # 5. UWDS Workflows (universal/)
  uwds:
    workflow_execution: true
    knowledge_chunks: true
    provider_adapters: true
    cross_provider_handoff: true

  # 6. Squad Coordination (coordination/)
  squad_coordination:
    parallel_deployment: true
    squads: ["ALPHA", "BRAVO", "CHARLIE", "DELTA"]
    mcp_blackboard: true

  # 7. Pattern Libraries (patterns/)
  pattern_libraries:
    cascade_patterns: true
    transformation_patterns: true
    map_access_safety: true

  # 8. Bootstrap Protocol (bootstrap/)
  bootstrap:
    preflight_checks: true
    startup_hooks: true
    debrief_generation: true
    telemetry: true

  # 9. Adapter System (adapters/)
  adapters:
    claude: true
    zed: true
    aide: true
    generic: true

  # 10. Policy Enforcement (policies/)
  policies:
    quality: true
    security: true
    epistemic_validation: true

# Command Parameters
parameters:
  # Required Parameters
  - name: "estimate_path"
    type: "string"
    required: true
    description: "Path to estimate reports directory"
    example: "reports/estimate/"

  # Optional Parameters - Basic
  - name: "output"
    type: "string"
    required: false
    description: "Output directory for plans"
    default: "plans"
    example: "--output plans/q1-2026/"

  - name: "capacity"
    type: "string"
    required: false
    description: "Path to team capacity file"
    default: "team/capacity.json"
    example: "--capacity team/capacity.json"

  - name: "sprint"
    type: "boolean"
    required: false
    description: "Generate sprint-level breakdown"
    default: false
    example: "--sprint"

  - name: "graph"
    type: "boolean"
    required: false
    description: "Generate dependency graph (Mermaid)"
    default: true
    example: "--graph"

  # AIAD Integration Parameters
  - name: "aiad-integration"
    type: "enum"
    required: false
    description: "AIAD integration level"
    values: ["none", "basic", "standard", "full"]
    default: "full"
    example: "--aiad-integration full"

  # Meta-Evolution Parameters
  - name: "session-learning"
    type: "boolean"
    required: false
    description: "Apply session learning patterns"
    default: true
    example: "--session-learning"
    integration: "meta_evolution"

  - name: "emergence-detection"
    type: "boolean"
    required: false
    description: "Detect emergent planning patterns"
    default: true
    example: "--emergence-detection"
    integration: "meta_evolution"

  # Quality Enforcement Parameters
  - name: "qdp-allocation"
    type: "enum"
    required: false
    description: "QDP allocation strategy for sprints"
    values: ["balanced", "front-loaded", "back-loaded", "custom"]
    default: "balanced"
    example: "--qdp-allocation balanced"
    integration: "quality_enforcement"

  - name: "qdp-phase"
    type: "enum"
    required: false
    description: "Override QDP phase detection"
    values: ["crisis", "aggressive", "accelerated", "standard", "final-push"]
    default: "auto"
    example: "--qdp-phase aggressive"
    integration: "quality_enforcement"

  # Network Coordination Parameters
  - name: "network-coordination"
    type: "boolean"
    required: false
    description: "Enable multi-agent network coordination"
    default: true
    example: "--network-coordination"
    integration: "network_coordination"

  - name: "network-topology"
    type: "enum"
    required: false
    description: "Agent network topology"
    values: ["flat", "hierarchical", "peer-to-peer"]
    default: "flat"
    example: "--network-topology hierarchical"
    integration: "network_coordination"

  # IR/PVM Parameters
  - name: "ir-workflow"
    type: "boolean"
    required: false
    description: "Generate IR workflow DAG"
    default: true
    example: "--ir-workflow"
    integration: "ir_pvm"

  - name: "pvm-compile"
    type: "boolean"
    required: false
    description: "Compile IR to PVM bytecode"
    default: false
    example: "--pvm-compile"
    integration: "ir_pvm"

  # UWDS Parameters
  - name: "uwds-workflow"
    type: "boolean"
    required: false
    description: "Generate UWDS cross-provider workflow"
    default: true
    example: "--uwds-workflow"
    integration: "uwds"

  - name: "provider-hints"
    type: "enum"
    required: false
    description: "Provider-specific optimization hints"
    values: ["claude", "gemini", "zed", "all"]
    default: "all"
    example: "--provider-hints all"
    integration: "uwds"

  # Squad Coordination Parameters
  - name: "parallel-squads"
    type: "boolean"
    required: false
    description: "Enable 4-squad parallel deployment"
    default: true
    example: "--parallel-squads"
    integration: "squad_coordination"

  - name: "squad-config"
    type: "string"
    required: false
    description: "Custom squad configuration file"
    default: ".aiad/coordination/parallel-squad-deployment.md"
    example: "--squad-config custom-squads.yaml"
    integration: "squad_coordination"

  # Pattern Library Parameters
  - name: "pattern-library"
    type: "boolean"
    required: false
    description: "Apply pattern library optimizations"
    default: true
    example: "--pattern-library"
    integration: "pattern_libraries"

  - name: "cascade-patterns"
    type: "boolean"
    required: false
    description: "Identify cascade effect opportunities"
    default: true
    example: "--cascade-patterns"
    integration: "pattern_libraries"

  # Bootstrap Parameters
  - name: "bootstrap-hooks"
    type: "boolean"
    required: false
    description: "Execute bootstrap startup hooks"
    default: true
    example: "--bootstrap-hooks"
    integration: "bootstrap"

  - name: "debrief"
    type: "boolean"
    required: false
    description: "Generate planning debrief"
    default: true
    example: "--debrief"
    integration: "bootstrap"

  # Adapter Export Parameters
  - name: "adapter-exports"
    type: "enum"
    required: false
    description: "Export to tool adapters"
    values: ["none", "claude", "zed", "aide", "all"]
    default: "all"
    example: "--adapter-exports all"
    integration: "adapters"

  # Policy Enforcement Parameters
  - name: "policy-enforcement"
    type: "enum"
    required: false
    description: "Policy enforcement level"
    values: ["none", "warn", "strict"]
    default: "strict"
    example: "--policy-enforcement strict"
    integration: "policies"

  - name: "skip-security-check"
    type: "boolean"
    required: false
    description: "Skip security policy validation (NOT RECOMMENDED)"
    default: false
    example: "--skip-security-check"
    integration: "policies"

# Agent Configuration
agent: "planner.v2"
pipeline: "pipelines/planning.pipe.md"

# Policy References
policies:
  - "policies/quality.md"
  - "policies/security.md"
  - "policies/epistemic-validation.md"

# Intelligence Configuration (Meta-Evolution)
intelligence:
  session_learning:
    source: ".claude/session-context/"
    pattern_types: ["success", "efficiency", "innovation"]
  recursive_optimization:
    depth: 3
    targets: ["plan_accuracy", "resource_utilization"]
  emergence_detection:
    sensitivity: 0.8
    cultivation: true

# Telemetry
telemetry:
  events:
    - "[:aiad, :plan, :started]"
    - "[:aiad, :plan, :phase, :completed]"
    - "[:aiad, :plan, :completed]"
  metrics:
    - duration_ms
    - phases_completed
    - ir_nodes
    - qdp_targets

# Exit Codes
exit_codes:
  0: "Success - plan generated with full AIAD integration"
  1: "Invalid estimate path"
  2: "Capacity file not found"
  3: "Planning failed (conflicting constraints)"
  4: "QDP calculation failed"
  5: "IR validation failed"
  6: "Network coordination failed"
  7: "Policy violation detected"
  8: "Bootstrap preflight check failed"
  9: "Adapter export failed"
  10: "Session learning failed"

# Metadata
metadata:
  author: "AIAD Core Team"
  created: "2025-11-11"
  updated: "2025-12-13"
  tags: [
    "planning",
    "ecosystem-integration",
    "meta-evolution",
    "quality-enforcement",
    "network-coordination",
    "ir-pvm",
    "uwds",
    "squad-coordination",
    "pattern-libraries",
    "bootstrap",
    "adapters",
    "policies"
  ]

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

---

## Usage Examples

### Basic Usage

```bash
# Generate roadmap with default AIAD integration
/plan reports/estimate/
```

### Full AIAD Ecosystem Integration

```bash
# Complete integration across all AIAD features
/plan reports/estimate/ \
  --aiad-integration full \
  --sprint \
  --qdp-allocation balanced \
  --ir-workflow \
  --parallel-squads \
  --uwds-workflow \
  --pattern-library \
  --network-coordination \
  --bootstrap-hooks \
  --adapter-exports all \
  --policy-enforcement strict
```

### Quality-Focused Planning

```bash
# Sprint planning with QDP targets and quality gates
/plan reports/estimate/ \
  --sprint \
  --qdp-allocation front-loaded \
  --qdp-phase aggressive \
  --policy-enforcement strict
```

### IR Workflow Generation

```bash
# Generate executable IR workflow with PVM compilation
/plan reports/estimate/ \
  --ir-workflow \
  --pvm-compile \
  --graph
```

### Multi-Agent Coordinated Planning

```bash
# 4-squad parallel planning with network coordination
/plan reports/estimate/ \
  --parallel-squads \
  --network-coordination \
  --network-topology hierarchical
```

### Cross-Provider Planning (UWDS)

```bash
# Create cross-provider compatible plan
/plan reports/estimate/ \
  --uwds-workflow \
  --provider-hints all \
  --adapter-exports all
```

### Meta-Evolution Optimized Planning

```bash
# Apply session learning and emergence detection
/plan reports/estimate/ \
  --session-learning \
  --emergence-detection \
  --pattern-library \
  --cascade-patterns
```

### Custom Output Location

```bash
# Save plans to custom directory
/plan reports/estimate/ --output docs/planning/q1-2026/
```

---

## Output Files

### Standard Outputs

| File | Description | AIAD Integration |
|------|-------------|------------------|
| `roadmap.md` | Project timeline with milestones | Meta-evolution optimized |
| `dependencies.mermaid` | Dependency graph | IR DAG structure |
| `sprint-plan.md` | Sprint breakdown | QDP targets included |
| `critical-path.md` | Critical path analysis | Network-aware |
| `resource-allocation.md` | Team assignments | Squad deployment |

### AIAD Integration Outputs

| File | Description | AIAD Feature |
|------|-------------|--------------|
| `ir-workflow.json` | IR DAG definition | IR/PVM Pipeline |
| `qdp-targets.md` | Quality debt plan | Quality Enforcement |
| `squad-deployment.md` | Squad assignments | Squad Coordination |
| `network-topology.json` | Agent network | Network Coordination |
| `planning-workflow.uwds.yaml` | UWDS workflow | UWDS Integration |
| `emergence-report.json` | Emergent patterns | Meta-Evolution |

### Adapter Exports

| File | Tool | Location |
|------|------|----------|
| `planning-result.json` | Claude | `.claude/plans/` |
| `planning-result.json` | Zed | `.zed/plans/` |
| `planning-result.json` | Aide | `.aide/plans/` |
| `planning-result.json` | Generic | `.aiad/plans/` |

---

## AIAD Features Integration

### 1. Meta-Evolution

**Session Learning**: Applies patterns from previous planning sessions
- Success factors
- Estimation accuracy
- Schedule optimization

**Emergence Detection**: Identifies spontaneous planning improvements
- New optimization patterns
- Efficiency discoveries
- Innovation opportunities

### 2. Quality Enforcement

**QDP Tracking**: Calculates and allocates quality debt targets
- Phase-aware quotas (Crisis, Aggressive, Accelerated, Standard, Final Push)
- Sprint allocation strategies
- Quality gate checkpoints

**Adaptive Scaling**: Adjusts requirements based on platform state
- Current QDP level
- Historical trends
- Resource availability

### 3. Network Coordination

**Agent Communication**: Multi-agent planning coordination
- Task delegation
- Result aggregation
- Coordination sync

**Load Balancing**: Optimal agent assignment
- Capability matching
- Workload distribution
- Circuit breaker protection

### 4. IR/PVM Pipeline

**DAG Generation**: Converts plan to executable workflow
- Node definitions (milestones, tasks)
- Edge dependencies
- Constraint specifications

**Validation**: Ensures workflow correctness
- Acyclicity check
- Artifact consistency
- Constraint validation

### 5. UWDS Workflows

**Cross-Provider**: Works with multiple AI tools
- Claude Code
- Gemini
- Zed
- Custom providers

**Knowledge Integration**: Applies platform knowledge
- Core rules
- Quality requirements
- Agent capabilities

### 6. Squad Coordination

**4-Squad Parallel Deployment**:
- **ALPHA**: Primary roadmap generation
- **BRAVO**: Quality planning
- **CHARLIE**: Resource optimization
- **DELTA**: Metrics setup

**MCP Blackboard**: Coordination state management

### 7. Pattern Libraries

**CASCADE Patterns**: High-leverage optimizations
- Type consistency
- Dependency optimization
- Resource smoothing

**Transformation Patterns**: Plan construction patterns

### 8. Bootstrap Protocol

**Preflight Checks**: Pre-planning validation
- Manifest validity
- Dependency availability
- Permission checks

**Debrief Generation**: Post-planning summary
- Key decisions
- Risk factors
- Next steps

### 9. Adapter System

**Multi-Tool Export**: Compatible with all AIAD tools
- Claude Code format
- Zed format
- Aide format
- Generic format

### 10. Policy Enforcement

**Quality Policy**: Mandatory quality standards
**Security Policy**: Security requirements validation
**Epistemic Policy**: Decision documentation requirements

---

## Integration Depth Levels

### `--aiad-integration none`

Basic planning without AIAD features:
- Simple roadmap generation
- Basic dependency graph
- Manual process

### `--aiad-integration basic`

Core AIAD features:
- Bootstrap hooks
- Basic QDP tracking
- Standard policy enforcement

### `--aiad-integration standard`

Extended AIAD features:
- All basic features
- Session learning
- Network coordination
- IR workflow generation

### `--aiad-integration full` (Default)

Complete AIAD ecosystem:
- All standard features
- Parallel squad deployment
- Meta-evolution optimization
- Emergence detection
- UWDS workflows
- Pattern library application
- Multi-adapter export
- Complete telemetry

---

## Performance Characteristics

| Integration Level | Duration | Features | Parallelism |
|-------------------|----------|----------|-------------|
| `none` | ~10s | 3 | None |
| `basic` | ~30s | 5 | Limited |
| `standard` | ~60s | 8 | Phase-level |
| `full` | ~180s | 10+ | Squad + Phase |

---

## Error Handling

### Exit Code Details

| Code | Error | Recovery |
|------|-------|----------|
| 1 | Invalid estimate path | Verify path exists |
| 2 | Capacity file not found | Create or specify --capacity |
| 3 | Conflicting constraints | Review estimates and capacity |
| 4 | QDP calculation failed | Check credo and compilation |
| 5 | IR validation failed | Review dependencies |
| 6 | Network coordination failed | Check MCP blackboard |
| 7 | Policy violation | Address policy requirements |
| 8 | Bootstrap failed | Check manifest and preflight |
| 9 | Adapter export failed | Verify adapter config |
| 10 | Session learning failed | Check session context |

---

## Related Resources

- **Agent**: `.aiad/agents/planner.agent.md`
- **Pipeline**: `.aiad/pipelines/planning.pipe.md`
- **AIAD Spec**: `.aiad/SPEC.md`
- **Network Spec**: `.aiad/network/NETWORK-SPEC.md`
- **IR/PVM Spec**: `.aiad/ir-pvm/README.md`
- **UWDS**: `.aiad/universal/README.md`
- **Quality Policy**: `.aiad/policies/quality.md`
- **Squad Coordination**: `.aiad/coordination/parallel-squad-deployment.md`
- **QDP Enforcement**: `.aiad/quality/qpd-enforcement.md`
- **Adapter Spec**: `.aiad/adapters/ADAPTER-SPEC.md`
- **Bootstrap Hooks**: `.aiad/bootstrap/hooks.md`

---

**Status**: Production Ready (FULL AIAD INTEGRATION)
**Command**: /plan v2.0.0
**Revolutionary**: First command with complete AIAD ecosystem integration

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
