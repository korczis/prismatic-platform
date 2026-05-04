+++
title = "Prismatic Platform Hub"
description = "Interactive dashboards, tools, and real-time analytics. Access the full Prismatic Platform with live agent registry, OSINT toolbox, due diligence workspace, perimeter security, and analytics."
sort_by = "weight"
template = "hub/list.html"
weight = 10

[extra]
category = "navigation"
tags = ["hub", "platform", "interactive", "dashboard", "real-time", "osint", "agents", "due-diligence"]
date_created = "2026-02-22"
platform_redirect = true
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
date_modified = "2026-05-04"
keywords = ["Prismatic", "Platform", "Hub", "Interactive", "Real-time", "Phoenix LiveView", "OTP", "Agent Registry", "OSINT Toolbox", "Due Diligence", "EASM", "Perimeter Management", "Analytics Dashboard"]
quality_score = 92
see_also = ["agents", "osint", "dd", "technologies", "capabilities", "academy"]
glossary_terms = ["phoenix-liveview", "otp", "elixir", "real-time-systems", "websocket", "supervisor", "genserver", "broadway", "telemetry"]
image = "/images/sections/hub.png"
image_alt = "Prismatic Platform Hub - Interactive dashboards, tools, and real-time analytics"

[taxonomies]
categories = ["platform"]
tags = ["hub", "platform", "interactive", "dashboard", "real-time"]
+++

# Prismatic Platform Hub

The **Prismatic Platform Hub** is the interactive command center for intelligence gathering, due diligence orchestration, attack-surface management, and real-time platform observability. While the documentation site you are reading describes capabilities, methodology, and reference material, the Hub is where those capabilities run live — connected to external data sources, agent supervisors, telemetry pipelines, and Phoenix LiveView dashboards that update in real time over WebSockets.

## What the Hub Is — and Is Not

The Hub is a Phoenix LiveView application supervised by OTP, with Broadway pipelines for ingestion, GenServer-backed agent processes, ETS caches, and Telemetry-driven dashboards. Each Hub section is a separate liveview mount that streams data from the underlying platform: ARES queries hit `live` Czech business registries, OSINT adapters call external APIs, and the agent registry reflects the current supervisor tree state. None of this data is static — refresh a Hub page and you may see different numbers because the platform itself moved.

The static documentation you are on (this Zola-generated site) complements the Hub by providing reference material that does not need to be live: agent specifications, OSINT source descriptions, methodology guides, glossary definitions, and architecture decisions. Both surfaces are intentional — different audiences, different update cadences, different rendering models.

## 🚀 Five Interactive Surfaces

### 🎯 Agent Registry — `/hub/agents`

**[→ Agent Hub](@/hub/agents.md)** · Static docs: **[Agent Documentation](@/agents/_index.md)**

Live access to the platform's complete agent ecosystem — 552 specialized AIAD (AI-Assisted Development) agents organized across 16 operational domains. The Hub view exposes runtime state that the static documentation cannot: which agents are currently `:active`, `:idle`, or `:busy`, how many requests they have processed in the last hour, their recent latency distribution, and which commands they are mapped to. Operators use this surface to deploy agent commands, inspect command queues, and triage stuck workers.

The registry is backed by Phoenix PubSub, so every state change propagates to all connected operators within milliseconds. Agent deployment uses OTP supervision — when an agent crashes, the supervisor restarts it according to its restart strategy (`:permanent`, `:temporary`, or `:transient`), and the Hub UI reflects the restart count.

### 🔍 OSINT Toolbox — `/hub/osint/toolbox`

**[→ OSINT Hub](@/hub/osint.md)** · Static docs: **[OSINT Reference](@/osint/_index.md)**

123+ self-registering OSINT adapters organized by jurisdiction (Czech, EU, UK, US, global) and data category (business registries, threat intelligence, sanctions lists, breach databases, infrastructure scanners). Each adapter is a module implementing a common `Prismatic.OSINT.Adapter` behaviour, with rate-limit awareness, circuit-breaker protection, and Telemetry instrumentation.

Operators query a single source or fan out across multiple — for example, identifying a Czech subject by combining ARES (business registry), Justice (court records), ISIR (insolvency), and Sanctions (EU/OFAC) lookups in one investigation. Results are correlated by entity identifiers and exported as JSON, CSV, or evidence-chained PDF reports for due-diligence dossiers.

### 📊 Analytics Dashboard — `/dashboard`

**[→ Analytics Hub](@/hub/analytics.md)** · Static docs: **[Technology Stack](@/technologies/_index.md)**

Real-time business intelligence and operational telemetry. Chart.js renders rolling-window metrics (operations per second, p50/p95/p99 latency, error rates, queue depth) updated via LiveView pushes. The dashboard surfaces both platform-internal metrics (BEAM scheduler utilization, ETS table sizes, process counts, mailbox depth) and business-level metrics (investigations opened, OSINT queries dispatched, agent hours consumed).

Threshold alerts trigger via the OrchestrationHealth pattern tracker; when error rate exceeds `:high_error_rate` (10+ errors in 5 minutes), the dashboard highlights the affected subsystem and suggests stabilization actions.

### ⚖️ Due Diligence Workspace — `/hub/dd`

**[→ DD Hub](#platform-access)** · Static docs: **[DD Methodology](@/dd/_index.md)**

The investigation workspace for pre-LOI Czech M&A and broader due-diligence work. Each case is a supervised process tree with its own evidence ledger, entity graph, OSINT query history, and report template. Investigators add subjects, run multi-source OSINT sweeps, link findings to evidence files, and generate compliant reports — all within a single workspace persisted to PostgreSQL with audit-trail rows for every operation.

### 🛡️ Perimeter Management (EASM) — `/perimeter`

**[→ EASM Hub](#platform-access)** · Static docs: **[Capabilities](@/capabilities/_index.md)**

External Attack Surface Management for Czech critical-infrastructure operators (CER/NIS2 scope) and commercial customers. Continuous discovery of internet-facing assets via Censys/Shodan/SSLMate Cert Spotter, security ratings on an A–F scale, vulnerability triage, and NIS2/ZKB compliance dashboards aligned with the Czech ZKB legal framework.

## 📚 Static Documentation (This Site)

For reference material and documentation that does not need to be live, explore these sections on this site:

- **[Agents Documentation](@/agents/_index.md)** — 552 agent specifications, command coverage, domain classification
- **[OSINT Reference](@/osint/_index.md)** — methodology and source catalog (123+ adapters)
- **[DD Methodology](@/dd/_index.md)** — pre-LOI Czech due-diligence process documentation
- **[Technology Stack](@/technologies/_index.md)** — Elixir/OTP/Phoenix architecture details
- **[Glossary](@/glossary/_index.md)** — 1,292+ technical terms with cross-reference network
- **[Academy](@/academy/_index.md)** — interactive learning paths and onboarding
- **[Kompendium](@/kompendium/_index.md)** — operational doctrine and methodology

## 🔄 Architecture Overview

| Surface | Interactive Hub | Static Documentation |
|---------|-----------------|----------------------|
| **Data freshness** | Live (WebSocket-pushed) | Build-time (Zola regeneration) |
| **Stack** | Phoenix LiveView + OTP + Broadway | Zola SSG + Tailwind CSS + Alpine.js |
| **URL pattern** | `/hub/*`, `/dashboard`, `/perimeter` | Promo site root paths |
| **Update cadence** | Continuous | Per commit |
| **Audience** | Operators, investigators, oncall | Engineers, analysts, partners |
| **Auth model** | Authenticated session | Public (no auth) |

## 🚀 Platform Access {#platform-access}

The interactive Hub runs as part of the Prismatic Platform deployment. Access depends on your environment configuration:

- **Agent Registry**: `{platform}/hub/agents`
- **OSINT Toolbox**: `{platform}/hub/osint/toolbox`
- **Analytics Dashboard**: `{platform}/dashboard`
- **DD Workspace**: `{platform}/hub/dd`
- **EASM (Perimeter)**: `{platform}/perimeter`

Configuration of the platform endpoint, authentication, and per-user authorization (agent levels L1–L5, OSINT category access, DD case ACLs) is handled by your deployment's configuration. See **[FAQ](@/faq/_index.md)** for setup questions or contact **[support](mailto:korczis@gmail.com)**.

---

**See also**: **[Agent Hub](@/hub/agents.md)** · **[OSINT Hub](@/hub/osint.md)** · **[Analytics Hub](@/hub/analytics.md)** · **[Glossary](@/glossary/_index.md)**
