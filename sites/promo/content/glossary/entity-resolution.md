+++
title = "Entity Resolution"
weight = 44
[extra]
category = "intelligence"
description = "Intelligence process of determining whether multiple data records from different sources refer to the same real-world entity, enabling identity consolidation across disparate datasets."
related_terms = ["osint", "nabla-infinity", "trinity-gate", "intelligence-fusion"]
+++

## Definition

Entity resolution (also known as record linkage, deduplication, or identity resolution) is the process of determining whether different data records refer to the same real-world entity. In intelligence contexts, this means linking a person, organization, domain, or asset across multiple data sources that may use different identifiers, spellings, formats, or levels of completeness.

Entity resolution is fundamental to intelligence analysis because raw data arrives from many sources with no shared identifier. Without resolution, analysts work with fragmented, duplicated views of their subjects. Effective entity resolution combines deterministic matching (exact field matches), probabilistic matching (fuzzy similarity scoring), and graph-based approaches (relationship pattern matching).

## Context in Prismatic

The Prismatic Platform performs entity resolution through dedicated L2 resolver agents that consolidate intelligence records across [OSINT](@/glossary/osint.md) sources. Social media profiles, corporate registry records, domain registrations, and financial data are linked to master entity records using multi-signal correlation validated against [NABLA Infinity](@/glossary/nabla-infinity.md) axioms (Signal Plurality, Provenance Mandatory). Resolution confidence scores must exceed the standard operations threshold (tau=0.80) before entity links are established.

## Key Aspects

| Aspect | Description |
|--------|-------------|
| **Deterministic** | Exact matches on unique identifiers (email, tax ID, domain) |
| **Probabilistic** | Fuzzy matching with similarity scores and thresholds |
| **Graph-Based** | Relationship pattern matching across entity networks |
| **Confidence** | Scored assertions with provenance tracking |
| **Master Record** | Consolidated view merging data from all resolved sources |

## Related Terms

- [OSINT](@/glossary/osint.md) - Intelligence methodology requiring entity resolution
- [NABLA Infinity](@/glossary/nabla-infinity.md) - Epistemic framework governing resolution confidence
- [Trinity Gate](@/glossary/trinity-gate.md) - Verification of resolution assertions

## See Also

- [Agents](@/agents/_index.md) - Entity resolution agents
