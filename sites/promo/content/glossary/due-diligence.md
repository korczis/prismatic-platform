+++
title = "Due Diligence"
weight = 40
[extra]
category = "intelligence"
description = "Systematic investigation and evaluation of a business, individual, or asset prior to a transaction or engagement, combining OSINT collection, entity resolution, and cross-validated risk assessment."
abbreviation = "DD"
related_terms = ["entity-resolution", "kyc", "aml", "beneficial-ownership", "sanctions-screening", "triple-check", "risk-score", "knowledge-graph"]
+++

## Definition

Due diligence is the systematic investigation and evaluation of a business, individual, or asset prior to entering into a transaction, partnership, or engagement. In its modern form, due diligence extends beyond traditional document review to encompass automated intelligence collection from hundreds of open sources, entity resolution across fragmented datasets, graph-based relationship analysis, temporal pattern detection, and structured risk assessment against regulatory frameworks. The goal is to establish an evidence-based understanding of the target's financial health, legal standing, ownership structure, operational resilience, and reputational profile -- with sufficient rigor to satisfy regulatory requirements and support informed decision-making.

Due diligence encompasses several specialized variants: commercial due diligence (market position, competitive landscape), financial due diligence (revenue verification, liability assessment), legal due diligence (litigation history, regulatory compliance), technical due diligence (technology stack, IP portfolio), and compliance due diligence (KYC/AML, sanctions screening, PEP identification). Modern due diligence platforms automate the data collection and cross-validation phases while preserving human judgment for interpretation and risk assessment.

## Context in Prismatic

The Prismatic Platform implements a purpose-built DD Intelligence subsystem accessible at `/dd` in the web application and documented in the [DD section](@/dd/_index.md) of the platform documentation. The subsystem integrates 122 OSINT source adapters, 30+ Czech public registries (ARES, Justice.cz, ISIR, RZP, CUZK, Registr Smluv), and global intelligence sources for comprehensive entity investigation.

The DD subsystem is implemented as the `prismatic_dd` OTP application within the umbrella, with case management, entity resolution, graph analysis via KuzuDB, and a [triple-check](@/glossary/triple-check.md) cross-validation engine built on the [NABLA Infinity](@/glossary/nabla-infinity.md) epistemic framework. Risk assessment produces letter grades (A-F) with numeric scores (300-900) mapped to NIS2 and ZKB compliance requirements.

The [Labs](/labs) page includes a DD Investigation tile for quick access to case creation and entity classification. The [Academy](@/academy/_index.md) provides a dedicated course on [DD Investigation Techniques](@/academy/dd-investigation.md).

## See Also

- [Entity Resolution](@/glossary/entity-resolution.md) - Record linkage and identity consolidation
- [KYC](@/glossary/kyc.md) - Know Your Customer compliance requirements
- [AML](@/glossary/aml.md) - Anti-Money Laundering regulatory framework
- [Beneficial Ownership](@/glossary/beneficial-ownership.md) - Ultimate beneficial owner identification
- [Sanctions Screening](@/glossary/sanctions-screening.md) - Regulatory sanctions list checking
- [Triple-Check](@/glossary/triple-check.md) - Three-source cross-validation methodology
- [Risk Score](@/glossary/risk-score.md) - Quantified risk assessment output
- [Knowledge Graph](@/glossary/knowledge-graph.md) - Graph structure storing entity relationships

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)