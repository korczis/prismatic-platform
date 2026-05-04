+++
title = "OSINT Hub"
description = "Interactive OSINT toolbox — 123+ self-registering adapters across Czech, EU, UK, US, and global jurisdictions with live data sources, multi-source correlation, and evidence-chained export."
weight = 10
redirect_url = "/hub/osint/toolbox"

[extra]
category = "platform-redirect"
tags = ["osint", "intelligence", "toolbox", "live-data", "ares", "shodan", "virustotal", "censys", "investigation"]
platform_path = "/hub/osint/toolbox"
static_equivalent = "/osint/"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
date_created = "2026-02-23"
date_modified = "2026-05-04"
keywords = ["OSINT", "Hub", "Interactive", "Czech", "ARES", "Justice", "ISIR", "Shodan", "VirusTotal", "Censys", "rate-limiting", "circuit-breaker", "evidence-chain", "Prismatic Platform"]
quality_score = 92
see_also = ["osint/_index", "dd/_index", "agents/_index", "perimeter"]
glossary_terms = ["osint", "open-source-intelligence", "data-source", "api", "rate-limiting", "circuit-breaker", "ares", "evidence-chain", "adapter"]
image = "/images/sections/hub.png"
image_alt = "OSINT Hub - Interactive toolbox with 123+ live OSINT adapters"

[taxonomies]
categories = ["platform"]
tags = ["osint", "intelligence", "toolbox", "interactive"]
+++

# OSINT Hub — Interactive Intelligence Toolbox

The **OSINT Hub** is the live workspace for open-source intelligence collection across 123+ self-registering adapters. The Hub combines source selection, query dispatch, result correlation, and evidence-chain export into a single LiveView surface that operators use during real investigations — Czech pre-LOI M&A due diligence, NIS2/ZKB perimeter monitoring, fraud investigation, and threat intelligence work.

## What "Live OSINT" Means Here

Each OSINT source on this platform is implemented as an **adapter module** — a piece of Elixir code that conforms to the `Prismatic.OSINT.Adapter` behaviour. Every adapter handles its own:

- **Authentication** (API keys, OAuth tokens, certificate-based auth, IP allowlisting)
- **Rate-limit awareness** (per-source limits, cool-off windows, fair-share queuing)
- **Circuit-breaker protection** (fast-fail when a source is degraded, exponential back-off on recovery)
- **Schema normalization** (mapping each source's bespoke response shape into the platform's canonical entity model)
- **Telemetry instrumentation** (`:telemetry.span/3` around every external call, feeding the Analytics Dashboard)

Adapters self-register via Elixir's compile-time module discovery — drop a new adapter file into the OSINT app, recompile, and the Hub picks it up automatically. The platform currently registers 123+ adapters with no manual configuration.

## 🚀 Interactive Toolbox

**[→ Access Live OSINT Hub](#platform-access)**

- **123+ live adapters** — Czech registries, global threat intel, breach databases, sanctions lists, infrastructure scanners
- **Multi-source correlation** — fan out a single subject identifier across multiple adapters, correlate results by entity ID
- **Real-time queries** — execute searches against live external APIs with rate-limit and circuit-breaker safety
- **Intelligence synthesis** — automated cross-referencing across sources, conflict resolution heuristics
- **Evidence-chain export** — every query is hashed, timestamped, and persisted; exports include the full chain for audit
- **Investigation workspace integration** — pipe results directly into a DD case file or perimeter report

## 🎯 Adapter Categories

The Hub UI groups adapters by jurisdiction and capability. Filtering is instantaneous — type a partial source name, jurisdiction code, or capability tag, and the list narrows live.

### Czech Legal & Business Sources

Czech jurisdiction is a first-class concern for this platform — pre-LOI M&A work in the Czech Republic requires evidence-grade access to government registries and court records.

- **ARES** — Czech business registry (Administrativní rejstřík ekonomických subjektů). Live API for company filings, beneficial ownership, registered seat, business activity codes.
- **Justice** — court records and proceedings. Civil and commercial case lookups, judgment text, parties, venues.
- **ISIR** — insolvency registry. Active insolvency proceedings, debt schedules, trustee assignments.
- **Commercial Register** — full company filings with historical changes (statutární orgán, jednatelé, předmět činnosti).
- **CNB** — Czech National Bank registers. Licensed financial entities, payment service providers, electronic money institutions.
- **DPH (VAT)** — VAT registration validation, reliability flag, tax compliance status.
- **CTU** — telecommunications regulator data. Operator registrations, frequency assignments.
- **Trade License Registry** — authorized trades per ICO with start/end dates.

### Global Intelligence

- **Shodan** — internet-connected device discovery, banner intelligence, vulnerability surface
- **VirusTotal** — file/URL/IP reputation, multi-engine malware detection
- **Censys** — internet asset discovery, certificate transparency, infrastructure mapping
- **AbuseIPDB** — IP reputation aggregation
- **Have I Been Pwned** — email breach correlation
- **Hunter.io** — email discovery and verification by domain
- **MISP** — threat intelligence sharing platform integration
- **Pipl** — people search aggregation
- **Wayback Machine** — historical web content via Internet Archive
- **ZoomEye** — internet asset discovery (Chinese-jurisdiction alternative to Censys)
- **SSLMate Cert Spotter** — certificate transparency monitoring

### Sanctions & Compliance

- **OFAC** — US Office of Foreign Assets Control SDN list
- **EU Sanctions** — consolidated EU sanctions list
- **UN Sanctions** — UN Security Council consolidated list

### EU/US/UK Specific

- **EBR** — European Business Register
- **SEC EDGAR** — US Securities and Exchange Commission filings
- **Companies House** — UK companies registry

## 🔄 Hub vs Static Documentation

| Hub | Static Documentation |
|-----|---------------------|
| **Live API queries** | **Source descriptions** (purpose, jurisdiction, capabilities) |
| **Real-time results** | **Methodology guides** (when to use which source) |
| **Multi-source correlation** | **Reference materials** (rate limits, auth requirements) |
| **Evidence-chain export** | **Adapter implementation patterns** |
| **Rate-limit & circuit-breaker UI** | **Source catalog (105 articles)** |

Use the Hub when running an active investigation. Use the **[static OSINT documentation](@/osint/_index.md)** when planning a sweep, training new investigators, or evaluating which sources to integrate next.

## Workflow: Cross-Source Subject Identification

A typical Czech M&A subject-identification sweep:

1. Open the OSINT Hub: `{platform}/hub/osint/toolbox`
2. Enter the subject's IČO (Czech business identifier) in the universal-query field
3. Select the adapter set: `czech-baseline` (ARES + Justice + ISIR + Commercial Register + Trade License + DPH)
4. Dispatch the query — the Hub fans out to all 6 adapters in parallel, respecting per-source rate limits
5. Watch results stream in as adapters return; the entity-correlation engine merges fields by IČO
6. Review the unified entity card: registered seat, statutory bodies, beneficial owners, active insolvency, court cases, VAT status
7. Click **Add to investigation** to persist into a DD case file with full evidence chain
8. Export the report (JSON / CSV / evidence-chained PDF) for the dossier

## 🚀 Platform Access {#platform-access}

The interactive OSINT Toolbox runs at `/hub/osint/toolbox` on your configured deployment. See **[Hub overview](@/hub/_index.md)** for environment setup.

Need static reference instead? Visit **[OSINT Reference](@/osint/_index.md)** for source catalog, methodology, and adapter implementation guides. For investigation workflow, see **[Due Diligence](@/dd/_index.md)**.

---

**See also**: **[Hub Overview](@/hub/_index.md)** · **[OSINT Reference](@/osint/_index.md)** · **[Due Diligence](@/dd/_index.md)** · **[Platform Access](#platform-access)**
