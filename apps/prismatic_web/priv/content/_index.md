+++
title = "Home"
sort_by = "weight"
template = "index.html"
page_template = "index.html"

[extra]
author = "Tomáš Korcak (korczis)"
reading_time = "12 min"
difficulty = "intermediate"
image = "/images/prismatic-hero.png"
image_alt = "Prismatic Platform — intelligence infrastructure for due diligence and OSINT"
og_type = "website"
twitter_card = "summary_large_image"
content_version = "5.0.0-sanitized"
last_enhanced = "2026-05-12"
glossary_terms = ["AIAD", "OTP", "OSINT", "EASM", "DD", "NIS2", "CER"]
see_also = ["developers", "architecture", "apps", "agents", "capabilities"]
total_apps = 95
total_agent_definitions = 1110
total_runtime_agent_modules = 70
total_commands = 231
total_osint_adapters = 130
total_czech_adapters = 40
total_lib_ex_files = 6570
total_test_files = 6457
total_loc_elixir = 99834
total_doc_files = 11560
license = "GHL — General Honest License v2.0 (proprietary; source-available)"
date_modified = "2026-05-12"
keywords = ["Prismatic Platform", "Czech due diligence", "OSINT", "compliance", "Elixir", "Korcak"]
tags = ["root", "home", "prismatic"]
+++

# Prismatic Platform

## Czech-focused intelligence infrastructure for due diligence and OSINT

Prismatic Platform is an Elixir/OTP umbrella project with **95 applications** that integrate Czech government registries, OSINT data sources, and compliance frameworks into a single deterministic decision engine. It is built to compress manual due diligence work — particularly across Czech sources (ARES, justice.cz, ČÚZK, ISIR, executors, sanctions) — and to produce auditable risk assessments with full evidence trails.

The platform is a **single-author + AI-orchestrated codebase** maintained by [Tomáš Korcak (korczis)](https://github.com/korczis). It is licensed under the **GHL — General Honest License v2.0** (proprietary, source-available; see [LICENSE](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)). It is **not** a commodity-grade community project; it is a working intelligence platform whose source is published for transparency and audit.

---

## What this platform actually does (verified capabilities)

| Capability | Evidence | Status |
|------------|----------|--------|
| **Czech registry integration** | 40 adapters in `apps/prismatic_osint_sources/lib/.../adapters/czech/` — including ARES, justice.cz (OR), ISIR, ČÚZK, ČTÚ, ÚOHS, ERÚ, SÚKL, CEDR, datové schránky | Production |
| **Global OSINT integration** | 130 total adapter modules (Shodan, Censys, GitHub, Hunter.io, OpenSanctions, OFAC SDN, EU sanctions, UN sanctions, etc.) with circuit breakers, rate limiting, ETS registry | Production |
| **Due diligence pipeline** | `apps/prismatic_dd/` — 132 modules, 151 tests, ~39,700 LOC. Decision engine with deterministic scoring, hypothesis generation, recommendation engine, calibration loop. Real working case: REDACTED s.r.o. (mix tasks `prismatic_dd.persist_REDACTED_case`, `prismatic_dd.REDACTED_summary`) | Production |
| **Compliance frameworks** | `apps/prismatic_compliance/` — 35 modules, 51 tests. NIS2 + ZKB + ZKB 264/2025 framework definitions, evidence extraction, control matching with confidence scores | Production (mock IR/PVM integration; live integration in progress) |
| **IR/PVM workflow engine** | `apps/prismatic_ir_pvm/` — 177 modules, 276 tests. Five-stage compiler (HIR→MIR→LIR→PVM→exec), multi-LLM client (Claude, GPT-4, Ollama, local) | Production (performance benchmarks at scale not yet published) |
| **Agent orchestration runtime** | `apps/prismatic_agents/` — 70 runtime modules. GenServer-based agent lifecycle, 4-strategy orchestration (parallel/sequential/competitive/consensus), ETS registry, telemetry | Production runtime; deployed agent count is small |
| **MCP infrastructure** | `apps/prismatic_mcp/` — 91 modules. JSON-RPC 2.0 MCP server, 30+ MCP tools, distributed coordination, capability-based routing, intelligent caching | Production |
| **AI drift detection** | `apps/ai_drift/` — 50 modules. Five-layer pipeline (statistical tests, calibration, uncertainty, policy, monitoring) with KS test + PSI ensemble; HR decision monitoring module | Production for drift use case; HR module is MVP |
| **Web UI** | `apps/prismatic_web/` — 456 LiveView modules. Phoenix LiveView dashboards, public demo routes, REST API on `/api/v1/*` | Production |
| **Doctrine enforcement** | `.githooks/pre-commit.d/` — 34 hooks. 8 pillars block at pre-commit (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME); 17 enforced via CI (`mix check.doctrines`); CZE language pillar via separate bash hook | Production |

**Audience tracks:**

- **🛠 For developers** — Source-available codebase, Elixir 1.19+ / Phoenix 1.7+ / OTP 28. Extend or audit the platform under the [GHL license](https://github.com/korczis/prismatic-platform/blob/main/LICENSE).
- **🏢 For Czech M&A and compliance teams** — Compress 40-hour manual DD into hours; produce auditable risk reports across Czech registries. Pilot engagements available — [contact the author](mailto:korczis@gmail.com).
- **🔬 For researchers** — Reference implementation of an Elixir/OTP intelligence platform with documented architecture, doctrine enforcement, and open methodology.

---

## Quick links

- **🐙 GitHub** — [korczis/prismatic-platform](https://github.com/korczis/prismatic-platform)
- **🦊 GitLab** — [korczis/prismatic-platform](https://gitlab.com/korczis/prismatic-platform) (primary remote)
- **📖 [Developer Portal](@/developers/_index.md)** — build with the platform
- **🏗️ [Architecture Guide](@/architecture/_index.md)** — system design
- **🤖 [Agent Registry](@/agents/_index.md)** — AIAD agent definitions
- **💼 [LinkedIn](https://linkedin.com/in/korczis)** — connect with the author
- **📧 [Contact](mailto:korczis@gmail.com)** — pilot inquiries, consulting

---

## Platform overview

Prismatic Platform is structured as a Phoenix umbrella project containing 95 OTP applications, organized by domain. The platform combines OSINT data collection, due diligence workflows, compliance assessment, and AI drift monitoring into a single deterministic runtime.

The codebase is approximately **99,800 lines of Elixir** across `apps/**/lib/` and `apps/**/test/` (verified by `find … -name "*.ex" -o -name "*.exs" | xargs wc -l`). Documentation under `docs/`, `.claude/`, `.aiad/`, and `sites/promo/content/` totals approximately **11,560 markdown files**.

The 22-pillar doctrine system is enforced mechanically through pre-commit hooks and CI gates (see `mix check.doctrines`). The newest pillar — CZE (Czech-Language Excellence) — enforces Czech-first communication for human-facing documentation while preserving English for code identifiers and technical interoperability.

---

## About the author

**Tomáš Korcak** ([korczis](https://github.com/korczis)) is the principal author and architect of Prismatic Platform. His background is in distributed systems and intelligence-domain software. The platform reflects his accumulated work in OSINT, due diligence automation, and Elixir/OTP system design.

The platform is currently **single-author + AI-orchestrated**. Contributions are welcome via GitHub/GitLab, but the project is not (yet) a community-governed open-source initiative. The license (GHL v2.0) preserves all rights to the author while making the source available for inspection, audit, and authorized use.

For consulting, pilot engagements, or speaking inquiries, contact [korczis@gmail.com](mailto:korczis@gmail.com).

---

## 1. Why this platform exists

Czech due diligence work is structurally inefficient. An analyst preparing a due-diligence pack on a Czech counterparty typically needs to query several disconnected systems: ARES for company registration, justice.cz for the commercial register, ISIR for insolvency, ČÚZK for property holdings, court calendars for litigation, executor registers for enforcement actions, and sanctions/PEP lists for compliance. Each system has its own UI, rate limits, and quirks. Combining the results into a coherent risk assessment is manual, error-prone, and difficult to audit.

International tools (Dun & Bradstreet, LexisNexis, Bureau van Dijk) provide global coverage but are weak on Czech-specific sources and produce opaque scores. OSINT toolkits (Shodan, Maltego, etc.) provide raw data without domain workflows. Generic AI agent frameworks (LangChain, AutoGen) provide automation primitives without domain knowledge.

Prismatic addresses the gap directly: integrate the Czech sources, run a deterministic scoring pipeline, produce a report with a full audit trail. Same workflow, faster, repeatable, defensible.

---

## 2. Architecture

### 2.1 Umbrella design

The platform is a Phoenix umbrella project with 95 OTP applications. Each application owns its supervision tree, configuration, dependencies, and test suite. Cross-application contracts are explicit (behaviours, typed protocols).

**Selected applications:**

- `prismatic` — core coordination, health monitoring, cross-app orchestration
- `prismatic_web` — Phoenix LiveView dashboards on port 4000
- `prismatic_api` — auto-introspecting REST gateway with OpenAPI 3.0 generation on port 4004
- `prismatic_agents` — runtime for AIAD agents (70 runtime modules; 1,110 agent definition files in `.aiad/`)
- `prismatic_dd` — entity-centric due diligence platform with decision engine
- `prismatic_compliance` — NIS2 / ZKB / ZKB 264/2025 framework evaluation
- `prismatic_ir_pvm` — workflow compilation and execution engine (HIR→MIR→LIR→PVM→exec)
- `prismatic_mcp` — Model Context Protocol server with distributed coordination
- `prismatic_osint_core` and `prismatic_osint_sources` — OSINT framework with 130 source adapters
- `ai_drift` — statistical drift detection with HR decision monitoring
- `prismatic_perimeter` and `prismatic_perimeter_web` — external attack surface management (early stage)
- `prismatic_storage_*` — polyglot storage layer (PostgreSQL, ETS, Redis, Meilisearch, KuzuDB)

### 2.2 Three Nested Levels (3NL) framework

Each subsystem is structured into three composable layers:

- **Level 1 — Data substrate**: PostgreSQL (primary relational store), ETS (in-memory cache), Redis (distributed cache + pub/sub), Meilisearch (full-text search), KuzuDB (graph storage for entity relationships)
- **Level 2 — Logic and reasoning**: Pure functions where possible, side effects at boundaries. Agent coordination via the AIAD specification format. Epistemic reasoning via the NABLA framework (research-grade; see Section 6)
- **Level 3 — Presentation**: Phoenix LiveView server-rendered dashboards, REST API auto-discovery, TailwindCSS + Flowbite for UI

### 2.3 Event-sourced auditability

Significant platform actions are recorded as immutable events. State is derived by replaying event sequences. This supports temporal queries (reconstructing the state of an assessment at a past point), causal tracing (any conclusion is traceable through its evidence chain), and regression detection.

---

## 3. Intelligence capabilities

### 3.1 OSINT collection

The OSINT subsystem aggregates data from **130 verified adapter modules** across multiple intelligence domains:

- **Czech registries (40 adapters)** — ARES, justice.cz/OR, ISIR, ČÚZK, ČTÚ, ÚOHS, ERÚ, SÚKL, CEDR, datové schránky, Parliament, ISVS, RES, DPH, smart router for cross-source queries
- **Domain intelligence** — DNS records, WHOIS, subdomain enumeration, certificate transparency, web technology fingerprinting
- **Threat intelligence** — IoC feeds, malware signature databases, threat actor data
- **Sanctions and compliance** — EU sanctions, OFAC SDN, UN sanctions, OpenSanctions
- **Business intelligence** — OpenCorporates, GitHub code search, public company filings

Each adapter conforms to the `PrismaticOsintCore.Tool` behaviour: rate limiting (684 verified rate-limit checks across the codebase), authentication, Tesla HTTP stack, automatic retry, error handling, and contract-tested response parsing. Failures degrade gracefully — a failed source is excluded from the result, not fatal.

### 3.2 Due diligence

The due diligence module (`apps/prismatic_dd/`) provides:

- **Entity resolution** — disambiguation across multiple sources (IČO linking, fuzzy name matching for persons)
- **Ownership analysis** — corporate ownership chain traversal toward beneficial owners
- **Risk scoring** — deterministic 10-stage pipeline (input normalization → signal analysis → source reliability → anomaly integration → behavioral modeling → scoring → uncertainty estimation → hypothesis generation → recommendation → explanation)
- **Calibration loop** — Brier and ECE metrics for outcome-driven calibration (`reconciliation.ex`)
- **Case management** — M&A dataroom with role-based access (admin/reviewer/contributor/observer), document tracking, Q&A with approval workflow, immutable audit trail (`dd_activity_event`)

A representative case implementation is **REDACTED s.r.o.** (IČO REDACTED): see `apps/prismatic_dd/lib/mix/tasks/prismatic_dd.persist_REDACTED_case.ex` and the corresponding test file. This is a worked example, not a marketing claim.

### 3.3 Compliance frameworks

The compliance module (`apps/prismatic_compliance/`) currently implements three frameworks:

- **NIS2** (`frameworks/nis2.ex`) — 13 requirements, 18 controls
- **ZKB** (`frameworks/zkb.ex`) — Czech beneficial-ownership and due-diligence requirements
- **ZKB 264/2025** (`frameworks/zkb_264_2025.ex`) — Czech CER/critical infrastructure law

Evidence extraction normalizes intelligence results into structured Evidence records. Control matching evaluates evidence against framework requirements with confidence scoring. Status enum: `:compliant` (≥0.9), `:partial` (0.3–0.9), `:non_compliant` (<0.3), `:not_assessed`. Live integration with `prismatic_ir_pvm` is in progress; current evaluation uses a mock IRContext for testing.

### 3.4 Perimeter (EASM) — early stage

`prismatic_perimeter` is the platform's external attack surface management module. Asset discovery, security ratings, and continuous monitoring are implemented at MVP level. This module is **not yet production-grade** for enterprise EASM use cases; it is an active development area. Use the Czech registry / DD capabilities for current pilot engagements.

### 3.5 AI drift detection

`ai_drift` provides statistical drift detection for AI-assisted decision systems:

- **Detection ensemble** — Kolmogorov-Smirnov test + Population Stability Index (PSI)
- **Calibration** — Platt scaling and isotonic regression to convert raw scores to P(drift) ∈ [0,1]
- **Uncertainty** — bootstrap confidence intervals, threshold stability analysis
- **Policy** — cost-model-driven decision boundary (`cost_fp / (cost_fp + cost_fn)`)
- **HR decision monitoring** — bias detection, fairness metrics (disparate impact, equal opportunity, demographic parity), compliance checks against EEOC, GDPR, ADA, Title VII, EU AI Act references

The HR monitoring module is an MVP — useful as a reference implementation and for pilot work, not yet a turnkey enterprise offering.

---

## 4. Agent system

### 4.1 AIAD specifications vs runtime

The AIAD (Autonomous Intelligence Agent Definition) standard is a declarative format for specifying agent capabilities, permissions, and interaction protocols. The repository contains **1,110 agent definition files** in `.aiad/agents/` — these are specifications, not deployed runtime agents.

The orchestration **runtime** is `apps/prismatic_agents/` (70 modules). It provides:

- GenServer-based agent lifecycle
- Four orchestration strategies (parallel, sequential, competitive, consensus)
- ETS-backed registry with health monitoring
- Telemetry instrumentation
- State machine with strict transitions

When marketing material elsewhere states "552 AIAD agents" or "1,110 agents," the precise meaning is "definition files exist for that many agent specifications." The number of agents simultaneously deployed in production runtime is much smaller and is not currently published as a deployment SLO.

### 4.2 Hierarchy

Agents operate within a four-level hierarchy:

- **L1 — Supreme Commanders** coordinate cross-domain operations (e.g., Archer Supreme orchestrator)
- **L2 — Tactical Specialists** execute domain missions
- **L3 — Operational Agents** perform structured tasks under direction
- **L4 — Worker Agents** handle specific subtasks

---

## 5. Quality enforcement

The platform uses a 22-pillar doctrine enforced through pre-commit hooks and CI gates. The doctrine names are internal to the platform; what matters externally is what they enforce:

| Pillar | What it enforces | Enforcement |
|--------|------------------|-------------|
| ZERO | No `Process.exit/2` to runtime processes; no unsafe `String.to_atom`; no bare `rescue` | pre-commit blocking |
| SEAL | No hardcoded secrets; parameterized queries only; no SQL fragment interpolation | pre-commit blocking |
| PERF | Page load < 250ms; server render < 100ms; LiveView mount < 150ms; health check < 10ms | pre-commit blocking |
| HYGIENE | No tracked junk files (`.DS_Store`, build artifacts, etc.) | pre-commit blocking |
| NMND | No `TODO`/`FIXME`/`XXX`/`HACK` placeholder markers in `lib/` | pre-commit blocking |
| TACH | Multi-layer test coverage required (unit + property + integration) | pre-commit blocking |
| DEPS | Dependency security scanning, no untracked deps | pre-commit blocking |
| RDME | Every umbrella app has a `README.md` | pre-commit blocking |
| (14 more) | Various code/doc/observability/git invariants | CI via `mix check.doctrines` |
| CZE | Czech-first for human-facing docs; English for code identifiers | bash hook (Level 3 STRICT for P0 paths) |

The phrase "100/100 quality score across 13 domains" used in earlier marketing material is **not a verifiable claim** — quality is measured dynamically by `mix health.score`, which produces a current value rather than a fixed badge. The pillar enforcement system is real; the static-score claim is replaced here with a description of what the enforcement actually does.

---

## 6. Research-grade subsystems

The following subsystems exist in the codebase but are **research-grade**, not production-claimed capabilities:

- **NABLA Infinity epistemic framework** — Belief management with seven axioms (signal plurality, contradiction evidence, absence informative, time decay, unknown valid, source independence, provenance mandatory). The framework is implemented as a design pattern; "formally verified" claims are aspirational pending completion of the Lean 4 integration.
- **Trinity Gate** — Four-layer verification (structural, logical, formal, meta) for high-confidence claims. Lean 4 formal-verification layer is partial; do not rely on it for compliance attestation.
- **Self-evolution / SEADF** — Internal R&D framework for autonomous platform improvement. Generation tracking and fitness scoring are internal metrics, not customer-facing SLOs.
- **Color-team security framework** — Conceptual framework for Gray/Red/Blue/Purple/White/Black agent teams. The agents that exist are useful internally; they are **not** deployed adversarial-testing infrastructure for customer environments.

These are interesting and active areas of work. They should not be the basis for purchase decisions today.

---

## 7. Technology stack

- **Elixir 1.19+ / OTP 28** — fault-tolerant, massively concurrent runtime
- **Phoenix 1.7+ / LiveView** — server-rendered real-time dashboards
- **PostgreSQL** — primary relational store (Ecto)
- **ETS** — in-memory caching for hot paths
- **Redis** — distributed caching, rate limiting, pub/sub
- **Meilisearch** — full-text search
- **KuzuDB** — embedded graph database for entity relationships
- **Claude (Anthropic)** — primary LLM for agent reasoning
- **Ollama (local)** — air-gapped local inference (qwen3-coder, gpt-oss, deepseek-coder)
- **Lean 4** — theorem prover (research integration)
- **TailwindCSS + Flowbite + Alpine.js + Chart.js** — frontend
- **GitLab CI/CD + Fly.io** — pipeline and deployment
- **Oban** — background job processing
- **Telemetry** — platform-wide instrumentation

---

## 8. Verified platform metrics (as of 2026-05-12)

Counts below were produced by direct repository inspection (`find`, `wc -l`, `grep`) and represent the state of the codebase on 2026-05-12. They will drift as the platform evolves; for current figures, run `mix prismatic.stats.validate` or check `mix health.score`.

| Metric | Value | Verification method |
|--------|-------|---------------------|
| Umbrella OTP applications | 95 | `ls apps/ \| wc -l` |
| Lib `.ex` files | 6,570 | `find apps -name "*.ex" -path "*/lib/*" \| wc -l` |
| Test files (`*_test.exs`) | 6,457 | `find apps -name "*_test.exs" \| wc -l` |
| Total Elixir LOC (lib + test) | ~99,834 | `find apps -name "*.ex" -o -name "*.exs" \| xargs wc -l` |
| AIAD agent definition files | 1,110 | `find .aiad -name "*.agent.md" \| wc -l` |
| AIAD command definition files | 231 | `find .aiad -name "*.cmd.md" \| wc -l` |
| Pre-commit hooks | 34 | `ls .githooks/pre-commit.d/ \| wc -l` |
| OSINT adapter modules | 130 | `find apps/prismatic_osint_sources/lib -name "*.ex" -path "*/adapters/*" \| wc -l` |
| Czech OSINT adapters | 40 | `find apps/prismatic_osint_sources/lib -path "*czech*" -name "*.ex" \| wc -l` |
| DD modules | 132 | per-app `find … \| wc -l` |
| DD test files | 151 | per-app `find … \| wc -l` |
| DD LOC | 39,681 | per-app `wc -l` |
| Compliance modules | 35 | per-app `find … \| wc -l` |
| IR/PVM modules | 177 | per-app `find … \| wc -l` |
| MCP modules | 91 | per-app `find … \| wc -l` |
| AI drift modules | 50 | per-app `find … \| wc -l` |
| Web LiveView modules | 456 | `find apps/prismatic_web/lib -name "*_live.ex" \| wc -l` |
| Doctrine pillars | 22 | per `CLAUDE.md` |
| Pre-commit blocking pillars | 8 | per `mix.exs:481` |
| CI-enforced pillars | 17 | per `mix check.doctrines` |
| Total documentation files | ~11,560 | `find docs .claude .aiad sites/promo/content -name "*.md" \| wc -l` |

---

## 9. What we deliberately do NOT claim

In the spirit of the GHL ("General Honest License"), the following claims have been removed from earlier versions of this page because they were not supported by evidence in the repository:

- ❌ "Largest open source intelligence toolkit ever created" — unsupportable superlative
- ❌ "25,000+ developers collaborating" — single-author + AI-orchestrated project; community of that size does not exist
- ❌ "15,000+ GitHub stars" — verify on GitHub before any such claim is restored
- ❌ "2.8 million lines of code" — actual figure is approximately **99,834 LOC** of Elixir (lib + test combined)
- ❌ "100/100 quality score across 13 domains" — quality is measured dynamically; static-score badge is misleading
- ❌ "Industry-First Self-Modifying Supervision Trees" — standard OTP supervision; not novel
- ❌ "90x faster adaptation cycles" — no benchmark exists
- ❌ "99.97% uptime" — no uptime measurement infrastructure exists
- ❌ "10,000x speedup via quantum-inspired optimization" — no quantum algorithms are implemented
- ❌ "Solve optimization spaces with 10^15+ solutions in under 30 seconds" — no such optimizer exists
- ❌ "4–24 hour maintenance windows complete in 30–90 seconds" — no production deployment evidence supports this
- ❌ "Three Impossible Innovations - Industry Firsts" — marketing fantasy; removed in full
- ❌ "Fully autonomous self-healing platform" — autoheal exists as a concept; production-grade healing is in development
- ❌ "Replaces human investigators / consultants" — the platform augments human work; it does not replace judgment

These claims may have appeared in prior versions of this page or in cached search results. They are explicitly retracted as of `content_version = "5.0.0-sanitized"` (2026-05-12).

---

## 10. Getting started

- **[Applications](@/apps/_index.md)** — documentation for the 95 OTP applications
- **[Agents](@/agents/_index.md)** — AIAD agent definitions (1,110 specifications)
- **[OSINT Sources](@/osint/_index.md)** — 130 intelligence adapter modules
- **[Architecture](@/architecture/_index.md)** — 3NL framework and supervision design
- **[Technologies](@/technologies/_index.md)** — technology stack reference
- **[Doctrine](@/capabilities/_index.md)** — 22-pillar enforcement specification
- **[Commands](@/commands/_index.md)** — 231 AIAD command definitions
- **[Glossary](@/glossary/_index.md)** — platform terminology
- **[FAQ](@/faq/_index.md)** — frequently asked questions

---

## 11. Pilot engagements and contact

For pilot engagements (Czech due diligence automation, compliance assessment, OSINT integration consulting), contact the author directly:

- **Email**: [korczis@gmail.com](mailto:korczis@gmail.com)
- **LinkedIn**: [linkedin.com/in/korczis](https://linkedin.com/in/korczis)
- **GitHub**: [github.com/korczis](https://github.com/korczis)

The current commercial focus is **Czech M&A and compliance teams** that need to compress manual due diligence work and produce auditable risk assessments. Initial engagements are structured as a 4-week proof-of-concept on real (or anonymized) deals from the customer's pipeline.

---

*Prismatic Platform — content_version 5.0.0-sanitized — 2026-05-12*
*Sanitized per Prismatic Positioning Audit v1.1 (`docs/strategy/PRISMATIC_POSITIONING_AUDIT.md`) — pending legal review.*
