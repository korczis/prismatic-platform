# WMD Contestability Policy

**Version**: 1.0.0
**Status**: Active
**Created**: 2026-03-27
**Authority**: Platform Governance

## Purpose

This policy defines the 8 mandatory WMD (Weapons of Math Destruction) failure modes that the Prismatic platform must structurally prevent. It establishes the contestability contract as the enforcement mechanism.

## The 8 Failure Modes

### 1. False Neutrality

**Definition**: A system presents biased outputs as objective by hiding the assumptions, training data, or weighting choices that produced them.

**Real-world manifestation**: Credit scoring models that use zip code as a proxy for race, then present the resulting score as "objective risk assessment."

**In typical ML systems**: Feature selection and weighting are hidden behind "the algorithm decided." Users see a score, not the choices that produced it.

**In Prismatic specifically**: The DD risk scoring pipeline (FrameEngine) produces `structural_fragility_score` and `reputational_instability_score` as floats. These scores aggregate multiple data sources with implicit weighting. A user sees "high risk: 0.87" without knowing that 5 of 8 sources were unavailable, or that Czech business registry data was weighted 3x more than other sources.

**Observable signals**: Decisions with `uncertainty: ""` (empty string). Confidence scores without explicit acknowledgment of data gaps.

**Required system constraint**: Every DecisionArtifact MUST have non-empty `uncertainty` field describing known gaps, limitations, or assumptions.

**Failure condition**: We failed if any decision artifact passes validation with empty or whitespace-only uncertainty.

---

### 2. Proxy Target Corruption

**Definition**: A system optimizes for a measurable proxy instead of the actual goal, and the proxy diverges from what matters.

**Real-world manifestation**: Recidivism prediction models that optimize for "re-arrest rate" instead of "re-offense rate," embedding policing patterns into the model.

**In typical ML systems**: The loss function optimizes for a metric that can be measured, not the outcome that matters. Over time, the proxy drifts from the goal.

**In Prismatic specifically**: The `confidence` field in Decision/Hypothesis types is a float between 0.0 and 1.0. High confidence may reflect algorithm certainty rather than factual correctness. An entity investigation could produce confidence: 0.95 from a single data source (e.g., ARES business registry) while ignoring that sanctions lists, court records, and ownership chains were not checked.

**Observable signals**: Confidence > 0.9 with < 2 evidence sources. Confidence > 0.95 with < 3 evidence sources.

**Required system constraint**: Validator detects overconfidence relative to evidence base depth. High confidence with thin evidence generates a violation.

**Failure condition**: We failed if a decision with confidence > 0.9 and a single evidence source passes validation without warning.

---

### 3. Opaque Score Authority

**Definition**: A system produces scores or classifications that affected parties cannot understand, trace, or challenge because the reasoning is hidden.

**Real-world manifestation**: Teacher evaluation models that produce "effectiveness scores" from opaque formulas, used for hiring/firing decisions with no explanation available.

**In typical ML systems**: Model outputs are presented as authoritative numbers. The inputs, transformations, and weights are inaccessible to the scored party.

**In Prismatic specifically**: The DD Frame produces `recommendation: :halt | :proceed | :proceed_with_conditions`. This recommendation aggregates multiple sub-scores, red flags, and conflict vectors. Without evidence lineage, there is no way to trace which specific data points drove a `:halt` recommendation, making it impossible to challenge.

**Observable signals**: Decisions with empty `evidence_lineage`. Evidence references without `source` or `ref` fields.

**Required system constraint**: Every DecisionArtifact MUST have at least one evidence lineage entry with traceable source and reference.

**Failure condition**: We failed if any decision artifact passes validation with empty evidence lineage.

---

### 4. Feedback Loop Poisoning

**Definition**: A system's outputs influence future inputs in ways that reinforce and amplify initial biases, creating a self-fulfilling prophecy.

**Real-world manifestation**: Predictive policing models that send more officers to areas with more recorded crime, generating more arrests, confirming the model's prediction.

**In typical ML systems**: Model predictions influence actions, actions generate data, data trains next model version. The loop is invisible.

**In Prismatic specifically**: If a DD investigation marks an entity as "high risk," future investigations of connected entities start with that prior. The `PrismaticIntelligence.Feedback.Loop` module processes feedback and adjusts agent profiles. Without alternative hypotheses, the system converges on a single narrative and reinforces it through agent confidence adjustments.

**Observable signals**: High-confidence decisions with no alternative hypotheses. Agent confidence adjustments that only go in one direction.

**Required system constraint**: Decisions with confidence > 0.8 MUST include at least one alternative hypothesis to prevent reasoning collapse.

**Failure condition**: We failed if a high-confidence decision with zero alternative hypotheses passes validation without warning.

---

### 5. Responsibility Dilution

**Definition**: No single person or component is accountable for a decision because responsibility is distributed across a complex system.

**Real-world manifestation**: Automated hiring systems where "the algorithm rejected you" and no human can explain or override the decision.

**In typical ML systems**: Multiple models, pipelines, and human review steps create a diffusion of responsibility where nobody owns the final output.

**In Prismatic specifically**: A DD investigation involves multiple agents (osint-engines-specialist, risk-intelligence-commander, etc.), multiple data sources, a scoring pipeline, and human override capability. When a decision is wrong, the chain of responsibility spans: data source -> agent -> scoring engine -> override layer -> reviewer. Each participant can point to another.

**Observable signals**: DecisionArtifacts with empty or anonymous `accountability.producer` field.

**Required system constraint**: Every DecisionArtifact MUST name the specific producer (agent, module, or human) accountable for the decision.

**Failure condition**: We failed if any decision artifact passes validation with an empty producer.

---

### 6. Appeal Impossibility

**Definition**: Affected parties have no meaningful mechanism to challenge a decision — either no appeal exists, or the appeal process is a formality.

**Real-world manifestation**: No-fly list placements where affected individuals cannot learn why they were listed or how to be removed.

**In typical ML systems**: Model outputs are final. There is no structured path for a counter-argument to enter the system and influence the outcome.

**In Prismatic specifically**: The DD Override mechanism allows authorized users to modify Frame scores and recommendations. However, the original decision has no built-in slot for dissent. If nobody records a counter-position at decision time, the Override mechanism is useless because there is no counter-argument to act on. The decision appears uncontested by default.

**Observable signals**: Decisions with empty `dissent` list. Decisions where all dissent entries have empty positions (performative dissent).

**Required system constraint**: Every DecisionArtifact MUST have at least one substantive dissent entry — a recorded counter-position, even if the decision-maker disagrees with it.

**Failure condition**: We failed if any decision artifact passes validation with zero dissent entries.

---

### 7. Scale-Amplified Harm

**Definition**: A flawed decision applied at scale causes disproportionate harm because the same error is replicated across many cases simultaneously.

**Real-world manifestation**: A single flawed formula in a student loan servicing system that miscalculates payments for millions of borrowers.

**In Prismatic specifically**: The DD Scheduler runs periodic entity refresh across all active cases. If the FrameEngine has a scoring bug, every entity in the system is re-scored with the same flaw. The `decision_context` field exists to ensure each decision carries enough context to scope its blast radius.

**Observable signals**: Decisions without `decision_context` (no scoping). Batch decisions that share identical confidence and evidence patterns.

**Required system constraint**: Every DecisionArtifact MUST include `decision_context` linking it to a specific case, run, or scope.

**Failure condition**: We failed if decisions are produced without context that limits their scope.

---

### 8. Audit Without Contestability

**Definition**: A system has extensive audit logs and compliance checks, but none of them enable a meaningfully different outcome — the audit confirms the system's own logic.

**Real-world manifestation**: Internal review boards that review algorithm outputs using the same data and methodology that produced them.

**In typical ML systems**: Audit trails record what the system did, not what it should have done. The audit answers "was the process followed?" not "was the decision right?"

**In Prismatic specifically**: Prismatic has 18 doctrine pillars, pre-commit hooks, CI enforcement, and health scoring. This infrastructure validates that the platform follows its own rules. But following rules does not make decisions correct. A decision can be fully NMND-compliant, pass all ZERO/SEAL/PERF checks, and still be wrong about whether an entity is high-risk. The audit infrastructure validates process, not substance.

**Observable signals**: Decisions with no dissent, no alternatives, and minimal evidence that still pass all doctrine checks. The "collapsed reasoning" pattern.

**Required system constraint**: Validator detects the "rubber stamp" pattern — decisions with no dissent, no alternatives, and minimal evidence are flagged as audit-without-contestability.

**Failure condition**: We failed if a decision with zero dissent, zero alternatives, and one or fewer evidence sources passes validation.

---

## Critical Risk: Prismatic as a Stronger WMD

Prismatic is MORE dangerous than a simple scoring model because:

1. **Higher complexity**: 142 apps, 1,091 agents, multiple scoring pipelines. The decision chain is too complex for any single human to audit end-to-end. Complexity is not safety — it is camouflage.

2. **Higher perceived legitimacy**: 18 doctrine pillars, automated enforcement, health scoring, truth validation. When a system has this much quality infrastructure, people trust its outputs more. But quality infrastructure validates process, not correctness.

3. **Stronger audit illusion**: NCLB validates that claims are evidence-backed. TACH validates that tests exist. ZERO validates that code is safe. None of these validate that a specific decision about a specific entity is correct. The audit answers "did we follow our rules?" not "should this person be flagged as high-risk?"

The contestability contract exists to insert a structural seam where these illusions break — forcing every decision to carry its own uncertainty, dissent, and accountability, regardless of how many doctrine pillars it passed.

## Enforcement

- **Implementation**: `Prismatic.Contestability.DecisionArtifact` (struct) + `Prismatic.Contestability.Validator` (pure function)
- **Adoption**: Voluntary per-module adoption initially; pipeline integration as a next step
- **Validation**: `Validator.validate/1` returns structured violations; `Validator.valid?/1` returns boolean
- **No silent pass**: Every check runs unconditionally on every artifact
