# Epistemic Charter for Prismatic Platform

**Version**: 1.0.0
**Effective Date**: 2025-12-14
**Classification**: Core Architectural Document
**Authority**: ARCHER SUPREME Mission Directive

---

## Executive Summary

This charter establishes the epistemic boundaries, principles, and invariants governing the Prismatic Platform's knowledge systems. It transforms the platform from an OSINT tool into an **epistemic reasoning engine** that distinguishes facts from interpretations, acknowledges uncertainty, and prevents false conclusions.

---

## Part I: Fundamental Epistemic Boundaries

### 1.1 The Fact-Hypothesis Boundary

**Core Principle**: The system MUST distinguish between what IS observed and what MIGHT BE true.

| Category | Definition | Example | Treatment |
|----------|------------|---------|-----------|
| **FACT** | Directly observable, verifiable datum | "Profile created 2020-03-15" | Store in Observation Layer |
| **HYPOTHESIS** | Interpretation of facts | "User is a technical expert" | Store in Interpretation Layer with confidence range |
| **WEAK SIGNAL** | Observable pattern requiring interpretation | "3 posts per day" | Store as Observation with `requires_interpretation: true` |

**Invariant F1**: A fact MUST NOT contain interpretive language (seems, likely, suggests, appears, indicates).

**Invariant F2**: A hypothesis MUST include:
- Confidence range (never point estimate)
- Evidence IDs tracing to observation layer
- Counterfactual conditions (what would change this)

### 1.2 The Identity Assertion Guard

**Core Principle**: Identity claims require extraordinary evidence.

**Forbidden Operations**:
1. Asserting "X IS person Y" without corroboration from 3+ independent sources
2. Treating weak signals as identity markers
3. Collapsing probability to certainty for identity claims

**Required Treatment**:
```
INSTEAD OF: "This email belongs to Jan Novak"
USE:        "Hypothesis: Email may belong to entity matching pattern [Jan Novak]
            Confidence: 0.4-0.6
            Evidence: [source_1, source_2]
            Counterfactual: Would be invalidated if domain ownership differs"
```

### 1.3 Self vs Third-Party Analysis Scope

**Core Principle**: Self-analysis has different constraints than third-party analysis.

| Analysis Type | Consent Model | Output Type | Identity Assertions |
|--------------|---------------|-------------|---------------------|
| **Self-Deep** | Explicit user consent | Full hypothesis set | IdentityHypothesis only |
| **Third-Party** | Public data only | Risk assessment | NEVER identity claims |
| **Entity Resolution** | Explicit authorization | Candidate matches | Confidence-scored matches |

**Invariant S1**: Self-analysis outputs MUST be labeled as `IdentityHypothesis`, never as verified identity.

---

## Part II: Forbidden Operations

The following operations are **absolutely prohibited** in the Prismatic epistemic system:

### 2.1 Prohibited Analysis Types

| Operation | Reason | Alternative |
|-----------|--------|-------------|
| **Sentiment Analysis** | Subjective, culturally biased, unreliable | Pattern frequency analysis |
| **Reputation Scoring** | Point estimates collapse uncertainty | Reputation hypothesis with ranges |
| **Identity Assertions** | False positives cause real harm | Identity hypothesis with evidence |
| **Behavioral Prediction** | Deterministic claims about humans invalid | Behavioral pattern hypothesis |
| **Moral Judgment** | Outside epistemic scope | Factual compliance checking |

### 2.2 Prohibited Language Patterns

The system MUST reject or flag observations containing:
```elixir
@forbidden_observation_patterns [
  ~r/\b(trustworthy|suspicious|reliable|credible)\b/i,
  ~r/\b(definitely|certainly|undoubtedly|always|never)\b/i,
  ~r/\b(good person|bad actor|malicious|benign)\b/i,
  ~r/\b(will|won't)\s+(do|be|become)/i,  # Future predictions
  ~r/\b(is|are)\s+(a|an)\s+(threat|risk|danger)/i  # Categorical assertions
]
```

### 2.3 Prohibited Data Operations

1. **No identity resolution without explicit authorization**
2. **No cross-correlation of personal data without consent flag**
3. **No storage of inferred sensitive attributes** (political, religious, health)
4. **No aggregation that de-anonymizes individuals**

---

## Part III: Epistemic Invariants (Lean-Enforced)

These invariants are enforced programmatically through the Lean4 formal verification layer.

### 3.1 Observation-Interpretation Boundary (INV-001)

```lean
theorem observation_interpretation_boundary :
  forall (node : EpistemicNode),
    node.layer = Layer.Observation ->
    not (contains_interpretive_language node.content)
```

**Enforcement**: All observation nodes validated before storage.

### 3.2 Hypothesis Counterfactual Requirement (INV-002)

```lean
theorem hypothesis_counterfactual :
  forall (h : Hypothesis),
    h.counterfactual_conditions.length > 0 /\
    not (is_asserted_as_fact h) /\
    h.confidence_range.low <= h.confidence_range.high
```

**Enforcement**: Hypothesis creation requires non-empty counterfactuals.

### 3.3 Evidence Provenance Chain (INV-003)

```lean
theorem evidence_provenance :
  forall (claim : Claim),
    exists (evidence : List Observation),
      evidence.length > 0 /\
      traces_to claim evidence /\
      all_observable evidence
```

**Enforcement**: Claims rejected without traceable evidence.

### 3.4 Confidence Decay (INV-004)

```lean
theorem confidence_decay :
  forall (h : Hypothesis) (t : Time),
    t > h.generated_at + decay_threshold ->
    h.confidence_range = apply_decay h.confidence_range (t - h.generated_at)
```

**Enforcement**: Time-based confidence reduction applied automatically.

### 3.5 Identity Assertion Guard (INV-005)

```lean
theorem identity_assertion_guard :
  forall (assertion : IdentityAssertion),
    assertion.evidence_sources.length >= 3 /\
    assertion.confidence_range.low >= 0.7 /\
    not (all_weak_signals assertion.evidence)
```

**Enforcement**: Identity assertions below threshold are blocked.

---

## Part IV: Success Metrics

### 4.1 False Positive Rate (Target: < 5%)

**Definition**: Percentage of hypotheses asserted with confidence > 0.7 that are later invalidated.

**Measurement**:
```elixir
defmodule Prismatic.Epistemic.Metrics do
  def false_positive_rate(period) do
    invalidated = count_invalidated_high_confidence_hypotheses(period)
    total = count_high_confidence_hypotheses(period)
    invalidated / max(total, 1)
  end
end
```

**Action Threshold**: If FPR > 5%, trigger epistemic audit.

### 4.2 Confidence Calibration (Target: Calibration Score > 0.9)

**Definition**: How well confidence ranges predict actual accuracy.

**Measurement**:
```elixir
def calibration_score(hypotheses_with_outcomes) do
  # Group by confidence bucket
  # Compare predicted confidence to actual accuracy
  # Perfect calibration = 1.0
  buckets = group_by_confidence_range(hypotheses_with_outcomes)

  Enum.reduce(buckets, 0.0, fn {range, hyps}, acc ->
    predicted = midpoint(range)
    actual = accuracy(hyps)
    acc + abs(predicted - actual) * weight(hyps)
  end) |> then(&(1.0 - &1))
end
```

**Action Threshold**: If calibration < 0.9, retrain confidence estimation.

### 4.3 Audit Explainability (Target: 100% Traceable)

**Definition**: Every conclusion must have a complete audit trail.

**Requirements**:
1. Evidence IDs traceable to source artifacts
2. Reasoning chain documented
3. Counterfactuals explicitly stated
4. Observer model documented
5. Timestamp and version recorded

**Measurement**: Percentage of hypotheses with complete audit trail.

### 4.4 Uncertainty Acknowledgment Rate (Target: > 30%)

**Definition**: Percentage of queries where system explicitly states uncertainty.

**Good Examples**:
- "Insufficient evidence to determine..."
- "Confidence range too wide for actionable conclusion"
- "Conflicting signals prevent definitive assessment"

**Action Threshold**: If UAR < 30%, system may be overconfident.

---

## Part V: Epistemic Fail States

When invariants are violated or metrics fail, the system enters defined fail states:

### 5.1 Downgrade Mode

**Trigger**: Single invariant violation
**Behavior**:
- Affected hypothesis marked as `degraded`
- Confidence range widened by 20%
- Alert generated for review
- Hypothesis still available but flagged

### 5.2 Silence Mode

**Trigger**: Multiple violations or FPR > 10%
**Behavior**:
- New hypotheses in affected domain suppressed
- System returns "Unable to assess" for queries
- Audit triggered automatically
- Existing hypotheses remain with degraded status

### 5.3 Explicit Uncertainty Mode

**Trigger**: Confidence range spans > 50% of scale
**Behavior**:
- System explicitly states "nevim" (I don't know)
- Lists conflicting evidence
- Suggests additional data needed
- Does NOT provide actionable conclusion

---

## Part VI: Observer Models

Different stakeholders interpret evidence differently. The system supports multiple observer perspectives:

### 6.1 Supported Observer Types

| Observer | Attention Focus | Red Flags | Positive Signals |
|----------|-----------------|-----------|------------------|
| Recruiter | Skills, experience, career trajectory | Gaps, inconsistencies | Promotions, recommendations |
| Investor | Track record, network, exits | Failed ventures, legal issues | Successful exits, thought leadership |
| Regulator | Compliance, disclosures, licenses | Unreported incidents | Proactive compliance |
| Journalist | Patterns, inconsistencies, connections | Contradictions, hidden ties | Transparency, consistency |
| Adversarial Analyst | Vulnerabilities, attack surface | Security gaps | Strong security posture |

### 6.2 Observer Model Constraints

**Invariant O1**: Same evidence MUST be able to generate different hypotheses for different observers.

**Invariant O2**: Observer model MUST be documented with each hypothesis.

**Invariant O3**: No observer model can assert certainty (all use confidence ranges).

---

## Part VII: Implementation Phases

This charter is implemented through the ALPINE TASK GRAPH methodology:

| Phase | Gate | Value Delivered |
|-------|------|-----------------|
| 0 (Foundation) | Charter ratified | Clear epistemic boundaries |
| 1 (Kuzu Discipline) | Strict types enforced | Clean factual data layer |
| 2 (Prolog Hypotheses) | Observer models active | Multiple conclusions possible |
| 3 (Lean Invariants) | Invariants blocking | System can say "nevim" |
| 4 (Self Lab) | Self-calibration loop | Continuous improvement |
| 5 (False Positive Detector) | FPR < 5% | Dramatically reduced errors |
| 6 (Epistemic Outputs) | Actionable insights | Human-readable reports |
| 7 (Future Gates) | Proof-carrying POC | Future capabilities prepared |

**Key Property**: Can stop at any phase without losing accumulated value.

---

## Part VIII: Governance

### 8.1 Charter Amendments

This charter may only be amended through:
1. Formal proposal with rationale
2. Impact assessment on existing data
3. Review by epistemic committee (or ARCHER SUPREME authority)
4. Version increment and migration plan

### 8.2 Violation Reporting

All invariant violations are:
1. Logged with full context
2. Reported to monitoring system
3. Aggregated for trend analysis
4. Reviewed in weekly epistemic audit

### 8.3 Continuous Improvement

The system maintains:
1. Hypothesis outcome tracking
2. Calibration measurement
3. False positive analysis
4. Observer model effectiveness review

---

## Appendix A: Glossary

| Term | Definition |
|------|------------|
| **Epistemic Layer** | Observation, Interpretation, or Validation |
| **Confidence Range** | Tuple (low, high) representing uncertainty bounds |
| **Counterfactual** | Condition that would change or invalidate a hypothesis |
| **Weak Signal** | Observable pattern requiring interpretation |
| **Observer Model** | Perspective-specific interpretation framework |
| **Provenance** | Complete chain from claim to source evidence |

## Appendix B: Related Documents

- [Self-Deep Types](../../apps/prismatic/lib/prismatic/epistemic/self_deep/types.ex)
- [Lean Layer Invariants](../../apps/prismatic/lib/prismatic/epistemic/self_deep/lean_layer.ex)
- [Prolog Hypothesis Engine](../../apps/prismatic/lib/prismatic/epistemic/self_deep/prolog_layer.ex)
- [Kuzu Evidence Storage](../../apps/prismatic/lib/prismatic/epistemic/self_deep/kuzu_layer.ex)

---

**Charter Ratified**: 2025-12-14
**Authority**: ARCHER SUPREME - Epistemic Evolution Alpine Task Graph Mission
**Next Review**: Phase 1 Completion

*"The goal is not to know more, but to know what we know and what we don't know."*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
