# Prismatic OSINT Business Financial — Globální obchodní a finanční zpravodajství

## Manažerské shrnutí

`prismatic_osint_business_financial` je doménová agregační vrstva pro mezinárodní obchodní a finanční zpravodajství. Sjednocuje data z 8 OSINT zdrojů — **OpenCorporates** (200M+ firem globálně), **Companies House** (UK účetní výkazy a statutární orgány), **SEC EDGAR** (USA — výkazy 10-K, 10-Q, 8-K), **GLEIF** (globální Legal Entity Identifier registr), **OFAC SDN** (americké sankce), **EU consolidated sanctions**, **UN Security Council** sankce a **OpenOwnership** (skutečné konečné vlastnictví, UBO) — do uceleného firemního profilu, vlastnické struktury a hodnocení finančního rizika.

**Pro koho je to určeno:** compliance týmy provádějící AML/KYC kontroly, M&A due diligence specialisté, korporátní bezpečnost, sankční screening operací, investigativní novináři a forenzní účetní mapující skryté vlastnické sítě napříč jurisdikcemi.

**Klíčové funkce:** screening sankčních seznamů s nulovou tolerancí, korelace přes LEI/CIK/UK company number/EU VAT, analýza UBO řetězců do hloubky 3 úrovní, detekce kruhového vlastnictví, hodnocení rizika 0.0–1.0 (Low → Critical) podle PEP statusu, insolvencí, jurisdikčních příznaků a adverse media. Profil zahrnuje statutární orgány, finanční výkazy, historii podání a propojení napříč zdroji.

**Provozní model:** ETS cache s TTL 12–48h (95% cache hit rate, business data se mění pomalu), circuit breakery pro chráněné API, rate limiting (OpenCorporates 100 req/min, Companies House 600 req/5min, SEC EDGAR 10 req/s), graceful degradation při výpadku zdroje. Stav: **Pattern Propagation Complete — Ready for Development**.

**Doktrína:** NO MERCY, NO DOUBTS — kompletní sankční screening, ověřené vlastnické řetězce, evidence-based risk assessment.

---

## Abstract

Domain aggregation layer for business and financial intelligence, unifying data from 8 international OSINT sources.



[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![OSINT](https://img.shields.io/badge/OSINT-Business%20Financial-blue.svg)]()

**Domain aggregation layer for international business and financial intelligence.**

## 📑 Navigation

- **[← Apps Overview](../README.md)** - All applications
- **[← Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

## Overview

`prismatic_osint_business_financial` provides unified access to global business and financial intelligence. It correlates data from 8 business/financial OSINT sources into comprehensive company profiles, ownership networks, and financial risk assessments.

**Status**: Pattern Propagation Complete - Ready for Development

## Key Features

- **Global Company Data** - OpenCorporates, Companies House, SEC EDGAR
- **LEI Registry** - GLEIF Legal Entity Identifier database
- **Sanctions Screening** - OFAC, UN, EU consolidated sanctions lists
- **UBO Analysis** - Ultimate Beneficial Owner registries
- **Ownership Chains** - Corporate network mapping

## Data Sources

| Source | Coverage | Description |
|--------|----------|-------------|
| **OpenCorporates** | 200M+ companies | Global business registry |
| **Companies House** | UK | UK company filings, accounts |
| **SEC EDGAR** | USA | Public company filings |
| **GLEIF** | Global | Legal Entity Identifiers |
| **OFAC SDN** | USA | US sanctions list |
| **EU Sanctions** | EU | European sanctions |
| **UN Sanctions** | Global | UN Security Council |
| **OpenOwnership** | Global | Beneficial ownership |

## Quick Start

### Installation

```elixir
# In mix.exs
{:prismatic_osint_business_financial, in_umbrella: true}
```elixir

### Basic Usage

```elixir
alias PrismaticOsintBusinessFinancial.Domain

# Get comprehensive company profile
{:ok, profile} = Domain.get_company_profile(lei: "529900T8BM49AURSDO55")

# Check sanctions
{:ok, sanctions_result} = Domain.check_sanctions(%{
  name: profile.name,
  jurisdiction: profile.jurisdiction
})

# Analyze ownership chain
{:ok, ownership} = Domain.get_ubo_chain(lei: profile.lei)
```text

## Architecture

```elixir
prismatic_osint_business_financial/
├── domain.ex              # Main API - unified access
├── correlation.ex         # Cross-source correlation
├── entity_resolver.ex     # Entity deduplication
├── ownership_analyzer.ex  # UBO chain analysis
├── sanctions_screener.ex  # Real-time sanctions checking
├── financial_analyzer.ex  # Financial health assessment
└── network_builder.ex     # Corporate network mapping
```text

## Risk Assessment

| Risk Level | Score | Description |
|------------|-------|-------------|
| **Low** | 0.0-0.2 | Clean record |
| **Medium** | 0.2-0.4 | Minor concerns |
| **High** | 0.4-0.6 | Significant issues |
| **Very High** | 0.6-0.8 | Major red flags |
| **Critical** | 0.8-1.0 | Sanctions/fraud risk |


---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Testing

```bash
cd apps/prismatic_osint_business_financial
mix test
mix test --cover
```

## AIAD Integration

### Related Agents

| Agent | Purpose | Authority |
|-------|---------|-----------|
| **asset-intelligence-commander** | Asset and financial intelligence | Domain Expertise |
| **due-diligence-intelligence-commander** | Due diligence operations | Domain Expertise |
| **ma-intelligence-supreme-commander** | M&A intelligence coordination | Supreme Command |

### Related Commands

| Command | Purpose |
|---------|---------|
| `/investigate` | Comprehensive investigation |
| `/ma-analyze` | M&A due diligence analysis |
| `/presales` | Presales intelligence |

### Doctrine Compliance

This module operates under **NO MERCY, NO DOUBTS** doctrine:
- Complete sanctions screening with zero tolerance
- Verified ownership chains before reporting
- Evidence-based risk assessments only

---

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture & patterns
- **[Czech Legal Domain](../prismatic_osint_czech_legal/README.md)** - Czech legal sources
- **[EU Institutions Domain](../prismatic_osint_eu_institutions/README.md)** - EU data sources
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents

---

*Part of [Prismatic Platform](../../README.md) - Business Financial Intelligence Domain*

---
---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_osint_core`](../prismatic_osint_core/README.md)
- [`prismatic_osint_sources`](../prismatic_osint_sources/README.md)

### Used By

Apps that depend on this one:

- [`prismatic_detection_engine`](../prismatic_detection_engine/README.md)

### Sibling Apps — OSINT Ecosystem

- [`prismatic_osint_core`](../prismatic_osint_core/README.md)
- [`prismatic_cer`](../prismatic_cer/README.md)
- [`prismatic_czech_autocrawler`](../prismatic_czech_autocrawler/README.md)
- [`prismatic_czech_courts`](../prismatic_czech_courts/README.md)
- `prismatic_osint_business_financial` _(this app)_
- [`prismatic_osint_czech_legal`](../prismatic_osint_czech_legal/README.md)
- [`prismatic_osint_eu_institutions`](../prismatic_osint_eu_institutions/README.md)
- [`prismatic_osint_network`](../prismatic_osint_network/README.md)
- [`prismatic_osint_social_media`](../prismatic_osint_social_media/README.md)
- [`prismatic_osint_sources`](../prismatic_osint_sources/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticOsintBusinessFinancial`
- `PrismaticOsintBusinessFinancial.AdvancedRiskAssessor`
- `PrismaticOsintBusinessFinancial.Application`
- `PrismaticOsintBusinessFinancial.Domain`
- `PrismaticOsintBusinessFinancial.FinancialAnalyzer`
- `PrismaticOsintBusinessFinancial.NetworkBuilder`
- `PrismaticOsintBusinessFinancial.OwnershipAnalyzer`
- `PrismaticOsintBusinessFinancial.ProfileBuilder`
- `PrismaticOsintBusinessFinancial.RiskAssessor`
- `PrismaticOsintBusinessFinancial.SanctionsScreener`
<!-- /RDME:MODULE-INDEX -->
