+++
title = "AML (Anti-Money Laundering)"
weight = 8
[extra]
category = "intelligence"
description = "Regulatory framework of laws, regulations, and procedures designed to prevent criminals from disguising illegally obtained funds as legitimate income through the financial system."
abbreviation = "AML"
related_terms = ["due-diligence", "kyc", "sanctions-screening", "beneficial-ownership", "risk-score", "entity-resolution"]
+++

## Definition

Anti-Money Laundering (AML) refers to the comprehensive framework of laws, regulations, and institutional procedures designed to detect, prevent, and report the laundering of proceeds from criminal activity through the financial system. Money laundering typically follows three stages: placement (introducing illicit funds into the financial system), layering (creating complex transaction chains to obscure the funds' origin), and integration (making the laundered funds appear legitimate through investment or commerce).

AML regulations mandate that regulated entities implement customer identification and verification (KYC), transaction monitoring, suspicious activity reporting (SARs), record-keeping, and compliance programs with designated officers. The EU Anti-Money Laundering Directives (AMLD 1-6) provide the European regulatory framework, with national implementations varying by member state. The Financial Action Task Force (FATF) sets international standards through its 40 Recommendations. Penalties for AML violations include fines measured in hundreds of millions of euros, operational restrictions, and criminal liability for responsible officers.

## Context in Prismatic

The Prismatic DD Platform supports AML compliance through its integrated investigation and risk assessment capabilities. The platform's 122 OSINT source adapters include dedicated [sanctions screening](@/glossary/sanctions-screening.md) against OFAC SDN, EU Consolidated Sanctions, and UN Security Council lists. The [entity resolution](@/glossary/entity-resolution.md) engine identifies connections between entities across jurisdictions, while graph analysis in KuzuDB reveals layered ownership structures that may indicate money laundering vehicles.

The risk assessment framework evaluates entities across seven dimensions including financial risk (insolvency history, tax compliance), legal risk (court proceedings, regulatory actions), and ownership risk (beneficial ownership opacity, nominee structures, PEP connections). Risk outputs map directly to NIS2 and ZKB 264/2025 Sb. compliance requirements, providing audit-ready documentation for regulatory submissions.

The [due diligence](@/glossary/due-diligence.md) case management system provides the organizational framework for AML investigations, with role-based access control ensuring that sensitive investigation details remain appropriately restricted.

## See Also

- [Due Diligence](@/glossary/due-diligence.md) - Investigation framework for AML compliance
- [KYC](@/glossary/kyc.md) - Customer identification and verification requirements
- [Sanctions Screening](@/glossary/sanctions-screening.md) - Regulatory list checking for AML
- [Beneficial Ownership](@/glossary/beneficial-ownership.md) - UBO identification to detect layered structures
- [Entity Resolution](@/glossary/entity-resolution.md) - Cross-source identity consolidation
- [Risk Score](@/glossary/risk-score.md) - Quantified risk assessment for AML evaluation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)