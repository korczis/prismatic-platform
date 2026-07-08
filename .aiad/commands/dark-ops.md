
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

**MANDATORY FIRST ACTION** (binding for `/dark-ops`):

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


# /dark-ops - Command Specification

**Command**: `/dark-ops` **Agent**: `structural-analyst` **Category**: crisis-detection
**Priority**: high

## Description

Structural crisis detection and analysis for organizational/system singularities. Activates Dark Ops
mode when detecting ∇∞ (nabla-infinity) states where conventional optimization fails. Maps
structural contradictions, decision topology, and provides crisis intervention recommendations.

## Command Specification

`command-spec yaml command-spec: id: "dark-ops" name: "/dark-ops" version: "1.0.0" agent: "structural-analyst" invocation: prefix: "/" argument_hint: "[ANALYSIS-TYPE] [TARGET-DOMAIN] [--depth LEVEL]" model: "claude-opus-4.5" tools: [Task, Read, Write, Edit, Grep, Glob, Bash] parameters: - name: "analysis_type" position: 1 required: true type: "string" enum: ["detect", "map", "intervene", "audit"] description: "Type of Dark Ops analysis to perform" - name: "target_domain" position: 2 required: true type: "string" description: "Domain or system to analyze (organization, codebase, process)" - name: "depth" flag: "--depth" required: false type: "integer" default: 7 description: "NABLA processing depth (0-14, default 7)" - name: "output_format" flag: "--format" required: false type: "string" enum: ["brief", "full", "tactical"] default: "tactical" description: "Output format for analysis results" metadata: category: "crisis-detection" priority: "high" source: ".aiad/commands/dark-ops.md" created_at: "2026-01-11" aiad_version: "1.0.0" documentation: "docs/architecture/prismatic-dark-ops-specification.md"`

## Agent Association

This command invokes the **structural-analyst** agent, which provides: - Structural crisis detection
capabilities - ∇∞ (nabla-infinity) state identification - Decision topology mapping - Contradiction
evidence analysis - Crisis intervention recommendations

## Parameters

| Parameter | Position/Flag | Required | Description |
|-----------|---------------|----------|-------------| | **analysis_type** | $1 | Yes | detect, map,
intervene, or audit | | **target_domain** | $2 | Yes | System/domain to analyze | | **--depth** |
flag | No | NABLA processing depth (0-14) | | **--format** | flag | No | Output format
(brief/full/tactical) |

## Analysis Types

### `detect` - ∇∞ State Detection

Identifies whether a system/domain has entered a structural singularity state.

```bash
/dark-ops detect "engineering-team"
/dark-ops detect "decision-making-process" --depth 10
```

**Output**: Attractor class (`:stable`, `:chaotic`, `:critical`, `:unknown`) with confidence score.

### `map` - Structural Contradiction Mapping

Maps contradictions, paradoxes, and structural tensions in the target domain.

```bash
/dark-ops map "organizational-culture"
/dark-ops map "codebase-architecture" --format full
```

**Output**: Contradiction graph, centrality analysis, cycle detection.

### `intervene` - Crisis Intervention Recommendations

Provides intervention strategies for detected ∇∞ states.

```bash
/dark-ops intervene "leadership-dynamics"
/dark-ops intervene "team-communication" --depth 12
```

**Output**: Intervention matrix with safety considerations.

### `audit` - Dark Ops Audit Trail

Reviews historical Dark Ops analyses and intervention outcomes.

```bash
/dark-ops audit "2026-Q1"
/dark-ops audit "project-alpha" --format brief
```

**Output**: Audit report with pattern analysis.

---

## Original Documentation

# 🔮 /dark-ops - Structural Crisis Detection Command

| Attribute | Value | |-----------|-------| | **Classification** | STRUCTURAL ANALYSIS | |
**Operational Authority** | STRATEGIC COMMAND | | **Mission Type** | ∇∞ Detection & Crisis
Intervention | | **Auto-Routing** | NABLA PIPELINE + DARK ETHICS | | **Output** | STRUCTURAL
ASSESSMENT + INTERVENTION MATRIX |

**🔴 CRITICAL: This command activates Dark Ops operational mode for structural crisis detection. Use
for situations where conventional optimization has failed or is counterproductive.**

## The ∇∞ Concept

### What is ∇∞ (Nabla-Infinity)?

∇∞ represents a **structural singularity** - a state where: - Small changes cause disproportionate
consequences - "Correct solutions" worsen the situation - Standard optimization approaches fail -
The system has entered a non-linear regime

### Two Operating Regimes

| Regime | Symbol | Characteristics | Approach | |--------|--------|-----------------|----------| |
**Optimizable** | ∇f | Local causes, predictable impact | Normal management | | **Singular** | ∇∞ |
Structural causes, chaotic response | Dark Ops mode |

## Dark Ops Command Hierarchy

```
🔮 DARK OPS ACTIVATION
    ↓
PHASE 1: DETECTION (0-2 minutes)
    ├── NABLA pipeline activation
    ├── Convergence state analysis
    ├── Attractor class determination
    ├── Chaos detection metrics
    └── Initial ∇∞ classification
    ↓
PHASE 2: MAPPING (2-10 minutes)
    ├── Contradiction graph construction
    ├── Decision topology analysis
    ├── Centrality node identification
    ├── Cycle detection
    └── Paradox mapping (Level 7)
    ↓
PHASE 3: ANALYSIS (10-20 minutes)
    ├── Pattern recognition (Level 11)
    ├── Philosophical override check (NI-12)
    ├── Ethical resonance evaluation (Level 8)
    ├── Belief decomposition (Level 10)
    └── Recursive convergence (Level ∞)
    ↓
PHASE 4: INTERVENTION DESIGN
    ├── Safety constraint analysis
    ├── Intervention option generation
    ├── Unintended consequence modeling
    ├── Decision tree construction
    └── Recommendation synthesis
    ↓
PHASE 5: DELIVERABLE
    └── Structural assessment + Intervention matrix
```

## Agent Activation

**Dark Ops Response Team**:

1. **Primary Analysis** (Immediate): - structural-analyst (crisis structure) - graph-analyst
(topology mapping) - contradiction-detector (paradox identification)

2. **Deep Processing** (NABLA Pipeline): - level-coordinator (pipeline orchestration) -
convergence-detector (∇∞ identification) - philosophical-override (NI-12 processing)

3. **Ethics & Safety** (Mandatory): - ethics-validator (intervention safety) - safety-guards
(boundary enforcement) - audit-agent (trail documentation)

## Technical Integration

### NABLA Pipeline Activation

```elixir
# Dark Ops analysis through NABLA
{:ok, result} = PrismaticNabla.process(input,
  levels: 0..14,
  mode: :dark_ops,
  context: %{
    domain: target_domain,
    depth: processing_depth
  }
)

# Extract attractor class
attractor = result.convergence.attractor_class
# => :stable | :chaotic | :critical | :unknown

# Check for ∇∞ state
if attractor in [:chaotic, :critical] do
  activate_dark_ops_mode(result)
end
```

### Convergence Detection

```elixir
defmodule PrismaticNabla.Core.ConvergenceDetector do
  @type attractor_class :: :stable | :chaotic | :critical | :unknown

  def detect_attractor(belief_history) do
    variance = calculate_variance(belief_history)
    trend = analyze_trend(belief_history)

    cond do
      converging_to_fixed_point?(trend) -> :stable
      chaotic_basin?(variance) -> :chaotic
      near_bifurcation?(trend, variance) -> :critical
      true -> :unknown
    end
  end

  defp chaotic_basin?(variance) do
    # High variance with no convergence indicates chaotic attractor
    variance > @chaos_threshold
  end
end
```

### Graph Evidence Analysis

```elixir
# Decision topology analysis
{:ok, graph} = PrismaticNabla.GraphEvidence.build_graph(evidence)

# Identify high-centrality nodes (power concentration)
centrality = GraphEvidence.calculate_centrality(graph)
critical_nodes = Enum.filter(centrality, fn {_, score} -> score > 0.8 end)

# Detect contradiction cycles
cycles = GraphEvidence.detect_cycles(graph)
paradox_cycles = Enum.filter(cycles, &contains_contradiction?/1)
```

## Case Study Examples

### Example 1: Organization Structural Analysis

```bash
/dark-ops detect "sales-engineering-conflict"
```

**Scenario**: Sales promises features that engineering cannot deliver. Attempts to "fix
communication" fail.

**Analysis Output**:

```
ATTRACTOR CLASS: :critical
VARIANCE: 0.87 (HIGH)
∇∞ DETECTED: YES

STRUCTURAL FINDINGS:
- Incentive misalignment (sales: volume vs engineering: quality)
- Information asymmetry (customer expectations vs technical reality)
- Authority gap (decision maker lacks domain knowledge)

INTERVENTION MATRIX:
1. Incentive restructuring (HIGH IMPACT, MEDIUM RISK)
2. Cross-functional authority (MEDIUM IMPACT, LOW RISK)
3. Information pipeline reform (MEDIUM IMPACT, MEDIUM RISK)

CONTRAINDICATED ACTIONS:
- "Improve communication" (increases noise without structure change)
- "Add more meetings" (amplifies existing dysfunction)
- "Hire mediator" (treats symptom, not structure)
```

### Example 2: Codebase Architecture Crisis

```bash
/dark-ops map "monolith-microservices-migration"
```

**Scenario**: Migration stalled, both architectures partially exist, each change breaks something.

**Analysis Output**:

```
ATTRACTOR CLASS: :chaotic
VARIANCE: 0.92 (CRITICAL)
∇∞ DETECTED: YES

TOPOLOGY ANALYSIS:
- Bidirectional dependencies: 47 (vs 0 target)
- Circular imports: 12 cycles detected
- Shared state: 8 global mutation points
- Service boundaries: UNDEFINED (0.23 cohesion score)

PARADOX MAP:
- "Cannot migrate without tests" ←→ "Cannot test without migration"
- "Need new features" ←→ "Cannot add features during migration"

INTERVENTION PRIORITY:
1. STRANGLER FIG pattern (isolate first, migrate second)
2. Dependency graph linearization
3. State extraction to dedicated service
4. Test infrastructure parallel build
```

## Output Formats

### `--format brief` Compact summary for quick assessment.

### `--format full` Complete analysis with all evidence and reasoning chains.

### `--format tactical` Action-oriented output with intervention priorities.

## Safety Constraints

### Ethical Boundaries

Dark Ops operates under strict ethical constraints:

1. **Transparency**: All analyses are documented in audit trail 2. **Non-manipulation**:
Recommendations inform, do not deceive 3. **Human authority**: Final decisions remain with humans 4.
**Harm prevention**: Interventions must pass ethical review

### Audit Trail

Every Dark Ops operation creates an immutable audit record:

```elixir
PrismaticAudit.record(%{
  operation: :dark_ops,
  type: analysis_type,
  target: target_domain,
  timestamp: DateTime.utc_now(),
  operator: operator_id,
  findings: structured_findings,
  recommendations: intervention_matrix,
  ethical_review: ethics_result
})
```

## Quality Gates

```
GATE 1: ACTIVATION CRITERIA
├── ∇∞ indicators present
├── Conventional approaches exhausted
├── Appropriate authority level
├── Ethical review passed
└── PASS/FAIL

GATE 2: ANALYSIS QUALITY
├── Evidence sufficiency (>3 independent signals)
├── Contradiction graph complete
├── Centrality analysis performed
├── Paradox mapping done
└── PASS/FAIL

GATE 3: INTERVENTION SAFETY
├── Unintended consequence analysis
├── Ethical boundary check
├── Risk assessment complete
├── Reversibility evaluation
└── PASS/FAIL

GATE 4: DOCUMENTATION
├── Audit trail complete
├── Decision rationale recorded
├── Evidence preserved
├── Intervention outcomes tracked
└── PASS/FAIL
```

## Related Commands

- `/dark-ops detect` → `/analyze` (deep structural analysis) - `/dark-ops map` → `/investigate`
(evidence gathering) - `/dark-ops intervene` → `/emergency` (crisis execution) - `/emergency` →
`/dark-ops audit` (post-incident review)

## Related Documentation

- **[Prismatic Dark Ops Specification](../../docs/architecture/prismatic-dark-ops-specification.md)** -
Complete technical specification - **[NABLA-Infinity
Engine](../../docs/architecture/nabla-infinity-epistemic-engine-specification.md)** - Epistemic
processing pipeline - **[NO MERCY, NO DOUBTS
Doctrine](../.aiad/doctrine/no-mercy-no-doubts.doctrine.md)** - Execution principles

---

**🔮 DARK OPS AUTHORITY: This command activates structural crisis detection mode. Use for situations
where conventional optimization has failed. All operations are audited and subject to ethical
review.**

**Command Status**: ✅ Active **Version**: 1.0.0 **Created**: 2026-01-11

---

**AIAD Information**: - **Created**: 2026-01-11 - **Standard**: AIAD v1.0.0 - **Category**:
crisis-detection - **Agent**: structural-analyst

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
