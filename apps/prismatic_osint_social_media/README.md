# Prismatic OSINT Social Media — Zpravodajství ze sociálních sítí (SOCMINT)

## Manažerské shrnutí

`prismatic_osint_social_media` je doménová agregační vrstva pro sociálně-mediální zpravodajství (SOCMINT — Social Media Intelligence) sjednocující data z 8 platforem do uceleného profilu osoby, analýzy sociálních sítí a hodnocení sentimentu. Pokrývá **Twitter/X** (oficiální API v2, 500K tweets/měsíc, confidence 0.95), **Reddit** (OAuth, 60 req/min, 0.95), **GitHub** (REST/GraphQL, 5000 req/h, 0.95) — primární zdroje s oficiálními API, dále **Telegram** (Bot API pro veřejné kanály, 0.80), **Facebook** (Graph API, omezená data, 0.85), **LinkedIn** (limited/scraping, vyžaduje obchodní dohodu, 0.70), **Instagram** (neoficiální, vysoké riziko banu, 0.70) a **TikTok** (pouze scraping, 0.65).

**Pro koho je to určeno:** orgány činné v trestním řízení a korporátní bezpečnost provádějící autorizovaná vyšetřování, threat intelligence týmy, výzkum veřejného zájmu s etickou recenzí, fraud teams, HR background check (s explicitním souhlasem), reputační management a brand monitoring.

**Klíčové funkce:** cross-platform background check osoby přes korelaci profilů, social graph analysis (centralita, komunity, šíření informací), sentiment analýza (positive/negative/neutral, detekce emocí, extrakce témat), influence skóring, agregace časové osy aktivity. Korelační síla: stejný email/telefon (0.95+), stejný username napříč platformami (0.80–0.90), facial recognition match (0.85–0.95), jméno + lokace + zaměstnavatel (0.70–0.80), pouze jméno (0.30–0.50 — vysoká falešná pozitivita). Risk assessment bere v potaz hate speech/extremismus (+0.8), šíření dezinformací (+0.5), obtěžování (+0.6), vydávání se za jiného (+0.7), bot-like chování (+0.4).

**Kritická bezpečnostní upozornění:** GDPR a CCPA aplikovatelné, mnohé platformy zakazují automatizovaný přístup ve svých TOS, agresivní scraping vede k trvalým banům, zneužití může představovat porušení trestního zákona o počítačových podvodech. **Vyžaduje právní review před nasazením.** Doporučené použití: autorizovaná vyšetřování, výzkum veřejného zájmu s etickou recenzí, threat intelligence v kybernetické bezpečnosti.

**Provozní model:** ETS cache (profily 1h, posty 6h, connections 12h, search 30min, ~80% hit rate), striktní circuit breakery (2 selhání → 15min timeout, exponential backoff, max 3 retries — sociální platformy banují agresivně), per-platform rate limiting, rotace user-agentů, respektování robots.txt. Stav: **Pattern Propagation Complete — Requires Legal Review**.

**Doktrína:** NO MERCY, NO DOUBTS — kompletní ověření právní compliance, evidence-based korelace, nulová tolerance pro porušení soukromí.

---

## Abstract

Domain aggregation layer for social media intelligence (SOCMINT), unifying data from 8 social media OSINT sources.



[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![OSINT](https://img.shields.io/badge/OSINT-Social%20Media-purple.svg)]()
[![Platforms](https://img.shields.io/badge/platforms-8-blue.svg)]()

**Domain aggregation layer for social media intelligence (SOCMINT).**

## 📑 Navigation

- **[← Apps Overview](../README.md)** - All applications
- **[← Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

## Overview

`prismatic_osint_social_media` unifies data from 8 social media OSINT sources into comprehensive person profiles, network analysis, and sentiment assessment. It provides cross-platform correlation and influence scoring.

**Status**: Pattern Propagation Complete - Requires Legal Review

## Key Features

- **Person Background Check** - Cross-platform profile correlation
- **Network Analysis** - Social graph centrality and communities
- **Sentiment Analysis** - Post sentiment and topic tracking
- **Influence Scoring** - Calculate social influence metrics
- **Timeline Building** - Aggregate activity across platforms

## Supported Platforms

| Platform | API Type | Rate Limit | Confidence |
|----------|----------|------------|------------|
| **Twitter/X** | Official API v2 | 500K/month | 0.95 |
| **Reddit** | OAuth API | 60/minute | 0.95 |
| **GitHub** | REST/GraphQL | 5000/hour | 0.95 |
| **Telegram** | Bot API | 30/second | 0.80 |
| **Facebook** | Graph API | 200/hour | 0.85 |
| **LinkedIn** | Limited/Scraping | Conservative | 0.70 |
| **Instagram** | Unofficial | Very conservative | 0.70 |
| **TikTok** | Scraping only | Very conservative | 0.65 |

## Quick Start

### Installation

```elixir
# In mix.exs
{:prismatic_osint_social_media, in_umbrella: true}
```elixir

### Basic Usage

```elixir
alias PrismaticOsintSocialMedia.Domain

# Search person across all platforms
{:ok, profiles} = Domain.search_person(%{
  name: "John Doe",
  location: "San Francisco, CA"
})

# Correlate accounts
{:ok, correlated} = Domain.correlate_profiles(profiles)

# Get network analysis
{:ok, network} = Domain.get_network(
  platform: :twitter,
  user_id: "12345",
  depth: 2
)

# Analyze sentiment for hashtag
{:ok, sentiment} = Domain.track_hashtag_sentiment(
  hashtag: "AI",
  platforms: [:twitter, :reddit],
  time_range: {~D[2025-01-01], ~D[2025-01-21]}
)
```text

## Architecture

```elixir
prismatic_osint_social_media/
├── domain.ex            # Main API - unified access
├── correlation.ex       # Cross-platform person matching
├── entity_resolver.ex   # Person deduplication
├── network_analyzer.ex  # Social network analysis
├── sentiment_analyzer.ex # Post sentiment analysis
├── influence_scorer.ex  # Social influence calculation
└── timeline_builder.ex  # Activity timeline aggregation
```text

## Correlation Strength

| Match Type | Confidence |
|------------|------------|
| Same email/phone | 0.95+ |
| Same username across platforms | 0.80-0.90 |
| Facial recognition match | 0.85-0.95 |
| Name + location + employer | 0.70-0.80 |
| Name only | 0.30-0.50 |

## Security & Compliance

⚠️ **Critical Warnings**:
- GDPR, CCPA apply to social media data collection
- Many platforms prohibit automated access
- Aggressive scraping can result in permanent bans
- Improper use may violate computer fraud laws

✅ **Recommended Usage**:
- Authorized investigations (law enforcement, corporate security)
- Public interest research (with ethical review)
- Threat intelligence (cybersecurity)


---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Testing

```bash
cd apps/prismatic_osint_social_media
mix test
mix test --cover
```

## AIAD Integration

### Related Agents

| Agent | Purpose | Authority |
|-------|---------|-----------|
| **osint-intelligence-operative** | OSINT investigation | Domain Expertise |
| **network-intelligence-commander** | Network analysis | Domain Expertise |
| **asset-intelligence-commander** | Asset intelligence | Domain Expertise |

### Related Commands

| Command | Purpose |
|---------|---------|
| `/investigate` | Comprehensive investigation |
| `/email-osint` | Email-based OSINT |
| `/person-investigate` | Person investigation |

### Doctrine Compliance

This module operates under **NO MERCY, NO DOUBTS** doctrine:
- Complete legal compliance verification required
- Evidence-based correlation only
- Zero tolerance for privacy violations

---

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture & patterns
- **[Czech Legal Domain](../prismatic_osint_czech_legal/README.md)** - Czech legal sources
- **[Business Financial](../prismatic_osint_business_financial/README.md)** - Global business data
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents

---

*Part of [Prismatic Platform](../../README.md) - Social Media Intelligence Domain*

**LEGAL DISCLAIMER**: This domain requires careful implementation with legal review. Social media scraping may violate Terms of Service. Use only with proper authorization and within legal bounds.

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

- [`prismatic_detection_engine`](../prismatic_detection_engine/README.md)

### Sibling Apps — OSINT Ecosystem

- [`prismatic_osint_core`](../prismatic_osint_core/README.md)
- [`prismatic_cer`](../prismatic_cer/README.md)
- [`prismatic_czech_autocrawler`](../prismatic_czech_autocrawler/README.md)
- [`prismatic_czech_courts`](../prismatic_czech_courts/README.md)
- [`prismatic_osint_business_financial`](../prismatic_osint_business_financial/README.md)
- [`prismatic_osint_czech_legal`](../prismatic_osint_czech_legal/README.md)
- [`prismatic_osint_eu_institutions`](../prismatic_osint_eu_institutions/README.md)
- [`prismatic_osint_network`](../prismatic_osint_network/README.md)
- `prismatic_osint_social_media` _(this app)_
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

- `PrismaticOsintSocialMedia`
- `PrismaticOsintSocialMedia.Application`
<!-- /RDME:MODULE-INDEX -->
