# Prismatic Bifurcation - Agent Deployment Guide

**Version**: 2.1.0
**Last Updated**: 2026-01-27
**Status**: Production
**Domain**: Dynamic Systems Analysis / Intelligence

---

## Navigation

| Level | Document | Description |
|-------|----------|-------------|
| **Platform Agents** | [AGENTS.md](../../AGENTS.md) | Complete agent ecosystem |
| **Platform** | [CLAUDE.md](../../CLAUDE.md) | Platform documentation |
| **Registry** | [AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md) | All 393 agents |
| **Commands** | [COMMAND_REGISTRY.md](../../.claude/COMMAND_REGISTRY.md) | All 202 commands |

### App Documentation

| Document | Purpose |
|----------|---------|
| [README.md](./README.md) | User-facing overview |
| [CLAUDE.md](./CLAUDE.md) | Development guide |
| [AGENTS.md](./AGENTS.md) | Agent deployment (this file) |
| [ALGORITHMS.md](./ALGORITHMS.md) | Algorithm reference |

---

## Overview

Agent deployment patterns for **prismatic_bifurcation** - the platform's dynamic systems analysis engine. This module provides bifurcation detection, DIL (Decision Integrity Layer) integration, NABLA axiom enforcement, and formal verification capabilities.

### Key Capabilities

| Capability | Description | Entry Point |
|------------|-------------|-------------|
| **Bifurcation Detection** | Detect regime changes in time series | `PrismaticBifurcation.detect/3` |
| **DIL Compliance** | Decision envelope validation | `DecisionEnvelope.new/1` |
| **NABLA Enforcement** | 7 axiom verification | `Nabla.AxiomEnforcement.enforce_all/1` |
| **Formal Verification** | Lean4 + Prolog proofs | `Lean4.VerificationBridge` |
| **Platform Integration** | Full Supreme engine | `Supreme.UnifiedEngine` |

---

## Primary Agents

### Domain-Level Agents

| Agent | Authority | Primary Use Case | Commands |
|-------|-----------|------------------|----------|
| **Bifurcation Coordinator** | SUPREME | Platform-wide bifurcation orchestration | `/orchestrate`, `/bifurcation` |
| **Mathematical Analysis Specialist** | DOMAIN | Deep numerical analysis | `/analyze`, `/compute` |
| **Dynamic Systems Expert** | DOMAIN | System dynamics interpretation | `/dynamics`, `/stability` |
| **DIL Envelope Specialist** | TACTICAL | Decision envelope management | `/dil`, `/envelope` |

### Supporting Agents

| Agent | Authority | Specialty | Trigger |
|-------|-----------|-----------|---------|
| **NABLA Axiom Enforcer** | DOMAIN | Axiom compliance verification | Automatic on detection |
| **Trinity Gate Validator** | DOMAIN | 4-layer validation | Confidence > 0.8 |
| **VETO Authority** | SUPREME | Decision blocking | Axiom violations |
| **HALT Optimizer** | TACTICAL | Action optimization | Uncertainty > 0.5 |

---

## Agent Deployment Patterns

### Pattern 1: Simple Detection

For basic bifurcation detection without full platform integration.

```bash
# Detect bifurcations in time series data
/detect :hopf --data $TIME_SERIES --threshold 0.8
```

**Agent Flow**:
```
User Request
    |
    v
[Mathematical Analysis Specialist]
    |
    v
PrismaticBifurcation.detect/3
    |
    v
Detection Result
```

**Elixir Implementation**:
```elixir
# Agent: Mathematical Analysis Specialist
def handle_detect(data, opts) do
  detector = PrismaticBifurcation.detector(:hopf, opts)
  PrismaticBifurcation.detect(detector, data, opts)
end
```

### Pattern 2: Multi-Detector Consensus

For robust detection using multiple algorithms.

```bash
# Multi-detector analysis
/analyze --multi-detect --detectors "hopf,crisis,saddle_node" --data $DATA
```

**Agent Flow**:
```
User Request
    |
    v
[Bifurcation Coordinator]
    |
    +---> [Hopf Specialist]
    +---> [Crisis Specialist]
    +---> [Saddle-Node Specialist]
    |
    v
[Consensus Aggregator]
    |
    v
Unified Result
```

**Elixir Implementation**:
```elixir
# Agent: Bifurcation Coordinator
def handle_multi_detect(data, detector_types, opts) do
  detectors = Enum.map(detector_types, &PrismaticBifurcation.detector/1)
  PrismaticBifurcation.Detection.multi_detect(detectors, data, opts)
end
```

### Pattern 3: Full DIL Compliance

For production decisions requiring audit trails and validation.

```bash
# DIL-compliant analysis
/orchestrate "analyze time series with full DIL compliance"
```

**Agent Flow**:
```
User Request
    |
    v
[Bifurcation Coordinator]
    |
    v
[DIL Envelope Specialist]
    |
    +---> Create DecisionEnvelope
    +---> Validate Invariants (I1-I14)
    +---> NABLA Axiom Check
    +---> Trinity Gate (if confidence > 0.8)
    |
    v
[Audit Trail Recorder]
    |
    v
Sealed DecisionEnvelope
```

**Elixir Implementation**:
```elixir
# Agent: DIL Envelope Specialist
def handle_dil_analysis(data, context) do
  alias PrismaticBifurcation.Supreme.UnifiedEngine

  {:ok, engine} = UnifiedEngine.start_link(
    enable_nabla: true,
    enable_lean4: true,
    enable_prolog: true
  )

  UnifiedEngine.analyze_dil(engine, data, context)
end
```

### Pattern 4: Real-Time Monitoring

For continuous bifurcation detection with alerting.

```bash
# Start real-time monitor
/monitor --bifurcation --stream $DATA_STREAM --alert-threshold 0.7
```

**Agent Flow**:
```
Data Stream
    |
    v
[Real-Time Monitor Agent]
    |
    +---> Window Collection
    +---> Quick Analysis (low latency)
    +---> Threshold Check
    |
    v
[Alerting Agent]         [Bifurcation Coordinator]
    |                           |
    v                           v
Send Alert               Deep Analysis (if triggered)
```

**Elixir Implementation**:
```elixir
# Agent: Real-Time Monitor
def handle_monitoring(data_source, opts) do
  detector = PrismaticBifurcation.detector(:hopf, opts)
  PrismaticBifurcation.monitor(detector, data_source, opts)
end
```

### Pattern 5: Supreme Unified Analysis

Full platform integration with all verification layers.

```bash
# Supreme analysis with all integrations
/archer-supreme "bifurcation analysis" --session $SESSION --formal-verification
```

**Agent Flow**:
```
User Request
    |
    v
[ARCHER SUPREME]
    |
    v
[Bifurcation Coordinator]
    |
    +---> Layer 1: Detection Core
    |         +---> All Detectors
    |         +---> Numerical Analysis
    |
    +---> Layer 2: Formal Verification
    |         +---> Lean4 Proofs
    |         +---> Prolog Reasoning
    |
    +---> Layer 3: Epistemic Control
    |         +---> NABLA Axioms
    |         +---> VETO Authority
    |         +---> HALT Optimizer
    |
    +---> Layer 4: Platform Integration
              +---> Stack Mode
              +---> Quality Gates
              +---> MCP Services
    |
    v
[DIL Envelope Specialist]
    |
    v
Complete unified_result in DecisionEnvelope
```

**Elixir Implementation**:
```elixir
# Agent: ARCHER SUPREME delegation
def handle_supreme_analysis(data, context) do
  alias PrismaticBifurcation.Supreme.UnifiedEngine

  {:ok, engine} = UnifiedEngine.start_link(
    enable_lean4: true,
    enable_prolog: true,
    enable_nabla: true,
    enable_stack_mode: true,
    confidence_threshold: context.confidence_threshold
  )

  full_context = %{
    source: :supreme,
    session_id: context.session_id,
    frame_id: context.frame_id,
    agent_id: "archer_supreme",
    epistemic_level: 5,
    confidence_threshold: 0.85,
    require_formal_verification: true,
    require_prolog_reasoning: true
  }

  UnifiedEngine.analyze_dil(engine, data, full_context)
end
```

---

## NABLA Axiom Agent Coordination

### Axiom Enforcement Flow

```
Detection Request
    |
    v
[NABLA Axiom Enforcer]
    |
    +---> Check Signal Plurality (min 2)
    +---> Check Time Decay
    +---> Check Provenance
    +---> Check Unknown Valid
    +---> Check Source Independence
    +---> Check Contradiction Evidence
    +---> Check Absence Tracking
    |
    v
Axiom Compliant? ----NO----> [VETO Authority] --> BLOCK
    |
   YES
    |
    v
Proceed with Detection
```

### Axiom-Specific Agent Actions

| Axiom | Agent Action | On Violation |
|-------|--------------|--------------|
| Signal Plurality | Verify 2+ signals present | VETO |
| Contradiction Evidence | Preserve conflicting results | Log + Continue |
| Absence Informative | Track non-detections | Log |
| Time Decay | Apply confidence decay | Reduce confidence |
| Unknown Valid | Accept unknown types | Allow |
| Source Independence | Prefer multi-detector | Weight adjustment |
| Provenance Mandatory | Verify source chain | VETO |

---

## Trinity Gate Validation Agents

### 4-Layer Validation Flow

```
High-Confidence Decision (confidence > 0.8)
    |
    v
[Trinity Gate Coordinator]
    |
    +---> Layer 1: [Structural Validator]
    |         Graph theory validation
    |
    +---> Layer 2: [Logical Validator]
    |         Prolog rule checking
    |
    +---> Layer 3: [Formal Validator]
    |         Lean4 proof verification
    |
    +---> Layer 4: [Consciousness Validator]
              Meta-cognitive check
    |
    v
All Passed? ----NO----> Reject Decision
    |
   YES
    |
    v
Approved for Publication
```

---

## Stack Mode Integration

### Conversation Frame Management

```
Conversation Stack
    |
    +---> Frame 0: Initial context
    +---> Frame 1: Analysis request
    +---> Frame 2: Detection in progress
    +---> Frame 3: Bifurcation detected! <-- CHECKPOINT
    +---> Frame 4: (awaiting user decision)
```

### Hard Stop Conditions

| Condition | Agent Action | Stack Effect |
|-----------|--------------|--------------|
| Critical bifurcation + low confidence | [HALT Agent] | Hard stop |
| NABLA violation | [VETO Authority] | Checkpoint |
| High confidence bifurcation | [Fork Agent] | Fork for exploration |
| Normal operation | Continue | None |

**Agent Implementation**:
```elixir
# Stack Mode Agent
def check_stack_action(detection_result, epistemic_analysis, state) do
  cond do
    detection_result.bifurcation_type in [:crisis, :codimension2] and
        epistemic_analysis.confidence_level < 0.70 ->
      :hard_stop

    detection_result.bifurcation_type != :none and
        length(epistemic_analysis.axioms_violated) > 0 ->
      :checkpoint

    detection_result.bifurcation_type != :none and
        epistemic_analysis.confidence_level > state.confidence_threshold ->
      :fork_required

    true ->
      :continue
  end
end
```

---

## Command Reference

### Primary Commands

| Command | Agent | Description |
|---------|-------|-------------|
| `/detect` | Mathematical Analysis Specialist | Simple detection |
| `/bifurcation` | Bifurcation Coordinator | Multi-detector analysis |
| `/analyze` | Dynamic Systems Expert | Deep analysis |
| `/dil` | DIL Envelope Specialist | DIL-compliant operation |
| `/monitor` | Real-Time Monitor | Continuous monitoring |

### Advanced Commands

| Command | Agent | Description |
|---------|-------|-------------|
| `/orchestrate "bifurcation ..."` | Bifurcation Coordinator | Full orchestration |
| `/archer-supreme "bifurcation"` | ARCHER SUPREME | Supreme analysis |
| `/trinity-gate` | Trinity Gate Coordinator | 4-layer validation |
| `/veto` | VETO Authority | Manual veto |
| `/halt` | HALT Optimizer | Halt evaluation |

### Numerical Analysis Commands

| Command | Module | Description |
|---------|--------|-------------|
| `/dfa` | Numerical.DFA | Detrended fluctuation |
| `/hurst` | Numerical.Hurst | Hurst exponent |
| `/entropy` | Numerical.Entropy | Entropy measures |
| `/rqa` | Numerical.RQA | Recurrence analysis |
| `/poincare` | Numerical.Poincare | Poincare maps |
| `/lyapunov` | Numerical.Lyapunov | Lyapunov exponents |

---

## Agent Configuration

### Agent Initialization

```yaml
# bifurcation-agents.yaml
agents:
  bifurcation_coordinator:
    authority: SUPREME
    modules:
      - PrismaticBifurcation.Supreme.UnifiedEngine
      - PrismaticBifurcation.Detection
    capabilities:
      - multi_detect
      - platform_coordination
      - dil_compliance
    doctrine:
      - no-mercy-no-doubts
      - nabla-infinity

  mathematical_specialist:
    authority: DOMAIN
    modules:
      - PrismaticBifurcation.Numerical.*
    capabilities:
      - numerical_analysis
      - algorithm_selection
    performance:
      max_latency_ms: 100
      memory_limit_mb: 500

  dil_specialist:
    authority: TACTICAL
    modules:
      - PrismaticBifurcation.DecisionEnvelope
      - PrismaticBifurcation.DIL.*
    capabilities:
      - envelope_creation
      - invariant_validation
      - audit_management
    compliance:
      invariants: [I1, I2, I3, I4, I5, I6, I7, I8, I9, I10, I11, I12, I13, I14]
```

---

## Error Handling

### Agent Error Responses

| Error | Responsible Agent | Action |
|-------|-------------------|--------|
| `{:error, :insufficient_data}` | Mathematical Specialist | Request more data |
| `{:error, :constant_time_series}` | Detection Agent | Report no variance |
| `{:violation, :signal_plurality, _}` | NABLA Enforcer | Trigger VETO |
| `{:error, {:dil_validation_failed, violations}}` | DIL Specialist | Report violations |
| `{:hard_stop, reason, _}` | Stack Mode Agent | Block execution |

### Recovery Patterns

```elixir
# Agent recovery pattern
def handle_error({:error, :insufficient_data}, context) do
  {:request_more_data, %{
    min_required: 10,
    current: context.data_points,
    message: "Need at least 10 data points for detection"
  }}
end

def handle_error({:violation, axiom, reason}, context) do
  {:veto_triggered, %{
    axiom: axiom,
    reason: reason,
    recovery: "Address axiom violation before proceeding"
  }}
end
```

---

## Performance Guidelines

### Agent Latency Targets

| Agent | Operation | Target Latency |
|-------|-----------|----------------|
| Detection Agent | Single detect | < 50ms |
| Multi-Detect Coordinator | Consensus | < 200ms |
| DIL Specialist | Envelope creation | < 10ms |
| Trinity Gate | Full validation | < 500ms |
| Real-Time Monitor | Per-window | < 100ms |

### Resource Allocation

```elixir
# Agent resource configuration
config :prismatic_bifurcation, :agent_resources,
  bifurcation_coordinator: %{
    max_memory: 1_000_000_000,  # 1GB
    max_cpu: 0.8,
    max_concurrent: 10
  },
  mathematical_specialist: %{
    max_memory: 500_000_000,    # 500MB
    max_cpu: 0.5,
    max_concurrent: 20
  }
```

---

## Integration Examples

### Full Workflow Example

```bash
# 1. Start with orchestration
/orchestrate "analyze time series for bifurcations with DIL compliance"

# 2. System detects data requirement
# Agent: "Please provide time series data"

# 3. Provide data
/data load $TIME_SERIES_FILE

# 4. Multi-detector analysis runs automatically
# [Bifurcation Coordinator] orchestrates:
#   - Hopf detection
#   - Crisis detection
#   - Period-doubling detection
#   - NABLA verification
#   - DIL envelope creation

# 5. Result returned as DecisionEnvelope
# {
#   decision_type: :bifurcation_detected,
#   confidence: 0.87,
#   uncertainty: 0.10,
#   payload: %{
#     bifurcation_type: :hopf,
#     ...
#   }
# }
```

---

## Cross-References

### Related Agent Documentation

| Document | Description |
|----------|-------------|
| [Platform AGENTS.md](../../AGENTS.md) | All platform agents |
| [AIAD Agents](../../.aiad/agents/) | Agent specifications |
| [Command Registry](../../.claude/COMMAND_REGISTRY.md) | All commands |

### Doctrine References

| Document | Description |
|----------|-------------|
| [NM/ND Doctrine](../../.aiad/doctrine/no-mercy-no-doubts.doctrine.md) | Execution doctrine |
| [NABLA Doctrine](../../.aiad/doctrine/nabla-infinity.doctrine.md) | Epistemic framework |

---

## Version History

| Version | Date | Changes |
|---------|------|---------|
| 2.1.0 | 2026-01-27 | Added Poincare, PeriodDoubling, comprehensive agent docs |
| 2.0.0 | 2026-01-26 | Added DIL integration, Supreme engine |
| 1.0.0 | 2025-12 | Initial release |

---

**Authority**: Bifurcation Coordinator (SUPREME)
**Template Version**: 2.1.0
**Doctrine Compliance**: NM/ND + NABLA

---

**Footer Navigation**

| Previous | Up | Next |
|----------|-----|------|
| [CLAUDE.md](./CLAUDE.md) | [Platform AGENTS.md](../../AGENTS.md) | [ALGORITHMS.md](./ALGORITHMS.md) |

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
