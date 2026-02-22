# /nabla-status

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
│ 3NL (THREE NESTED LOOPS) INTEGRATION                           │
├─────────────────────────────────────────────────────────────────┤
│ L1 Logic Layer                                                  │
│ ├── Fact Store:        prismatic_3nl.fact_store      ✓ ACTIVE │
│ ├── Inference Engine:  prismatic_3nl.inference      ✓ ACTIVE │
│ └── Axiom Enforcement: mandatory                     ✓ ACTIVE │
├─────────────────────────────────────────────────────────────────┤
│ L2 Neural Layer                                                 │
│ ├── Pattern Recognizer: prismatic_3nl.patterns      ✓ ACTIVE │
│ ├── Adaptive Learner:   prismatic_3nl.learner       ✓ ACTIVE │
│ └── Memory Network:     prismatic_3nl.memory        ✓ ACTIVE │
├─────────────────────────────────────────────────────────────────┤
│ L3 Linguistic Layer                                             │
│ ├── NLP Engine:         prismatic_3nl.nlp           ✓ ACTIVE │
│ ├── Context Manager:    prismatic_3nl.context       ✓ ACTIVE │
│ └── Response Generator: prismatic_3nl.response      ✓ ACTIVE │
├─────────────────────────────────────────────────────────────────┤
│ Fusion Engine                                                   │
│ ├── Cross-Layer:        ENABLED                                │
│ └── QEVE Bridge:        prismatic_3nl.qeve          ✓ ACTIVE │
└─────────────────────────────────────────────────────────────────┘
```

### 5. Confidence Calibration
```
┌─────────────────────────────────────────────────────────────────┐
│ CONFIDENCE CALIBRATION                                          │
├─────────────────────────────────────────────────────────────────┤
│ Critical Decisions:    τ = 0.95    Last: 0.97     ✓ CALIBRATED│
│ Standard Operations:   τ = 0.80    Last: 0.88     ✓ CALIBRATED│
│ Exploratory Analysis:  τ = 0.60    Last: 0.72     ✓ CALIBRATED│
│ Research Queries:      τ = 0.50    Last: 0.63     ✓ CALIBRATED│
├─────────────────────────────────────────────────────────────────┤
│ Bayesian Feedback Loop: ACTIVE                                  │
│ Monte Carlo Integration: ACTIVE                                 │
│ Overall Calibration Score: 98.5%                               │
└─────────────────────────────────────────────────────────────────┘
```

### 6. NM/ND Transition Status
```
┌─────────────────────────────────────────────────────────────────┐
│ NABLA → NM/ND TRANSITION PROTOCOL                               │
├─────────────────────────────────────────────────────────────────┤
│ Trigger Condition: confidence >= τ AND trinity_gate.passed     │
│ Current Mode: EXPLORATION (Nabla Active)                       │
│ Rollback on Contradiction: ENABLED                             │
│ Audit Trail: MANDATORY                                          │
├─────────────────────────────────────────────────────────────────┤
│ Last Transition: 2025-12-23 14:32:17                           │
│ Transitions Today: 47                                           │
│ Rollbacks Today: 0                                              │
└─────────────────────────────────────────────────────────────────┘
```

---

## Agent Compliance Check

When `--agents` is specified:

```
┌─────────────────────────────────────────────────────────────────┐
│ AGENT NABLA INTEGRATION COMPLIANCE                              │
├─────────────────────────────────────────────────────────────────┤
│ Total Agents:                 351                               │
│ With nabla_integration block: 1                                 │
│ Missing nabla_integration:    350                               │
│ Compliance Rate:              0.3%                              │
├─────────────────────────────────────────────────────────────────┤
│ RECOMMENDATION: Run propagation script                          │
│ ./scripts/propagate-nabla-integration.sh                       │
└─────────────────────────────────────────────────────────────────┘
```

---

## Examples

```bash
# Full status check
/nabla-status

# Check pipeline levels only
/nabla-status --scope pipeline

# Check axiom compliance
/nabla-status --scope axioms --verbose

# Check Trinity Gate health
/nabla-status --scope trinity

# Check specific level
/nabla-status --level L4

# Check 3NL integration
/nabla-status --scope 3nl

# Check confidence calibration
/nabla-status --scope confidence

# Check agent integration compliance
/nabla-status --agents

# Auto-fix minor issues
/nabla-status --check-compliance --fix
```

---

## Exit Codes

| Code | Meaning |
|------|---------|
| 0 | All checks passed |
| 1 | Minor warnings (soft axiom violations) |
| 2 | Hard axiom violations |
| 3 | Trinity Gate failures |
| 4 | Pipeline level failures |
| 5 | Critical system error |

---

## Integration Points

### Mix Tasks
```bash
mix nabla.status          # Elixir equivalent
mix nabla.axioms --check  # Axiom verification
mix nabla.trinity --test  # Trinity Gate test
mix nabla.calibration     # Confidence calibration
```

### MCP Tools
```json
{
  "tool": "nabla_status",
  "parameters": {
    "scope": "all",
    "verbose": true
  }
}
```

---

## Enforcement

```yaml
enforcement:
  doctrine: "nabla-infinity"
  version: "1.0.0"
  compliance: mandatory
  nmnd_doctrine: "no-mercy-no-doubts"
  nmnd_version: "2.0.0"
```

---

## Related Commands

| Command | Description |
|---------|-------------|
| `/nmnd-status` | NO MERCY, NO DOUBTS compliance |
| `/quality-enforce` | Quality gate enforcement |
| `/evolve` | AIAD evolution cycle |
| `/mycelialize` | Pattern propagation |

---

## References

- **Doctrine**: `.aiad/doctrine/nabla-infinity.doctrine.md`
- **Integration Guide**: `.aiad/guides/NABLA-AIAD-INTEGRATION-GUIDE.md`
- **Implementation**: `apps/prismatic_nabla/`
- **3NL System**: `apps/prismatic_3nl/`

---

**Command Status**: ACTIVE
**Version**: 1.0.0
**Category**: Epistemic
**Authority**: SUPREME COMMAND

---

*Explore with precision. Validate with rigor. Execute with confidence.*

*Generated by: AIAD Command Registry*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
