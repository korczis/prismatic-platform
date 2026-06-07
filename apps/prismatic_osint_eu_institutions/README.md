# Prismatic OSINT EU Institutions — Zpravodajství institucí Evropské unie

## Manažerské shrnutí

`prismatic_osint_eu_institutions` je doménová agregační vrstva poskytující sjednocený přístup k institucionálním datům Evropské unie z 13 zdrojů. Pokrývá **Evropskou komisi** (politické návrhy, směrnice, nařízení), **Evropský parlament** (legislativní aktivita, hlasování poslanců EP), **Radu EU** (rozhodnutí, zápisy z jednání), **Soudní dvůr EU** (judikatura), **Účetní dvůr** (auditní zprávy), **ECB** (měnová politika), **Transparency Register** (lobbing), **TED — Tenders Electronic Daily** (veřejné zakázky), **Eurostat** (statistická data), **EEAS** (zahraniční politika), **EU agentury** (EMA, EFSA, EEA), **Evropského ombudsmana** a **EDPS** (ochrana osobních údajů).

**Pro koho je to určeno:** korporátní compliance sledující dopad EU regulace, M&A týmy posuzující regulatorní rizika cílových firem, advokátní kanceláře pro EU právo, lobbisté a public affairs, investigativní novináři mapující legislativní procesy, vědecká pracoviště analyzující veřejné zakázky a politické trendy.

**Klíčové funkce:** sledování legislativy přes celý lifecycle, analýza hlasovacích vzorců poslanců EP a politických koalic, propojování firem s EU tendry přes VAT, vícejazyčné vyhledávání ve všech 24 oficiálních jazycích EU, korelace přes CELEX čísla (`32025R1234`), identifikátory soudních případů (`C-123/25`), referenční čísla Úředního věstníku (`L 2025/123`) a TED notice ID (`2025/S 123-456789`). Risk assessment bere v potaz ECJ kauzy, auditní nálezy, Transparency Register prohřešky, OLAF vyšetřování (anti-fraud), pokuty za ochranu osobních údajů, státní podporu a antitrustová řízení.

**Provozní model:** ETS cache s diferencovaným TTL (1h pro live data jako TED/Eurostat, 6h pro semi-statický obsah, 24h pro neměnné dokumenty jako rozsudky), circuit breakery, rate limiting per-API (Komise 1000 req/h, Parlament 100 req/min, TED 50 req/min, ECJ 500 req/h, Eurostat 200 req/min). 90% cache hit rate, 85–90% redukce volání externích API. Stav: **Pattern Propagation Complete — Ready for Development**.

**Doktrína:** NO MERCY, NO DOUBTS — kompletní ověření zdrojů, vícejazyčná přesnost, nulová tolerance pro neúplné compliance kontroly.

---

## Abstract

Domain aggregation layer for European Union institutional intelligence, unifying data from 13 EU institutional OSINT sources.



[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![OSINT](https://img.shields.io/badge/OSINT-EU%20Institutions-blue.svg)]()
[![Sources](https://img.shields.io/badge/sources-13-blue.svg)]()

**Domain aggregation layer for European Union institutional intelligence.**

## 📑 Navigation

- **[← Apps Overview](../README.md)** - All applications
- **[← Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

## Overview

`prismatic_osint_eu_institutions` provides unified access to EU institutional data from 13 sources. It correlates policy proposals, legislative activity, court decisions, procurement data, and lobbying registries into comprehensive organization and policy profiles.

**Status**: Pattern Propagation Complete - Ready for Development

## Key Features

- **Policy Tracking** - Track legislation through EU institutions
- **Voting Analysis** - MEP voting patterns and political alignment
- **Procurement Matching** - Connect organizations to EU tenders
- **Multilingual Search** - 24 official EU languages supported
- **ECJ Case Law** - Court decisions and legal precedents

## Data Sources

| Source | Description | Data Type |
|--------|-------------|-----------|
| **European Commission** | Policy proposals, directives | Real-time |
| **European Parliament** | MEP voting, legislative activity | Daily |
| **Council of EU** | Decisions, meeting minutes | Weekly |
| **European Court of Justice** | Case law, judgments | Irregular |
| **Court of Auditors** | Financial reports, audits | Monthly |
| **ECB** | Monetary policy, stability | Daily |
| **Transparency Register** | Lobbying activity | Weekly |
| **TED** | Public procurement | Real-time |
| **Eurostat** | Statistical data | Daily |
| **EEAS** | Foreign policy, diplomacy | Daily |
| **EU Agencies** | EMA, EFSA, EEA data | Varies |
| **European Ombudsman** | Complaints, recommendations | Irregular |
| **EDPS** | Data protection decisions | Irregular |

## Quick Start

### Installation

```elixir
# In mix.exs
{:prismatic_osint_eu_institutions, in_umbrella: true}
```elixir

### Basic Usage

```elixir
alias PrismaticOsintEuInstitutions.Domain

# Search for policy proposals
{:ok, proposals} = Domain.search_policies(%{
  topic: "artificial intelligence",
  status: :proposed,
  date_from: ~D[2024-01-01]
})

# Get organization profile with EU activity
{:ok, profile} = Domain.get_organization_profile(vat_number: "EU123456789")

# Check for EU-related risks
case profile.risk_assessment.level do
  :clean -> "No EU regulatory issues"
  :minor -> "Minor administrative issues"
  :moderate -> "Review EU compliance history"
  :significant -> "Regulatory red flags present"
  :critical -> "Serious EU violations on record"
end
```text

## Architecture

```elixir
prismatic_osint_eu_institutions/
├── domain.ex              # Main API - unified access
├── correlation.ex         # Cross-source correlation
├── entity_resolver.ex     # Entity deduplication
├── policy_tracker.ex      # Track policy lifecycle
├── voting_analyzer.ex     # Analyze MEP voting patterns
├── procurement_matcher.ex # Match orgs to tenders
└── multilingual_search.ex # Multi-language queries
```text

## EU Document Identifiers

| Format | Example | Source |
|--------|---------|--------|
| **CELEX** | `32025R1234` | Legal acts |
| **Case Number** | `C-123/25` | ECJ |
| **OJ Reference** | `L 2025/123` | Official Journal |
| **TED Notice** | `2025/S 123-456789` | Procurement |


---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Testing

```bash
cd apps/prismatic_osint_eu_institutions
mix test
mix test --cover
```

## AIAD Integration

### Related Agents

| Agent | Purpose | Authority |
|-------|---------|-----------|
| **osint-intelligence-operative** | OSINT investigation | Domain Expertise |
| **due-diligence-intelligence-commander** | Due diligence | Domain Expertise |
| **asset-intelligence-commander** | Asset intelligence | Domain Expertise |

### Related Commands

| Command | Purpose |
|---------|---------|
| `/investigate` | Comprehensive investigation |
| `/ma-analyze` | M&A due diligence |
| `/presales` | Presales intelligence |

### Doctrine Compliance

This module operates under **NO MERCY, NO DOUBTS** doctrine:
- Complete source verification for all EU data
- Multilingual accuracy requirements
- Zero tolerance for incomplete compliance checks

---

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture & patterns
- **[Czech Legal Domain](../prismatic_osint_czech_legal/README.md)** - Czech legal sources
- **[Business Financial](../prismatic_osint_business_financial/README.md)** - Global business data
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents

---

*Part of [Prismatic Platform](../../README.md) - EU Institutions Intelligence Domain*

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
- [`prismatic_osint_business_financial`](../prismatic_osint_business_financial/README.md)
- [`prismatic_osint_czech_legal`](../prismatic_osint_czech_legal/README.md)
- `prismatic_osint_eu_institutions` _(this app)_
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

- `PrismaticOsintEuInstitutions`
- `PrismaticOsintEuInstitutions.Adapters.EU.Agencies`
- `PrismaticOsintEuInstitutions.Adapters.EU.Commission`
- `PrismaticOsintEuInstitutions.Adapters.EU.CourtOfAuditors`
- `PrismaticOsintEuInstitutions.Adapters.EU.ECB`
- `PrismaticOsintEuInstitutions.Adapters.EU.ECJ`
- `PrismaticOsintEuInstitutions.Adapters.EU.EDPS`
- `PrismaticOsintEuInstitutions.Adapters.EU.EEAS`
- `PrismaticOsintEuInstitutions.Adapters.EU.EurLex`
- `PrismaticOsintEuInstitutions.Adapters.EU.Eurostat`
- `PrismaticOsintEuInstitutions.Adapters.EU.Ombudsman`
- `PrismaticOsintEuInstitutions.Adapters.EU.Parliament`
- `PrismaticOsintEuInstitutions.Adapters.EU.TED`
- `PrismaticOsintEuInstitutions.Adapters.EU.TransparencyRegister`
- `PrismaticOsintEuInstitutions.Application`
- `PrismaticOsintEuInstitutions.Domain`
- `PrismaticOsintEuInstitutions.Domain.ComplianceMonitor`
- `PrismaticOsintEuInstitutions.Domain.MultilingualSearch`
- `PrismaticOsintEuInstitutions.Domain.PolicyTracker`
- `PrismaticOsintEuInstitutions.Domain.ProcurementMatcher`
- `PrismaticOsintEuInstitutions.Domain.RiskAssessor`
- `PrismaticOsintEuInstitutions.Domain.VotingAnalyzer`
<!-- /RDME:MODULE-INDEX -->
