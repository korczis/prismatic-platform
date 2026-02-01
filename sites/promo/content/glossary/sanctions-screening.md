+++
title = "Sanctions Screening"
weight = 29
[extra]
description = "Automated checking against EU, US, UK, and UN sanctions lists"
category = "osint"
related_terms = ["osint", "intelligence-fusion", "nis2", "easm"]
+++

## Definition

Sanctions Screening is the automated process of checking entities (individuals, organizations, vessels, addresses) against official sanctions lists maintained by the European Union, United States (OFAC), United Kingdom, and United Nations. The process identifies sanctioned entities, politically exposed persons (PEPs), and entities subject to restrictive measures.

## Context

Within the Prismatic Platform, sanctions screening integrates with the broader OSINT and intelligence fusion pipeline. Screening results feed into Security Ratings and compliance assessments, particularly for NIS2 Directive requirements around supply chain security. The system uses fuzzy matching and entity resolution to handle name variations, transliterations, and aliases across multiple sanctions list formats and update frequencies.

## See Also

- [OSINT](/glossary/osint/) - Source methodology for public sanctions data
- [Intelligence Fusion](/glossary/intelligence-fusion/) - Correlation of screening results
- [NIS2 Directive](/glossary/nis2/) - Compliance framework requiring screening
- [EASM](/glossary/easm/) - Attack surface context for screening results
