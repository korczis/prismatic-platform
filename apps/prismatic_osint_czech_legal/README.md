# Prismatic OSINT Czech Legal — České právní zpravodajství

## Manažerské shrnutí

`prismatic_osint_czech_legal` je production-ready doménová agregační vrstva sjednocující 4 klíčové české právní OSINT zdroje do uceleného profilu firmy nebo osoby s kvantitativním hodnocením rizika. Pokrývá **ISIR** (Insolvenční rejstřík — bankroty, restrukturalizace, oddlužení, věřitelské nároky), **Obchodní rejstřík** (justice.cz — registrace firem, statutární orgány, základní kapitál, právní stav), **InfoSoud** (civilní, trestní a správní soudní řízení s informacemi o stranách) a **Exekuce.cz** (aktivní exekuční řízení, dlužníci, vymáhané částky, příslušný exekutorský úřad).

**Pro koho je to určeno:** firmy provádějící due diligence českých protistran, advokátní kanceláře a compliance, banky a leasing pro screening klientů, provozovatelé kritické infrastruktury podle CER/NIS2, investigativní novináři mapující majetkovou kriminalitu, M&A týmy a korporátní bezpečnost.

**Klíčové funkce:** unified search napříč všemi zdroji, korelace přes IČO (firmy) a fuzzy normalizované jméno (osoby), entity resolution s deduplikací, kvantitativní rizikový skór 0.0–1.0 (Minimal → Critical) podle aktivní insolvence (+0.4), historických insolvencí (+0.2), počtu soudních sporů (+0.1/spor, max 0.2), aktivních exekucí (+0.3), past executions (+0.1), nečinného stavu (+0.2). Komplexní profil obsahuje základní informace, právní řízení, hodnocení rizika a chronologickou časovou osu událostí.

**Provozní model:** ETS cache s TTL 6h (~85% hit rate po náhřevu), circuit breakery (3–5 selhání → 60s timeout) pro každý zdroj, telemetry události, graceful degradation, podpora 100+ souběžných dotazů. Production-Ready — Phase 2B kompletní.

**Doktrína:** NO MERCY, NO DOUBTS — kompletní ověření zdrojů, nulová tolerance pro neúplné profily, výhradně evidence-based skórování.

---

## Abstract

Domain aggregation layer for Czech legal intelligence, correlating data from 4 production Czech legal OSINT sources.



[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![OSINT](https://img.shields.io/badge/OSINT-Czech%20Legal-green.svg)]()
[![Sources](https://img.shields.io/badge/sources-4-blue.svg)]()

**High-level domain aggregation layer for Czech legal intelligence.**

## 📑 Navigation

- **[← Apps Overview](../README.md)** - All applications
- **[← Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

## Overview

`prismatic_osint_czech_legal` unifies and correlates data from 4 production Czech legal OSINT sources into comprehensive company and person profiles with risk assessment.

**Status**: Production-Ready (Phase 2B complete)

## Key Features

- **Unified Search** - Query all Czech legal sources simultaneously
- **Cross-Source Correlation** - Link entities across ISIR, OR, Court Cases, Executors
- **Entity Resolution** - Deduplicate and merge related records
- **Risk Assessment** - Calculate legal risk scores (0.0-1.0)
- **Timeline Construction** - Chronological event tracking

## Data Sources

| Source | Description | Coverage |
|--------|-------------|----------|
| **ISIR** | Insolvency Register | Bankruptcy, restructuring, debt relief |
| **Commercial Register (OR)** | Business Registry | Company registration, representatives |
| **Court Cases (InfoSoud)** | Court System | Civil, criminal, administrative cases |
| **Executors (Exekuce.cz)** | Enforcement Proceedings | Active executions, debtors |

## Quick Start

### Installation

```elixir
# In mix.exs
{:prismatic_osint_czech_legal, in_umbrella: true}
```elixir

### Basic Usage

```elixir
alias PrismaticOsintCzechLegal.Domain

# Get comprehensive company profile
{:ok, profile} = Domain.get_company_profile("12345678")

# Check risk level
case profile.risk_assessment.level do
  :unassessed -> "Not assessed: #{inspect(profile.sources_not_checked)} not read"
  :minimal -> "Company is low risk"
  :low -> "Minor concerns"
  :medium -> "Moderate risk - review required"
  :high -> "High risk - detailed investigation needed"
  :critical -> "Critical risk - avoid business"
end

# Search person across all sources; a source that did not answer is named, never dropped
{:ok, %{matches: matches, sources_not_checked: unread}} = Domain.search_person("Jan Novák")
```text

## Architecture

```elixir
prismatic_osint_czech_legal/
├── domain.ex           # Main API - unified access
├── correlation.ex      # Cross-source correlation
├── entity_resolver.ex  # Entity deduplication
├── risk_assessment.ex  # Legal risk scoring
└── profile_builder.ex  # Profile construction
```text

## Risk Assessment

| Risk Level | Score | Factors |
|------------|-------|---------|
| **Minimal** | 0.0-0.1 | No issues found |
| **Low** | 0.1-0.3 | Minor concerns |
| **Medium** | 0.3-0.5 | Active legal proceedings |
| **High** | 0.5-0.7 | Insolvency/executions |
| **Critical** | 0.7-1.0 | Multiple critical issues |
| **Unassessed** | `nil` | A source was not read; `score_floor`/`level_floor` hold what the read sources reach |

## Configuration

```elixir
config :prismatic_osint_czech_legal,
  cache_ttl: :timer.hours(6),
  circuit_breaker_threshold: 5,
  circuit_breaker_timeout: 60_000
```text


---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Testing

```bash
cd apps/prismatic_osint_czech_legal
mix test
mix test --cover
```

## AIAD Integration

### Related Agents

| Agent | Purpose | Authority |
|-------|---------|-----------|
| **osint-intelligence-operative** | OSINT investigation | Domain Expertise |
| **due-diligence-intelligence-commander** | Due diligence | Domain Expertise |
| **fofr-commando** | Czech registry operations | Domain Expertise |

### Related Commands

| Command | Purpose |
|---------|---------|
| `/investigate` | Comprehensive investigation |
| `/cer-screen` | CER employee screening |
| `/cer-vet` | CER supplier vetting |

### Doctrine Compliance

This module operates under **NO MERCY, NO DOUBTS** doctrine:
- Complete source verification before reporting
- Zero tolerance for incomplete profiles
- Evidence-based risk scoring only

---

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture & patterns
- **[OSINT Sources](../prismatic_osint_sources/README.md)** - 120 production adapters
- **[Business Financial](../prismatic_osint_business_financial/README.md)** - Global business data
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents

---

*Part of [Prismatic Platform](../../README.md) - Czech Legal Intelligence Domain*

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

## Supplementary Trees

- [`bench/`](./bench/README.md)

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_osint_core`](../prismatic_osint_core/README.md)
- [`prismatic_osint_sources`](../prismatic_osint_sources/README.md)

### Used By

Apps that depend on this one:

- [`prismatic_cer`](../prismatic_cer/README.md)
- [`prismatic_detection_engine`](../prismatic_detection_engine/README.md)

### Sibling Apps — OSINT Ecosystem

- [`prismatic_osint_core`](../prismatic_osint_core/README.md)
- [`prismatic_cer`](../prismatic_cer/README.md)
- [`prismatic_czech_autocrawler`](../prismatic_czech_autocrawler/README.md)
- [`prismatic_czech_courts`](../prismatic_czech_courts/README.md)
- [`prismatic_osint_business_financial`](../prismatic_osint_business_financial/README.md)
- `prismatic_osint_czech_legal` _(this app)_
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

- `PrismaticOsintCzechLegal`
- `PrismaticOsintCzechLegal.Application`
- `PrismaticOsintCzechLegal.AresClient`
- `PrismaticOsintCzechLegal.Correlation`
- `PrismaticOsintCzechLegal.Domain`
- `PrismaticOsintCzechLegal.EntityResolver`
- `PrismaticOsintCzechLegal.ProfileBuilder`
- `PrismaticOsintCzechLegal.RiskAssessment`
<!-- /RDME:MODULE-INDEX -->
