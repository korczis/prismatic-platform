<!-- cze-skip -->
<!-- Justification: large directory listing of 92 umbrella apps (~5 lines per app).
     CZ summary at top provides Czech overview; per-app translations are in
     individual app README.md files (each has full bilingual upgrade). -->
# Adresář umbrella aplikací — Prismatic Platform (Apps Directory)

## 🇨🇿 Manažerské shrnutí

Tento adresář obsahuje všech 92 umbrella aplikací Prismatic Platform organizovaných do logických domén. Každá aplikace je samostatný OTP application s vlastní supervizí, vlastním testovacím setem, vlastní dokumentací (README.md + CLAUDE.md + AGENTS.md) a vlastním boundary do okolního ekosystému přes API moduly. Cross-app komunikace probíhá výhradně přes veřejná API rozhraní, nikdy přes interní moduly — toto je vynucováno platform-scalability-renaissance policy.

V praxi: každá aplikace má jasně definovanou roli a doménu. Domény zahrnují core (jádro, foundational types), web (Phoenix LiveView frontend), API (REST + auto-discovery), agents (AIAD agentní runtime), OSINT (128+ adaptérů), DD (due diligence investigation), perimeter (EASM), academy (vzdělávací), storage (multi-backend), auth/compliance/security (governance), telemetry/health/safety (observability + reliability), evolution (auto-improvement), AI alignment (safety + value alignment), specialized features (browser, audio, manipulation detection).

Každá aplikace má svůj README.md s českým manažerským shrnutím + původním English content. Tento README slouží jako rozcestník — pokud hledáte konkrétní funkcionalitu, prohlédněte si seznam aplikací a klikněte na relevantní README. Doctrine binding: všechny aplikace operují pod 19-pilířovou doktrínou (3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL+KNOW+RDME+NLLB+HYGIENE+CZE).

## Original English content

**142 umbrella applications** | **15,240 total .ex/.exs** | **6,248 test files** | **18-pillar doctrine**

The Prismatic Platform is an Elixir/OTP umbrella project organized into domain-specific applications. Each app follows OTP supervision principles with clearly defined boundaries, typed interfaces, and comprehensive test coverage.

---

## Navigation

| Link | Description |
|------|-------------|
| [Platform Root](../README.md) | Main project documentation |
| [CLAUDE.md](../CLAUDE.md) | Comprehensive architecture and development guide |
| [AGENTS.md](../AGENTS.md) | 1,091 AIAD agent ecosystem |
| [Knowledge Index](../.claude/KNOWLEDGE_INDEX.md) | Documentation cross-reference |
| [Agent Registry](../.claude/AGENT_REGISTRY.md) | Complete agent catalog |
| [Command Registry](../.claude/COMMAND_REGISTRY.md) | All platform commands |
| [Architecture Docs](../docs/architecture/) | System architecture deep-dives |
| [AIAD Standard](../.aiad/README.md) | Agent development framework |
| [App README Template](./README_TEMPLATE.md) | Template for new app documentation |

---

## Apps by Domain

- [Core Platform](#core-platform) (7 apps) -- Foundation, coordination, kernel
- [Storage Layer](#storage-layer) (9 apps) -- Multi-backend persistence and caching
- [Web and API](#web-and-api) (5 apps) -- HTTP interfaces, dashboards, REST API
- [OSINT and Intelligence](#osint-and-intelligence) (14 apps) -- Open-source intelligence collection and analysis
- [Security and Perimeter](#security-and-perimeter) (7 apps) -- Attack surface management, compliance, safety
- [AI and Cognitive](#ai-and-cognitive) (16 apps) -- AI alignment, drift detection, metacognition
- [Epistemic and Logic](#epistemic-and-logic) (15 apps) -- Formal verification, deduction, reasoning
- [Social Intelligence](#social-intelligence) (7 apps) -- Social media monitoring and analysis
- [Specialized Domains](#specialized-domains) (12 apps) -- Due diligence, property, presales, content
- [Infrastructure and Tooling](#infrastructure-and-tooling) (14 apps) -- Telemetry, compression, testing, DevOps

---

## Core Platform

Foundation applications providing shared abstractions, coordination, and business logic.

| App | Description | Status |
|-----|-------------|--------|
| [prismatic](./prismatic/) | Core business logic, agent coordination, workflow execution, unified storage API | Production |
| [prismatic_core](./prismatic_core/) | Foundational shared library -- common schemas, behaviors, utilities used across all apps | Production |
| [prismatic_kernel](./prismatic_kernel/) | Kernel-level process management, system initialization, runtime services | Production |
| [prismatic_storage](./prismatic_storage/) | Central storage coordination layer -- unified interface for all backends with failover and routing | Production |
| [prismatic_storage_core](./prismatic_storage_core/) | Foundation traits and protocols -- Rust-inspired trait system for Elixir storage abstraction | Production |
| [prismatic_supervisor](./prismatic_supervisor/) | Compositional supervision -- dependency-aware startup, domain supervisors, pluggable backends | Production |
| [prismatic_claude](./prismatic_claude/) | Claude AI integration -- session context, AIAD coordination, MCP server, analytics | Production |

---

## Storage Layer

Multi-backend storage adapters sharing a unified trait-based interface.

| App | Description | Status |
|-----|-------------|--------|
| [prismatic_storage_ets](./prismatic_storage_ets/) | High-performance in-memory adapter built on ETS -- caching, sessions, concurrent access | Production |
| [prismatic_storage_ecto](./prismatic_storage_ecto/) | PostgreSQL persistent adapter via Ecto -- ACID transactions, relationships, complex queries | Production |
| [prismatic_storage_meilisearch](./prismatic_storage_meilisearch/) | Full-text search adapter -- instant search, typo tolerance, faceted filtering | Production |
| [prismatic_storage_kuzudb](./prismatic_storage_kuzudb/) | Graph database adapter via KuzuDB NIF -- Cypher queries, relationship management | Production |
| [prismatic_storage_redis](./prismatic_storage_redis/) | Redis cache and pub/sub adapter -- distributed caching, streams, rate limiting | Production |
| [prismatic_storage_duckdb](./prismatic_storage_duckdb/) | Analytics-optimized OLAP adapter via DuckDB -- analytical queries, time-series, large datasets | Production |
| [prismatic_blackboard](./prismatic_blackboard/) | Blackboard architecture pattern -- shared knowledge repository for loosely-coupled collaboration | Production |
| [prismatic_power_graph](./prismatic_power_graph/) | Dual-layer versioned graph engine -- ETS for real-time ingestion, KuzuDB for deep analytics | Production |
| [prismatic_compression](./prismatic_compression/) | Multi-algorithm compression -- gzip, zstd, lz4 with streaming and automatic selection | Production |

---

## Web and API

HTTP-facing applications for dashboards, REST endpoints, and developer tools.

| App | Description | Status |
|-----|-------------|--------|
| [prismatic_web](./prismatic_web/) | Phoenix LiveView dashboards (port 4000) -- real-time monitoring, Flowbite UI, Chart.js | Production |
| [prismatic_api](./prismatic_api/) | Auto-introspecting REST API gateway (port 4004) -- OpenApiSpex 3.0, SwaggerUI, generic dispatch | Development |
| [prismatic_tidewave](./prismatic_tidewave/) | Tidewave debugging framework integration for enhanced Phoenix development | Production |
| [app_ide](./app_ide/) | Browser-based Claude Code IDE -- LiveView file explorer, job-based AI operations, audit logging | Development |
| [sparkline](./sparkline/) | Content virality and engagement analysis SaaS (port 4002) -- multi-tenant, billing, API-first | Production |

---

## OSINT and Intelligence

Open-source intelligence collection, analysis, and monitoring across multiple domains.

| App | Description | Status |
|-----|-------------|--------|
| [prismatic_osint_core](./prismatic_osint_core/) | OSINT foundation -- core behaviors, protocols, schemas, investigation framework | Production |
| [prismatic_osint_sources](./prismatic_osint_sources/) | 27,000+ intelligence source definitions and adapter implementations | Production |
| [prismatic_osint_czech_legal](./prismatic_osint_czech_legal/) | Czech legal intelligence domain -- 4 production sources, company and person profiles | Production |
| [prismatic_osint_business_financial](./prismatic_osint_business_financial/) | International business/financial intelligence -- 8 sources, ownership networks, risk | Development |
| [prismatic_osint_eu_institutions](./prismatic_osint_eu_institutions/) | EU institutional intelligence -- 13 sources, organization and policy profiles | Development |
| [prismatic_osint_social_media](./prismatic_osint_social_media/) | Social media intelligence (SOCMINT) -- 8 sources, network analysis, sentiment | Development |
| [prismatic_osint_network](./prismatic_osint_network/) | Network intelligence -- infrastructure mapping, domain analysis, IP intelligence | Production |
| [prismatic_osint_monitoring](./prismatic_osint_monitoring/) | Production monitoring for OSINT operations -- health checks, alerting, metrics | Production |
| [prismatic_crawler](./prismatic_crawler/) | Czech business intelligence web scraping -- automated crawling, data extraction | Production |
| [prismatic_crawler_core](./prismatic_crawler_core/) | Crawler foundation -- URL management, rate limiting, politeness, content extraction | Production |
| [prismatic_czech_autocrawler](./prismatic_czech_autocrawler/) | 3NL autonomous crawler for Czech business registry data | Production |
| [prismatic_czech_courts](./prismatic_czech_courts/) | Czech court system integration -- case law retrieval, judicial document analysis | Development |
| [prismatic_browser](./prismatic_browser/) | Headless browser automation via Playwright for Czech OSINT sources | Production |
| [prismatic_dark](./prismatic_dark/) | Dark web and deep web monitoring -- Tor access, leak detection, threat intelligence | Development |

---

## Security and Perimeter

External attack surface management, compliance, authorization, and safety infrastructure.

| App | Description | Status |
|-----|-------------|--------|
| [prismatic_perimeter](./prismatic_perimeter/) | External Attack Surface Management (EASM) -- asset discovery, security ratings (A-F), risk scoring | Production |
| [prismatic_perimeter_core](./prismatic_perimeter_core/) | Perimeter core logic -- scanning engines, vulnerability assessment, scoring algorithms | Production |
| [prismatic_perimeter_web](./prismatic_perimeter_web/) | Perimeter LiveView dashboard -- real-time monitoring, compliance views, asset inventory | Production |
| [prismatic_cer](./prismatic_cer/) | Critical Entity Resilience compliance -- NIS2 Directive, Czech ZKB 264/2025 Sb. | Production |
| [prismatic_compliance](./prismatic_compliance/) | Compliance framework mapping -- NIS2 and ZKB assessment from IR/PVM investigation results | Production |
| [prismatic_auth](./prismatic_auth/) | Authorization engine -- ACL/RBAC/ABAC with pluggable storage adapters | Production |
| [prismatic_safety](./prismatic_safety/) | Safety infrastructure -- circuit breakers, rate limiting, authorization gates, quality floor | Production |

---

## AI and Cognitive

AI alignment, safety, transparency, cognitive architectures, and agent personality systems.

| App | Description | Status |
|-----|-------------|--------|
| [prismatic_agents](./prismatic_agents/) | 370+ agent runtime -- registration, deployment, lifecycle management | Production |
| [prismatic_ai_alignment_core](./prismatic_ai_alignment_core/) | AI alignment core -- value alignment verification, safety constraints | Production |
| [app_ai_drift](./app_ai_drift/) | AI decision drift monitoring -- detect behavioral changes in AI systems | Production |
| [app_ai_drift_web](./app_ai_drift_web/) | AI Drift LiveView dashboard -- real-time drift visualization | Production |
| [app_ai_evo_monitor](./app_ai_evo_monitor/) | AI evolution monitoring -- track model and capability changes over time | Production |
| [app_ai_interpretability](./app_ai_interpretability/) | AI interpretability -- explanation generation, decision transparency | Production |
| [app_ai_metacognitive](./app_ai_metacognitive/) | AI metacognition -- self-awareness, reasoning about reasoning | Production |
| [app_ai_safety](./app_ai_safety/) | AI safety enforcement -- guardrails, boundary detection, harm prevention | Production |
| [app_ai_transparency](./app_ai_transparency/) | AI transparency -- audit trails, decision provenance, accountability | Production |
| [app_ai_value_align](./app_ai_value_align/) | AI value alignment -- human value integration, ethical decision-making | Production |
| [prismatic_traits](./prismatic_traits/) | 949 psychological trait modules across 43 categories for LLM personality modeling | Production |
| [prismatic_modalities](./prismatic_modalities/) | Behavioral expression framework -- translates trait scores into 150+ observable behaviors | Production |
| [prismatic_ollama](./prismatic_ollama/) | Ollama local AI facade -- typed interface for 10+ functions, telemetry, mock testing | Production |
| [prismatic_mcp](./prismatic_mcp/) | Model Context Protocol gateway -- distributed agent coordination, health monitoring, caching | Production |
| [prismatic_ir_pvm](./prismatic_ir_pvm/) | IR/PVM compiler -- natural language to executable bytecode via 5-stage pipeline (HIR/MIR/LIR/PVM) | Production |
| [prismatic_ir_pvm_web](./prismatic_ir_pvm_web/) | IR/PVM web interface -- visual debugging, execution monitoring, IR graph visualization | Production |

---

## Epistemic and Logic

Formal verification, logical reasoning, epistemic defense, and belief management systems.

| App | Description | Status |
|-----|-------------|--------|
| [prismatic_nabla](./prismatic_nabla/) | NABLA-Infinity cognitive architecture -- 14-level hierarchical belief processing, paradox handling | Production |
| [prismatic_deduction](./prismatic_deduction/) | Deterministic rule engine -- claim graphs, typed relations, contradiction detection (R1-R4) | Production |
| [prismatic_lean](./prismatic_lean/) | Lean theorem prover integration for formal verification of platform logic | Beta |
| [prismatic_lean4](./prismatic_lean4/) | Lean 4 integration -- formal proofs, proof checking, mathematically verified code generation | Production |
| [prismatic_logic_prolog](./prismatic_logic_prolog/) | Pure Elixir Prolog engine -- logical reasoning without external dependencies | Production |
| [prismatic_3nl](./prismatic_3nl/) | Three Nested Layers (3NL) language system -- advanced NLP for human-AI communication | Production |
| [prismatic_bifurcation](./prismatic_bifurcation/) | Dynamic systems analysis -- bifurcation detection, reality branching, state space exploration | Production |
| [prismatic_monte_carlo](./prismatic_monte_carlo/) | Probabilistic simulation engine -- risk analysis, uncertainty quantification, stochastic optimization | Production |
| [prismatic_annihilation](./prismatic_annihilation/) | Epistemic defense system -- 150 attack technique taxonomy, real-time detection, countermeasures | Production |
| [prismatic_manipulation](./prismatic_manipulation/) | Manipulation detection and prevention -- pattern identification in communications and media | Development |
| [prismatic_override](./prismatic_override/) | Moral disengagement detection -- Bandura's 8 mechanisms, rationalization analysis | Production |
| [prismatic_suppression](./prismatic_suppression/) | Epistemic suppression detection -- alternative interpretation preservation (detection only) | Production |
| [prismatic_narrative](./prismatic_narrative/) | Narrative execution layer -- epistemic-to-narrative projection with temporal coherence | Production |
| [prismatic_signals](./prismatic_signals/) | Real-time DWT weak signal detection -- Daubechies wavelet transform, decision integrity gating | Production |
| [prismatic_transcendence](./prismatic_transcendence/) | L4 Transcendence engine for ARCHER SUPREME double extra mile operations | Production |

---

## Social Intelligence

Social media monitoring, automation, and community analysis.

| App | Description | Status |
|-----|-------------|--------|
| [prismatic_social_core](./prismatic_social_core/) | Core utilities and abstractions for social media integration | Production |
| [app_social_agents](./app_social_agents/) | Specialized agents for social media monitoring, analysis, and automation | Production |
| [app_social_driver](./app_social_driver/) | Browser-based automation for platforms lacking official APIs | Production |
| [app_social_fb](./app_social_fb/) | Facebook and Meta platform integration for social intelligence | Production |
| [social_ui](./social_ui/) | UI components for social media dashboards, analytics, and monitoring | Production |
| [social_vault](./social_vault/) | Secure storage for social media credentials, tokens, and sensitive config | Production |
| [social_test_support](./social_test_support/) | Testing utilities, mocks, and fixtures for social media integrations | Production |

---

## Specialized Domains

Domain-specific intelligence and analysis platforms.

| App | Description | Status |
|-----|-------------|--------|
| [prismatic_dd](./prismatic_dd/) | Due Diligence platform -- multi-source investigations, entity management, capital risk assessment | Production |
| [prismatic_property_intelligence](./prismatic_property_intelligence/) | Property intelligence -- valuation, ownership research, market analysis | Production |
| [prismatic_presales](./prismatic_presales/) | Presales intelligence -- competitive analysis, opportunity scoring, deal qualification | Development |
| [prismatic_detection_engine](./prismatic_detection_engine/) | Multi-vector detection platform -- 5 vectors (OSINT, security, quality, ML, competitive) | Production |
| [prismatic_trinity_nexus](./prismatic_trinity_nexus/) | Real-time AI-first investigation platform -- multi-agent intelligence, live OSINT dashboard | Production |
| [prismatic_hawkeye](./prismatic_hawkeye/) | HAWKEYE domain logic -- B2B visitor tracking, visitor intelligence core | Production |
| [prismatic_hawkeye_web](./prismatic_hawkeye_web/) | HAWKEYE web interface -- visitor analytics dashboard | Production |
| [prismatic_visitor_intelligence](./prismatic_visitor_intelligence/) | HAWKEYE B2B visitor intelligence -- high-throughput processing with epistemic guardrails | Production |
| [prismatic_tracking](./prismatic_tracking/) | Passive web visitor tracking -- browser fingerprinting analytics without cookies | Production |
| [prismatic_influence](./prismatic_influence/) | Network influence analysis -- propagation modeling, key influencer identification | Development |
| [prismatic_embodiment](./prismatic_embodiment/) | Community embodiment -- persistent presence analysis, reputation tracking, trust mapping | Development |
| [prismatic_convergence](./prismatic_convergence/) | Cross-domain convergence pipelines -- unified intelligence from Perimeter, DD, Academy, API | Development |

---

## Infrastructure and Tooling

Platform infrastructure, quality enforcement, testing, and developer productivity.

| App | Description | Status |
|-----|-------------|--------|
| [prismatic_telemetry](./prismatic_telemetry/) | Unified telemetry and observability via Erlang `:telemetry` library | Production |
| [prismatic_audit](./prismatic_audit/) | Ecto change tracking and versioning -- immutable audit trail for all operations | Production |
| [prismatic_credo](./prismatic_credo/) | Custom Credo regression prevention checks specific to the platform | Production |
| [prismatic_quality_intelligence](./prismatic_quality_intelligence/) | Self-evolving quality system -- 3NL integration, autonomous violation detection and fixing | Production |
| [prismatic_test_versioning](./prismatic_test_versioning/) | Versioned test fixtures -- machine+human readable, automatically tracked enforcement | Production |
| [prismatic_tooling](./prismatic_tooling/) | Developer tooling -- stateless pure-function architecture, canonical tooling source of truth | Production |
| [prismatic_algorithms](./prismatic_algorithms/) | Pure functional decision algorithms -- lambda-calculus-style, deterministic | Production |
| [prismatic_mycelial_nx](./prismatic_mycelial_nx/) | Mycelial network pipeline framework -- distributed processing with intelligent routing | Beta |
| [prismatic_academy](./prismatic_academy/) | API-first interactive learning platform -- real-world cases, decision-making outcomes | Production |
| [prismatic_labs](./prismatic_labs/) | Sandboxed development environments -- process isolation, resource monitoring, audit trails | Production |
| [prismatic_evil](./prismatic_evil/) | Dark epistemic research framework -- cognitive warfare study for AI safety (academic) | Production |
| [prismatic_prisc](./prismatic_prisc/) | PRISC -- Prismatic Reduced Instruction Set Computing, optimized computation framework | Development |
| [prismatic_audio](./prismatic_audio/) | Audio processing -- transcription, audio analysis, voice-related OSINT | Development |

---

## Quick Stats

| Metric | Value |
|--------|-------|
| Total Applications | 106 |
| Source Files (.ex) | 6,973 |
| Test Files (*_test.exs) | 5,432 |
| Total Elixir Files | 13,090 |
| Lines of Elixir Code | 873,200+ |
| AIAD Agents | 434 |
| AIAD Commands | 213 |
| Quality Score | 100/100 |
| Platform Generation | Gen 18 |

---

## Cross-References

| Resource | Path | Description |
|----------|------|-------------|
| Platform Glossary | [docs/PLATFORM_GLOSSARY.md](../docs/PLATFORM_GLOSSARY.md) | Technical terminology definitions |
| Academy | [prismatic_academy](./prismatic_academy/) | Interactive learning paths and tutorials |
| Labs | [prismatic_labs](./prismatic_labs/) | Sandboxed experimentation environments |
| Architecture Docs | [docs/architecture/](../docs/architecture/) | System design and architecture deep-dives |
| AIAD Agents | [.aiad/agents/](../.aiad/agents/) | All agent definition files |
| AIAD Commands | [.aiad/commands/](../.aiad/commands/) | All command definition files |
| AIAD Policies | [.aiad/policies/](../.aiad/policies/) | Enforcement policies |
| Quality DNA | [.claude/quality-dna/](../.claude/quality-dna/) | Cross-session quality continuity |
| Session Context | [.claude/session-context/](../.claude/session-context/) | Session history and continuity |
| Promo Site | [sites/promo/](../sites/promo/) | Public-facing Zola site (prismatic-promo) |
| GARDEN Legacy | [.aiad/guides/GARDEN-MASTER-INTEGRATION-GUIDE.md](../.aiad/guides/GARDEN-MASTER-INTEGRATION-GUIDE.md) | 22-repo legacy knowledge integration |

---

## Development

### Running a specific app

```bash
# Test a single app
mix test apps/prismatic_storage_core

# Compile with warnings-as-errors
mix compile --warnings-as-errors

# Quality gates
mix quality.gates

# Credo strict
mix credo --strict
```

### Adding a new app

```bash
mix new apps/my_new_app --sup
```

Then add `{:my_new_app, in_umbrella: true}` to dependent apps and create README.md and CLAUDE.md following the [template](./README_TEMPLATE.md).

### Exploring the codebase

```bash
# Git Trees (fast, ~80ms for 35,000 files)
./scripts/git-trees.sh apps          # List all apps with file counts
./scripts/git-trees.sh elixir        # Elixir files only
mix git_trees find "regex_pattern"   # Find files by pattern
mix git_trees --type=test            # Filter by type
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
