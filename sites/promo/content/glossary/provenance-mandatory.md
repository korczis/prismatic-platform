+++
title = "Provenance Mandatory"
weight = 3
[extra]
category = "doctrine"
description = "NABLA axiom requiring all beliefs and knowledge claims to maintain complete traceability back to their original sources."
related_terms = ["nabla-infinity", "signal-plurality", "epistemic-pipeline", "trinity-gate"]
+++

## Definition

Provenance Mandatory is the seventh axiom of the NABLA Infinity epistemic framework. It requires that every belief, conclusion, and knowledge claim in the platform maintains a complete, traceable chain back to its original source signals. No knowledge can exist in the system without an auditable provenance trail documenting where it came from, how it was processed, and what transformations it underwent. This axiom enables verification, debugging, and accountability for all platform knowledge.

The axiom is enforced as a HARD constraint -- beliefs without provenance are rejected.

## Context in Prismatic

Provenance tracking is built into the epistemic pipeline at every level. When OSINT data flows through processing stages, each transformation appends provenance metadata. When agents synthesize conclusions, the provenance chain includes all input signals and reasoning steps. The Purple Team's closure analysis verifies provenance integrity, and the White Team's formal verification can trace any belief back through its complete derivation history.

## Key Characteristics

- **HARD Enforcement**: Beliefs without provenance are rejected -- no exceptions
- **Complete Chain**: Every transformation step is recorded in the provenance trail
- **Audit Capability**: Any belief can be traced back to original source signals
- **Pipeline Integration**: Provenance metadata attached at every processing level

## Related Terms

- [NABLA Infinity](@/glossary/nabla-infinity.md) - Epistemic framework defining this axiom
- [Signal Plurality](@/glossary/signal-plurality.md) - Related axiom requiring multiple sources
- [Epistemic Pipeline](@/glossary/epistemic-pipeline.md) - Processing system maintaining provenance
- [Trinity Gate](@/glossary/trinity-gate.md) - Verification system checking provenance integrity

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
