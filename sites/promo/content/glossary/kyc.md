+++
title = "KYC (Know Your Customer)"
weight = 60
[extra]
category = "intelligence"
description = "Regulatory compliance process requiring businesses to verify the identity and assess the risk profile of their customers before and during business relationships."
abbreviation = "KYC"
related_terms = ["due-diligence", "aml", "beneficial-ownership", "sanctions-screening", "entity-resolution", "risk-score"]
+++

## Definition

Know Your Customer (KYC) is the regulatory compliance process by which businesses -- particularly financial institutions, but increasingly organizations across all regulated sectors -- verify the identity of their customers, assess their risk profiles, and monitor their activities for suspicious behavior. KYC encompasses three core components: Customer Identification (collecting and verifying identity documents and data), Customer Due Diligence (CDD, assessing the customer's risk level based on their profile, business activities, and geographic exposure), and ongoing monitoring (continuous surveillance for changes in risk profile or transaction patterns).

Enhanced Due Diligence (EDD) applies additional scrutiny to higher-risk customers, including Politically Exposed Persons (PEPs), customers from high-risk jurisdictions, and complex corporate structures with opaque beneficial ownership. KYC obligations are mandated by the EU Anti-Money Laundering Directives (AMLD), the US Bank Secrecy Act, and equivalent legislation worldwide. Non-compliance carries severe penalties including fines, license revocation, and criminal prosecution.

## Context in Prismatic

The Prismatic DD Platform supports KYC compliance through automated entity verification workflows. When a person or company entity is created in a [due diligence](@/glossary/due-diligence.md) case, the platform triggers parallel identity verification across relevant registries and databases: Czech business registries (ARES, Justice.cz) for company verification, identity databases for natural person verification, and [sanctions screening](@/glossary/sanctions-screening.md) against OFAC SDN, EU Consolidated Sanctions, and UN Security Council lists.

The [entity resolution](@/glossary/entity-resolution.md) engine consolidates identity data from multiple sources, while the [triple-check](@/glossary/triple-check.md) validation engine ensures that identity claims are corroborated by at least three independent sources before being marked as verified. The risk assessment framework produces compliance-ready output mappable to NIS2 and ZKB regulatory requirements.

## See Also

- [Due Diligence](@/glossary/due-diligence.md) - Broader investigation framework encompassing KYC
- [AML](@/glossary/aml.md) - Anti-Money Laundering regulations driving KYC requirements
- [Beneficial Ownership](@/glossary/beneficial-ownership.md) - UBO identification in KYC processes
- [Sanctions Screening](@/glossary/sanctions-screening.md) - Regulatory list checking
- [Entity Resolution](@/glossary/entity-resolution.md) - Identity consolidation across sources
- [Risk Score](@/glossary/risk-score.md) - Quantified customer risk assessment

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)