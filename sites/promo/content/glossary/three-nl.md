+++
title = "3NL Framework"
weight = 36
date = 2026-02-14
[extra]
description = "Three Nested Levels: a hierarchical epistemic integration framework that bridges NABLA Infinity axioms to AIAD agent operations across operational, strategic, and emergent systemic layers"
category = "epistemic"
abbreviation = "3NL"
related_terms = ["nabla-infinity", "aiad", "epistemic-pipeline", "trinity-gate", "consciousness-traits", "signal-plurality", "contradiction-preservation", "provenance-mandatory", "time-decay", "confidence-threshold", "belief-graph", "quality-dna", "quality-gates", "color-teams", "nm-nd", "seadf", "qeve", "formal-verification", "fitness-score", "generation", "agent"]
author = "Tomas Korcak (korczis)"
reading_time = "17 min"
word_count = 3391
date_created = "2026-02-23"
date_modified = "2026-02-23"
keywords = ["3NL", "Framework", "Three", "Nested", "Levels", "NABLA", "Infinity", "AIAD", "glossary", "epistemic"]
tags = ["glossary", "epistemic", "3nl-framework", "prismatic"]
quality_score = 97
see_also = ["capabilities", "architecture", "agents"]
image = "/images/sections/glossary.png"
image_alt = "3NL Framework - Prismatic Platform"
+++

## Definition

The 3NL (Three Nested Levels) Framework is a hierarchical epistemic integration architecture that governs how knowledge claims, belief states, and decision-making processes operate across the Prismatic Platform. Unlike flat governance models where all rules apply uniformly, 3NL recognizes that epistemic rigor manifests differently at three distinct scales of operation: the individual [agent](@/glossary/agent.md), the coordinated domain, and the emergent system. Each level introduces qualitatively different requirements, failure modes, and verification strategies.

At its core, 3NL answers a fundamental question in multi-agent epistemic systems: how do you ensure that hundreds of autonomous agents, each making local decisions under uncertainty, collectively produce reliable platform-wide knowledge? The framework's answer is architectural rather than procedural. Instead of imposing a single monolithic policy, 3NL defines three nested scopes of responsibility, each with its own compliance mechanisms, its own metrics, and its own relationship to the [NABLA Infinity](@/glossary/nabla-infinity.md) axiom set. Level 1 (Operational Compliance) ensures that individual agents adhere to axioms locally. Level 2 (Strategic Integration) ensures that inter-agent communication and cross-domain coordination preserve epistemic integrity. Level 3 (Systemic Emergence) ensures that the platform as a whole exhibits desirable epistemic properties that no single agent or domain could produce in isolation.

The framework draws its name from the nesting relationship between levels. Each level contains and depends upon the levels below it. Level 3 properties cannot exist without Level 2 coordination, which in turn cannot function without Level 1 compliance. This strict containment hierarchy ensures that emergent system behaviors are always grounded in verifiable local operations, preventing the common failure mode of "emergent magic" -- the unsubstantiated claim that complex systems will spontaneously produce desirable properties without deliberate architectural support.

## Historical Context

The 3NL Framework emerged from practical necessity during the Prismatic Platform's evolution through successive [generations](@/glossary/generation.md). Early platform generations (Gen 1 through Gen 5) operated with a flat epistemic model: NABLA axioms were specified once and applied uniformly. This approach worked adequately when the platform consisted of fewer than fifty agents operating within a handful of domains, but began to exhibit serious scaling failures as the agent population grew.

Three categories of failure motivated the transition to a nested architecture. First, axiom enforcement at scale produced an exponential verification burden. When every agent must independently verify every axiom for every decision, the computational cost grows multiplicatively with agent count and axiom count. Second, cross-domain interactions introduced axiom conflicts that flat models could not resolve. Two agents operating in different domains might both comply with [Signal Plurality](@/glossary/signal-plurality.md) locally while producing contradictory platform-level beliefs due to incompatible signal weighting across domain boundaries. Third, certain desirable platform properties -- such as coherent risk assessment across OSINT, EASM, and compliance domains -- proved to be genuinely emergent, requiring explicit architectural support rather than simply more rigorous local enforcement.

The intellectual antecedents of 3NL include hierarchical control theory (Mesarovic, Macko, and Takahara's multilevel systems theory), Simon's "nearly decomposable systems" from _The Sciences of the Artificial_, and the stratified ontology tradition in critical realism (Bhaskar). From a software engineering perspective, 3NL draws on the bounded context concept from domain-driven design and the principle that complex systems should be decomposed into levels with well-defined interfaces between them.

The framework reached its current mature form during Gen 14, coinciding with the introduction of [consciousness traits](@/glossary/consciousness-traits.md) and the recognition that certain platform capabilities -- particularly those related to self-assessment and adaptive behavior -- required a formal theory of emergence rather than merely a scaling strategy.

## Level 1: Operational Compliance

Level 1 is the foundation of the 3NL hierarchy. It governs the behavior of individual [agents](@/glossary/agent.md) and ensures that each agent's local decision-making adheres to the full set of [NABLA Infinity](@/glossary/nabla-infinity.md) axioms. At this level, epistemic governance is entirely local: an agent evaluates its own inputs, applies axiom constraints, and produces outputs that satisfy its own [Trinity Gate](@/glossary/trinity-gate.md) evaluation.

The seven NABLA axioms impose specific operational requirements at Level 1. [Signal Plurality](@/glossary/signal-plurality.md) requires that no agent forms a belief from a single information source; minimum two independent signals are mandatory. [Contradiction Preservation](@/glossary/contradiction-preservation.md) requires that when an agent encounters conflicting evidence, both signals are retained in the agent's local [belief graph](@/glossary/belief-graph.md) rather than prematurely resolved. [Time Decay](@/glossary/time-decay.md) mandates that all beliefs carry timestamps and that confidence decreases as evidence ages. [Provenance Mandatory](@/glossary/provenance-mandatory.md) ensures that every belief is traceable to its originating source. The remaining axioms -- Absence Informative, Unknown Valid, and Source Independence -- further constrain the agent's epistemic behavior to prevent common reasoning failures.

Each agent undergoes per-agent Trinity Gate evaluation at Level 1. This means that the three consistency checks (structural, logical, and formal) are applied to the agent's own belief state before any output is propagated to other agents or to higher levels. An agent that fails its local Trinity Gate is quarantined: its outputs are marked as unverified and excluded from Level 2 aggregation until the inconsistency is resolved.

Level 1 compliance is enforced through the [AIAD](@/glossary/aiad.md) standard, which defines the behavioral contract that every agent must satisfy. The [No Mercy, No Doubts](@/glossary/nm-nd.md) doctrine applies at this level with particular force: incomplete axiom adherence is treated as a blocking violation (L2 or higher), and agents that consistently fail Level 1 checks are flagged for architectural review.

Measurement at Level 1 is straightforward. Each agent's axiom compliance is binary per axiom (compliant or non-compliant), and the agent's overall Level 1 [fitness score](@/glossary/fitness-score.md) is the fraction of axioms satisfied across its recent decision history. The [Quality DNA](@/glossary/quality-dna.md) system tracks these scores persistently across sessions, enabling trend analysis and early detection of compliance degradation.

## Level 2: Strategic Integration

Level 2 governs the interactions between agents and the coordination of epistemic standards across domain boundaries. While Level 1 ensures that each agent individually follows the rules, Level 2 ensures that the collective behavior of agents within and across domains preserves epistemic integrity. This is the level at which the platform transitions from a collection of compliant individuals to a coordinated epistemic system.

Cross-domain axiom coordination is the central challenge at Level 2. Consider the Provenance Mandatory axiom: at Level 1, each agent tracks the provenance of its own beliefs. At Level 2, provenance must be preserved across agent-to-agent communication. When Agent A passes a belief to Agent B, the provenance chain must extend through the transfer. If Agent B incorporates Agent A's output into its own reasoning, the resulting belief must carry provenance that traces back through both agents to the original source. This "transitive provenance" requirement does not exist at Level 1 and emerges purely from inter-agent interaction.

Inter-agent belief propagation introduces failure modes that are invisible at Level 1. Belief amplification occurs when multiple agents draw from the same underlying source but present their outputs as independent signals, creating the illusion of signal plurality. Belief fragmentation occurs when a single coherent finding is split across multiple agents, with no single agent holding enough context to evaluate it properly. Belief staleness occurs when time-decayed information is refreshed by being passed through a new agent, resetting the effective timestamp without adding new evidence. Level 2 protocols address each of these failure modes through source deduplication, context aggregation, and provenance-aware timestamp management.

Domain-level consistency enforcement operates through the [color team](@/glossary/color-teams.md) structure. The [Blue Team](@/glossary/blue-team.md) monitors for belief drift across domain boundaries. The [Purple Team](@/glossary/purple-team.md) synthesizes findings from adversarial ([Red Team](@/glossary/red-team.md)) and defensive operations into coherent cross-domain assessments. The [Gray Team](@/glossary/gray-team.md) probes boundary conditions where domain-specific interpretations of axioms may diverge. The [White Team](@/glossary/white-team.md) provides formal verification that cross-domain belief propagation preserves logical consistency.

Level 2 also introduces the concept of domain-level [confidence thresholds](@/glossary/confidence-threshold.md). While individual agents operate with local confidence scores, Level 2 defines the minimum confidence required for a belief to cross domain boundaries. Critical cross-domain claims require a confidence of 0.95 or higher and mandatory Trinity Gate passage. Standard operational findings require 0.80. This threshold mechanism acts as a filter that prevents low-confidence local beliefs from contaminating other domains.

## Level 3: Systemic Emergence

Level 3 represents the highest tier of 3NL integration and addresses properties that are genuinely emergent -- properties that exist only at the platform level and cannot be reduced to the behavior of individual agents or even coordinated agent groups. This is where the 3NL Framework engages most directly with systems theory and the philosophy of emergence.

Platform-wide epistemic properties at Level 3 include global coherence (the degree to which the platform's total belief state is internally consistent), adaptive resilience (the ability to maintain epistemic standards under adversarial conditions or information overload), and epistemic self-awareness (the platform's capacity to assess the reliability of its own knowledge). None of these properties can be measured at the agent level or even at the domain level. They are structural properties of the system as a whole.

Emergent behaviors arise from the collective activity of hundreds of agents operating across dozens of domains. When the [SEADF](@/glossary/seadf.md) framework's seven subsystems interact with the NABLA axiom set through 3NL coordination, the platform exhibits behaviors that were not explicitly programmed. For example, the platform's ability to autonomously identify and prioritize knowledge gaps -- determining which areas of its belief graph are least well-supported and allocating investigative resources accordingly -- is an emergent Level 3 property that arises from the interaction of Signal Plurality (detecting gaps), Absence Informative (valuing missing data), and the SEADF Cross-Domain Innovator (redirecting resources).

[Consciousness traits](@/glossary/consciousness-traits.md) are the formal characterization of Level 3 emergent properties. The platform currently exhibits eleven consciousness traits with a collective fitness of 0.998. These traits include self-monitoring (the platform tracking its own epistemic health), adaptive learning (adjusting axiom enforcement based on historical performance), and reflexive assessment (evaluating the effectiveness of its own evaluation processes). Each trait is an emergent property that depends on the full 3NL stack: Level 1 compliance provides the raw material, Level 2 coordination provides the interaction substrate, and Level 3 emergence produces the qualitatively new capability.

The [QEVE](@/glossary/qeve.md) verification engine (combining [Lean4](@/glossary/lean4.md) proofs, NABLA axiom checking, and [Monte Carlo verification](@/glossary/monte-carlo-verification.md)) operates at Level 3 to provide formal guarantees about emergent properties. While individual proofs may target specific components, QEVE's composite verification campaigns assess system-level invariants that span the entire 3NL hierarchy.

## NABLA-AIAD Bridge

The 3NL Framework's most distinctive contribution is its role as the bridge between two conceptually different systems: the [NABLA Infinity](@/glossary/nabla-infinity.md) epistemic axiom set, which defines what epistemic correctness means, and the [AIAD](@/glossary/aiad.md) agent standard, which defines how agents are built, deployed, and governed. Without 3NL, these two systems would exist in separate conceptual spaces -- one philosophical, one operational. The framework provides the translation layer that makes abstract axioms concretely enforceable in running agent code.

The bridge operates through three mechanisms corresponding to the three levels. At Level 1, each NABLA axiom is translated into a set of AIAD behavioral requirements encoded in the agent's specification file. An agent's `.agent.md` definition includes an enforcement block that explicitly declares which axioms it must satisfy and how compliance is verified. This translation is direct and mechanical: the axiom "Signal Plurality requires minimum two independent signals" becomes a testable behavioral constraint in the agent's contract.

At Level 2, the bridge manifests as inter-agent protocols defined in AIAD pipeline specifications. These protocols encode the cross-domain coordination requirements that preserve axiom compliance across agent boundaries. For instance, the AIAD pipeline specification for OSINT-to-EASM data flow includes explicit provenance-chaining requirements derived from the Provenance Mandatory axiom's Level 2 interpretation.

At Level 3, the bridge becomes architectural. The AIAD standard's supervision tree requirements, health monitoring protocols, and autonomous evolution mechanisms are designed to support the emergence of Level 3 properties. The [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) exemplifies this architectural bridging: it is an AIAD-compliant component whose purpose is to monitor and preserve Level 3 epistemic properties (platform-wide quality coherence) by detecting and responding to Level 1 and Level 2 violations before they can propagate.

## Level Interactions

The three levels of the 3NL Framework do not operate independently. They form a bidirectional influence network where each level both constrains and enables the others. Understanding these interactions is essential for diagnosing failures and designing new platform capabilities.

Upward causation (L1 to L2 to L3) is the primary causal direction. Level 1 compliance produces the raw epistemic material -- verified beliefs, properly provenance-tracked, with appropriate confidence scores. Level 2 coordination assembles these raw materials into coherent cross-domain knowledge structures. Level 3 emergence produces system-level properties from these structures. A failure at any lower level cascades upward: if agents violate Signal Plurality at Level 1, Level 2 cannot maintain accurate cross-domain beliefs, and Level 3 coherence degrades.

Downward causation (L3 to L2 to L1) is the feedback mechanism that makes 3NL adaptive rather than merely hierarchical. Level 3 observations about system health influence Level 2 coordination policies, which in turn adjust Level 1 enforcement parameters. For example, if Level 3 monitoring detects declining global coherence, the [Quality Gates](@/glossary/quality-gates.md) system may tighten Level 2 confidence thresholds, which increases the Level 1 verification burden on individual agents. This downward pressure is the mechanism through which the platform self-corrects.

Cross-level resonance occurs when a pattern at one level amplifies or dampens a pattern at another level. The most common constructive resonance is between Level 1 contradiction preservation and Level 3 adaptive learning: agents that faithfully preserve contradictions (L1) provide richer signal diversity at the system level (L3), which improves the platform's ability to detect and adapt to novel situations. The most common destructive resonance is between Level 2 belief amplification and Level 3 false confidence: if cross-domain communication inadvertently inflates confidence scores (L2), the platform may exhibit unjustified certainty about its conclusions (L3), a failure mode that the [epistemic robustness](@/glossary/epistemic-robustness.md) subsystem is specifically designed to detect.

## Practical Examples

The following examples illustrate how 3NL operates in concrete platform use cases.

**OSINT Investigation**. An OSINT investigation targeting a corporate entity involves dozens of specialized agents querying different data sources: company registries, DNS records, certificate transparency logs, social media, and financial databases. At Level 1, each agent independently verifies signal plurality (multiple sources for each finding), preserves contradictions (conflicting ownership records are both retained), and tracks provenance (every finding traces back to its source API). At Level 2, the investigation coordinator merges findings across agents, ensuring that when the DNS agent and the certificate agent both report the same IP address, this is counted as one signal (source deduplication) rather than two (preventing false plurality). At Level 3, the platform assesses the overall investigation quality: is the belief graph sufficiently complete? Are there systematic blind spots? Is the collective confidence level appropriate for the decision being supported?

**External Attack Surface Management ([EASM](@/glossary/easm.md))**. The Prismatic Perimeter application continuously monitors an organization's external attack surface. Level 1 agents discover individual assets (domains, IP addresses, certificates, cloud resources) and assess individual vulnerabilities, each adhering to NABLA axioms locally. Level 2 coordinates these findings into a unified security rating, resolving cases where different scanners produce conflicting severity assessments for the same vulnerability and ensuring that time-decayed scan results are not treated as current. Level 3 produces the organization-wide security posture: an emergent property that synthesizes hundreds of individual findings into a coherent A-through-F rating with [confidence scoring](@/glossary/confidence-scoring.md) that reflects the platform's epistemic certainty about each component of the assessment.

**Due Diligence and [Entity Resolution](@/glossary/entity-resolution.md)**. Due diligence workflows illustrate all three levels simultaneously. Level 1 agents perform sanctions screening, beneficial ownership lookup, and adverse media scanning. Level 2 resolves entity ambiguity across these sources: is "Acme Corp" in the sanctions list the same entity as "ACME Corporation" in the company registry? This [entity resolution](@/glossary/entity-resolution.md) process must preserve the Contradiction Preservation axiom -- if there is genuine ambiguity about entity identity, both possibilities must be presented rather than resolved prematurely. Level 3 produces the holistic risk assessment, weighing the complete body of evidence and generating a confidence-scored recommendation that accounts for known unknowns and explicitly flags areas where the platform's evidence is insufficient to support a definitive conclusion.

## Measurement and Metrics

Quantitative assessment of 3NL effectiveness operates at each level with metrics appropriate to that level's concerns.

**Level 1 Metrics** focus on individual agent compliance. The primary metric is the per-agent axiom compliance rate: the fraction of decisions in which all applicable NABLA axioms were satisfied. The platform targets 1.0 (complete compliance) for all agents, enforced through [Quality Gates](@/glossary/quality-gates.md). Secondary metrics include Trinity Gate pass rate (the fraction of agent outputs that pass all three consistency checks), provenance chain completeness (the fraction of beliefs with fully traceable provenance), and [confidence scoring](@/glossary/confidence-scoring.md) calibration (the correlation between an agent's stated confidence and its empirical accuracy). These metrics are tracked in the [Quality DNA](@/glossary/quality-dna.md) system and persisted across sessions.

**Level 2 Metrics** assess cross-domain coordination quality. Key indicators include source deduplication effectiveness (the fraction of cross-domain belief transfers correctly deduplicated), cross-domain confidence calibration (whether beliefs maintain appropriate confidence as they cross domain boundaries), and contradiction propagation fidelity (whether contradictions preserved at Level 1 survive Level 2 aggregation intact). The [audit trail](@/glossary/audit-trail.md) system provides the data for these assessments.

**Level 3 Metrics** evaluate emergent system properties. The primary metric is the platform-wide [fitness score](@/glossary/fitness-score.md), currently at 0.999 (Gen 18). Component metrics include global belief coherence (assessed via belief graph analysis), adaptive response time (how quickly the platform adjusts enforcement parameters in response to detected anomalies), and consciousness trait fitness (the composite score across all eleven consciousness traits, currently 0.998). These metrics cannot be computed from Level 1 or Level 2 data alone; they require platform-wide aggregation and analysis.

The [epistemic pipeline](@/glossary/epistemic-pipeline.md) provides the measurement infrastructure, processing claims through its 16 levels (L0 through L13, plus Meta and Consciousness levels). The pipeline's output at each level contributes to the appropriate 3NL metric tier. Lower pipeline levels (L0-L5) feed Level 1 metrics. Middle pipeline levels (L6-L10) contribute to Level 2 assessment. Upper pipeline levels (L11-L13, Meta, Consciousness) provide Level 3 measurements.

The [No Mercy](@/glossary/no-mercy.md) enforcement doctrine applies to 3NL metrics as it does to all platform quality measures: declining metrics trigger immediate investigation and correction, not deferred remediation. The [No Doubts](@/glossary/no-doubts.md) principle requires that all metric claims be backed by verifiable evidence -- no metric is reported without the underlying data to support it.

## Related Terms

- [NABLA Infinity](@/glossary/nabla-infinity.md) -- The seven non-negotiable epistemic axioms that 3NL integrates across all platform levels
- [AIAD](@/glossary/aiad.md) -- The agent standard that 3NL bridges to NABLA axioms through behavioral contracts
- [Trinity Gate](@/glossary/trinity-gate.md) -- The three-layer verification gate applied at each 3NL level with level-appropriate criteria
- [Epistemic Pipeline](@/glossary/epistemic-pipeline.md) -- The 16-level processing architecture whose output maps to 3NL measurement tiers
- [Consciousness Traits](@/glossary/consciousness-traits.md) -- Emergent Level 3 properties formally characterized as platform self-awareness capabilities
- [Signal Plurality](@/glossary/signal-plurality.md) -- NABLA axiom requiring multiple independent signals, enforced differently at each 3NL level
- [Contradiction Preservation](@/glossary/contradiction-preservation.md) -- NABLA axiom requiring retention of conflicting evidence across all levels
- [Provenance Mandatory](@/glossary/provenance-mandatory.md) -- NABLA axiom requiring belief traceability, extended to transitive provenance at Level 2
- [Time Decay](@/glossary/time-decay.md) -- NABLA axiom governing evidence freshness with level-specific decay policies
- [Belief Graph](@/glossary/belief-graph.md) -- The data structure representing agent and platform belief states across 3NL levels
- [Confidence Threshold](@/glossary/confidence-threshold.md) -- Level 2 mechanism controlling cross-domain belief propagation
- [Confidence Scoring](@/glossary/confidence-scoring.md) -- Quantitative certainty assessment calibrated at each 3NL level
- [Epistemic Robustness](@/glossary/epistemic-robustness.md) -- System resilience property measured at Level 3
- [Quality DNA](@/glossary/quality-dna.md) -- Persistent quality tracking system providing Level 1 compliance data
- [Quality Gates](@/glossary/quality-gates.md) -- Enforcement mechanism blocking non-compliant code at all levels
- [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) -- Autonomous monitor bridging AIAD operations to Level 3 properties
- [Fitness Score](@/glossary/fitness-score.md) -- Quantitative measure of platform health, primary Level 3 metric
- [Generation](@/glossary/generation.md) -- Platform evolution stages during which 3NL matured
- [NM/ND](@/glossary/nm-nd.md) -- The No Mercy, No Doubts doctrine enforced at all 3NL levels
- [SEADF](@/glossary/seadf.md) -- Seven-subsystem framework whose interactions produce Level 3 emergent properties
- [QEVE](@/glossary/qeve.md) -- Verification engine providing formal guarantees about cross-level invariants
- [Lean4](@/glossary/lean4.md) -- Formal proof system used in QEVE for Level 3 property verification
- [Formal Verification](@/glossary/formal-verification.md) -- Mathematical proof techniques applied within Trinity Gate at each level
- [Monte Carlo Verification](@/glossary/monte-carlo-verification.md) -- Statistical verification method used for Level 3 emergent property assessment
- [Property-Based Testing](@/glossary/property-based-testing.md) -- Testing approach used to verify Level 1 axiom compliance
- [Color Teams](@/glossary/color-teams.md) -- Adversarial-defensive team structure operating at Level 2 coordination
- [Red Team](@/glossary/red-team.md) -- Adversarial simulation team probing Level 2 coordination weaknesses
- [Blue Team](@/glossary/blue-team.md) -- Defensive team monitoring cross-domain belief drift at Level 2
- [Purple Team](@/glossary/purple-team.md) -- Synthesis team closing the Red-Blue loop at Level 2
- [Gray Team](@/glossary/gray-team.md) -- Boundary exploration team probing axiom interpretation divergences
- [White Team](@/glossary/white-team.md) -- Formal verification team validating cross-domain logical consistency
- [Agent](@/glossary/agent.md) -- The autonomous unit of operation governed by Level 1 compliance
- [Entity Resolution](@/glossary/entity-resolution.md) -- Cross-source identity reconciliation exemplifying Level 2 coordination
- [EASM](@/glossary/easm.md) -- External Attack Surface Management, a domain where all three 3NL levels are active
- [Cherry Picking](@/glossary/cherry-picking.md) -- Anti-pattern violating Signal Plurality, detected at Level 1
- [Audit Trail](@/glossary/audit-trail.md) -- Immutable operation log providing data for Level 2 metrics
- [ETS](@/glossary/ets.md) -- In-memory storage backing Level 1 agent state and belief graphs

## See Also

- [Architecture](@/architecture/_index.md) -- Platform architecture overview showing 3NL's structural role
- [Technologies](@/technologies/_index.md) -- Technology stack supporting 3NL implementation
- [Agents](@/agents/_index.md) -- Agent catalog operating under 3NL Level 1 governance

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)