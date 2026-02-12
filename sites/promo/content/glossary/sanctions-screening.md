+++
title = "Sanctions Screening"
weight = 29
[extra]
description = "Automated checking against EU, US, UK, and UN sanctions lists"
category = "osint"
related_terms = ["osint", "intelligence-fusion", "nis2", "easm", "entity-resolution", "security-rating"]
+++

## Definition

Sanctions Screening is the automated process of checking entities (individuals, organizations, vessels, addresses) against official sanctions lists maintained by the European Union, United States (OFAC), United Kingdom, and United Nations. The process identifies sanctioned entities, politically exposed persons (PEPs), and entities subject to restrictive measures through fuzzy matching and entity resolution.

## Context in Prismatic

Within the Prismatic Platform, sanctions screening integrates with the broader OSINT and intelligence fusion pipeline. Screening results feed into Security Ratings and compliance assessments, particularly for NIS2 Directive requirements around supply chain security. The system uses fuzzy matching and entity resolution to handle name variations, transliterations, and aliases across multiple sanctions list formats and update frequencies.

## Key Characteristics

- **Multi-List Coverage**: Checks against EU, US (OFAC), UK, and UN sanctions lists simultaneously
- **Fuzzy Matching**: Handles name variations, transliterations, aliases, and spelling differences
- **Entity Resolution**: Deduplicates and correlates entities across different list formats and jurisdictions
- **Compliance Integration**: Results feed into NIS2 and ZKB compliance assessments and security ratings

## Related Terms

- [OSINT](@/glossary/osint.md) - Source methodology for accessing public sanctions data
- [Intelligence Fusion](@/glossary/intelligence-fusion.md) - Multi-source correlation of screening results
- [NIS2 Directive](@/glossary/nis2.md) - Compliance framework requiring supply chain screening
- [EASM](@/glossary/easm.md) - Attack surface context enriching screening results
- [Security Rating](@/glossary/security-rating.md) - Scores incorporating sanctions screening outcomes

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
