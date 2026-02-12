+++
title = "GARDEN"
weight = 71
[extra]
description = "22-repo legacy knowledge base with 3,050+ files and 55+ reusable patterns"
category = "evolution"
abbreviation = "GARDEN"
related_terms = ["osint", "kuzudb", "mycelial-network", "seadf", "blackboard"]
+++

## Definition

GARDEN is the platform's legacy knowledge base comprising 22 repositories, 3,050+ files, and 55+ documented patterns accumulated over 20+ years of development. Organized into 5 tiers from T1 Production (actively deployed) through T5 R&D (experimental), GARDEN preserves institutional knowledge, battle-tested patterns, and reusable components for integration into the modern platform.

## Context in Prismatic

Within the Prismatic Platform, GARDEN provides foundational assets including 250+ OSINT providers from the `sig` repository, the Blackboard multi-agent coordination system, the KuzuDB Elixir SDK (`kuzu-ex`), and 55+ architectural patterns. Key repositories include `sig` (T1, OSINT), `prismatic` (T1, AI), `kuzu-ex` (T2, graph DB SDK), and `prismatic-legacy` (T4, 1,302 archived files). GARDEN knowledge is accessed via `/gardener status|sync|cultivate` and `/garden-explore` commands.

## Key Characteristics

- **Tiered Organization**: 5 tiers from T1 Production through T5 R&D with clear promotion paths between levels
- **Pattern Library**: 55+ documented architectural and implementation patterns extracted from real-world usage
- **OSINT Heritage**: 250+ intelligence providers from the legacy `sig` repository form the OSINT foundation
- **Knowledge Preservation**: 20+ years of institutional knowledge systematically indexed and accessible

## Related Terms

- [OSINT](@/glossary/osint.md) - 250+ providers originating from GARDEN's sig repository
- [Mycelial Network](@/glossary/mycelial-network.md) - Pattern propagation system distributing GARDEN knowledge
- [SEADF](@/glossary/seadf.md) - Evolution framework that integrates GARDEN patterns
- [Quality DNA](@/glossary/quality-dna.md) - Cross-session persistence inspired by GARDEN's knowledge preservation
- [Umbrella Application](@/glossary/umbrella-application.md) - Modern architecture that GARDEN patterns feed into

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
