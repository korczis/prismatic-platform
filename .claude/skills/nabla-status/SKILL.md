---
name: nabla-status
description: "Verify Nabla Infinity (∇∞) epistemic engine status, axiom compliance, Trinity Gate health, and 3NL integration across…"
---

# /nabla-status - Nabla Infinity Epistemic Engine Status

**Version**: 1.0.0
**Category**: Epistemic
**Classification**: 3NL Level 1
**Authority**: SUPREME COMMAND

---

## Command Specification

```yaml
command-spec:
  id: "nabla-status"
  name: "/nabla-status"
  version: "1.0.0"
  category: "epistemic"
  classification: "3NL Level 1"
  authority: "SUPREME COMMAND"
```

---

## Purpose

Verify Nabla Infinity (∇∞) epistemic engine status, axiom compliance, Trinity Gate health, and 3NL integration across the AIAD ecosystem.

---

## Usage

```bash
/nabla-status [options]
```

---

## Parameters

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `--scope` | enum | `all` | Scope: `all`, `pipeline`, `axioms`, `trinity`, `3nl`, `confidence` |
| `--verbose` | boolean | `false` | Detailed output with metrics |
| `--check-compliance` | boolean | `false` | Verify component compliance |
| `--agents` | boolean | `false` | Check agent Nabla integration |
| `--level` | string | `all` | Check specific level: `L0`-`L13`, `L∞`, or `all` |
| `--fix` | boolean | `false` | Auto-fix minor compliance issues |

---

## Output Sections

### 1. Pipeline Status
```
┌─────────────────────────────────────────────────────────────────┐
│ ∇∞ NABLA INFINITY EPISTEMIC PIPELINE                           │
├─────────────────────────────────────────────────────────────────┤
│ L0  Raw Perception       [████████████████████] 100% HEALTHY   │
│ L1  Belief Formation     [████████████████████] 100% HEALTHY   │
│ L2  Recursive Belief     [████████████████████] 100% HEALTHY   │
│ L3  Emotional Modulation [████████████████████] 100% HEALTHY   │
│ L4  Contradiction Detect [████████████████████] 100% HEALTHY   │
│ L5  Social Inference     [████████████████████] 100% HEALTHY   │
│ L6  Metacognitive Echo   [████████████████████] 100% HEALTHY   │
│ L7  Paradox Mapping      [████████████████████] 100% HEALTHY   │
│ L8  Ethical Resonance    [████████████████████] 100% HEALTHY   │
│ L9  Self-Modeling        [████████████████████] 100% HEALTHY   │
│ L10 Belief Decomposition [████████████████████] 100% HEALTHY   │
│ L11 Pattern Recognition  [████████████████████] 100% HEALTHY   │
│ L12 Philosophical Ovride [████████████████████] 100% HEALTHY   │
│ L13 Formal Validation    [████████████████████] 100% HEALTHY   │
│ L∞  Recursive Convergenc [████████████████████] 100% HEALTHY   │
└─────────────────────────────────────────────────────────────────┘
```

### 2. Axiom Compliance
```
┌─────────────────────────────────────────────────────────────────┐
│ 7 NON-NEGOTIABLE AXIOMS                                        │
├─────────────────────────────────────────────────────────────────┤
│ ✓ Signal Plurality       [HARD]   100% Compliant              │
│ ✓ Contradiction Evidence [HARD]   100% Compliant              │
│ ✓ Absence Informative    [SOFT]   100% Compliant              │
│ ✓ Time Decay            [HARD]   100% Compliant              │
│ ✓ Unknown Valid         [HARD]   100% Compliant              │
│ ✓ Source Independence   [SOFT]   100% Compliant              │
│ ✓ Provenance Mandatory  [HARD]   100% Compliant              │
├─────────────────────────────────────────────────────────────────┤
│ OVERALL: 7/7 AXIOMS ENFORCED                                   │
└─────────────────────────────────────────────────────────────────┘
```

### 3. Trinity Gate Status
```
┌─────────────────────────────────────────────────────────────────┐
│ TRINITY GATE                                                    │
├─────────────────────────────────────────────────────────────────┤
│ Layer 1: Structural Consistency (Graph Theory)    ✓ ACTIVE     │
│ Layer 2: Logical Consistency (Rule-Based)         ✓ ACTIVE     │
│ Layer 3: Formal Necessity (Modal Logic + Lean4)   ✓ ACTIVE     │
├─────────────────────────────────────────────────────────────────┤
│ Pass Rate: 99.7%  |  Last Failure: None                        │
│ Lean4 Proofs: 47 verified  |  Pending: 0                       │
└─────────────────────────────────────────────────────────────────┘
```

### 4. 3NL Integration Status
```
┌─────────────────────────────────────────────────────────────────┐
│ 3NL NATURAL LANGUAGE LOGIC INTEGRATION                         │
├─────────────────────────────────────────────────────────────────┤
│ NL→Logic Bridge:           [████████████████████] 98% HEALTHY  │
│ Logic→Action Bridge:       [████████████████████] 97% HEALTHY  │
│ Confidence Calibration:    [████████████████████] 99% HEALTHY  │
│ Real-time Validation:      [████████████████████] 96% HEALTHY  │
├─────────────────────────────────────────────────────────────────┤
│ Active 3NL Sessions: 47    |    Queue: 3                       │
│ Average Latency: 127ms     |    P99 Latency: 450ms             │
└─────────────────────────────────────────────────────────────────┘
```

---

## Usage Examples

```bash
# Full system status
/nabla-status

# Check only Trinity Gate
/nabla-status --scope trinity

# Verbose pipeline analysis
/nabla-status --scope pipeline --verbose

# Check specific levels
/nabla-status --level L0-L3

# Verify all agent integrations
/nabla-status --agents --check-compliance

# Auto-fix minor issues
/nabla-status --fix
```

---

## Enforcement Block

```yaml
enforcement:
  doctrine: "nabla-infinity"
  version: "1.0.0"
  compliance: mandatory
  epistemic_framework: "addiction-preservation"
  trinity_gate_required: true
```

---

## Related Documentation

- [Nabla Infinity Doctrine](.aiad/doctrine/nabla-infinity.doctrine.md)
- [Trinity Gate Architecture](../../../sites/promo/content/glossary/trinity-gate.md)
- [3NL Integration Guide](.aiad/guides/3nl-integration.md)
- [Epistemic Framework](.aiad/doctrine/addiction-preservation.doctrine.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)