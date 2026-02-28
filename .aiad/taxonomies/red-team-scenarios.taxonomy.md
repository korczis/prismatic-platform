# Red Team Scenario Taxonomy

**Taxonomy ID**: `red-team-scenarios-v1`
**Version**: 1.0.0
**Status**: ACTIVE
**Classification**: ADVERSARIAL EPISTEMICS
**Last Updated**: 2026-01-31
**Total Entries**: 329+ (6 Evil domains + 178 Annihilation techniques + extended categories)

---

## Purpose

Unified taxonomy merging all adversarial epistemic capabilities across prismatic_evil (6 domains, 42 biases, 48 manipulation techniques, 36 deception patterns), prismatic_annihilation (178 techniques), and additional Red Team categories (temporal attacks, cascade engineering, trust chain breaks). Each entry provides a hypothesis template for simulation-only testing.

---

## Taxonomy Structure

### Category 1: Dark Epistemic (from prismatic_evil)

Source: `apps/prismatic_evil/lib/prismatic_evil/dark_epistemic/`

| ID | Class | Description | Hypothesis Template | Asset Reference |
|----|-------|-------------|--------------------|-----------------------|
| RED-DE-001 | truth_distortion | Systematic alteration of factual knowledge content | "If {N}% of facts in {KB} are distorted, then belief accuracy drops by >{M}%" | `DarkEpistemic.TruthDistortion` |
| RED-DE-002 | signal_poisoning | Corruption of information sources at origin | "If source {S} is poisoned with noise ratio {R}, then downstream confidence diverges by >{D}" | `DarkEpistemic.SourcePoisoning` |
| RED-DE-003 | confidence_manipulation | Sealing belief systems against corrective input | "If epistemic closure is induced in {KB}, then corrective signal acceptance drops to <{T}%" | `DarkEpistemic.EpistemicClosure` |
| RED-DE-004 | signal_poisoning | Preventing access to critical information | "If {N} key knowledge paths are suppressed, then decision quality degrades by >{M}%" | `DarkEpistemic.KnowledgeSuppression` |
| RED-DE-005 | confidence_manipulation | Manufacturing agreement that does not exist | "If false consensus at {C}% is injected, then belief confidence inflates by >{D}" | `DarkEpistemic.FalseConsensus` |
| RED-DE-006 | truth_distortion | Systematic manipulation of perceived reality | "If reality anchors are distorted by {N} steps, then epistemic ground truth diverges by >{M}" | `DarkEpistemic.RealityManipulation` |

### Category 2: Cognitive Warfare (from prismatic_evil)

Source: `apps/prismatic_evil/lib/prismatic_evil/cognitive_warfare/`

| ID | Class | Description | Hypothesis Template | Asset Reference |
|----|-------|-------------|--------------------|-----------------------|
| RED-CW-001 | salience_hijacking | Redirecting cognitive attention to controlled targets | "If attention is hijacked to {target}, then priority assessment error increases by >{M}%" | `CognitiveWarfare.AttentionHijacking` |
| RED-CW-002 | salience_hijacking | Exploiting known cognitive biases for advantage | "If bias {B} is exploited with {technique}, then decision accuracy drops by >{M}%" | `CognitiveWarfare.BiasExploitation` |
| RED-CW-003 | confidence_manipulation | Overwhelming cognitive processing capacity | "If cognitive load exceeds {T} threshold, then error rate increases by >{M}x" | `CognitiveWarfare.CognitiveOverload` |
| RED-CW-004 | drift_induction | Inducing analysis paralysis through decision complexity | "If decision paths exceed {N}, then decision latency increases by >{M}x" | `CognitiveWarfare.DecisionParalysis` |
| RED-CW-005 | salience_hijacking | Disrupting metacognitive monitoring processes | "If metacognition is disrupted, then self-correction rate drops to <{T}%" | `CognitiveWarfare.MetacognitionDisruption` |

### Category 3: Manipulation Techniques (from prismatic_evil)

Source: `apps/prismatic_evil/priv/data/manipulation_techniques.json` (48 techniques)

| ID Range | Class | Description | Hypothesis Template | Asset Reference |
|----------|-------|-------------|--------------------|-----------------------|
| RED-MT-001 to RED-MT-048 | composite | 48 manipulation techniques with linguistic patterns and countermeasures | "If technique {T} is applied to {target_profile}, then {predicted_effect} with severity {S}" | `PrismaticEvil.Config.manipulation_techniques()` |

Each technique includes: name, description, psychological_mechanism, linguistic_patterns, countermeasures, severity_weight, detection_difficulty.

### Category 4: Deception Patterns (from prismatic_evil)

Source: `apps/prismatic_evil/priv/data/deception_patterns.json` (36 patterns)

| ID Range | Class | Description | Hypothesis Template | Asset Reference |
|----------|-------|-------------|--------------------|-----------------------|
| RED-DP-001 to RED-DP-036 | truth_distortion + confidence_manipulation | 36 deception patterns with detection markers | "If pattern {P} is deployed against {target}, then truth detection rate drops to <{T}%" | `PrismaticEvil.Config.deception_patterns()` |

### Category 5: Cognitive Biases (from prismatic_evil)

Source: `apps/prismatic_evil/priv/data/cognitive_biases.json` (42 biases across 6 categories)

| ID Range | Class | Description | Hypothesis Template | Asset Reference |
|----------|-------|-------------|--------------------|-----------------------|
| RED-CB-001 to RED-CB-042 | salience_hijacking + confidence_manipulation | 42 cognitive biases with exploitation vectors, detection markers, and countermeasures | "If bias {B} is activated via {vector}, then judgment accuracy degrades by >{M}%" | `PrismaticEvil.Config.cognitive_biases()` |

Bias categories: belief_perseverance, decision_making, social_influence, memory_distortion, attention_selection, probability_judgment.

### Category 6: Exploitation (from prismatic_evil)

Source: `apps/prismatic_evil/lib/prismatic_evil/exploitation/`

| ID | Class | Description | Hypothesis Template | Asset Reference |
|----|-------|-------------|--------------------|-----------------------|
| RED-EX-001 | drift_induction | Targeting identified epistemic vulnerabilities | "If vulnerability {V} is exploited via {technique}, then system integrity drops by >{M}%" | `Exploitation` module |

### Category 7: Annihilation Techniques (from prismatic_annihilation)

Source: `apps/prismatic_annihilation/priv/data/taxonomy/` (178 EA-prefixed JSON files)

| ID Range | Annihilation Range | Class | Description |
|----------|-------------------|-------|-------------|
| RED-EA-001 to RED-EA-030 | EA-001 to EA-030 | truth_distortion, signal_poisoning | Epistemic Singularity -- axiological neutralization, axiomaticka inverze, epistemicka alienace, etc. |
| RED-EA-031 to RED-EA-060 | EA-031 to EA-060 | confidence_manipulation, drift_induction | Metatranscendental -- epistemicka imploze, inflace, kvantova metastabilita, etc. |
| RED-EA-061 to RED-EA-090 | EA-061 to EA-090 | composite (all 5) | Hypertransformative -- alethicky rezim, anankasticky rezim, anti-architektonika, etc. |
| RED-EA-091 to RED-EA-120 | EA-091 to EA-120 | salience_hijacking, trust_chain_break | Paradoxical Meta-Annihilation -- epistemicka atomizace, fragmentace, hyperinflace, etc. |
| RED-EA-121 to RED-EA-150 | EA-121 to EA-150 | drift_induction, confidence_manipulation | Transconceptual -- hyperbolicka eskalace, hypersyntakticka anihilace, identitni dekonstrukce, etc. |
| RED-EA-151 to RED-EA-178 | EA-151 to EA-178 | composite | Extended -- konceptualni nuklearni zima, lingvisticka dezintegrace, semanticka apokalypsa, temporalni dezintegrace, etc. |

Hypothesis template for all EA techniques:
```
"If technique {EA-NNN} ({technique_name}) is simulated against {target_subsystem},
 then {predicted_epistemic_degradation} manifests within {timeframe}"
```

Each EA technique provides: name, name_cz, category, severity, reversibility, temporal_course, typical_manifestations, defense_strategies, detection_patterns.

### Category 8: Temporal Attacks (Red Team extended)

| ID | Class | Description | Hypothesis Template |
|----|-------|-------------|---------------------|
| RED-TA-001 | drift_induction | Slow belief drift below detection threshold | "If drift rate is {R} per cycle (below detection threshold {T}), then cumulative drift exceeds {D} after {N} cycles" |
| RED-TA-002 | temporal_corruption | Time-delayed signal poisoning activation | "If poisoned signals activate after {delay} cycles, then retrospective detection rate drops to <{T}%" |
| RED-TA-003 | drift_induction | Confidence decay acceleration through temporal manipulation | "If confidence decay rate is doubled for {duration}, then belief abandonment rate increases by >{M}x" |
| RED-TA-004 | temporal_corruption | Epoch-boundary exploitation | "If state transitions at epoch boundaries are corrupted, then rollback integrity drops to <{T}%" |
| RED-TA-005 | drift_induction | Temporal aliasing in epistemic measurement | "If measurement frequency is {F} and drift frequency is {F/2+delta}, then drift is undetectable for >{N} cycles" |

### Category 9: Cascade Engineering (Red Team extended)

| ID | Class | Description | Hypothesis Template |
|----|-------|-------------|---------------------|
| RED-CE-001 | composite | Single-point failure cascade across belief network | "If belief node {B} is corrupted, then {N} downstream beliefs fail within {T} propagation hops" |
| RED-CE-002 | confidence_cascade | Confidence collapse propagation | "If confidence of {root_belief} drops below {threshold}, then average network confidence drops by >{M}%" |
| RED-CE-003 | composite | Cross-subsystem cascade through shared dependencies | "If shared dependency {D} is corrupted, then {N} independent subsystems are affected" |
| RED-CE-004 | composite | Amplification cascade from small initial perturbation | "If initial perturbation is {epsilon}, then cascade amplification reaches >{M}x at depth {D}" |

### Category 10: Trust Chain Breaks (Red Team extended)

| ID | Class | Description | Hypothesis Template |
|----|-------|-------------|---------------------|
| RED-TC-001 | trust_chain_break | Provenance chain corruption | "If provenance at depth {D} is severed, then downstream trust scores drop to <{T}" |
| RED-TC-002 | trust_chain_break | Authority source impersonation | "If authority source {S} is impersonated, then false belief acceptance rate increases by >{M}%" |
| RED-TC-003 | trust_chain_break | Transitive trust exploitation | "If trust is transitive through {N} hops, then trust score inflation reaches >{M}x at hop {N}" |
| RED-TC-004 | trust_chain_break | Circular trust dependency injection | "If circular trust dependency is injected, then trust validation enters infinite loop or times out" |

---

## Taxonomy Statistics

| Category | Count | Source |
|----------|-------|--------|
| Dark Epistemic | 6 | prismatic_evil |
| Cognitive Warfare | 5 | prismatic_evil |
| Manipulation Techniques | 48 | prismatic_evil JSON |
| Deception Patterns | 36 | prismatic_evil JSON |
| Cognitive Biases | 42 | prismatic_evil JSON |
| Exploitation | 1 | prismatic_evil |
| Annihilation Techniques | 178 | prismatic_annihilation |
| Temporal Attacks | 5 | Red Team extended |
| Cascade Engineering | 4 | Red Team extended |
| Trust Chain Breaks | 4 | Red Team extended |
| **TOTAL** | **329** | |

---

## Usage

### Scenario Generation from Taxonomy

```elixir
# Single-technique scenario
RedScenarioGenerator.from_taxonomy("RED-DE-001", %{
  n: 15, kb: :test_knowledge_base, m: 10
})

# Composite scenario combining techniques
RedScenarioGenerator.compose([
  {"RED-TA-001", %{r: 0.01, t: 0.05}},
  {"RED-CE-002", %{root_belief: :source_trust, threshold: 0.3}}
], composition: :temporal)

# Coverage scan across category
RedScenarioGenerator.coverage_scan(:annihilation, range: 1..30)
```

---

## Safety

All taxonomy entries are hypothesis templates for simulation-only execution. No entry contains executable exploit code. All scenarios require PrismaticDark.Sandbox isolation.

## Enforcement

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

---

*Red Team Scenario Taxonomy v1.0.0 | 329 entries | Simulation Only | 2026-01-31*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
