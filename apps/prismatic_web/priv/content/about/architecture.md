+++
title = "Architecture Overview"
weight = 3
[extra]
description = "Prismatic Platform architecture at a glance — 19-pillar doctrine, 92 umbrella apps, 552 AIAD agents, OTP supervision, Zola promo + Phoenix LiveView app, Trinity Gate epistemic enforcement."
audience = "architect"
difficulty = "intermediate"
glossary_terms = ["three-nl", "nabla-infinity", "trinity-gate", "epistemic-pipeline", "process-isolation", "supervision-tree"]
author = "Tomas Korcak (korczis)"
reading_time = "8 min"
date_created = "2026-05-03"
date_modified = "2026-05-03"
keywords = ["Prismatic", "architecture", "OTP", "umbrella", "Zola", "Phoenix LiveView", "doctrine"]
tags = ["about", "architecture", "platform-overview"]
quality_score = 80
see_also = ["architecture", "capabilities", "teams"]
image = "/images/sections/about.png"
image_alt = "Prismatic Platform Architecture"
+++

## What This Page Is

A compact, opinionated cross-section of the Prismatic Platform architecture from the platform-architect perspective — what's deployed where, why, and which doctrine pillar enforces each layer. For deep dives, follow the see-also links.

## Layered View

The platform splits cleanly into five tiers, each with its own runtime, doctrine surface, and failure boundary:

### 1. Infrastructure tier (Elixir/OTP umbrella)

- **92 umbrella apps** under `apps/` — per-domain isolation, independent compile units, dedicated supervision trees.
- **BEAM VM** with [process isolation](@/glossary/process-isolation.md) + per-process [garbage collection](@/glossary/garbage-collection.md) — no global stop-the-world pauses, soft-real-time guarantees.
- **Storage adapters**: [PostgreSQL](@/glossary/postgresql.md) (transactional), [KuzuDB](@/glossary/kuzudb.md) (graph queries), [Meilisearch](@/glossary/meilisearch.md) (full-text), [ETS](@/glossary/ets.md) (in-process cache), [Cachex](@/glossary/cachex.md) (cross-process L2). All exposed via [Adapter Pattern](@/glossary/adapter-pattern.md).
- **Supervision**: [Three-Nested-Loops (3NL)](@/glossary/three-nested-loops.md) — outer (mission), middle (epoch), inner (cycle) — each with own state, telemetry, termination criteria.

### 2. Decision tier (NABLA Infinity)

- **[NABLA Infinity](@/glossary/nabla-infinity.md)** — seven-axiom epistemic engine: Signal Plurality, Contradiction Preservation, Provenance Mandatory, ...
- **[Trinity Gate](@/glossary/trinity-gate.md)** — every analytic claim must survive structural + logical + formal-verification checks before downstream consumption.
- **[Epistemic Pipeline](@/glossary/epistemic-pipeline.md)** — typed claim flow with provenance, falsification gates, and uncertainty propagation.
- **Quality DNA + autoevolve** — tracks experimental quality across sessions; identifies improvement opportunities in graduated code.

### 3. Web tier (Zola + Phoenix)

- **Zola promo site** at `sites/promo/` — static content (4400+ pages: agents catalog, glossary, OSINT toolbox docs, Kompendium of manipulation patterns), deployed to GitHub Pages at `https://prismatic-reality-com.github.io/prismatic-promo/` via the `.github/workflows/deploy-promo.yml` workflow.
- **Phoenix LiveView app** at `apps/prismatic_web/` (port 4000 / fly.dev production) — interactive UI: real-time dashboards, OSINT toolbox, DD case management, decision engine, investigation reports.
- **Cross-product linking**: Zola pages reference Phoenix routes via the `{{ cross_link(path=, text=) }}` shortcode, which renders to `https://prismatic-prod.fly.dev/<path>` when `[extra] deploy_target="ghpages"` and to a relative `/<path>` when `deploy_target="fly"`. Single source of truth in `sites/promo/config.toml`.
- **API**: REST (`prismatic_api` umbrella app, port 4004 — auto-introspecting, 218+ endpoints discovered), MCP, GraphQL.

### 4. Agent tier (AIAD)

- **552 specialized agents** registered via the AIAD standard, organized into 16 domains (Quality, OSINT, Security, Development, Strategic, M&A, Integration, Evolution, Mycelial, Infrastructure, Performance, Documentation, Crisis, ...).
- **231 commands** as agent entry points (`/archer-supreme`, `/orchestrate`, `/investigate`, `/fix`, ...).
- **Color teams** ({{ cross_link(path="/aiad/color-teams/", text="red, blue, purple, green, ...") }}) for adversarial simulation, defensive evidence-building, and findings closure.
- **Authority levels**: L1 workers, L2 specialists, L3 tactical, L4 operational, SUPREME, COSMIC.

### 5. Doctrine tier (19 pillars)

Compile-time, pre-commit, and CI enforcement of platform invariants:

| Pillar | Surface | Enforcement |
|--------|---------|-------------|
| **3NL** | Three-nested-loops architecture | architectural |
| **NMND** | No Mercy, No Doubts | pre-commit BLOCK |
| **NWB** | No Way Back (forward-only) | CI |
| **FLLM** | Flowbite LLM CSS Hygiene | CI advisory |
| **M5M** | Max 5 Minutes | CI advisory |
| **NCLB** | No Claim Left Behind | CI BLOCK |
| **TACH** | Total Assurance Comprehensive Hardened | pre-commit BLOCK |
| **ZERO** | Zero Error Runtime Operations | pre-commit BLOCK |
| **PERF** | Performance Engineering Runtime Fence | pre-commit BLOCK |
| **SEAL** | [Security Enforcement Absolute Lock](@/glossary/seal.md) | pre-commit BLOCK |
| **DEPS** | Dependency Engineering Protection | pre-commit BLOCK |
| **DOCS** | Documentation Standard | CI |
| **OTEL** | Observability Telemetry | CI |
| **GITL** | GitLab Integration & Traceability | CI |
| **KNOW** | Knowledge Coverage | CI advisory |
| **RDME** | README Required In Every App | pre-commit BLOCK |
| **NLLB** | No Link Left Behind | pre-commit (Check 7) + CI |
| **HYGIENE** | Repository Hygiene | pre-commit BLOCK |
| **CZE** | Czech-Language Excellence | bash hook (Level 3 STRICT for P0 docs) |

## Cross-Cutting Concerns

- **Telemetry**: every interesting event flows through `Telemetry.execute/3` with structured metadata; subscribers feed real-time dashboards + audit trails.
- **Provenance**: every analytic claim carries provenance (source, transformation chain, confidence) — enforced by the [NABLA Infinity](@/glossary/nabla-infinity.md) Provenance Mandatory axiom.
- **Health-aware orchestration**: agents check `Prismatic.OrchestrationHealth.summary_line()` before launching missions; system errors trigger stabilization-first behavior.
- **Reproducibility**: dynamic stats (`mix prismatic.stats.validate`) prevent hardcoded counts from drifting; commit-time pillar validation prevents regression.

## Failure Boundaries

The platform is designed to fail at well-defined boundaries:

- **Process boundary**: a crashing GenServer is restarted by its supervisor; sibling processes unaffected.
- **App boundary**: a misbehaving umbrella app can be hot-restarted without bringing down others.
- **Doctrine boundary**: a code change that would regress an enforced pillar is rejected at pre-commit or CI — never lands.
- **Epistemic boundary**: a claim that can't pass [Trinity Gate](@/glossary/trinity-gate.md) is held back from downstream consumers, not silently propagated.

## See Also

- [Architecture deep dives](@/architecture/_index.md) — adapter architecture, event sourcing, Phoenix LiveView, NABLA framework, PostgreSQL+KuzuDB
- [Capabilities](@/capabilities/_index.md) — what the platform can do (OSINT, EASM, M&A intelligence, color teams, autonomous self-healing)
- [Teams](@/teams/_index.md) — color team specifications and operational doctrine
- [About — Prismatic for Architects](@/about/for-architects.md) — extended architecture narrative for senior architects

---

> **Status**: This page is a structurally complete architecture overview created
> during the 2026-05-03 NLLB content-completion sweep, replacing the prior
> 50-references-deep `/about/architecture` placeholder. Living document — full
> sections on each tier are tracked in the [architecture](@/architecture/_index.md)
> section.
