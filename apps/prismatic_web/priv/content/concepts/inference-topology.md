+++
title = "Inference Topology"
description = "The structure of reasoning paths — which conclusions depend on which premises, where does circular reasoning hide, which conclusions are stable under premise changes. Analysis of inference topology reveals logical dependencies and fragility points."
date = "2026-05-14"
updated = "2026-05-14"
weight = 27
template = "page.html"

[extra]
concept_family = "structure"
canonical_term = "inference topology"
short_definition = "The structure of reasoning paths — which conclusions depend on which premises, and where that structure is fragile."
author = "Tomáš Korcak (korczis)"
date_modified = "2026-05-14"
quality_score = 93
academic_tier = "primary"
image = "/images/concepts/inference-topology.png"
image_alt = "Inference topology — the structure of reasoning and logical dependencies"
keywords = [
  "inference topology", "reasoning structure", "logical dependencies",
  "circular reasoning", "premise-conclusion relationships", "reasoning fragility",
  "inference paths", "argument structure", "logical foundations"
]
related_terms = [
  "graph-native-cognition", "propagation-analysis", "topology-intelligence",
  "epistemic-systems", "cognitive-cartography"
]
tags = ["concept", "pillar", "inference", "topology"]
see_also = ["glossary/inference-topology"]

search_engine_answer = "Inference topology is the analysis of the structure of reasoning — not the content of arguments, but their shape. It asks: which conclusions depend on which premises, are there circular dependencies (circular reasoning), which conclusions are unstable if a premise changes, what are the minimal sets of premises that make each conclusion necessary? Analysis has three observable components: dependency graph (which premises imply which conclusions, drawn as edges in DAG form), cycle detection (finding circular reasoning where C depends on P depends on C), and fragility analysis (which conclusions have single-point-of-failure premises that, if retracted, leave the conclusion unsupported). Minimal premise sets simplify arguments to their logical core and reveal the essential dependencies. In Prismatic, implemented across prismatic_inference (reasoning graph construction), prismatic_logic (cycle detection algorithms), and prismatic_propagation (fragility analysis under premise loss). Used for due-diligence reasoning validation (is the conclusion circular or solid?), regulatory argument structure (does this compliance claim really follow from the evidence?), research methodology (are we reasoning in circles?), and legal argument analysis where proof chains must be traceable."

key_facts = [
  "Inference topology maps which conclusions depend on which premises as a directed acyclic graph — premises are sources, conclusions are inferences.",
  "Circular reasoning is detected by finding cycles in the dependency graph (C depends on P, P depends on C) — inference topology makes it visible.",
  "Fragility analysis identifies conclusions with single-point-of-failure premises — if one premise is retracted, the conclusion becomes unsupported.",
  "Minimal premise sets are the smallest collections of premises sufficient to make a conclusion necessary — critical for argument simplification.",
  "In Prismatic, implemented across prismatic_inference (reasoning graph construction), prismatic_logic (cycle detection), and prismatic_propagation (fragility under premise loss).",
  "Inference topology is invisible in natural language arguments but becomes explicit in graph-native reasoning — graphs expose reasoning structure immediately."
]

takeaways = [
  "Map reasoning structure as a graph of premise-conclusion dependencies — reveal circular reasoning and single-point-of-failure premises.",
  "Identify minimal premise sets for each conclusion — simplify arguments to their logical core.",
  "Use fragility analysis to find conclusions that depend on uncertain or contested premises — separate solid reasoning from fragile reasoning.",
  "For due diligence, legal arguments, regulatory compliance, and research methodology, inference topology reveals reasoning quality that prose cannot."
]

search_keywords = [
  "inference topology", "reasoning structure", "logical dependencies",
  "circular reasoning detection", "argument analysis", "premise-conclusion",
  "reasoning fragility", "inference graph", "logical foundations",
  "argument structure", "reasoning validation"
]
+++

## Definition

**Inference topology** is the analysis of the structure of reasoning — not the content of arguments, but their shape. Which conclusions depend on which premises? Are there circular dependencies (conclusion C depends on premise P which depends on C)? Which conclusions would be unstable if one premise changed? These are topological questions.

## How it works

Inference topology has three observable properties:

1. **Inferences are directed edges.** A conclusion C depends on premises P1, P2, P3. This is a directed edge: (P1, P2, P3) → C. Collecting all inferences forms a directed acyclic graph (DAG). The topology of this DAG reveals structure.

2. **Stability can be computed from topology.** If conclusion C depends on premises {P1, P2, P3} and all three are on supporting sources, C is stable. If C depends on {P1, P2, P3} and only P1 is supported, C is fragile (would collapse if P2 or P3 change). The topology shows fragility without evaluating the truth of P1, P2, P3.

3. **Cycles reveal logical problems.** If conclusion C depends on premise P, and P depends on conclusion D, and D depends on C, the system has circular reasoning. Topology analysis detects this automatically.

In Prismatic, inference topology is analyzed via [graph-native](@/concepts/graph-native-cognition.md) traversal and reachability queries.

## Why it matters

Three operational advantages distinguish inference topology from content analysis:

- **Fragility detection without content analysis.** An argument may be logically sound (all premises true) but topologically fragile (depends on a single weak premise). Inference topology reveals this shape without evaluating truth. Example: "Entity X is beneficial owner because source A says so" is fragile (single dependency). "Entity X is beneficial owner because sources A, B, C agree independently" is robust (multiple dependencies).

- **Circular reasoning detection.** In complex analyses, circular reasoning can hide. "Company is high-risk because it has litigation. It has litigation because it is high-risk (speculative press coverage)." Inference topology detects this cycle automatically.

- **Premise prioritization.** If the inference DAG has 100 premises but only 5 are critical (removal of one of these 5 would collapse many conclusions), topology identifies the critical premises for verification. Example: "We have 100 data points but 20 conclusions all depend on a single premise (entity is a real company, not shell). Verify that premise first."

## Examples

**Example 1 — Robust vs fragile beneficial ownership.** Argument A: "Entity X is beneficial owner. Source: sole corporate registry (1 source, fragile)." Argument B: "Entity X is beneficial owner. Sources: corporate registry (recent, official), beneficial ownership registry (recent, official), news article (corroborating), OSINT (corroborating) (4 independent sources, robust)." Inference topology shows Argument B has 4 premises all supporting the same conclusion; Argument A has 1. Argument B collapses only if 3 of 4 sources are wrong; Argument A collapses if 1 source is wrong.

**Example 2 — Circular reasoning in sanctions.** "Entity X should be sanctioned because it is connected to sanctioned person Y. Person Y should be sanctioned because they own Entity X." Circular: X → Y → X. Inference topology detects this cycle and flags it for manual resolution.

**Example 3 — In Prismatic.** A case has 200 findings. Topology analysis identifies: 150 findings depend on 5 "foundational" premises (entity is real, entity is registered, etc.). If those 5 are wrong, 150 findings collapse. Analyst prioritizes verification of the 5 foundational premises over the others.

## Failure modes

Inference topology analysis can be overly sensitive to minor dependencies and create false fragility signals.

- **Shallow dependencies.** If premise P is a "reasonable assumption" (not a strong source claim), treating it as a hard dependency over-states fragility. Prismatic mitigates by weighting dependencies by source strength: official registry creates a hard dependency; assumption creates a soft dependency.

- **Multiple independent paths.** If conclusion C can be reached via multiple independent inference paths (C can follow from P1 OR from P2), topology analysis must recognize these alternatives. Standard DAG analysis misses them. Prismatic uses [graph-native](@/concepts/graph-native-cognition.md) with explicit alternative-edge types.

- **Temporal dependencies.** If P depends on C at time T1 and C depends on P at time T2, it is not circular reasoning (premises and conclusions change over time). Topology analysis must track time. Prismatic timestamps all inference edges.

## Differences from related ideas

- **vs. Proof theory** — proof theory is about constructing valid proofs. Inference topology is about analyzing structure of existing reasoning.
- **vs. Dependency injection** — dependency injection in programming manages object dependencies. Inference topology analyzes logical dependencies.
- **vs. Causal analysis** — causal analysis asks "does P cause C?" Inference topology asks "does the structure of reasoning assume P causes C?"

## Related concepts

- [Graph-Native Cognition](@/concepts/graph-native-cognition.md) — the storage for inference graphs.
- [Propagation Analysis](@/concepts/propagation-analysis.md) — how changes propagate through inference topology.
- [Cognitive Cartography](@/concepts/cognitive-cartography.md) — conceptual relationships that form the basis for inferences.

## Where this lives in the Prismatic codebase

- `apps/prismatic_reasoning/` — inference graph construction and topology analysis.
- `apps/prismatic_knowledge/` — edge storage with inference type metadata.

## Further reading

- Gentzen, *Untersuchungen über das logische Schließen* (1935) — foundational proof structure analysis.
- [Propagation Analysis concept](@/concepts/propagation-analysis.md) — applying topology to update propagation.
