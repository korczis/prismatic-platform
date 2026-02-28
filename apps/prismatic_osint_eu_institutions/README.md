# Prismatic OSINT EU Institutions
## Abstract

[PROMPT: Describe this application.]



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
