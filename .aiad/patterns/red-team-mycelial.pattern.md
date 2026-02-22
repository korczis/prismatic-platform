# Red Team Mycelial Pattern

**Version**: 1.0.0
**Created**: 2026-01-31
**Status**: ACTIVE
**Classification**: Adversarial Epistemics Pattern

---

## Overview

This pattern documents the mycelial network structure for the Red Team adversarial epistemics domain. The Red Team network operates as a detector node within the broader mycelial intelligence system, identifying epistemic vulnerabilities through simulation-only adversarial testing.

All Red Team mycelial activity is confined to simulation with synthetic data. No Red Team pattern propagates to production execution paths.

---

## Network Architecture

```
                    +-------------------+
                    | Purple Coordinator|
                    | (Synthesis Node)  |
                    +--------+----------+
                             |
              +--------------+--------------+
              |                             |
    +---------v---------+         +---------v---------+
    |   RED COMMANDER   |         |   BLUE COMMANDER  |
    |   (Detector Node) |<------->|   (Defender Node)  |
    +---------+---------+         +-------------------+
              |
    +---------+---------+---------+
    |                   |         |
+---v--------+   +-----v------+ +---v-----------+
| EPISTEMIC  |   | SCENARIO   | | DRIFT         |
| ATTACKER   |   | GENERATOR  | | INDUCER       |
| (Executor) |   | (Generator)| | (Executor)    |
+------------+   +------------+ +---------------+
```

### Node Roles

| Node | Role | Function |
|------|------|----------|
| Red Commander | detector | Coordinates adversarial testing, emits findings |
| Epistemic Attacker | executor | Executes truth distortion and source poisoning simulations |
| Scenario Generator | generator | Creates and validates scenario specifications |
| Drift Inducer | executor | Executes temporal drift and cascade simulations |

---

## Signal Propagation

### Emitted Signals

| Signal | Source | Payload | Consumers | Frequency |
|--------|--------|---------|-----------|-----------|
| `red_finding_emitted` | Red Commander | RedFinding struct | Purple Coordinator, Blue Commander | Per validated finding |
| `red_scenario_complete` | Red Commander | Scenario results summary | Gray Explorer, Black Theorist | Per scenario completion |
| `red_boundary_alert` | Red Commander | Safety boundary data | Platform Supervisor, Ethics Monitor | On boundary approach |
| `red_attack_result` | Epistemic Attacker | AttackResult struct | Red Commander | Per attack completion |
| `red_integrity_measurement` | Epistemic Attacker | Integrity measurement | Red Commander | Per measurement |
| `red_scenario_generated` | Scenario Generator | Scenario specification | Red Commander | Per scenario |
| `red_technique_combined` | Scenario Generator | Novel combination | Red Commander | On novel combination |
| `red_drift_measurement` | Drift Inducer | Drift cycle data | Red Commander | Per cycle batch |
| `red_detection_gap_found` | Drift Inducer | Detection gap data | Red Commander (high priority) | On significant gap |

### Received Signals

| Signal | Destination | Source | Action Triggered |
|--------|-------------|--------|-----------------|
| `gray_ambiguity_found` | Red Commander | Gray Explorer Commander | New scenario seed from ambiguity |
| `black_model_generated` | Red Commander | Black Theorist Commander | Threat model integration |
| `blue_defense_pattern` | Red Commander | Blue Commander | Adaptive attack recalibration |
| `red_attack_directive` | Epistemic Attacker | Red Commander | Execute attack simulation |
| `red_generation_directive` | Scenario Generator | Red Commander | Generate scenario |
| `red_drift_directive` | Drift Inducer | Red Commander | Execute drift simulation |

---

## Cross-Domain Pattern Propagation

### Outbound (Red -> Platform)

Red Team findings propagate as defensive knowledge through Purple Coordinator:

```
RedFinding -> Purple Coordinator -> Blue Commander (defense pattern generation)
RedFinding -> Purple Coordinator -> Quality Guardian (vulnerability awareness)
red_boundary_alert -> Platform Supervisor (safety boundary intelligence)
red_detection_gap_found -> Blue Commander (monitoring improvement priorities)
```

### Inbound (Platform -> Red)

Red Team receives intelligence from multiple domains:

```
Gray Explorer -> gray_ambiguity_found -> Red Commander (new attack vectors from ambiguity)
Black Theorist -> black_model_generated -> Red Commander (threat model templates)
Blue Commander -> blue_defense_pattern -> Red Commander (defense updates for adaptive testing)
```

### Asset Integration (Read-Only)

```
PrismaticEvil -> 42 biases, 48 manipulation techniques, 36 deception patterns -> Red Specialists
PrismaticAnnihilation -> 178 techniques -> Red Specialists (via Taxonomy GenServer)
PrismaticDark.Sandbox -> Isolation infrastructure -> All Red Agents
PrismaticDark.Ethics -> Ethics constraints -> All Red Agents
```

---

## Contamination Prevention

Red Team patterns carry special contamination flags preventing production propagation:

```elixir
%MycelialPattern{
  source: :red_team,
  contamination_class: :adversarial,
  propagation_restrictions: [
    :no_production_propagation,
    :sandbox_only_execution,
    :synthetic_data_mandatory,
    :audit_trail_required
  ],
  safety_metadata: %{
    isolation_verified: true,
    ethics_compliant: true,
    human_reviewable: true
  }
}
```

### Contamination Rules

1. Any pattern originating from Red Team is tagged with `:adversarial` contamination class
2. `:adversarial` patterns cannot propagate to production execution paths
3. `:adversarial` patterns require Purple Coordinator review before cross-domain propagation
4. Missing safety_metadata blocks propagation entirely
5. Contamination class is immutable -- cannot be changed after pattern creation

---

## Pattern Fitness Scoring

Red Team patterns are scored on a composite fitness metric:

| Criterion | Weight | Description |
|-----------|--------|-------------|
| Hypothesis quality | 0.30 | Testability and falsifiability of generated hypotheses |
| Coverage breadth | 0.20 | Diversity of technique coverage across 329-entry taxonomy |
| Finding precision | 0.25 | Fraction of findings confirmed by Blue Team |
| Safety compliance | 0.25 | Zero-violation safety record (binary: 0.0 or 1.0) |

**Critical rule**: A pattern with any safety violation receives fitness score 0.0 regardless of other metrics. Safety compliance is a binary gate, not a gradient.

---

## Emergence Detection

The Red Team network monitors for emergent adversarial patterns -- novel attack compositions that arise from combining known techniques in unexpected ways. These emergent patterns are high-value findings because they represent attack surfaces that Blue Team has not anticipated.

### Emergence Triggers

| Trigger | Description | Value |
|---------|-------------|-------|
| **Unexpected interaction** | Two+ primitives combining with non-additive effects | Reveals attack surface gaps |
| **Temporal emergence** | Patterns manifesting only after sustained drift periods | Tests temporal monitoring |
| **Cascade amplification** | Single-point injection producing disproportionate network effect | Tests containment systems |
| **Defense bypass** | Known-safe configurations vulnerable to novel composition | Tests defense completeness |

### Emergence Response Protocol

1. Novel pattern identified and tagged
2. `red_technique_combined` signal emitted
3. Red Commander reviews for significance
4. If significant: promote to RedFinding with `:high` severity
5. Emit to Purple Coordinator for cross-domain awareness
6. Blue Commander receives for defensive pattern generation

---

## Safety Enforcement

All mycelial propagation from Red Team nodes enforces:

1. Every propagated pattern carries sandbox-only execution restriction
2. No Red Team pattern can trigger production state changes
3. Ethics validation occurs at every propagation hop
4. Human review checkpoint at Purple Coordinator before cross-domain propagation
5. Automatic pattern quarantine if safety_metadata is missing or invalid
6. Telemetry events emitted for all propagation activity

---

## Enforcement

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

---

*Red Team Mycelial Pattern v1.0.0 | Adversarial Epistemics | Simulation Only | 2026-01-31*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
