+++
title = "Platform Architecture"
description = "Prismatic Platform architecture overview — 92 umbrella applications organized across 7 capability layers (storage, reasoning, inference, governance, domain applications, OSINT, and web interface). Type system, deployment patterns, and module relationships."
weight = 5
template = "page.html"

[extra]
author = "Tomáš Korcak (korczis)"
date = "2026-05-14"
updated = "2026-05-14"
date_modified = "2026-05-14"
quality_score = 95
academic_tier = "primary"
image = "/images/architecture/platform-overview.png"
image_alt = "Prismatic Platform architecture — 7 capability layers, 92 applications"
keywords = [
  "platform architecture", "Elixir", "Phoenix", "BEAM", "OTP",
  "microservices", "distributed systems", "knowledge graph", "epistemic reasoning",
  "due diligence", "OSINT", "application layers", "module organization"
]
related_terms = [
  "distributed-inference", "graph-native-cognition", "epistemic-systems",
  "cognitive-operating-systems", "AIAD"
]
tags = ["architecture", "platform", "overview"]
see_also = ["glossary/beam", "glossary/otp", "glossary/aiad"]
+++

## Overview

Prismatic Platform is a 92-application Elixir/Phoenix monorepo organized into **7 capability layers**:

1. **Storage Layer** (6 apps) — Polymorphic storage (PostgreSQL, ETS, Meilisearch, KuzuDB)
2. **Reasoning Layer** (8 apps) — Graph traversal, bifurcation analysis, Monte Carlo sampling
3. **Inference Layer** (5 apps) — Evidence projection, confidence aggregation, Trinity Gate discharge
4. **Governance Layer** (4 apps) — Authentication, authorization, compliance, quality assurance
5. **Domain Applications** (12 apps) — M&A due diligence, attack-surface management (Perimeter), visitor intelligence (Hawkeye)
6. **OSINT & Intelligence** (8 apps) — 157+ self-registering OSINT adapters, continuous monitoring
7. **Web Interface** (1 app) — Phoenix LiveView dashboards, REST API, administrative tools

**Type system**: 45,000+ types across all layers with strict gradual typing (no `any`). **Test coverage**: 223 property-based tests + 6,501 unit tests. **Build time**: <120 seconds (local) / <300 seconds (CI). **Health monitoring**: Real-time via PubSub, dashboards at `/system/*`.

## Layer 1: Storage (6 apps)

**Goal**: Polymorphic persistence with trait-based abstraction.

| App | Substrate | Purpose | Layer |
|-----|-----------|---------|-------|
| **prismatic_storage_core** | — | Trait definitions, contracts, adapter protocol | Core |
| **prismatic_storage_ecto** | PostgreSQL | ACID transactions, complex queries, durable state | Primary |
| **prismatic_storage_ets** | ETS (in-memory) | Sub-50ms caching, volatile state, fast access | Cache |
| **prismatic_storage_meilisearch** | Meilisearch | Full-text search, typo tolerance, faceted filtering | Search |
| **prismatic_storage_kuzudb** | Kuzu (columnar graph) | Property graphs, relationship queries, topology analysis | Graph |
| **prismatic_storage_duckdb** | DuckDB (in-process OLAP) | Fast aggregation, micro-batching, local analytics | Analytics |

**Key patterns**:
- Trait-based polymorphism: all adapters implement `PrismaticStorageCore.Adapter` behavior
- Transaction semantics: PostgreSQL provides transactions; other adapters provide eventual consistency
- Caching hierarchy: ETS (L1, <50ms) → Cachex (L2, <200ms) → persistent storage (L3, variable)

**Type system**: `t:PrismaticStorageCore.Adapter.t()` is the central type; all adapters implement it.

## Layer 2: Reasoning (8 apps)

**Goal**: Inference algorithms and scenario exploration.

| App | Purpose | Pattern |
|-----|---------|---------|
| **prismatic_knowledge** | Knowledge graph schema, entity/relationship storage | Graph store + AIAD manifests |
| **prismatic_reasoning** | Graph traversal, sub-graph extraction, reachability | Algorithms via KuzuDB queries |
| **prismatic_monte_carlo** | Scenario sampling, ensemble generation, distribution exploration | Statistical sampling + evaluation |
| **prismatic_dynamics** | Bifurcation detection, regime-change analysis, parameter sweeps | Dynamical systems via bifurcation algorithms |
| **prismatic_uncertainty** | Belief distribution construction, confidence propagation | Epistemic systems + Bayesian operators |
| **prismatic_osint_core** | OSINT adapter framework, tool registry, execution harness | Self-registering plugins via ETS + metaprogramming |
| **prismatic_quality_intelligence** | Quality gate enforcement, doctrine validation, automatic rejection | Pattern matching + CLI tasks |
| **prismatic_safety** | Safety floor guardian, type invariant enforcement, abort on violation | Compile-time + runtime checks |

**Key patterns**:
- **Graph-native**: reasoning operates on [graph-native-cognition](@/concepts/graph-native-cognition.md) edges, not chunks
- **Self-registration**: OSINT adapters auto-register via `@after_compile` hooks; no manual registration
- **Bifurcation as primary output**: Monte Carlo and dynamics apps output bifurcation diagrams, not point estimates
- **AIAD contracts**: every inference agent declares edge types via manifest

**Type system**: `t:Prismatic.Reasoning.subgraph()` and `t:Prismatic.Uncertainty.confidence()` are central types.

## Layer 3: Inference (5 apps)

**Goal**: Projection of evidence graphs to decision-ready findings.

| App | Purpose | Gate |
|-----|---------|------|
| **prismatic_inference** | Sub-graph extraction, finding projection, evidence bundling | Primary inference logic |
| **prismatic_nabla** | Confidence operator, drift detection, propagation framework | Epistemic framework |
| **prismatic_epistemics** | Source-type registry, false-positive calibration, aggregation operators | Calibration + operator selection |
| **prismatic_truth** | Ground-truth consensus, contradiction surfacing, transitive invalidation | Semantic resolution |
| **prismatic_compliance** | NIS2/CER compliance, regulatory gate logic, audit trail | Compliance-specific gates |

**Key patterns**:
- **Trinity Gate as discharge point**: findings only leave the system once Trinity Gate discharges (N independent sources, declared types, within freshness window)
- **Confidence as data structure**: confidence is `t:Prismatic.Nabla.confidence()` (operator + inputs), not a scalar
- **Propagation-aware**: when sources change, confidence operators re-run automatically via propagation

**Type system**: `t:Prismatic.Inference.finding()` and `t:Prismatic.Nabla.confidence_op()` are central.

## Layer 4: Governance (4 apps)

**Goal**: Authentication, authorization, compliance, quality assurance.

| App | Purpose | Protocol |
|-----|---------|----------|
| **prismatic_auth** | User management, session handling, permission enforcement | JWT + session cookies |
| **prismatic_telemetry** | Metrics, logs, error tracking, observability | Telemetry + OpenTelemetry |
| **prismatic_compliance** | Regulatory frameworks, audit logging, gate doctrine | See Layer 3 |
| **prismatic_mcp** | Model Context Protocol server, external AI integration | MCP v1.0 |

## Layer 5: Domain Applications (12 apps)

**Goal**: Due diligence, threat intelligence, and compliance-specific reasoning.

| App | Capability | LiveView Routes |
|-----|-----------|-----------------|
| **prismatic_dd** | M&A due diligence, triple-verified findings, risk scoring | `/hub/dd/cases`, `/hub/dd/entities`, `/hub/dd/investigate` |
| **prismatic_perimeter** + **_web** | External attack-surface management (EASM) | `/perimeter` |
| **prismatic_hawkeye** + **_web** | Visitor intelligence, behavioral fingerprinting | `/hawkeye` |
| **prismatic_ir_pvm** + **_web** | Incident response + penetration testing, vulnerability mapping | `/investigations` |
| **prismatic_threat_intel** | Threat pattern extraction, campaign attribution | `/threat-intel` |
| **prismatic_sanctions** | Sanctions screening, AML/KYC compliance | `/sanctions` |

## Layer 6: OSINT & Intelligence (8 apps)

**Goal**: External data integration via 157+ self-registering OSINT adapters.

| App | Purpose | Adapters |
|-----|---------|----------|
| **prismatic_osint_sources** | 157 self-registering OSINT tool adapters | Czech (40), Global (50), Sanctions (15), EU/UK/US (30), Universal (22) |
| **prismatic_osint_monitoring** | Continuous monitoring, change detection, scheduled runs | Scheduler + watcher pattern |
| **prismatic_osint_integration** | Adapter execution harness, error handling, result normalization | Tool runner + error gates |
| **prismatic_osint_toolbox** | Interactive toolbox UI with search, categories, execution, history | `/osint/toolbox` LiveView |

**Self-registration pattern**:
```elixir
# In any adapter module
@after_compile &OsintRegistry.register_adapter/1
```
New adapters appear in UI automatically upon compilation. No manual registration.

## Layer 7: Web Interface (1 app + 1 SaaS)

**Goal**: Interactive dashboards, REST API, administrative tools.

| Component | Purpose | Port |
|-----------|---------|------|
| **prismatic_web** (Phoenix) | LiveView dashboards, REST API, administrative UI | 4000 |
| **sparkline** (SaaS) | Content analysis micro-service | 4002 |
| **prismatic_api** (REST endpoint) | Auto-introspecting API, OpenAPI 3.0 | 4004 |

**Key routes**:
- Dashboard: `/dashboard` (real-time BI with Chart.js)
- System Health: `/system/cpu`, `/system/memory`, `/system/storage`
- Living Intelligence: `/mycelial/living` (mycelial consciousness monitoring)
- Due Diligence: `/hub/dd/*` (case management, entity exploration)
- OSINT Toolbox: `/osint/toolbox` (157 tools, real-time execution)
- Attack Surface: `/perimeter` (EASM dashboard)
- Visitor Intelligence: `/hawkeye` (behavioral analysis)

## Deployment Patterns

### Development

```bash
mix phx.server              # Start all 92 apps + web interface
mix test                    # Run 6,500+ unit tests
mix ecto.setup              # Set up database
```

### Production (Three-Phase Doctrine)

```bash
just pre-deploy-validate    # Phase 1: Quality gates + doctrine + security
just deploy-validate staging # Phase 2: Deploy to staging + validate
just deploy-production      # Phase 3: Deploy to production + monitor
```

All three phases are **non-bypassable** (TEAM doctrine, pillar #22).

## Type System Highlights

**Central types**:
- `t:Prismatic.Knowledge.entity()` — anything with an identity (person, company, domain)
- `t:Prismatic.Knowledge.claim()` — a source-attributed statement about an entity
- `t:Prismatic.Reasoning.subgraph()` — a connected set of entities and claims
- `t:Prismatic.Inference.finding()` — a discharged, Trinity-Gate-approved conclusion
- `t:Prismatic.Nabla.confidence()` — {operator, inputs, posterior} tuple
- `t:Prismatic.Storage.Adapter.t()` — polymorphic storage backend

**Gradual typing**: 45,000+ types, no `any` in production code (banned by SEAL pillar).

## Module Organization

```
apps/
├── prismatic_storage_*          [Layer 1: Storage]
├── prismatic_reasoning/         [Layer 2: Reasoning]
├── prismatic_inference/         [Layer 3: Inference]
├── prismatic_*_compliance/      [Layer 4: Governance]
├── prismatic_dd/                [Layer 5: Domain — Due Diligence]
├── prismatic_perimeter/         [Layer 5: Domain — EASM]
├── prismatic_osint_*/           [Layer 6: OSINT]
└── prismatic_web/              [Layer 7: Web]

Related:
├── prismatic_agents/            [AIAD agent runtime, 1,091 agents]
├── prismatic_claude/            [Claude API integration]
├── prismatic_ollama/            [Local LLM integration]
└── sparkline/                   [SaaS content analysis]
```

## Key Architectural Decisions

1. **BEAM/OTP for concurrency**: 1,091+ agents running concurrently via lightweight processes
2. **Trait-based storage**: add new adapters (Redis, GraphQL, etc.) without modifying core
3. **Graph-native reasoning**: edges are first-class inference units, not retrieval artifacts
4. **Self-registering OSINT**: 157 adapters auto-integrate via ETS registry and metaprogramming
5. **Trinity Gate as trust boundary**: findings approved by gate before external exposure
6. **19-pillar doctrine**: quality enforcement pre-commit, CI, and production validation

## Further Reading

- [Distributed Inference concept](@/concepts/distributed-inference.md) — architecture foundation
- [AIAD Standard](@/glossary/aiad.md) — agent contracts and type requirements
- [BEAM Runtime](@/glossary/beam.md) — OTP concurrency model
- [Deployment Documentation](../../docs/deployment/DEPLOYMENT.md) — three-phase doctrine
