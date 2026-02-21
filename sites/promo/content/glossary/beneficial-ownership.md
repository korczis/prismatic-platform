+++
title = "Beneficial Ownership"
weight = 15
[extra]
category = "intelligence"
description = "The identification of natural persons who ultimately own or control a legal entity, either directly through shareholding or indirectly through chains of corporate ownership, nominee arrangements, or other means of control."
abbreviation = "UBO"
related_terms = ["due-diligence", "kyc", "aml", "entity-resolution", "sanctions-screening", "knowledge-graph", "risk-score"]
+++

## Definition

Beneficial ownership refers to the identification of the natural person or persons who ultimately own or control a legal entity, either directly (through shareholding exceeding a defined threshold, typically 25%) or indirectly (through chains of corporate ownership, nominee arrangements, trusts, bearer shares, or other legal mechanisms that obscure the true controller). The concept is central to anti-money laundering regulation, corporate transparency, and due diligence investigations, because the legal owner of record may differ substantially from the person who actually controls or benefits from the entity's operations and assets.

Determining beneficial ownership requires traversing ownership chains that may span multiple jurisdictions, corporate forms, and legal systems. A company may be owned by a holding company, which is owned by a trust, which is settled by a foundation in a third jurisdiction. Each layer adds complexity and potential opacity. Modern AML directives (EU AMLD 4/5/6) require member states to maintain beneficial ownership registers and mandate that regulated entities identify UBOs as part of their customer due diligence obligations.

The challenge of beneficial ownership identification is compounded by several factors: layered corporate structures designed to obscure control, nominee directors and shareholders who act on behalf of undisclosed principals, jurisdictional fragmentation where different countries maintain different standards of corporate transparency, and temporal dynamics where ownership changes may not be immediately reflected across all registries.

## Context in Prismatic

The Prismatic DD Platform's graph analysis engine in KuzuDB is specifically designed for beneficial ownership traversal. When a company entity is created in a [due diligence](@/glossary/due-diligence.md) case, the platform automatically traverses ownership chains through the Czech Commercial Register (Justice.cz), ARES, and international corporate databases to identify ultimate beneficial owners.

The ownership chain traversal algorithm follows shareholding links upward through holding company hierarchies, identifying natural persons at the terminus of each chain. Shared director networks, address clustering, and cross-jurisdictional entity resolution help identify cases where nominee structures or circular ownership patterns may obscure the true beneficial owner. Findings are validated through the [triple-check](@/glossary/triple-check.md) methodology and scored using [NABLA Infinity](@/glossary/nabla-infinity.md) confidence thresholds.

The risk assessment framework assigns elevated risk scores to entities with opaque beneficial ownership structures, nominee patterns, or connections to Politically Exposed Persons (PEPs), directly supporting [KYC](@/glossary/kyc.md) and [AML](@/glossary/aml.md) compliance workflows.

## See Also

- [Due Diligence](@/glossary/due-diligence.md) - Investigation framework for UBO identification
- [KYC](@/glossary/kyc.md) - Regulatory requirement driving UBO identification
- [AML](@/glossary/aml.md) - Anti-money laundering framework mandating UBO transparency
- [Entity Resolution](@/glossary/entity-resolution.md) - Cross-source identity consolidation for ownership chains
- [Sanctions Screening](@/glossary/sanctions-screening.md) - Checking identified UBOs against sanctions lists
- [Knowledge Graph](@/glossary/knowledge-graph.md) - Graph structure storing ownership relationships
- [Risk Score](@/glossary/risk-score.md) - Elevated risk for opaque ownership structures

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)