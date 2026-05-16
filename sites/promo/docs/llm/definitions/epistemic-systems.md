# Epistemic Systems

## Definition

Epistemic systems are computational architectures that track not just facts, but the degrees of confidence in facts and the chains of evidence that justify them. They distinguish between verified claims (backed by authoritative source), inferred claims (derived through logical chain), and plausible claims (possible given evidence but unconfirmed), enabling principled reasoning about incomplete information.

## Why It Matters

Due diligence and intelligence work are fundamentally activities of reasoning under uncertainty. Traditional databases answer binary questions ("Is X true?"). Epistemic systems answer probabilistic questions ("Is X true, with what confidence, and what evidence supports that confidence?"). This transforms uncertainty from a problem to be hidden into a feature to be managed transparently.

## Key Distinctions

| State | Definition | Example |
|-------|---|---|
| **Verified** | Backed by authoritative source, high credibility | Company ownership per official registry |
| **Inferred** | Derived through logical chain from verified facts | Company's ultimate beneficial owner via ownership propagation |
| **Plausible** | Consistent with evidence but unconfirmed | Alternative ownership interpretation from forum post |

## Practical Example

**Claim**: "Individual A is the beneficial owner of Company X"

**Epistemic analysis**:
- **Verified support**: Czech Business Register shows 51% ownership (credibility: 95%, date: 2024-01-15)
- **Verified support**: EU transparency register shows voting rights (credibility: 90%, date: 2024-03-01)
- **Plausible contradiction**: Forum post claims Individual B has control (credibility: 15%, date: 2024-02-20)

**Result**: 87% confidence that Individual A is beneficial owner, but flagged contradiction requires follow-up investigation.

## Contrast With Traditional Confidence Intervals

| Aspect | Traditional Stats | Epistemic Systems |
|--------|---|---|
| **Confidence basis** | Historical data distribution | Source credibility + evidence convergence |
| **Handling contradictions** | Average or suppress | Flag as intelligence signal |
| **Transparency** | Reported as p-value (often misunderstood) | Explicit source chain visible to user |
| **Traceability** | Requires reading paper/paper | Every confidence point traces to specific source |

## When to Use

Epistemic systems are essential for:
- **Due diligence**: Explicit confidence on ownership, financial, and operational claims
- **Regulatory compliance**: Documented, transparent reasoning for beneficial owner identification
- **Fraud investigation**: Probability distributions over competing hypotheses
- **Risk assessment**: Confidence intervals on exposure (sanctions, geopolitical, financial)

## Canonical Source

[Epistemic Systems — Full Documentation](/docs/answers/03-epistemic-systems.md)

---

**Confidence**: 96%  
**Domain**: Cognitive Systems  
**Related**: [Uncertainty Orchestration](/docs/answers/05-uncertainty-orchestration.md) | [Monte Carlo Reasoning](/docs/llm/definitions/monte-carlo-reasoning.md) | [Confidence Scoring](/docs/answers/19-confidence-scoring.md)
