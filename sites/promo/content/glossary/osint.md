+++
title = "OSINT"
weight = 27
[extra]
description = "Open Source Intelligence gathering and analysis from publicly available sources"
category = "osint"
abbreviation = "OSINT"
related_terms = ["intelligence-fusion", "threat-intelligence", "easm", "hawkeye", "entity-resolution", "garden", "sanctions-screening"]
+++

## Definition

Open Source Intelligence (OSINT) is the discipline of collecting, processing, and analyzing information from publicly available sources to produce actionable intelligence. Sources include public records, social media, domain registrations, certificate transparency logs, DNS records, web content, and government databases. OSINT emphasizes legal and ethical collection methods with structured analysis workflows.

## Context in Prismatic

The Prismatic Platform has deep OSINT roots, with the GARDEN knowledge base containing 250+ OSINT providers from the legacy `sig` repository. OSINT capabilities power multiple platform systems: Prismatic Perimeter uses OSINT for external attack surface discovery, HAWKEYE correlates visitor intelligence from open sources, and sanctions screening cross-references public lists. The platform's 3NL OSINT adapters provide structured access to Czech Registry and other data sources.

## Key Characteristics

- **Public Source Collection**: Gathers intelligence exclusively from legally accessible public information sources
- **Multi-Source Correlation**: Combines signals from DNS, certificates, registries, and web content for comprehensive analysis
- **Entity Resolution**: Fuzzy matching and deduplication across name variations, transliterations, and aliases
- **NABLA Compliance**: All OSINT findings require signal plurality and provenance tracking per NABLA axioms

## Related Terms

- [Intelligence Fusion](@/glossary/intelligence-fusion.md) - Multi-source correlation methodology for OSINT data
- [Threat Intelligence](@/glossary/threat-intelligence.md) - Structured threat information derived from OSINT
- [EASM](@/glossary/easm.md) - OSINT-powered external attack surface management
- [GARDEN](@/glossary/garden.md) - Legacy knowledge base with 250+ OSINT providers
- [Sanctions Screening](@/glossary/sanctions-screening.md) - Regulatory compliance using OSINT data sources

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
