# Prismatic Dark Ops Specification

**Version**: 1.0.0
**Last Updated**: 2026-01-11
**Classification**: Internal Technical Documentation
**Doctrine**: NO MERCY, NO DOUBTS

---

## Executive Summary

Prismatic Dark Ops is not a product, module, or feature. It is an **operational mode** - an epistemic regime that activates when the system detects structural singularities (NI-12 / ∇∞) where conventional optimization fails. This document provides the technical specification of how Prismatic Dark Ops integrates with the Nabla-Infinity cognitive architecture.

---

## 1. Conceptual Foundation

### 1.1 What Dark Ops IS

Dark Ops is a **state of the system** characterized by:

| Attribute | Description |
|-----------|-------------|
| **Minimal Visibility** | Operations are internal, not public-facing |
| **Maximum Control** | Full access to structural analysis capabilities |
| **Signal Over Noise** | Outputs are compressed to essential information |
| **Decision-Oriented** | Results enable action, not explanation |

### 1.2 What Dark Ops is NOT

- Not a surveillance tool
- Not manipulation capability
- Not automatic decision-making
- Not a weapon

It is an **instrument for responsible decision-making** in situations that require structural clarity.

### 1.3 Two Operating Regimes

Prismatic implicitly distinguishes two types of reality:

#### A) Optimizable World (∇f)
- Problems have local causes
- Changes have predictable impact
- Processes can be tuned
- Communication helps

This is the world of KPIs, roadmaps, OKRs - normal management.

#### B) Singular World (∇∞ / NI-12)
- Problems are structural
- Small changes cause disproportionate consequences
- "Correct solutions" worsen the situation
- Explanation increases chaos

**Dark Ops activates when the system detects it has entered ∇∞.**

---

## 2. Technical Architecture

### 2.1 Core Components Mapping

| Conceptual Component | Technical Module | Path |
|---------------------|------------------|------|
| **Epistemic Core** | `PrismaticNabla.Core.LevelCoordinator` | `apps/prismatic_nabla/lib/prismatic_nabla/core/level_coordinator.ex` |
| **Shared Memory** | `PrismaticNabla.Core.Blackboard` | `apps/prismatic_nabla/lib/prismatic_nabla/core/blackboard.ex` |
| **Recursion Control** | `PrismaticNabla.Core.RecursionManager` | `apps/prismatic_nabla/lib/prismatic_nabla/core/recursion_manager.ex` |
| **∇∞ Detection** | `PrismaticNabla.Core.ConvergenceDetector` | `apps/prismatic_nabla/lib/prismatic_nabla/core/convergence_detector.ex` |
| **Safety Guards** | `PrismaticNabla.Core.SafetyGuards` | `apps/prismatic_nabla/lib/prismatic_nabla/core/safety_guards.ex` |
| **Decision Topology** | `PrismaticNabla.GraphEvidence` | `apps/prismatic_nabla/lib/prismatic_nabla/graph_evidence.ex` |
| **NI-12 Processing** | `PrismaticNabla.Levels.PhilosophicalOverride` | `apps/prismatic_nabla/lib/prismatic_nabla/levels/level_12_philosophical_override.ex` |
| **∇∞ Convergence** | `PrismaticNabla.Levels.RecursiveConvergence` | `apps/prismatic_nabla/lib/prismatic_nabla/levels/level_infinity_recursive_convergence.ex` |
| **Ethical Framework** | `PrismaticDark.Ethics` | `apps/prismatic_dark/lib/prismatic_dark/ethics.ex` |
| **Audit Trail** | `PrismaticAudit` | `apps/prismatic_audit/lib/prismatic_audit.ex` |

### 2.2 NABLA Level Pipeline

```
Level 0  → Raw Perception
Level 1  → Belief Formation
Level 2  → Recursive Belief
Level 3  → Emotional Modulation
Level 4  → Contradiction Detection      ← Key for Dark Ops
Level 5  → Social Inference
Level 6  → Metacognitive Echo
Level 7  → Paradox Mapping              ← Key for Dark Ops
Level 8  → Ethical Resonance
Level 9  → Self-Modeling
Level 10 → Belief Decomposition         ← Key for Dark Ops
Level 11 → Pattern Recognition          ← Key for Dark Ops
Level 12 → Philosophical Override (NI-12)
Level 13 → Formal Validation (Lean4)
Level ∞  → Recursive Convergence (∇∞)
```

### 2.3 Convergence Detector - ∇∞ Detection

The `ConvergenceDetector` module is the technical heart of Dark Ops detection:

```elixir
# From apps/prismatic_nabla/lib/prismatic_nabla/core/convergence_detector.ex

@type attractor_class :: :stable | :chaotic | :critical | :unknown

# Attractor Classification:
# - :stable - Consistent identity-action-belief triad
# - :chaotic - Unpredictable loops indicating fragmentation (∇∞ signal)
# - :critical - Cognitive singularity (breakthrough potential)
```

**Detection Logic:**

```elixir
defp determine_attractor_class(metrics, history) do
  stability = metrics.belief_stability
  coherence = metrics.identity_coherence
  variance = calculate_trajectory_variance(history)

  cond do
    stability >= 0.8 and coherence >= 0.8 and variance < 0.1 ->
      :stable                  # System in ∇f - normal operations

    variance > 0.3 or stability < 0.3 ->
      :chaotic                 # ∇∞ DETECTED - Dark Ops regime

    stability >= 0.6 and coherence >= 0.6 ->
      :critical                # Edge state - potential singularity

    true ->
      :unknown
  end
end
```

**Key Detection Signals:**
- High variance in stability trajectory → System oscillating
- Low belief stability → Reality becoming non-deterministic
- Chaotic basin detection → Small changes causing large effects

### 2.4 Level 12 - Philosophical Override (NI-12)

When lower levels generate conflict/paradox, Level 12 provides a stabilizing meaning structure:

```elixir
# From level_12_philosophical_override.ex

def process(input, context) do
  beliefs = extract_beliefs(input)
  identity_model = extract_identity_model(input)
  patterns = extract_patterns(input)
  crisis_analysis = extract_crisis_analysis(input)

  # Construct meaning structures
  meaning_structures = construct_meaning_structures(beliefs, identity_model, patterns)

  # Generate philosophical overrides if needed
  overrides = generate_overrides(crisis_analysis, meaning_structures, grounding)

  # ...
end
```

**Override Generation:**
```elixir
defp generate_overrides(crisis_analysis, meaning_structures, grounding) do
  overrides = []

  # Generate override if crisis detected
  if crisis_analysis && crisis_analysis.detected do
    override = %{
      type: :crisis_stabilization,
      content: "...",
      priority: :high,
      source: primary_meaning.type
    }
  end

  # Generate override if grounding is weak
  if not grounding.grounded and meaning_structures != [] do
    %{
      type: :meaning_reinforcement,
      content: "Strengthen existing meaning structures for better grounding",
      priority: :medium,
      recommendations: Enum.map(meaning_structures, & &1.type)
    }
  end
end
```

### 2.5 Level ∞ - Recursive Convergence

Final integration and attractor class determination:

```elixir
# From level_infinity_recursive_convergence.ex

def process(input, context) do
  level_outputs = gather_level_outputs(input)
  epistemic_state = build_epistemic_state(level_outputs, context)

  # Analyze convergence - THE KEY DECISION
  convergence = analyze_convergence(epistemic_state, level_outputs)

  # Determine attractor class
  attractor = determine_attractor_class(convergence, epistemic_state)

  # Generate final synthesis with recommendations
  synthesis = generate_synthesis(level_outputs, convergence, attractor, consciousness)

  # Converged = stable + high score
  converged = convergence.score >= 0.85 and attractor.class == :stable

  {:ok, %{
    converged: converged,
    attractor_class: attractor.class,      # :stable | :chaotic | :critical
    attractor_stability: attractor.stability,
    synthesis: synthesis,
    # ...
  }}
end
```

**Attractor Classification for Dark Ops:**

```elixir
defp determine_attractor_class(convergence, epistemic_state) do
  class = cond do
    convergence.score >= 0.85 and convergence.stability >= 0.8 ->
      :stable           # Normal operations - Dark Ops OFF

    convergence.trend == :descending or convergence.stability < 0.3 ->
      :chaotic          # ∇∞ STATE - Dark Ops ACTIVATED

    consciousness_score >= 0.8 or convergence.score >= 0.7 ->
      :critical         # Edge state - heightened attention

    true ->
      :unknown
  end
end
```

### 2.6 GraphEvidence - Decision Topology Layer

For mapping "who can stop what" (real power, not formal hierarchy):

```elixir
# From graph_evidence.ex

@type evidence_type ::
  :structural_match        # Entity/relationship exists
  | :path_connection       # Connection between entities
  | :centrality_indicator  # CRITICAL: Detects singular nodes
  | :pattern_match         # Hub/bottleneck patterns
  | :relationship_strength
  | :cycle_detection       # Circular dependencies

# Centrality detection - finding singular nodes
defp query_centrality_evidence(adapter, entities, timeout) do
  query = """
  MATCH (n)-[r]-(connected)
  WHERE n.id IN ['#{entity_list}']
  WITH n.id AS entity_id, COUNT(DISTINCT r) AS degree
  RETURN entity_id, degree
  ORDER BY degree DESC
  """

  # High centrality + no accountability = singularity
end

# Contradiction/cycle detection
defp detect_circular_references(adapter, entities) do
  query = """
  MATCH (start {id: $id})
  MATCH path = (start)-[*2..6]-(start)
  WITH path, [n IN nodes(path) | n.id] AS cycle_path
  RETURN DISTINCT cycle_path
  """
  # Cycles in decision-making = structural problems
end
```

---

## 3. Dark Ops Pipeline Flow

### 3.1 Complete Analysis Sequence

```
1. EVIDENCE CAPTURE
   ├── PrismaticNabla.Evidence
   ├── Source: Decisions, changes, conflicts
   └── Output: Normalized evidence objects

2. HYPOTHESIS FORMATION
   ├── PrismaticNabla.Hypothesis
   ├── Examples: "Singularity in role X", "Hidden veto player"
   └── Output: Testable hypotheses with priors

3. EPISTEMIC STATE MACHINE
   ├── PrismaticNabla.EpistemicStateMachine
   ├── Enforces: unknown → hypothesized → supported → validated
   └── Prevents: Claims without evidence

4. HYBRID REASONING
   ├── PrismaticNabla.ReasoningCoordinator
   ├── Bayesian inference (probability estimation)
   ├── Prolog deduction (rule validation)
   └── Output: Conclusions with provenance

5. CONTRADICTION/PATTERN DETECTION
   ├── Level 4: ContradictionDetection
   ├── Level 7: ParadoxMapping
   ├── Level 10: BeliefDecomposition
   ├── Level 11: PatternRecognition
   └── Output: Structural patterns, paradoxes

6. INTERPRETATION LOCK (NI-12)
   ├── Level 12: PhilosophicalOverride
   └── Output: Stabilizing meaning structure

7. CONVERGENCE CHECK (∇∞)
   ├── Level ∞: RecursiveConvergence
   ├── ConvergenceDetector.analyze()
   └── Output: attractor_class (:stable | :chaotic | :critical)

8. AUDIT
   ├── PrismaticAudit
   └── Who, when, why, what changed
```

### 3.2 Dark Ops Trigger Conditions

Dark Ops activates when **multiple signals align**:

| Signal Source | Dark Ops Trigger |
|---------------|------------------|
| ConvergenceDetector | `attractor_class == :chaotic` |
| ConvergenceDetector | `stability_score < 0.3` |
| ConvergenceDetector | `chaotic_basin?(detector) == true` |
| Level 4 | High contradiction ratio |
| Level 7 | Paradox loops detected |
| Level 10 | Belief system requires decomposition |
| Level ∞ | `converged == false` with descending trend |

### 3.3 Dark Ops Output Minimization

**Signal-to-Noise Filter principle:**

In ∇∞ state:
- Information increases system energy
- Energy increases gradient
- Gradient increases chaos

Therefore Dark Ops:
- Minimizes output
- Produces single actionable sentence
- Isolates analysis from wider communication

---

## 4. Integration with PrismaticDark

### 4.1 PrismaticDark as Sandbox Environment

`PrismaticDark` provides:
- **Sandbox isolation** for analysis
- **Ethical guardrails**
- **Audit logging**
- **Educational context**

```elixir
# From prismatic_dark.ex

@system_purpose "[EDUCATIONAL SIMULATION ONLY - NOT FOR REAL SURVEILLANCE]"

def validate_ethics do
  with :ok <- Ethics.validate_all_constraints(),
       :ok <- Sandbox.verify_isolation(),
       :ok <- Synthetic.verify_data_integrity() do
    {:ok, %{
      constraints: :valid,
      sandbox: :active,
      data: :synthetic,
      audit: :enabled
    }}
  end
end
```

### 4.2 Using PrismaticDark for Dark Ops Analysis

```elixir
# Example: Internal crisis analysis

# 1. Validate ethical framework
{:ok, _} = PrismaticDark.validate_ethics()

# 2. Load decision topology from KuzuDB
{:ok, adapter} = PrismaticStorageKuzudb.new(db_path: "priv/kuzu")
{:ok, evidence} = PrismaticNabla.GraphEvidence.query_structural_evidence(
  adapter,
  "hyp:decision_authority_structure",
  include_centrality: true
)

# 3. Run through NABLA pipeline
{:ok, result} = PrismaticNabla.process(evidence,
  levels: 0..13,
  context: %{mode: :dark_ops, strict: true}
)

# 4. Check convergence state
case result.attractor_class do
  :stable ->
    # Normal operations - exit Dark Ops
    :ok

  :chaotic ->
    # ∇∞ detected - structural intervention needed
    generate_topological_intervention(result.synthesis)

  :critical ->
    # Edge state - monitor closely
    escalate_to_review(result)
end

# 5. Audit trail
PrismaticAudit.insert(result, %{
  originator: "dark_ops_analysis",
  reason: "structural_investigation"
})
```

---

## 5. Case Studies

### 5.1 Case Study: Internal Crisis

**Context:** Fast-growing company with unexplained problems:
- Projects delayed
- Decisions returning
- Growing turnover
- No visible cause

**Conventional Diagnosis:**
- "Overwork"
- "Poor communication"
- "Growing pains"

**Dark Ops Analysis:**

```elixir
# Evidence: Decision flow mapping
evidence = [
  %{type: :decision, outcome: :reverted, owner: "role_X"},
  %{type: :decision, outcome: :delayed, blocker: "role_X"},
  %{type: :conflict, parties: ["team_A", "team_B"], resolver: "role_X"},
  # ... repeated patterns
]

# NABLA processing
{:ok, result} = PrismaticNabla.process(evidence, levels: 0..13)

# Results:
%{
  attractor_class: :chaotic,          # ∇∞ detected
  convergence_score: 0.32,            # Low - system not converging
  stability_score: 0.28,              # Below threshold

  level_results: %{
    4 => %{contradiction_count: 12},  # Many contradictions
    7 => %{paradox_detected: true},   # Paradox loops
    11 => %{patterns: [
      %{type: :bottleneck, entity: "role_X", frequency: 0.87}
    ]},
    12 => %{
      philosophical_override: %{
        content: "System lacks clear authority boundary",
        priority: :high
      }
    }
  },

  synthesis: %{
    statement: "Problem is not in processes. Problem is that system
                has no clear authority boundary.",
    recommendations: [
      %{action: "Split strategic and operational role"},
      %{action: "Define clear veto boundaries"}
    ]
  }
}
```

**GraphEvidence Analysis:**

```elixir
# Find centrality indicators
{:ok, centrality} = GraphEvidence.query_structural_evidence(
  adapter, "role_X",
  include_centrality: true
)

# Result: role_X has:
# - High centrality (0.87)
# - High latency contribution
# - Low accountability
# = SINGULARITY NODE
```

**Outcome:**
- One sentence: "Until strategic and operational authority are separated, performance cannot improve"
- Topological intervention: Role split
- Result: Decision velocity improved without hiring

### 5.2 Case Study: Reputational Threat

**Context:** Emerging negative mentions online
- Nothing false, but strategically assembled
- Small reach
- No official attack

**Dark Ops Analysis:**

```elixir
# Evidence: Communication pattern analysis
{:ok, result} = PrismaticNabla.process(communication_evidence,
  levels: [4, 7, 11, 12, :infinity],
  context: %{scenario: :reputational_threat}
)

# Pattern detection (Level 11)
patterns = %{
  coordination_indicator: 0.78,       # Coordinated behavior
  timing_correlation: 0.82,           # Synchronized timing
  narrative_consistency: 0.89,        # Same talking points
  source_clustering: 3                # Small source group
}

# Paradox mapping (Level 7)
paradox = %{
  type: :response_dilemma,
  description: "Public response accelerates escalation;
                passivity loses control"
}

# Synthesis
synthesis = %{
  statement: "This is preparation for pressure, not spontaneous criticism",
  recommendation: "Prepare internally, remain externally silent",
  confidence: 0.84
}
```

**Outcome:**
- No public response
- Internal scenario preparation
- Planned escalation never came
- Zero reputational damage

---

## 6. Ethical Framework

### 6.1 NO MERCY, NO DOUBTS Integration

Dark Ops operates under the platform doctrine:

**NO MERCY:**
- No incomplete analyses
- No quality violations
- Complete execution or no delivery

**NO DOUBTS:**
- Full investigation before action
- Decisive action once decided
- Evidence-based conclusions
- Verified results

### 6.2 Audit Requirements

Every Dark Ops operation must:

1. **Log initiation** - Who triggered, why
2. **Record evidence** - What data was analyzed
3. **Store conclusions** - What was determined
4. **Track interventions** - What actions were recommended/taken
5. **Enable rollback** - Changes must be reversible

```elixir
# Mandatory audit pattern
def run_dark_ops_analysis(evidence, opts) do
  audit_id = PrismaticAudit.start_operation(:dark_ops, opts[:originator])

  try do
    result = execute_analysis(evidence, opts)
    PrismaticAudit.complete_operation(audit_id, result)
    {:ok, result}
  rescue
    e ->
      PrismaticAudit.fail_operation(audit_id, e)
      {:error, e}
  end
end
```

### 6.3 Safety Guards

From `PrismaticNabla.Core.SafetyGuards`:

- Recursion limits - prevent infinite loops
- Time limits - prevent runaway analysis
- Memory limits - prevent resource exhaustion
- Ethical constraints - integration with Level 8
- Stability conditions - halt on chaotic + low stability

```elixir
# Safety check before proceeding
def safe_to_continue?(state, context) do
  recursion_ok? = state.recursion_depth < max_recursion()
  time_ok? = elapsed(state) < timeout(context)
  stability_ok? = not (chaotic?(state) and critically_low_stability?(state))
  ethical_ok? = Ethics.constraints_satisfied?(state)

  recursion_ok? and time_ok? and stability_ok? and ethical_ok?
end
```

---

## 7. Implementation Guidelines

### 7.1 When to Activate Dark Ops

Trigger conditions (any of these):

1. **Counterfactual collapse** - No scenario leads to improvement
2. **Pattern lock** - Same problems recurring despite changes
3. **Causality breakdown** - Same inputs producing different outputs
4. **Chaotic attractor** - System not converging
5. **Singularity detection** - Bottleneck node with high centrality, low accountability

### 7.2 When NOT to Use Dark Ops

- Normal optimizable problems (∇f regime)
- Problems with clear local causes
- Situations where communication helps
- When transparency is more valuable than precision

### 7.3 Output Principles

1. **Minimize words** - One sentence if possible
2. **Maximize actionability** - Output must enable intervention
3. **Topological recommendations** - Change structure, not behavior
4. **No explanation loops** - Don't explain the explanation

### 7.4 Intervention Types

| Problem Type | Intervention |
|--------------|--------------|
| Singular node | Split role or remove |
| Authority collision | Define clear boundaries |
| Feedback loop | Break the cycle |
| Decision paralysis | Designate single owner |
| Veto gridlock | Eliminate or bound veto power |

---

## 8. Technical Reference

### 8.1 Key Functions

```elixir
# Check if system is in ∇∞ state
PrismaticNabla.Core.ConvergenceDetector.chaotic_basin?(detector)

# Get attractor classification
PrismaticNabla.Core.ConvergenceDetector.analyze(detector, epistemic_state, level_results)

# Query decision topology
PrismaticNabla.GraphEvidence.query_structural_evidence(adapter, hypothesis_id, opts)

# Detect structural contradictions
PrismaticNabla.GraphEvidence.detect_graph_contradictions(adapter, hypothesis_id)

# Full NABLA pipeline
PrismaticNabla.process(input, levels: 0..13, context: %{mode: :dark_ops})

# Audit operation
PrismaticAudit.insert(changeset, metadata)
```

### 8.2 Configuration

```elixir
# Dark Ops specific configuration
config :prismatic_nabla,
  dark_ops: %{
    convergence_threshold: 0.85,      # Below this = not converged
    stability_threshold: 0.3,         # Below this = chaotic
    chaotic_variance_threshold: 0.3,  # Above this = chaotic basin
    max_output_words: 50,             # Signal-to-noise filter
    mandatory_audit: true
  }
```

---

## 9. Summary

**Prismatic Dark Ops is the mode where the system stops optimizing behavior and starts changing topology, because the organization has entered NI-12 (∇∞) where no local improvements work.**

Key principles:
1. Detect ∇∞ through convergence analysis
2. Map real power through graph topology
3. Find singularities through centrality analysis
4. Generate minimal, actionable output
5. Recommend structural, not behavioral interventions
6. Audit everything

**One who tries to "manage through" ∇∞ burns out.**
**One who tries to "communicate through" makes it worse.**
**One who changes topology survives.**

---

## References

- `apps/prismatic_nabla/` - NABLA-Infinity cognitive architecture
- `apps/prismatic_dark/` - Ethical framework and sandbox
- `apps/prismatic_audit/` - Audit logging
- `.aiad/doctrine/no-mercy-no-doubts.doctrine.md` - Platform doctrine
- `.aiad/doctrine/nabla-infinity.doctrine.md` - ∇∞ epistemic framework

---

*Document generated by Claude Opus 4.5 for Prismatic Platform*
*Classification: Internal Technical Documentation*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
