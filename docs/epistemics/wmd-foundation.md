# WMD Foundation: Decision Contestability for Prismatic

**Version**: 1.0.0
**Date**: 2026-03-27
**Authority**: Epistemic Architecture
**ADR**: [ADR-033](../adrs/ADR-0085-wmd-contestability-foundation.md)

---

## Core Thesis

Prismatic is not the solution to Weapons of Math Destruction.
It is a system that can either resist or intensify WMD patterns
depending on whether contestability is structurally preserved.

**Prismatic must not only improve decision quality.
It must improve decision contestability.**

---

## 8 WMD Failure Modes

### FM-1: False Neutrality

**Definition**: A decision system presents its outputs as objective when they encode subjective assumptions, values, or priorities of its creators.

**Why it matters**: Decisions that appear neutral inherit unearned authority. Users treat them as facts rather than opinions.

**Conventional ML manifestation**: A credit scoring model trained on historically biased data produces scores that replicate discrimination while appearing mathematically neutral.

**Prismatic manifestation**: An orchestration pipeline that aggregates multiple agent outputs into a "confidence score" without exposing which agent's weighting dominated, or why those weights were chosen. The multi-agent architecture makes the bias harder to find, not easier.

**Observable signals**:
- Decision outputs lack attribution to specific reasoning paths
- Weighting factors are embedded in code rather than declared as parameters
- System documentation describes outputs as "objective" or "data-driven"

**Required Prismatic countermeasure**: Every decision output must carry an explicit `assumptions` field listing the subjective choices that shaped it. No decision may be labeled "objective."

**Failure criterion**: A decision is produced where an independent reviewer cannot identify the subjective assumptions within 5 minutes of inspection.

---

### FM-2: Proxy Target Corruption

**Definition**: The system optimizes for a measurable proxy that diverges from the actual goal, and no mechanism detects the divergence.

**Why it matters**: All metrics are proxies. When the proxy becomes the target, the system optimizes for the metric while the real goal degrades (Goodhart's Law).

**Conventional ML manifestation**: A recidivism model optimizes for "re-arrest" as proxy for "re-offending," encoding policing bias as prediction accuracy.

**Prismatic manifestation**: A due diligence pipeline optimizes for "number of sources checked" as proxy for "investigation thoroughness." More sources checked = higher score, but shallow checks across many sources may miss what deep analysis of fewer sources would catch.

**Observable signals**:
- High confidence scores on decisions where ground truth later disagrees
- Metrics improve while stakeholder satisfaction decreases
- System rewards quantity of evidence over quality

**Required Prismatic countermeasure**: Every decision must declare its `target` (what it aims to measure) and its `proxy` (what it actually measures), with an explicit `proxy_gap_assessment`.

**Failure criterion**: A decision is produced where target and proxy are conflated or where no proxy gap assessment exists.

---

### FM-3: Opaque Score Authority

**Definition**: A numerical score acquires decision-making authority disproportionate to its explanatory power, because the number itself conveys false precision.

**Why it matters**: Numbers feel precise. A "risk score of 0.73" implies three things that may all be false: that risk is quantifiable, that the model captured it, and that 0.73 means something specific.

**Conventional ML manifestation**: A teacher evaluation score computed from student test results, parent complaints, and peer reviews becomes the sole basis for termination decisions.

**Prismatic manifestation**: A `confidence_score` on an `EpistemicReport` becomes the de facto go/no-go signal, despite being an aggregation of heterogeneous agent outputs with incompatible uncertainty profiles.

**Observable signals**:
- Downstream consumers use scores as thresholds without reading explanations
- Score precision exceeds the precision of underlying evidence
- No confidence interval or uncertainty range accompanies scores

**Required Prismatic countermeasure**: Every score must carry an `uncertainty_range` (not a point estimate). Scores must be accompanied by `score_lineage` showing how they were composed, and a `precision_warrant` stating what level of precision the evidence supports.

**Failure criterion**: A score is produced without uncertainty range, or with precision exceeding what the evidence supports.

---

### FM-4: Feedback Loop Poisoning

**Definition**: The system's outputs influence future inputs in a way that reinforces its initial assumptions, creating a self-confirming cycle.

**Why it matters**: Once a feedback loop forms, the system stops learning from reality and starts learning from its own prior outputs. It becomes unfalsifiable from within.

**Conventional ML manifestation**: Predictive policing sends more officers to "high-crime" areas, which generates more arrests, which confirms the prediction, regardless of actual crime distribution.

**Prismatic manifestation**: An entity flagged as "high-risk" in early pipeline stages receives more intensive scrutiny in later stages, producing more findings, which confirms the high-risk assessment. The investigation intensity correlates with the label, not the reality.

**Observable signals**:
- Entities that enter the system with a label rarely exit with a different one
- Confidence scores increase over pipeline stages without new independent evidence
- The system's prior assessments appear as inputs to later assessments

**Required Prismatic countermeasure**: Decisions must track `prior_influence` — whether and how earlier system outputs influenced the current decision. Independent re-evaluation paths must exist where prior labels are quarantined.

**Failure criterion**: A decision's confidence increases across pipeline stages without introduction of genuinely new, independent evidence.

---

### FM-5: Responsibility Dilution

**Definition**: Decision accountability is distributed across so many components that no single entity (human or system) can be identified as responsible for a specific outcome.

**Why it matters**: Distributed systems distribute blame. When a decision harms someone, "the pipeline decided" is not an answer. Someone chose the weights, the thresholds, the data, the agents.

**Conventional ML manifestation**: A loan denial is produced by a model trained by team A, on data curated by team B, deployed by team C, with thresholds set by team D. Nobody is responsible.

**Prismatic manifestation**: A due diligence conclusion emerges from 5 agents, 3 strategies, 2 synthesis steps, and 1 report generator. The "decision" has no single owner. When contested, each component points to the others.

**Observable signals**:
- Decision outputs lack a clear `accountable_party` field
- Error reports cannot trace back to a specific decision point
- Post-hoc reviews cannot identify who could have intervened

**Required Prismatic countermeasure**: Every decision must have an explicit `accountable_party` — the human or role that authorized the decision parameters. The system must not produce decisions without this field populated.

**Failure criterion**: A decision is produced where no identifiable party can be held accountable for its parameters and thresholds.

---

### FM-6: Appeal Impossibility

**Definition**: The system provides no mechanism for a decision's subject to challenge, contest, or request re-evaluation of the decision.

**Why it matters**: A system without appeal is a system without correction. It will accumulate errors that compound over time because there is no channel for reality to push back.

**Conventional ML manifestation**: An applicant denied insurance has no way to know why, no way to correct wrong inputs, and no way to request re-evaluation.

**Prismatic manifestation**: An entity assessed as "high-risk" in a due diligence report has no structured way to submit counter-evidence, challenge specific findings, or trigger re-evaluation. The report is a one-way broadcast.

**Observable signals**:
- Decision outputs are final with no revision mechanism
- No structured format for counter-evidence submission
- Re-evaluation requires restarting the entire pipeline rather than updating specific claims

**Required Prismatic countermeasure**: Every decision must include a `contestability` field defining: what can be contested, how counter-evidence is submitted, and what triggers re-evaluation. Decisions without contestability paths must not be marked as final.

**Failure criterion**: A decision marked as final has no defined contestability path.

---

### FM-7: Scale-Amplified Harm

**Definition**: A flawed decision mechanism that would cause limited harm at small scale causes disproportionate harm when applied across many subjects simultaneously.

**Why it matters**: Scale is a force multiplier for both value and harm. A wrong assumption applied to one case is an error; applied to ten thousand cases it is a policy.

**Conventional ML manifestation**: A flawed hiring algorithm that incorrectly penalizes employment gaps affects every applicant who took parental leave — thousands of people, simultaneously, silently.

**Prismatic manifestation**: A misconfigured OSINT source adapter that misinterprets a data field produces wrong findings for every entity processed through it. Batch processing amplifies the single misconfiguration across all subjects.

**Observable signals**:
- Same finding pattern appears across many unrelated subjects
- Error rates are not tracked per-source, only in aggregate
- No circuit breaker halts processing when anomaly rates spike

**Required Prismatic countermeasure**: Decisions produced at scale must carry `batch_context` including: how many subjects were affected by the same logic path, per-source error rates, and whether anomaly detection was active. Circuit breakers must exist for batch operations.

**Failure criterion**: A batch of decisions is produced without per-source error tracking or anomaly detection.

---

### FM-8: Audit Without Contestability

**Definition**: The system provides audit trails that document what happened but not mechanisms to challenge whether what happened was correct.

**Why it matters**: Audit trails create the illusion of accountability. They answer "what" and "when" but not "should this have happened differently?" An audit log that nobody can act on is just a more detailed way of being helpless.

**Conventional ML manifestation**: A model produces detailed feature-importance explanations, but there is no mechanism to say "this feature should not have been used" and trigger re-evaluation.

**Prismatic manifestation**: Prismatic produces reasoning traces, evidence chains, and confidence lineages — a comprehensive audit trail. But if no mechanism exists to say "this reasoning step was wrong, re-evaluate from here," the audit trail is documentation, not accountability.

**Observable signals**:
- Audit trails are read-only with no action hooks
- Review processes examine outputs but cannot trigger re-evaluation
- System distinguishes "what happened" from "what should have happened" nowhere

**Required Prismatic countermeasure**: Audit trails must be actionable. Every traced reasoning step must support a `challenge` operation that quarantines that step and triggers re-evaluation of all downstream conclusions. Audit without action is theater.

**Failure criterion**: An audit trail exists for a decision but no mechanism exists to challenge any specific step and trigger re-evaluation.

---

## The Contestability Contract

The 8 failure modes converge on one structural requirement:

**Every decision produced by Prismatic must be contestable.**

Contestability means:
1. The decision's assumptions are visible
2. The decision's evidence lineage is traceable
3. The decision's uncertainty is quantified
4. The decision has an accountable party
5. The decision can be challenged at any reasoning step
6. The challenge triggers re-evaluation, not just logging

This is implemented as `PrismaticIntelligence.WMD.ContestabilityContract` —
a validation module that checks whether a decision artifact meets minimum
contestability requirements.

See: `apps/prismatic_intelligence/lib/prismatic_intelligence/wmd/`

---

## What This Is Not

- Not a scoring engine
- Not a dashboard
- Not an agent framework
- Not a replacement for the existing epistemic system
- Not a broad platform rewrite

It is a narrow contract that any decision-producing component can validate against.

---

## Next Steps (Not Now)

1. **Wire contestability validation into Decision.Coordinator** — when a decision is resolved, validate it against the contestability contract before marking it final
2. **Add contestability fields to the existing Decision struct** — extend, don't replace, the current type with optional WMD fields
3. **Create a dissent agent behaviour** — a behaviour for agents whose job is to generate counter-positions to majority conclusions
4. **Add feedback loop detection** — detect when a decision's prior outputs appear in its current inputs (FM-4)
5. **Integrate with NCLB** — register contestability validation as a platform claim that can be evidence-checked
