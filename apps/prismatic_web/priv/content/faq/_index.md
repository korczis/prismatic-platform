+++
title = "FAQ"
description = "Frequently asked questions about the Prismatic Platform — fully interlinked reference covering architecture, capabilities, doctrine, color-team security, due diligence, deployment, and the AIAD development workflow."
sort_by = "weight"
template = "faq/list.html"

[extra]
author = "Tomas Korcak (korczis)"
reading_time = "32 min"
word_count = 13500
difficulty = "beginner-to-advanced"
image = "/images/sections/faq.png"
image_alt = "Prismatic Platform — Frequently Asked Questions"
og_type = "article"
twitter_card = "summary_large_image"
academic_tier = "documentation"
content_version = "3.0.0"
last_enhanced = "2026-05-03"
quality_score = 98
glossary_terms = ["aiad", "otp", "3nl", "nabla-infinity", "trinity-gate", "no-mercy-no-doubts", "seadf", "qeve", "archer-supreme", "pvm", "quality-gates", "quality-dna", "easm", "due-diligence", "osint", "umbrella", "beam", "genserver", "telemetry", "epistemic-pipeline"]
keywords = ["Prismatic Platform FAQ", "Elixir OTP questions", "AI agent platform overview", "OSINT platform guide", "security platform FAQ", "doctrine pillars", "color teams", "due diligence platform", "external attack surface management", "NIS2 compliance", "ZKB 264/2025"]
tags = ["faq", "documentation", "guide", "overview", "doctrine", "interlinked"]
see_also = ["architecture", "apps", "glossary", "capabilities", "teams", "executive", "developers"]
total_questions = 57
date_modified = "2026-05-03"
+++

This FAQ is the **interlinked reference manual** for the [Prismatic Platform](@/about/author.md) — every question links to the [glossary](@/glossary/_index.md), to deeper [architecture](@/architecture/_index.md) and [capability](@/capabilities/_index.md) pages, to the [agent registry](@/registry/agents.md), and to the relevant [doctrine policies](@/capabilities/aiad-standard.md). It is organized for non-linear reading: jump in by category, by direct anchor link (`#q-platform`, `#q-nmnd`, etc.), or by full-text search.

## Abstract

The [Prismatic Platform](@/about/author.md) is an enterprise-grade [AI](@/glossary/artificial-intelligence.md)-orchestrated intelligence and development infrastructure built on [Elixir](@/glossary/elixir.md) and the [BEAM virtual machine](@/glossary/beam.md). It comprises 92 [umbrella applications](@/glossary/umbrella.md), 552 autonomous [AIAD agents](@/glossary/aiad.md), 121+ [OSINT](@/glossary/osint.md) source integrations, and approximately ~99,800 lines of code, organized around the [3NL](@/glossary/3nl.md) architecture and governed by 19 enforcement pillars. This FAQ consolidates the questions most frequently raised by developers, security professionals, intelligence analysts, M&A practitioners, and compliance officers evaluating or working with the platform.

The 57 answers below are organized into 11 thematic sections: platform overview, architecture and design, capabilities and features, development and workflow, quality and compliance, the 19-pillar doctrine, [color-team](@/capabilities/color-teams.md) security operations, [due diligence](@/glossary/due-diligence.md) workflows, integration and API, deployment and operations, and a glossary-and-conventions disambiguation. Every answer is self-contained but links to authoritative deeper material when readers want more depth. Where a Czech-language equivalent or context exists, it is signalled inline rather than duplicated as a parallel page.

> **How to read this FAQ** · Each question carries a stable anchor (e.g. `#q-3nl`) for direct linking and citation. Answers begin with a one-line **TL;DR**, follow with the substantive explanation, and close with a `Related` line pointing to neighbouring questions, glossary entries, and feature pages. Doctrine references use the [policy file paths](https://github.com/korczis/prismatic-platform/tree/main/.aiad/policies) under `.aiad/policies/`. Statistics are dynamic and computed by [`mix truth.report`](@/glossary/quality-dna.md); occasional minor mismatches between the live count and the values cited here reflect the pace of platform evolution.

---

## 1. Platform Overview / Co je platforma

This section addresses foundational questions: what the platform is, what problem it solves, who it serves, what it is built on, and what "Generation 19" means.

### 1.1 What is the Prismatic Platform? {#q-platform}

**TL;DR** · A single-runtime, [Elixir](@/glossary/elixir.md)/[OTP](@/glossary/otp.md) intelligence-and-development infrastructure with 552 [AIAD agents](@/glossary/aiad.md), 92 [umbrella apps](@/glossary/umbrella.md), 121+ [OSINT](@/glossary/osint.md) sources, and a 19-pillar enforcement [doctrine](@/capabilities/aiad-standard.md).

The Prismatic Platform is an [AI](@/glossary/artificial-intelligence.md)-orchestrated intelligence, security, and development infrastructure implemented as an [Elixir](@/glossary/elixir.md) [umbrella project](@/glossary/umbrella.md). It comprises 92 [OTP](@/glossary/otp.md) applications running on a single [BEAM virtual machine](@/glossary/beam.md), coordinated through [supervision trees](@/architecture/supervision-trees.md), [PubSub](@/architecture/pubsub.md) event buses, and a pluggable [storage adapter layer](@/architecture/storage-adapters.md). The platform hosts 552 autonomous [AI agents](@/glossary/ai-agent.md) operating across 14 domains — from open-source intelligence gathering and external attack surface management to formal verification with [Lean 4](@/glossary/lean4.md) theorem proofs.

At its core, the platform unifies capabilities that are typically fragmented across dozens of separate tools: [OSINT](@/glossary/osint.md) data collection from 121+ sources, [due diligence](@/glossary/due-diligence.md) investigation workflows, [security rating](@/api/perimeter-rating.md) computation comparable to products like BitSight and SecurityScorecard, [AI agent orchestration](@/glossary/agent-orchestration.md) with epistemic quality controls, and a self-evolving quality infrastructure under the [SEADF](@/glossary/seadf.md) framework that has progressed through 19 generations of autonomous improvement. The entire system achieves microsecond inter-service latency without the operational complexity of distributed microservices, because all applications share the same [Erlang runtime](@/glossary/beam.md).

> **Deep dive** · See [/architecture/umbrella-apps/](@/architecture/umbrella-apps.md) for the application taxonomy, [/registry/agents/](@/registry/agents.md) for the agent catalog, and [/capabilities/aiad-standard/](@/capabilities/aiad-standard.md) for the AIAD framework specification.

**Related** · [#q-problem](#q-problem) · [#q-audience](#q-audience) · [#q-elixir-choice](#q-elixir-choice) · [Glossary: AIAD](@/glossary/aiad.md) · [Architecture overview](@/architecture/_index.md)

### 1.2 What problem does the Prismatic Platform solve? {#q-problem}

**TL;DR** · Consolidates dozens of fragmented intelligence, security, compliance, and development tools into one fault-tolerant, in-process runtime where data flows by direct function call rather than network API.

Intelligence, security, and compliance operations typically require teams to integrate dozens of specialised tools — threat intelligence feeds, [OSINT](@/glossary/osint.md) databases, compliance assessment frameworks, security scanners, case management systems, and reporting platforms — each with its own data model, authentication scheme, and operational overhead. The Prismatic Platform consolidates these capabilities into a single, fault-tolerant runtime where data flows between subsystems through direct function calls and in-process [message passing](@/glossary/genserver.md) rather than network APIs.

This consolidation eliminates several categories of operational friction. Data enrichment that would require multiple API calls across separate services happens through parallel in-process queries. [Security ratings](@/api/perimeter-rating.md) that depend on asset discovery, vulnerability assessment, and compliance mapping are computed within a single supervision tree. Intelligence workflows that combine Czech registry data, global threat feeds, and [sanctions screening](@/dd/methodology.md) share a [unified entity model](@/dd/entity-management.md) rather than requiring ETL pipelines between disconnected systems. The same runtime that performs OSINT enrichment also persists evidence into the [event-sourced audit log](@/architecture/event-sourcing.md) and renders the [LiveView dashboard](@/architecture/phoenix-liveview.md) the analyst is looking at — without crossing a network boundary.

The second class of problem the platform addresses is **epistemic discipline**. Most security and intelligence platforms produce findings with implicit confidence; Prismatic enforces explicit, traceable belief formation through the [NABLA Infinity](@/glossary/nabla-infinity.md) framework, the [Trinity Gate](@/glossary/trinity-gate.md) verification barrier, and the [QEVE](@/glossary/qeve.md) quantified epistemic verification engine, so every conclusion can be audited back to its source signals.

**Related** · [#q-audience](#q-audience) · [#q-osint](#q-osint) · [#q-nabla](#q-nabla) · [Capabilities: Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) · [Executive overview](@/executive/_index.md)

### 1.3 Who is the Prismatic Platform designed for? {#q-audience}

**TL;DR** · Four primary audiences — security teams, intelligence analysts, platform developers, and compliance officers — each with a dedicated landing page under `/about/for-*/`.

The platform serves four primary audiences, each with a tailored entry point:

1. **[Security teams](@/about/for-security.md)** use the [Perimeter (EASM)](@/glossary/easm.md) module for [external attack surface management](@/capabilities/easm.md), security ratings, and continuous compliance monitoring against frameworks like [NIS2](@/glossary/nis2.md) and [ZKB](@/glossary/zkb.md), and engage the [color-team](@/capabilities/color-teams.md) framework for adversarial-defensive simulation.
2. **Intelligence analysts** use the [OSINT integration layer](@/dd/osint-integration.md) and [due-diligence workflows](@/dd/methodology.md) to investigate entities across 121+ data sources, with particular depth in [Czech government registries](@/dd/czech-registries.md).
3. **[Developers](@/about/for-developers.md)** working on the platform itself interact with the 552-agent ecosystem, the [quality enforcement infrastructure](@/capabilities/quality-gates.md), and the [AIAD](@/glossary/aiad.md) standard for defining new [agents](@/glossary/agent.md) and [commands](@/glossary/command.md).
4. **Compliance officers** use the [automated compliance assessment engine](@/api/perimeter-compliance.md) to evaluate organizational posture against EU and Czech regulatory requirements, generating evidence-based reports with confidence scores and full [provenance](@/glossary/audit-trail.md).

A fifth audience — **executives and board members** — is served by the [executive portal](@/executive/_index.md) with its own [ROI calculator](@/executive/roi-calculator.md), [board governance framework](@/executive/board-governance.md), and [strategic risk assessment](@/executive/strategic-risk-assessment.md).

**Related** · [#q-platform](#q-platform) · [#q-easm](#q-easm) · [#q-color-teams](#q-color-teams) · [About: For Architects](@/about/for-architects.md) · [About: For Executives](@/about/for-executives.md)

### 1.4 What programming languages and frameworks does the platform use? {#q-stack}

**TL;DR** · [Elixir](@/glossary/elixir.md) on the [BEAM](@/glossary/beam.md), [Phoenix](@/glossary/phoenix-liveview.md) for web, [Ecto](@/glossary/ecto.md)/[PostgreSQL](@/glossary/postgresql.md) plus [Meilisearch](@/glossary/meilisearch.md)/[KuzuDB](@/glossary/kuzudb.md)/[Redis](@/glossary/redis.md)/[ETS](@/glossary/ets.md) for storage, [Lean 4](@/glossary/lean4.md) for proofs, [Claude](@/glossary/claude-ai.md)+[Ollama](@/glossary/ollama.md) for AI, [Tailwind](@/glossary/technologies.md)/[Flowbite](@/glossary/technologies.md) for UI.

The primary implementation language is [Elixir](@/glossary/elixir.md), running on the [BEAM](@/glossary/beam.md) (Erlang Virtual Machine) with [OTP](@/glossary/otp.md) (Open Telecom Platform) for fault tolerance and concurrency. Web interfaces are built with [Phoenix Framework and LiveView](@/glossary/phoenix-liveview.md) for real-time server-rendered dashboards. The data layer uses [PostgreSQL via Ecto](@/architecture/postgresql-kuzudb.md) as the primary relational store, [ETS (Erlang Term Storage)](@/glossary/ets.md) for high-speed in-memory caching, [Meilisearch](@/glossary/meilisearch.md) for full-text search, [KuzuDB](@/glossary/kuzudb.md) for graph queries, and [Redis](@/glossary/redis.md) for distributed caching and rate limiting. Formal verification uses [Lean 4](@/glossary/lean4.md) for theorem proving. AI capabilities integrate [Claude](@/glossary/claude-ai.md) (Anthropic) for complex reasoning and local [Ollama](@/glossary/ollama.md) models (qwen3-coder, deepseek-coder, gpt-oss:20b) for low-latency inference. The front-end styling uses TailwindCSS with Flowbite components exclusively — custom CSS and inline styles are forbidden by the [FLLM doctrine pillar](#q-doctrine-overview).

A complete list of every technology in use is maintained at [/technologies/](@/technologies/_index.md), with 47 individual reference pages covering language tooling, web stack, storage, testing, DevOps, AI providers, and visualization libraries.

**Related** · [#q-elixir-choice](#q-elixir-choice) · [#q-storage](#q-storage) · [#q-fllm](#q-fllm) · [Architecture overview](@/architecture/_index.md) · [Technologies catalog](@/technologies/_index.md)

### 1.5 What does "Generation 19" mean? {#q-generation}

**TL;DR** · A counter for measurable autonomous improvement cycles applied across the codebase — not a semantic version. Generation 19 reflects ongoing platform evolution under [SEADF](@/glossary/seadf.md).

The platform tracks its evolutionary state using a generation counter. Each generation represents a measurable improvement cycle driven by [autonomous evolution protocols](@/glossary/autonomous-evolution.md) coordinated by the [SEADF framework](@/glossary/seadf.md) and triggered through commands like [`/evolve`](@/commands/evolve.md), [`/auto`](@/commands/auto.md), and [`/mycelialize`](@/commands/mycelialize.md). These protocols scan for quality improvements, detect code patterns that can be optimized, eliminate technical debt, and validate that the platform's [fitness score](@/glossary/quality-dna.md) (a composite metric covering quality, performance, and architectural health) improves or at least does not regress.

The platform has progressed from Generation 1 through Generation 19, achieving fitness scores in the 0.998–0.999 range — near the theoretical maximum. This is **not** a [semantic version](@/glossary/api-versioning.md) in the traditional sense; it reflects the cumulative effect of thousands of autonomous improvement cycles applied across the platform's ~99,800 lines of code. The current generation is reported by [`mix health.score`](@/api/health.md) and persisted in `.claude/quality-dna/current-state.json` for trend analysis.

**Related** · [#q-archer](#q-archer) · [#q-quality-score](#q-quality-score) · [Capabilities: Autonomous Self-Healing](@/capabilities/autonomous-self-healing.md) · [Glossary: SEADF](@/glossary/seadf.md)

---

## 2. Architecture and Design / Architektura a návrh

These questions cover the technical decisions underlying the platform's structure, runtime characteristics, and data architecture.

### 2.1 Why was Elixir/OTP chosen over other technology stacks? {#q-elixir-choice}

**TL;DR** · Three requirements disqualify most runtimes: preemptive lightweight processes, per-process garbage collection with crash isolation, and hot code loading. [BEAM](@/glossary/beam.md)/[OTP](@/glossary/otp.md) is the only mature runtime that satisfies all three.

The choice is driven by three requirements that disqualify most runtime environments:

1. **Preemptive scheduling.** The [BEAM scheduler](@/glossary/beam.md) provides preemptive scheduling across lightweight processes with sub-millisecond context switching, which is essential when 552 [AI agents](@/glossary/ai-agent.md), [LiveView dashboard](@/architecture/phoenix-liveview.md) connections, and background crawl jobs share the same runtime. Cooperatively-scheduled runtimes (Node.js, Python asyncio) cannot guarantee fair scheduling under load; thread-based runtimes (JVM, .NET) carry orders-of-magnitude higher per-task memory.
2. **Crash isolation.** Each Erlang process has its own heap and garbage-collects independently, meaning a crash in one process does not corrupt another's memory — [OTP supervisors](@/architecture/supervision-trees.md) automatically restart failed processes according to configurable strategies, making the system [self-healing](@/capabilities/autonomous-self-healing.md) at the process level.
3. **Hot code loading.** The [BEAM](@/glossary/beam.md) supports hot code loading, enabling module replacement in a running system without dropping connections — directly relevant to the [zero-downtime operations](@/capabilities/zero-downtime-operations.md) capability.

The platform also enforces a meta-rule to maintain idiomatic Elixir: *"If the same solution could be written identically in Node.js, it is WRONG."* This is documented in the platform's [development module](@/architecture/_index.md) and enforced by [Credo](@/glossary/credo.md) custom checks.

**Related** · [#q-umbrella-vs-microservices](#q-umbrella-vs-microservices) · [#q-supervision](#q-supervision) · [#q-stack](#q-stack) · [Architecture: Phoenix LiveView](@/architecture/phoenix-liveview.md)

### 2.2 Why an umbrella project rather than microservices? {#q-umbrella-vs-microservices}

**TL;DR** · Microservice-like modularity (independent compilation, isolated tests, explicit deps) without microservice operational overhead — no service discovery, no network serialization, no container fleet, microsecond inter-app latency.

The [umbrella structure](@/glossary/umbrella.md) provides microservice-like modularity — independent compilation, isolated testing, explicit dependency declarations enforced at compile time — without microservice operational overhead. There is no service discovery, no network serialization between components, no distributed tracing requirement, and no container orchestration complexity. All 92 [applications](@/architecture/umbrella-apps.md) share a single [BEAM node](@/glossary/beam.md), communicating through direct function calls and message passing with microsecond latency.

A failure in the [Perimeter application's](@/glossary/prismatic-perimeter.md) supervision tree does not propagate to the [Web application's](@/architecture/phoenix-liveview.md) supervision tree because the top-level supervisor uses the `:one_for_one` restart strategy. This delivers fault isolation equivalent to separate services while maintaining the deployment simplicity of a monolith.

The trade-off is bounded: independent horizontal scaling per microservice is replaced by per-process scaling within the BEAM, and language polyglot is sacrificed (everything must run on the BEAM). For this platform's workload — high agent concurrency, shared in-memory state, frequent inter-app calls — the umbrella choice is dominant by an order of magnitude in latency and operational cost.

**Related** · [#q-elixir-choice](#q-elixir-choice) · [#q-supervision](#q-supervision) · [Architecture: Umbrella Apps](@/architecture/umbrella-apps.md)

### 2.3 What is the 3NL (Three Nested Levels) architectural framework? {#q-3nl}

**TL;DR** · Strategic / Tactical / Operational layering enforced as a coupling rule: code at one level only calls into appropriate abstractions, never reaches into a deeper level's internals.

[3NL](@/glossary/3nl.md) is the architectural abstraction framework that organizes all platform components across three levels:

- **Level 1 (Strategic)** encompasses public APIs, [facade modules](@/glossary/architectural-pattern.md), and external interfaces — the surface that consumers interact with.
- **Level 2 (Tactical)** covers inter-application coordination, pipeline orchestration, and [agent messaging](@/glossary/agent-orchestration.md) — the connective tissue between domains.
- **Level 3 (Operational)** contains [OTP process](@/glossary/genserver.md) internals, [ETS](@/glossary/ets.md) operations, and [BEAM](@/glossary/beam.md)-level optimizations — the implementation details that consumers should never depend on.

The framework ensures that code at each level interacts only with appropriate abstractions. A [LiveView](@/architecture/phoenix-liveview.md) controller at Level 1 calls a facade function at Level 1; it never reaches into a [GenServer's](@/glossary/genserver.md) internal state at Level 3. This is the first of the platform's [19 enforcement pillars](#q-doctrine-overview), formalised as the "3NL" pillar in the [doctrine catalog](@/capabilities/aiad-standard.md).

**Related** · [#q-aiad](#q-aiad) · [#q-doctrine-overview](#q-doctrine-overview) · [Glossary: 3NL](@/glossary/3nl.md) · [Architectural pattern](@/glossary/architectural-pattern.md)

### 2.4 What is the AIAD standard? {#q-aiad}

**TL;DR** · [AIAD](@/glossary/aiad.md) (AI-Agent Interface Definition) is the YAML-based machine-readable specification governing every [agent](@/glossary/agent.md), [command](@/glossary/command.md), pipeline, policy, and adapter on the platform — 1,110 agent definitions (~70 runtime), 231 commands, all introspectable.

[AIAD](@/glossary/aiad.md) is the platform's specification format for defining [agents](@/glossary/agent.md), [commands](@/glossary/command.md), pipelines, policies, and adapters. Every agent is defined in a YAML file under `.aiad/agents/` with structured metadata including its name, [domain classification](@/glossary/agent-tier.md), [authority level (L1 through L5)](@/glossary/authority-level.md), available tools and capabilities, behavioural rules, input/output contracts, and compliance requirements with the [NO MERCY / NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine.

The standard enables machine-readable agent definitions that the platform's runtime can introspect, validate, and enforce. There are currently 552 [AIAD-defined agents](@/registry/agents.md) and 228 [AIAD-defined commands](@/registry/commands.md) across the platform. The AIAD auto-indexer (`./.aiad/bin/aiad index`) maintains a registry that keeps all agent and command metadata synchronized; the resulting catalog is exposed both at `/registry/agents/` and `/registry/commands/`, and is queryable via the [agent registry API](@/api/agents-list.md).

The AIAD standard is **vendor-neutral and polyglot** — it does not assume a particular [LLM](@/glossary/ai-model.md) vendor or a particular runtime. The current implementation runs on Elixir/BEAM, but the spec format would survive a re-implementation in another language.

**Related** · [#q-create-agent](#q-create-agent) · [#q-create-command](#q-create-command) · [#q-skills-vs-commands](#q-skills-vs-commands) · [Capabilities: AIAD Standard](@/capabilities/aiad-standard.md) · [Glossary: AIAD](@/glossary/aiad.md)

### 2.5 How does the storage adapter architecture work? {#q-storage}

**TL;DR** · A [behaviour-based adapter pattern](@/glossary/adapter-pattern.md) (`PrismaticStorage.Adapter`) that routes every read/write through a uniform interface; current adapters: [ETS](@/glossary/ets.md), [Ecto](@/glossary/ecto.md)/[PostgreSQL](@/glossary/postgresql.md), [Meilisearch](@/glossary/meilisearch.md), [KuzuDB](@/glossary/kuzudb.md), [Redis](@/glossary/redis.md).

The storage layer implements a [behaviour-based adapter pattern](@/glossary/adapter-pattern.md) through the `PrismaticStorage.Adapter` [behaviour](@/glossary/behaviour.md). All storage operations — `store/3`, `fetch/2`, `delete/2`, `list/2` — route through this uniform interface regardless of the underlying backend. The platform currently implements five adapters:

| Adapter | Use case | Latency | Persistence |
|---------|----------|---------|-------------|
| [ETS](@/glossary/ets.md) | In-memory caching, hot lookups | Microseconds | Process lifetime |
| [Ecto](@/glossary/ecto.md)/[PostgreSQL](@/glossary/postgresql.md) | Relational data, [ACID transactions](@/glossary/acid-transactions.md) | Milliseconds | Durable |
| [Meilisearch](@/glossary/meilisearch.md) | Full-text search, typo tolerance | Sub-50 ms | Durable index |
| [KuzuDB](@/glossary/kuzudb.md) | Graph queries (ownership, relationship) | Milliseconds | Durable |
| [Redis](@/glossary/redis.md) | Distributed cache, rate limiting | Sub-ms (network) | Optional persist |

Domain code never references a specific backend directly; it calls the adapter protocol, and the configuration determines which implementation handles the request. This makes it possible to swap storage backends without changing any domain logic. See the [storage architecture deep dive](@/architecture/storage-adapters.md) and [Academy: Storage Patterns](@/academy/storage-patterns.md) for implementation walkthroughs.

**Related** · [#q-postgres-kuzu](#q-postgres-kuzu) · [#q-storage](#q-storage) · [Architecture: Storage Adapters](@/architecture/storage-adapters.md) · [Glossary: Adapter Pattern](@/glossary/adapter-pattern.md)

### 2.6 How does supervision work in practice? {#q-supervision}

**TL;DR** · OTP supervision trees with `:one_for_one` strategies isolate failures; every [GenServer](@/glossary/genserver.md) has a defined restart policy; supervisor crash propagates to the [application](@/glossary/application.md) boundary, never further.

Each Prismatic [umbrella application](@/glossary/umbrella.md) has its own [supervision tree](@/architecture/supervision-trees.md). The top-level [Application](@/glossary/application.md) module starts one or more supervisors, which in turn supervise [GenServers](@/glossary/genserver.md), [DynamicSupervisors](@/glossary/genserver.md), [Tasks](@/glossary/genserver.md), and [Registries](@/glossary/agent-registry.md). The most common restart strategies in use:

- **`:one_for_one`** — only the failing child restarts. Used for siblings whose failures are independent.
- **`:one_for_all`** — every sibling restarts when one fails. Used when children share state that becomes inconsistent on partial failure.
- **`:rest_for_one`** — restart the failing child and every child started after it. Used for ordered initialization chains.

The platform standardizes on `:one_for_one` at the application top level so that a failure in one app's tree never propagates to another app. Within a tree, more aggressive strategies are used where consistency is paramount. For full background see [Academy: OTP Fundamentals](@/academy/otp-fundamentals.md) and [Lab: Architecture Validation](@/lab/architecture-validation.md).

**Related** · [#q-elixir-choice](#q-elixir-choice) · [#q-umbrella-vs-microservices](#q-umbrella-vs-microservices) · [Architecture: Supervision Trees](@/architecture/supervision-trees.md)

### 2.7 What is Phoenix PubSub used for? {#q-pubsub}

**TL;DR** · A built-in distributed event bus connecting agents, [LiveView](@/architecture/phoenix-liveview.md) processes, and the audit pipeline; same broadcast API works in single-node and clustered deployments.

[Phoenix PubSub](@/architecture/pubsub.md) is the platform's in-process and inter-node event broadcast mechanism. [Agents](@/glossary/agent.md) emit telemetry and domain events on named topics; [LiveView](@/architecture/phoenix-liveview.md) processes subscribe to the topics they need to render in real time; the [audit pipeline](@/glossary/audit-trail.md) subscribes to all state-changing topics for [event sourcing](@/architecture/event-sourcing.md). The platform uses PubSub topics that combine a domain prefix and an entity identifier — for example, `perimeter:scan:#{scan_id}` — so subscribers can fan out by entity granularity without spamming unrelated processes.

PubSub also forms the substrate for [`/mycelialize`](@/commands/mycelialize.md) cross-domain pattern propagation: when a pattern emerges in one domain, the relevant orchestrator broadcasts on a `mycelium:emergence:#{pattern_id}` topic, and other domains can subscribe to attempt local application.

**Related** · [#q-supervision](#q-supervision) · [#q-telemetry](#q-telemetry) · [Architecture: PubSub](@/architecture/pubsub.md)

### 2.8 How are PostgreSQL and KuzuDB combined? {#q-postgres-kuzu}

**TL;DR** · [PostgreSQL](@/glossary/postgresql.md) holds canonical entity records and [transactional state](@/glossary/acid-transactions.md); [KuzuDB](@/glossary/kuzudb.md) holds the [relationship graph](@/dd/graph-analysis.md) computed from those records. Updates flow Postgres → KuzuDB via change capture.

The platform combines [PostgreSQL](@/glossary/postgresql.md) and [KuzuDB](@/glossary/kuzudb.md) in a hybrid relational-graph model. Postgres holds the canonical entity records — companies, persons, domains, emails, IPs — with their attributes, history, and transactional consistency. KuzuDB holds the relationship graph: ownership chains, director networks, address co-occurrence, infrastructure adjacency. Updates to canonical Postgres rows trigger relationship recomputation in KuzuDB through an event-sourced change-data-capture pipeline.

This split lets the platform serve two access patterns at appropriate speed: SQL [aggregations](@/glossary/aggregation.md) and pivot tables run against Postgres, while traversal queries ("show me every Czech company sharing a director with target X within three hops") run against KuzuDB. The [DD case-management](@/dd/case-management.md) workflow uses both: entity summary cards pull from Postgres, the visualization graph pulls from KuzuDB.

**Related** · [#q-storage](#q-storage) · [#q-storage](#q-storage) · [DD: Graph Analysis](@/dd/graph-analysis.md) · [Architecture: PostgreSQL + KuzuDB](@/architecture/postgresql-kuzudb.md)

---

## 3. Capabilities and Features / Schopnosti a funkce

These questions cover the platform's intelligence gathering, security assessment, and AI orchestration capabilities.

### 3.1 What OSINT capabilities does the platform provide? {#q-osint}

**TL;DR** · 121+ [OSINT](@/glossary/osint.md) source adapters covering Czech registries, global threat feeds, sanctions lists, and crypto/blockchain — all behind a unified adapter interface with circuit-breaker fallback.

The platform integrates 121+ [intelligence sources](@/dd/osint-integration.md) organized across multiple categories. **Czech government registries** include [ARES](@/glossary/_index.md) (business register), [Justice.cz](@/glossary/_index.md) (commercial register), RZP (trade licensing), the Insolvency Register, ČÚZK (land registry), CEDR (subsidies database), and ČNB (central bank data), among others — see [/dd/czech-registries/](@/dd/czech-registries.md) for the full list. **Global intelligence sources** include [Shodan](@/glossary/shodan.md), [Censys](@/glossary/censys.md), VirusTotal, AbuseIPDB, [GreyNoise](@/glossary/greynoise.md), and specialized threat feeds. **Sanctions screening** covers OFAC SDN (US Treasury), the EU Consolidated Sanctions List, and UN Security Council sanctions with fuzzy entity matching.

All sources implement a [standard adapter interface](@/glossary/adapter-pattern.md) enabling hot-swapping, unified error handling, and [circuit breaker](@/glossary/_index.md) protection. When a primary source fails, the system automatically falls to alternatives and then to cached data, maintaining continuous intelligence gathering even during multi-source outages. The full toolbox is browseable interactively at [/hub/osint/](@/hub/osint.md) and exposed through the [OSINT engines command](@/commands/osint-engines.md).

**Related** · [#q-ma-dd](#q-ma-dd) · [#q-czech-registries](#q-czech-registries) · [#q-easm](#q-easm) · [DD: OSINT Integration](@/dd/osint-integration.md) · [Glossary: OSINT](@/glossary/osint.md)

### 3.2 What is the Perimeter (EASM) module? {#q-easm}

**TL;DR** · [Prismatic Perimeter](@/glossary/prismatic-perimeter.md) is the platform's [External Attack Surface Management](@/glossary/easm.md) capability — A–F security ratings on a 300-900 scale, automated asset discovery, and [NIS2](@/glossary/nis2.md)/[ZKB](@/glossary/zkb.md) compliance assessment. Comparable to BitSight and SecurityScorecard.

[Prismatic Perimeter](@/glossary/prismatic-perimeter.md) is the platform's [External Attack Surface Management](@/capabilities/easm.md) capability, designed to compete with commercial products like BitSight, Black Kite, and SecurityScorecard. It provides:

- **A–F security ratings** computed on a 300–900 numeric scale, exposed via [`/api/v1/perimeter/rating`](@/api/perimeter-rating.md).
- **Automated asset discovery** across domains, IP addresses, TLS certificates, cloud resources, and exposed services — see [`/api/v1/perimeter/discover`](@/api/perimeter-discover.md) and [Lab: EASM Discovery](@/lab/easm-discovery.md).
- **Compliance assessment** against the [NIS2 Directive (EU 2022/2555)](@/glossary/nis2.md) and [ZKB (Czech Cybersecurity Act 264/2025 Sb.)](@/glossary/zkb.md), at [`/api/v1/perimeter/compliance`](@/api/perimeter-compliance.md).

Ratings are evidence-based with confidence levels attached to each finding. The module exposes a real-time [LiveView dashboard](@/architecture/phoenix-liveview.md) at `/perimeter` with sub-pages for asset inventory, compliance assessment, and the advanced EASM view. For developer integration patterns, see [Academy: EASM Development](@/academy/easm-development.md).

**Related** · [#q-osint](#q-osint) · [#q-nis2-zkb](#q-nis2-zkb) · [#q-nis2-zkb](#q-nis2-zkb) · [Capabilities: EASM](@/capabilities/easm.md) · [Glossary: EASM](@/glossary/easm.md)

### 3.3 What are color teams and how do they operate? {#q-color-teams}

**TL;DR** · Six adversarial-defensive teams (Gray, [Red](@/glossary/red-team.md), [Blue](@/glossary/blue-team.md), [Purple](@/glossary/purple-team.md), [White](@/glossary/white-team.md), [Black](@/glossary/black-team.md)) totalling 20 specialized agents; safety protocols enforce sandboxed synthetic data only.

The platform implements six color-coded security teams with 20 specialized agents (deep dive at [/capabilities/color-teams/](@/capabilities/color-teams.md)):

| Team | Agents | Role | Mode |
|------|--------|------|------|
| [Gray](@/glossary/gray-team.md) | 3 | Boundary exploration, edge case discovery | Read-only |
| [Red](@/glossary/red-team.md) | 4 | Adversarial simulation, [epistemic attack primitives](@/glossary/adversarial-simulation.md) | Sandboxed, synthetic data only |
| [Blue](@/glossary/blue-team.md) | 4 | Defensive posture, evidence synthesis, [drift detection](@/glossary/anomaly-detection.md) | Active monitoring |
| [Purple](@/glossary/purple-team.md) | 4 | Red-Blue feedback closure, regression-trap detection | Coordinator |
| [White](@/glossary/white-team.md) | 3 | Constructive verification, [property-based testing](@/glossary/assertion.md), [Lean 4](@/glossary/lean4.md) proofs | Verifier |
| [Black](@/glossary/black-team.md) | 2 | Abstract threat modelling, no executable content | Maximum isolation |

The Red team's five [epistemic attack primitives](@/glossary/adversarial-simulation.md) — truth distortion, confidence manipulation, signal poisoning, drift induction, and salience hijacking — execute exclusively in sandboxed environments with synthetic data only. The Black team operates under maximum isolation, producing abstract threat models without ever generating executable content. All teams operate under strict safety protocols: no real data, no network access for Red/Black operations, and automated ethics checks every 10–15 seconds.

The deeper team-level documentation lives at [/teams/red/](@/teams/red.md), [/teams/blue/](@/teams/blue.md), [/teams/purple/](@/teams/purple.md), [/teams/gray/](@/teams/gray.md), [/teams/white/](@/teams/white.md), and [/teams/black/](@/teams/black.md). Color-team simulation experiments run at [Lab: Color Team Simulation](@/lab/color-team-simulation.md).

**Related** · [#q-nabla](#q-nabla) · [#q-nabla](#q-nabla) · [#q-red-deep-dive](#q-red-deep-dive) · [Capabilities: Color Teams](@/capabilities/color-teams.md) · [Academy: Color Team Security](@/academy/color-team-security.md)

### 3.4 What is NABLA Infinity and the Trinity Gate? {#q-nabla}

**TL;DR** · [NABLA Infinity (∇∞)](@/glossary/nabla-infinity.md) is the platform's epistemic framework with seven non-negotiable axioms; the [Trinity Gate](@/glossary/trinity-gate.md) is the three-layer validation barrier that every belief must pass before it can influence a decision.

[NABLA Infinity](@/glossary/nabla-infinity.md) is the platform's epistemic framework governing how beliefs are formed, validated, and propagated through the system. It enforces seven non-negotiable [axioms](@/glossary/axiom.md):

1. **Signal Plurality** — minimum two independent signals for any belief.
2. **Contradiction Evidence** — both sides of conflicts must be preserved.
3. **Absence Informative** — missing signals are tracked as evidence.
4. **Time Decay** — mandatory timestamps on all data.
5. **Unknown Valid** — "I don't know" is an acceptable and honest response.
6. **Source Independence** — independent sources receive higher weight.
7. **Provenance Mandatory** — all beliefs must be traceable to their origin.

The [Trinity Gate](@/glossary/trinity-gate.md) is a three-layer validation barrier that every belief must pass before influencing decisions:

- **Structural Consistency** — graph-theoretic validation.
- **Logical Consistency** — rule-based evaluation.
- **Formal Necessity** — modal logic verification with optional [Lean 4](@/glossary/lean4.md) proof.

If any gate fails, the operation is halted for review. Together, NABLA + Trinity power the [QEVE](@/glossary/qeve.md) (Quantified Epistemic Verification Engine) that translates AI-grade scores into legally defensible conclusions — see the [QEVE deep dive](@/about/qeve-deep-dive.md).

**Related** · [#q-color-teams](#q-color-teams) · [#q-ai-drift](#q-ai-drift) · [#q-quality-score](#q-quality-score) · [Capabilities: NABLA Axioms](@/capabilities/nabla-axioms.md) · [Glossary: NABLA Infinity](@/glossary/nabla-infinity.md)

### 3.5 How does the AI Drift detection system work? {#q-ai-drift}

**TL;DR** · The `ai_drift` application monitors [AI](@/glossary/artificial-intelligence.md)-assisted decisions for statistical drift using [Kolmogorov–Smirnov](@/glossary/_index.md) and [Cramér–von Mises](@/glossary/_index.md) tests; alerts fire on distribution shift; a governance registry tracks every AI-influenced decision.

The AI Drift module (application `ai_drift`) monitors [AI](@/glossary/artificial-intelligence.md)-assisted decisions for statistical drift from established baselines. It uses [Kolmogorov–Smirnov](@/glossary/_index.md) and [Cramér–von Mises](@/glossary/_index.md) statistical tests to detect when the distribution of AI outputs has shifted significantly from the baseline distribution. When drift is detected, the system generates alerts through configurable channels (webhooks, [PubSub](@/architecture/pubsub.md) events, dashboard notifications), logs the drift event with full [provenance](@/glossary/audit-trail.md), and can trigger automatic baseline recomputation.

The module includes a [governance decision registry](@/glossary/automated-decision-making.md) for tracking which AI-influenced decisions were made and their outcomes over time. This is particularly relevant for compliance contexts (e.g., the EU AI Act and NIS2 reporting) where organizations must demonstrate that AI systems are operating within expected parameters. Sub-threshold drift detection is studied in detail at [Lab: Drift Detection](@/lab/drift-detection.md).

**Related** · [#q-nabla](#q-nabla) · [#q-quality-score](#q-quality-score) · [Capabilities: Real-Time Monitoring](@/capabilities/real-time-monitoring.md) · [Lab: Drift Detection](@/lab/drift-detection.md)

### 3.6 Does the platform support M&A due diligence? {#q-ma-dd}

**TL;DR** · Yes — `/ma-create`, `/ma-analyze`, `/ma-report` are the M&A-specific commands; the [Czech registry suite](@/dd/czech-registries.md) plus [graph analysis](@/dd/graph-analysis.md) plus [triple verification](@/dd/methodology.md) is the differentiator over generic DD tools.

Yes. The platform's [M&A intelligence capability](@/capabilities/ma-intelligence.md) automates significant parts of pre-LOI [due diligence](@/glossary/due-diligence.md). The workflow runs from target identification through entity normalization, [beneficial-ownership](@/glossary/beneficial-ownership.md) traversal in [KuzuDB](@/glossary/kuzudb.md), [sanctions screening](@/dd/methodology.md), [Czech registry](@/dd/czech-registries.md) deep dive (ARES, Justice.cz, ISIR, RZP, ČÚZK), risk scoring, and report generation. Commands [`/ma-create`](@/commands/ma-create.md), [`/ma-analyze`](@/commands/ma-analyze.md), [`/ma-report`](@/commands/ma-report.md), and [`/ma-status`](@/commands/ma-status.md) drive the lifecycle; the [`/ma-dashboard`](@/commands/ma-dashboard.md) command surfaces an interactive deal view.

[Triple-verification methodology](@/dd/methodology.md) requires every finding to be corroborated across independent sources before it earns a place in the final report — this is the [NABLA](@/glossary/nabla-infinity.md) Signal Plurality axiom expressed at the workflow level. Risk scores are produced on a [seven-dimensional rubric](@/dd/risk-assessment.md) with A–F grades on a 300–900 numeric scale, mirroring the [Perimeter](@/glossary/easm.md) approach.

**Related** · [#q-osint](#q-osint) · [#q-czech-registries](#q-czech-registries) · [#q-ma-dd](#q-ma-dd) · [Executive: M&A Automation](@/executive/ma-automation.md) · [DD: M&A Workflow](@/dd/ma-due-diligence.md)

### 3.7 What is the Academy and how does it relate to the platform? {#q-academy}

**TL;DR** · [`/academy/`](@/academy/_index.md) is the interactive learning system — 18 hands-on courses from "Getting Started" through formal verification and EASM development, each tied to working code in `apps/prismatic_academy/`.

The [Academy](@/academy/_index.md) is the platform's interactive learning system, implemented as a `PrismaticAcademy.Topic` [behaviour](@/glossary/behaviour.md) under `apps/prismatic_academy/` with content rendered through [LiveView](@/architecture/phoenix-liveview.md). It currently hosts 18 courses spanning [Getting Started](@/academy/getting-started.md), [Building Your First Autonomous Agent](@/academy/first-agent.md), [The AIAD Standard Explained](@/academy/aiad-standard.md), [Multi-Agent Orchestration Patterns](@/academy/agent-orchestration.md), [Decision Core Fundamentals](@/academy/decision-core-fundamentals.md), [API Integration](@/academy/api-integration.md), [Development Workflow & CI/CD](@/academy/development-workflow.md), [OTP Fundamentals](@/academy/otp-fundamentals.md), [Storage Patterns](@/academy/storage-patterns.md), [Building LiveView Dashboards](@/academy/liveview-dashboards.md), [Color Team Security](@/academy/color-team-security.md), [DD Investigation Techniques](@/academy/dd-investigation.md), [Quality Standards](@/academy/quality-standards.md), [Applying NABLA Infinity Axioms](@/academy/nabla-infinity-guide.md), [Self-Evolving Agent Ecosystems](@/academy/evolution-patterns.md), [Formal Verification with Lean 4](@/academy/formal-verification-guide.md), [Building EASM Features](@/academy/easm-development.md), and [Monte Carlo Fundamentals](@/academy/monte-carlo-fundamentals.md).

Each topic interconnects with the [glossary](@/glossary/_index.md) and the experimental [Lab](@/lab/_index.md), so a reader can move from a definition in the glossary to a course in the Academy to an experiment in the Lab to the production code in `apps/`. The [KNOW](#q-doctrine-overview) doctrine pillar requires this triad — glossary, Academy, Lab — for every significant module.

**Related** · [#q-getting-started](#q-getting-started) · [#q-doctrine-overview](#q-doctrine-overview) · [Academy index](@/academy/_index.md) · [Glossary index](@/glossary/_index.md)

---

## 4. Development and Workflow / Vývoj a pracovní postup

These questions address how developers work with the platform, run tests, and contribute code.

### 4.1 How do I get started with the platform? {#q-getting-started}

**TL;DR** · Clone, install Elixir 1.19+/OTP, `just setup`, `just serve` — production-grade dev server with quality gates and sub-250 ms page loads. Full path documented in [`/about/for-developers/`](@/about/for-developers.md).

The basic setup sequence is: clone the repository, install [Elixir](@/glossary/elixir.md) 1.19+ and [Erlang/OTP](@/glossary/otp.md), then run `mix deps.get` to fetch dependencies, `mix compile` to build the platform (approximately 45 seconds for a clean build), and `mix test` to execute the test suite. The platform requires [PostgreSQL](@/glossary/postgresql.md) for persistent storage and optionally [Redis](@/glossary/redis.md) and [Meilisearch](@/glossary/meilisearch.md) for full capabilities.

The repository ships a comprehensive [`justfile`](https://github.com/korczis/prismatic-platform/blob/main/justfile) — preferred over raw `mix` commands. Key recipes:

- **`just setup`** — complete environment setup.
- **`just serve`** — development server (port 4000, sub-250 ms page load target per [PERF doctrine](#q-doctrine-overview)).
- **`just quality`** — full quality-gate enforcement (mandatory before commit).
- **`just test`** — full test suite + coverage.
- **`just deploy-validate staging`** — deploy + post-deploy validation.

For codebase exploration, the platform provides `mix git_trees` (or the faster shell script `./scripts/git-trees.sh`) which operates approximately 100× faster than standard `find` commands on the 15,000+ file repository. Individual applications can be compiled and tested in isolation with `mix test apps/prismatic_perimeter`. The [Academy: Getting Started](@/academy/getting-started.md) course walks through the sequence interactively.

**Related** · [#q-create-agent](#q-create-agent) · [#q-quality-gates](#q-quality-gates) · [#q-deployment](#q-deployment) · [About: For Developers](@/about/for-developers.md) · [Academy: Getting Started](@/academy/getting-started.md)

### 4.2 How do I create a new AIAD agent? {#q-create-agent}

**TL;DR** · Drop a YAML file under `.aiad/agents/`, run `./.aiad/bin/aiad index`, the runtime auto-registers it. Every agent must include the [NMND](#q-nmnd) compliance block.

Create a YAML file under `.aiad/agents/` following the [`agent-spec`](@/glossary/agent-module.md) schema. The file must define the agent's name, description, [domain classification](@/glossary/agent-tier.md), [authority level (L1–L5)](@/glossary/authority-level.md), available tools and capabilities, behavioural rules, input/output contracts, and [NMND](@/glossary/no-mercy-no-doubts.md) enforcement compliance block. After creating the file, run `./.aiad/bin/aiad index` to update the [agent registry](@/registry/agents.md). The platform will automatically discover and validate the new agent definition at the next boot. Every agent must include the mandatory enforcement block declaring compliance with the [NO MERCY / NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine.

The interactive [Academy: First Agent](@/academy/first-agent.md) course walks through this end-to-end with a concrete OSINT-collector example.

**Related** · [#q-aiad](#q-aiad) · [#q-create-command](#q-create-command) · [#q-skills-vs-commands](#q-skills-vs-commands) · [Academy: First Agent](@/academy/first-agent.md) · [Glossary: AIAD Agent](@/glossary/aiad-agent.md)

### 4.3 How do I add a new command to the platform? {#q-create-command}

**TL;DR** · Same AIAD pattern: YAML under `.aiad/commands/`, run the indexer, command becomes available globally. 231 commands currently registered.

Commands follow the same [AIAD standard](@/glossary/aiad.md) as agents. Create a YAML file under `.aiad/commands/` following the `command-spec` schema, defining the command's name, syntax, description, parameters, execution logic, and authorization requirements. Run `./.aiad/bin/aiad index` to register it. Commands can be invoked through the platform's [command interface](@/glossary/command.md) and are discoverable through the [command registry](@/registry/commands.md) at `.claude/COMMAND_REGISTRY.md`.

> ℹ **Note** · Commands and skills are different concepts — see [#q-skills-vs-commands](#q-skills-vs-commands) for disambiguation. The 228-command registry counts AIAD commands; Claude Code skills are tracked separately.

**Related** · [#q-create-agent](#q-create-agent) · [#q-skills-vs-commands](#q-skills-vs-commands) · [Glossary: Command](@/glossary/command.md)

### 4.4 What is the testing strategy? {#q-testing}

**TL;DR** · Multi-layer (unit + property + integration + E2E + performance benchmarks); 6,500+ test files under [TACH doctrine](#q-tach); every bug fix requires a regression test under [NMND](#q-nmnd).

The platform uses a multi-level testing approach with 6,500+ test files. Unit tests use [ExUnit](@/glossary/_index.md) with the [Arrange-Act-Assert](@/glossary/_index.md) pattern. [Property-based testing](@/glossary/assertion.md) discovers edge cases through random input generation. Integration tests run against real database instances rather than mocks. End-to-end tests validate complete workflows using [Wallaby](@/glossary/_index.md) and [Playwright](@/glossary/_index.md) across [Phoenix LiveView](@/architecture/phoenix-liveview.md). The test suite is organized into three phases: Phase 1 (Workflow/Step tests), Phase 2 (Storage/Web/Agent tests), and Phase 3 (E2E tests).

Every bug fix requires mandatory regression tests following a strict protocol: identify the root cause, create a test that fails with unfixed code, apply the fix, verify the test passes. Commits are blocked without compliance — this is the [TACH](#q-tach) and [NMND](#q-nmnd) doctrines acting in tandem. The [`--no-verify`](@/glossary/no-mercy.md) flag is **forbidden**.

**Related** · [#q-quality-gates](#q-quality-gates) · [#q-tach](#q-tach) · [#q-nmnd](#q-nmnd) · [Capabilities: Regression Tests](@/capabilities/regression-tests.md) · [Academy: Quality Standards](@/academy/quality-standards.md)

### 4.5 How do quality gates work? {#q-quality-gates}

**TL;DR** · Pre-commit blocks 8 doctrine pillars; CI enforces 17. Quality Floor Guardian escalates from OPTIMAL → WARNING → CRITICAL → EMERGENCY when scores degrade.

[Quality gates](@/capabilities/quality-gates.md) are automated pre-commit checks that all must pass before any code can be merged. The gate sequence includes: zero compilation warnings (enforced with `--warnings-as-errors`), [Credo](@/glossary/credo.md) strict mode compliance (all checks must pass), [Dialyzer](@/glossary/dialyzer.md) type analysis (full PLT verification), test suite passage, coverage requirements, and zero [Quality Debt Points](@/glossary/quality-dna.md).

The [Quality Floor Guardian](@/capabilities/autonomous-self-healing.md) monitors these metrics continuously with four escalation levels:

| Level | Range | Action |
|-------|-------|--------|
| OPTIMAL | 100% | Monitor only |
| WARNING | 98-99% | Alert and investigate |
| CRITICAL | 95-98% | Auto-evolution trigger |
| EMERGENCY | <95% | Block commits and escalate |

The platform currently maintains a perfect 22-pillar doctrine compliance across all quality domains with zero violations. See [#q-doctrine-overview](#q-doctrine-overview) for the full pillar list, and [`mix health.score`](@/api/health.md) for the live metric.

**Related** · [#q-quality-score](#q-quality-score) · [#q-nmnd](#q-nmnd) · [#q-doctrine-overview](#q-doctrine-overview) · [Capabilities: Quality Gates](@/capabilities/quality-gates.md) · [Glossary: Quality DNA](@/glossary/quality-dna.md)

### 4.6 What is /archer-supreme and when do I use it? {#q-archer}

**TL;DR** · [`/archer-supreme`](@/commands/archer-supreme.md) is the strict-quality multi-agent orchestrator for impossible missions: parallel agent dispatch, mandatory health-aware checks, no [`--no-verify`](@/glossary/no-mercy.md) escape hatches, full context preservation.

[ARCHER SUPREME](@/glossary/archer-supreme.md) is the platform's ultimate-authority orchestration command for missions that demand zero-error completion under strict quality enforcement. Invocations decompose the mission into 2–4 parallel investigation tracks, dispatch them as concurrent [agent calls](@/glossary/agent-orchestration.md), synthesise the results, execute, and validate — all under mandatory [doctrine](#q-doctrine-overview) compliance. Pre-mission and post-mission [health checks](@/api/health.md) are part of the protocol, so feature work is gated on system stability.

Use `/archer-supreme` when the mission is either large (multi-file, multi-app), high-risk (touches infrastructure or doctrine), or "impossible" (the user has framed it as so). For routine multi-step work, prefer the lighter-weight [`/mycelialize`](@/commands/mycelialize.md) which favours emergent multi-agent coordination over strict enforcement.

**Related** · [#q-mycelialize](#q-mycelialize) · [#q-quality-gates](#q-quality-gates) · [#q-doctrine-overview](#q-doctrine-overview) · [Glossary: ARCHER SUPREME](@/glossary/archer-supreme.md)

### 4.7 What is /mycelialize? {#q-mycelialize}

**TL;DR** · [`/mycelialize`](@/commands/mycelialize.md) is the default multi-agent orchestrator — biological-pattern-inspired emergence, network healing, cross-domain pattern propagation. Recommended for ~95% of tasks.

[`/mycelialize`](@/commands/mycelialize.md) is the platform's recommended orchestration command for AI-assisted multi-agent work. It applies a biological mycelium metaphor: when a useful pattern emerges in one domain, the orchestrator detects it, broadcasts via [PubSub](@/architecture/pubsub.md), and other domains attempt local propagation. Variants include [`/mycelialize-living`](@/commands/mycelialize-living.md) (live AST + introspection), [`/mycelialize-formal`](@/commands/mycelialize-formal.md) ([Lean 4](@/glossary/lean4.md) + Prolog formalisation), and [`/mycelialize-enforced`](@/commands/mycelialize-enforced.md) (QDP-strict mode).

The [Lab: Mycelial Propagation](@/lab/mycelial-propagation.md) experiment tracks success rates of cross-domain pattern transfer over time.

**Related** · [#q-archer](#q-archer) · [#q-mycelialize](#q-mycelialize) · [Lab: Mycelial Propagation](@/lab/mycelial-propagation.md)

---

## 5. Quality and Compliance / Kvalita a soulad

These questions address the platform's quality-enforcement philosophy, compliance capabilities, and operational standards.

### 5.1 What does "NO MERCY, NO DOUBTS" mean in practice? {#q-nmnd-practice}

**TL;DR** · [NMND](@/glossary/no-mercy-no-doubts.md) = zero placeholders, zero stubs, zero TODOs in `lib/`; full investigation before action; evidence backing for every claim; `--no-verify` forbidden.

[NO MERCY / NO DOUBTS](@/glossary/no-mercy-no-doubts.md) is the platform's universal doctrine governing all development and operational decisions.

**NO MERCY** enforces zero tolerance for incomplete implementations, untested code, quality violations, stubs, mocks, placeholders, TODOs, or FIXMEs. Every line of code must be production-ready from the moment of creation. All [quality gates](@/capabilities/quality-gates.md) must pass before any merge. Bug fixes without [regression tests](@/capabilities/regression-tests.md) are rejected. The `--no-verify` flag is absolutely forbidden.

**NO DOUBTS** requires full investigation before action, decisive execution once a decision is made, evidence backing for every claim (through tests, benchmarks, or [Lean 4 verification](@/glossary/lean4.md)), and validated results with no unvalidated claims or unchecked outputs. Violations are classified from L1 (minor deviation, warning plus immediate correction) through L4 (doubt-compromised, rejection plus supreme review).

In practice: a developer writing a stub function will be blocked at pre-commit by the NMND grep-scan; a `lib/` file containing `TODO:` will block the commit; a bug fix without a regression test will block the commit; an answer to a customer question that cannot be evidenced from the codebase or telemetry is treated as a [doubt violation](@/capabilities/no-doubts.md) and rolled back.

**Related** · [#q-nmnd](#q-nmnd) · [#q-quality-gates](#q-quality-gates) · [#q-doctrine-overview](#q-doctrine-overview) · [Capabilities: No Mercy](@/capabilities/no-mercy.md) · [Capabilities: No Doubts](@/capabilities/no-doubts.md)

### 5.2 What is the platform's quality score and how is it measured? {#q-quality-score}

**TL;DR** · Composite over 13 domains, doctrine-enforced target, computed dynamically by [`mix health.score`](@/api/health.md) and persisted in [`.claude/quality-dna/current-state.json`](@/glossary/quality-dna.md) — no hand-edited numbers (NCLB).

The platform maintains a 22-pillar doctrine compliance measured across 13 domains: [Dialyzer](@/glossary/dialyzer.md) (type analysis), [Credo](@/glossary/credo.md) (code quality), Compilation (zero warnings), DateTime Precision, Guard Functions, [@impl](@/glossary/_index.md) Coverage, [Memory Safety](@/capabilities/quality-gates.md), [Performance](@/glossary/_index.md), [Regression Prevention](@/capabilities/regression-tests.md), Timing Patterns, TODO Management, [Typespec Coverage](@/glossary/api-versioning.md), and Unsafe Map Access. Each domain must show zero violations for the score to remain at 100.

The [Quality DNA system](@/glossary/quality-dna.md) (`.claude/quality-dna/current-state.json`) persists quality metrics across development sessions, enabling trend analysis and regression detection over time. Counts are dynamic — the [NCLB doctrine pillar](#q-doctrine-overview) forbids hardcoded values and requires every claim to be evidenced from the live codebase via [`mix truth.report`](@/glossary/quality-dna.md) and friends.

**Related** · [#q-quality-gates](#q-quality-gates) · [#q-nmnd](#q-nmnd) · [#q-doctrine-overview](#q-doctrine-overview) · [Glossary: Quality DNA](@/glossary/quality-dna.md)

### 5.3 How does the platform handle NIS2 and ZKB compliance? {#q-nis2-zkb}

**TL;DR** · The [Perimeter compliance engine](@/api/perimeter-compliance.md) maps controls to [NIS2](@/glossary/nis2.md) (EU 2022/2555) and [ZKB](@/glossary/zkb.md) (Czech Cybersecurity Act 264/2025 Sb.); generates gap analysis, compliance scores, and remediation guidance.

> ⚠ **Regulatory disclaimer** · Compliance assessments produced by the platform are decision-support outputs, not legal advice. Final compliance certification requires sign-off from a qualified legal/compliance professional and is a customer responsibility.

The Perimeter [compliance engine](@/capabilities/compliance.md) maps security controls to the requirements of the [NIS2 Directive (EU 2022/2555)](@/glossary/nis2.md) and the [Czech Cybersecurity Act (ZKB 264/2025 Sb.)](@/glossary/zkb.md). For each framework, the engine evaluates the target organization's security posture against the specified control requirements, generates [gap analysis](@/glossary/_index.md) reports identifying areas of non-compliance, computes compliance scores with confidence levels, and produces remediation guidance.

Compliance assessments can be triggered programmatically through the Elixir API (`PrismaticPerimeter.assess_compliance/2`) or through the [REST API](@/api/perimeter-compliance.md) and the [LiveView dashboard](@/architecture/phoenix-liveview.md) at `/perimeter/compliance`. Continuous re-assessment runs on a schedule and emits [PubSub events](@/architecture/pubsub.md) for any control whose status changes, enabling real-time compliance dashboards.

**Related** · [#q-easm](#q-easm) · [#q-audit](#q-audit) · [#q-doctrine-overview](#q-doctrine-overview) · [Capabilities: Compliance](@/capabilities/compliance.md) · [Glossary: NIS2](@/glossary/nis2.md)

### 5.4 What audit and traceability features exist? {#q-audit}

**TL;DR** · Immutable append-only audit log via `prismatic_audit`; [event sourcing](@/architecture/event-sourcing.md) for critical subsystems; [NABLA Provenance Mandatory](@/glossary/nabla-infinity.md) axiom extends traceability into the epistemic layer.

The platform implements immutable, append-only [audit logging](@/glossary/audit-trail.md) through the `prismatic_audit` application. Every state-changing operation produces an audit record with full provenance — who performed the action, when, from what context, and with what parameters. The [NABLA Provenance Mandatory](@/glossary/nabla-infinity.md) axiom extends this to the epistemic layer: every belief formed by the system must be traceable to its source signals.

The combination of audit logging, [event sourcing](@/architecture/event-sourcing.md) for critical subsystems, and epistemic [provenance tracking](@/glossary/audit-trail.md) provides a comprehensive traceability chain from raw intelligence signals through synthesized beliefs to the decisions and actions they inform. For audit-trail integration patterns see [Capabilities: Telemetry Integration](@/capabilities/telemetry-integration.md) and the [OTEL doctrine pillar](#q-doctrine-overview).

**Related** · [#q-nabla](#q-nabla) · [#q-telemetry](#q-telemetry) · [#q-doctrine-overview](#q-doctrine-overview) · [Architecture: Event Sourcing](@/architecture/event-sourcing.md) · [Glossary: Audit Trail](@/glossary/audit-trail.md)

### 5.5 What is the regression test protocol? {#q-regression}

**TL;DR** · Identify root cause → write a failing test → apply fix → confirm pass. Mandatory under [TACH](#q-tach) + [NMND](#q-nmnd). Bug fixes without regression tests are blocked by pre-commit.

The [regression test protocol](@/capabilities/regression-tests.md) is non-bypassable. Every bug fix must include a regression test plus a validation report following this template:

1. **Identify the root cause** — not the symptom; the underlying defect.
2. **Write a test that fails** with the unfixed code, demonstrating the bug.
3. **Apply the fix** to make the test pass.
4. **Verify the test passes** and that no other tests regress.
5. **Document the fix** in commit message with `Refs:` to the originating issue ([GITL doctrine](#q-doctrine-overview)).

The [pre-commit hook](https://github.com/korczis/prismatic-platform/tree/main/.githooks/pre-commit.d) inspects the commit set for the presence of new tests when files matching bug-fix patterns are touched; commits that look like fixes without accompanying tests are rejected. The full template lives in [.aiad/policies/](https://github.com/korczis/prismatic-platform/tree/main/.aiad/policies) under the regression doctrine.

**Related** · [#q-testing](#q-testing) · [#q-nmnd](#q-nmnd) · [#q-quality-gates](#q-quality-gates) · [Capabilities: Regression Tests](@/capabilities/regression-tests.md)

---

## 6. Doctrine Pillars / Pilíře doktríny

The platform is governed by a 19-pillar enforcement doctrine. This section defines each pillar at a level appropriate for an external reader: what it forbids, what it requires, where it is enforced, and where to find authoritative policy text.

### 6.1 What is the 19-pillar doctrine? {#q-doctrine-overview}

**TL;DR** · A list of 19 acronym-named enforcement principles (3NL, NMND, NWB, FLLM, M5M, NCLB, TACH, ZERO, PERF, SEAL, DEPS, DOCS, OTEL, GITL, KNOW, RDME, NLLB, HYGIENE, CZE) — each backed by a policy file under `.aiad/policies/`, most enforced at pre-commit and/or CI.

The doctrine is the platform's universal enforcement layer. Each pillar is named by a short acronym and backed by a policy file under [`.aiad/policies/`](https://github.com/korczis/prismatic-platform/tree/main/.aiad/policies). The matrix below shows the full set:

| Pillar | Full name | Pre-commit | CI | Note |
|--------|-----------|------------|----|----|
| **3NL** | Three-Nested-Loops Architecture | — | — | Architectural philosophy ([#q-3nl](#q-3nl)) |
| **NMND** | No Mercy, No Doubts | ✅ BLOCK | ✅ | [#q-nmnd](#q-nmnd) |
| **NWB** | No Way Back | — | ✅ | Permanent fixes, no backward-compat shims |
| **FLLM** | Flowbite LLM CSS Hygiene | advisory | ✅ | [#q-fllm](#q-fllm) |
| **M5M** | Max 5 Minutes (granular execution) | advisory | ✅ | Tasks ≤ 5 min |
| **NCLB** | No Claim Left Behind | — | ✅ BLOCK | Evidence-based stats |
| **TACH** | Total Assurance Comprehensive Hardened | ✅ BLOCK | ✅ | [#q-tach](#q-tach) |
| **ZERO** | Zero Error Runtime Operations | ✅ BLOCK | ✅ | [#q-zero](#q-zero) |
| **PERF** | Performance Engineering Runtime Fence | ✅ BLOCK | ✅ | [#q-perf](#q-perf) |
| **SEAL** | Security Enforcement Absolute Lock | ✅ BLOCK | ✅ | [#q-seal](#q-seal) |
| **DEPS** | Dependency Engineering Protection | ✅ BLOCK | ✅ | mix.exs/mix.lock hygiene |
| **DOCS** | Documentation Standard | — | ✅ BLOCK | @moduledoc + @doc + @spec required |
| **OTEL** | Observability Telemetry | — | ✅ | [#q-telemetry](#q-telemetry) |
| **GITL** | GitLab Integration & Traceability | — | ✅ | [#q-gitl](#q-gitl) |
| **KNOW** | Knowledge Coverage | — | advisory | Glossary + Academy + Lab triad |
| **RDME** | README Required In Every App | ✅ BLOCK | ✅ | Nested README scaffolding |
| **NLLB** | No Link Left Behind | — | ✅ | Broken-link scanner |
| **HYGIENE** | Repository Hygiene | ✅ BLOCK | ✅ | No `.DS_Store`, build artifacts |
| **CZE** | Czech-Language Excellence | bash hook | — | [#q-cze](#q-cze) |

**8 pillars block at pre-commit** (ZERO, SEAL, PERF, HYGIENE, NMND, TACH, DEPS, RDME); **17 pillars enforced in CI** via [`mix check.doctrines`](@/glossary/quality-dna.md) (3NL is architectural philosophy; CZE is enforced via a separate bash hook). The full text of each policy lives at [`.aiad/policies/`](https://github.com/korczis/prismatic-platform/tree/main/.aiad/policies).

> ⚠ **`--no-verify` is forbidden** · Bypassing pre-commit hooks is a direct doctrine violation and is rejected by the policy. All 19 pillars are active for every commit, with no opt-out.

**Related** · [#q-nmnd](#q-nmnd) · [#q-quality-gates](#q-quality-gates) · [Capabilities: AIAD Standard](@/capabilities/aiad-standard.md) · [.aiad/policies](https://github.com/korczis/prismatic-platform/tree/main/.aiad/policies)

### 6.2 What is the NMND pillar in detail? {#q-nmnd}

**TL;DR** · Detects TODO / FIXME / HACK / stub / placeholder patterns in `lib/` code; blocks the commit with a hard error. No exemptions.

[NMND (No Mercy, No Doubts)](@/glossary/no-mercy-no-doubts.md) is the most-cited pillar of the doctrine and pairs with TACH and ZERO to form the production-readiness floor. It is enforced as a [pre-commit grep scan](https://github.com/korczis/prismatic-platform/tree/main/.githooks/pre-commit.d) over staged files: any of the patterns `TODO`, `FIXME`, `HACK`, `XXX`, `pass`, `stub`, `placeholder` appearing in `lib/` code triggers an immediate block. Tests, scripts, and documentation are not in scope (those have their own pillars).

The pillar exists because every developer is tempted to leave "I'll come back to this later" markers — and on a 15,000-file codebase, "later" is the enemy of correctness. NMND treats half-implementations as worse than no implementation: the latter signals work-to-do, the former signals work-already-done.

**Related** · [#q-nmnd-practice](#q-nmnd-practice) · [#q-tach](#q-tach) · [#q-zero](#q-zero) · [Glossary: No Mercy, No Doubts](@/glossary/no-mercy-no-doubts.md)

### 6.3 What is the ZERO pillar? {#q-zero}

**TL;DR** · Detects 8 BEAM-specific runtime-failure anti-patterns: bare `rescue`, `String.to_atom/1` on user input, unsafe `binary_to_term/1`, unsafe map dot in HEEx, blocking `GenServer.call` in async handlers, and similar.

[ZERO (Zero Error Runtime Operations)](https://github.com/korczis/prismatic-platform/blob/main/.aiad/policies/zero-runtime-error-prevention.policy.md) prevents the BEAM-specific runtime failures that the type system cannot catch:

- **`bare rescue`** — catches everything including system exits; specific exception lists required.
- **`String.to_atom/1` on unbounded input** — atom table is finite and not GC'd; whitelist-based atom creation required.
- **`binary_to_term/1` without `:safe` opt** — code-injection vector.
- **Unsafe map dot notation in HEEx** — raises `KeyError` at render time.
- **Blocking `GenServer.call` from a `handle_info/2`** — deadlock pattern.
- **Etc.** — full list in policy.

Marker comments (`# ZERO:RESCUE_OK - reason`) above an intentionally-defensive rescue exempt that line, so the pillar can be locally suspended for justified cases like the [LiveView mount hardening pattern](https://github.com/korczis/prismatic-platform/tree/main/.aiad/policies).

**Related** · [#q-perf](#q-perf) · [#q-seal](#q-seal) · [#q-doctrine-overview](#q-doctrine-overview)

### 6.4 What is the SEAL pillar? {#q-seal}

**TL;DR** · Three-layer defense (pre-commit grep + Mix task + AST analysis) covering 12 [OWASP Top 10](@/glossary/_index.md) vulnerabilities: SQL injection, code injection, command injection, open redirect, path traversal, mass assignment, hardcoded secrets, log leakage, unsafe deserialization, insecure randomness, SSRF.

[SEAL (Security Enforcement Absolute Lock)](https://github.com/korczis/prismatic-platform/blob/main/.aiad/policies/seal-security-enforcement.policy.md) is the platform's security-doctrine pillar. It detects 12 [OWASP Top 10](@/glossary/_index.md) categories through a three-layer defense:

1. **Pre-commit grep** — fast scan of staged files for obvious patterns (string interpolation in SQL, hardcoded API keys, `Mix.shell` with user input).
2. **Mix task** — `mix seal.validate` runs deeper checks against the full codebase.
3. **AST analysis** — `mix credo` plus custom Credo checks for context-sensitive issues.

The policy gives line-level guidance for false positives, and supports `# SEAL:EXEMPT - reason` markers for justified exceptions. See also the [Capabilities: Compliance](@/capabilities/compliance.md) page and the broader [security review skill](@/about/for-security.md).

**Related** · [#q-zero](#q-zero) · [#q-perf](#q-perf) · [About: For Security](@/about/for-security.md) · [Capabilities: Compliance](@/capabilities/compliance.md)

### 6.5 What is the PERF pillar? {#q-perf}

**TL;DR** · Detects N+1 queries, unbounded queries, string concatenation in loops, list-append in loops, blocking sync calls, inefficient empty checks. Sub-250 ms page-load fence.

[PERF (Performance Engineering Runtime Fence)](https://github.com/korczis/prismatic-platform/blob/main/.aiad/policies/perf-performance-enforcement.policy.md) is the performance-discipline pillar. Static analysis at commit time detects:

- **N+1 query patterns** in [Ecto](@/glossary/ecto.md) usage.
- **Unbounded queries** missing `limit/2`.
- **String concatenation in loops** (use interpolation or `IO.iodata`).
- **List append in loops** (use prepend + reverse or `Enum.into/2`).
- **Blocking sync calls** in `GenServer.handle_call/3` without timeouts.
- **Inefficient empty checks** (`length(list) == 0` vs `list == []`).

Performance fences also enforce absolute limits: page load <250 ms, server render <100 ms, [LiveView](@/architecture/phoenix-liveview.md) mount <150 ms, [health check](@/api/health.md) <10 ms. Misses are logged via [OTEL](@/capabilities/telemetry-integration.md) and surfaced on the platform [health dashboard](@/api/health.md).

**Related** · [#q-zero](#q-zero) · [#q-telemetry](#q-telemetry) · [#q-quality-gates](#q-quality-gates)

### 6.6 What is the TACH pillar? {#q-tach}

**TL;DR** · "Total Assurance Comprehensive Hardened" — every module needs unit tests, every pure function needs property-based tests, every cross-app boundary needs an integration test, every [LiveView](@/architecture/phoenix-liveview.md) needs E2E.

[TACH](https://github.com/korczis:prismatic-platform/tree/main/.aiad/policies) requires a four-layer test pyramid for every part of the platform. The pre-commit hook flags missing tests when source files in `lib/` are added or modified without corresponding tests. The CI pipeline runs the full test suite (6,500+ files) and fails the pipeline if coverage drops below the configured floor.

Marker comments (`# TACH:EXEMPT - reason`) above a `defmodule` exempt that module, used sparingly for behaviour modules, runtime-only adapters, and modules whose coverage is delivered through their consumers' tests.

**Related** · [#q-testing](#q-testing) · [#q-regression](#q-regression) · [#q-nmnd](#q-nmnd)

### 6.7 What is the FLLM pillar? {#q-fllm}

**TL;DR** · "Flowbite LLM CSS Hygiene" — UI must use only Flowbite components and Tailwind utilities. Inline `style=` and custom CSS forbidden except via `@apply` with explicit markers.

FLLM enforces strict [design-system](@/glossary/architectural-pattern.md) compliance: every HTML/HEEx/LiveView/Zola template must use Flowbite components and Tailwind utility classes only. Inline styles, raw CSS, and ad-hoc class declarations are forbidden. The pillar exists because the platform integrates many AI-assisted UI generators, and each is tempted to invent its own CSS — FLLM forces convergence on a single well-tested design system.

Advisory in pre-commit, blocking in CI. Exemptions require `<!-- fllm-skip -->` markers in HEEx or template files.

**Related** · [#q-stack](#q-stack) · [#q-doctrine-overview](#q-doctrine-overview)

### 6.8 What is the GITL pillar? {#q-gitl}

**TL;DR** · GitLab Integration & Traceability. Conventional-commit prefixes (`feat:` / `fix:` / `refactor:` / etc.); every commit references a GitLab issue (`Refs: #123`, `Closes #456`); full traceability requirement → implementation → verification.

[GITL](https://github.com/korczis/prismatic-platform/tree/main/.aiad/policies) requires:

- **Conventional-commit prefix** on the commit subject (`feat:`, `fix:`, `refactor:`, `perf:`, `build:`, `ci:`, `style:`, `test:`, `revert:`, `docs:`, `chore:`).
- **GitLab issue reference** in the body (`Refs: #123` for in-flight, `Closes #456` for completed).
- **Subject line ≤ 72 characters**.
- **Co-author footer** for AI-assisted commits.

The `[skip-gitl]` marker bypasses the GitLab-issue requirement for routine docs/cleanup commits. The pillar pairs with [`/gitlab-sync`](@/commands/gitlab-sync.md) and [`/gitlab-mr`](@/commands/gitlab-mr.md) for the full lifecycle.

**Related** · [#q-doctrine-overview](#q-doctrine-overview) · [Glossary: GitLab CI](@/glossary/gitlab-ci.md)

### 6.9 What is the CZE pillar? {#q-cze}

**TL;DR** · Czech-Language Excellence — governance docs in Czech (cs-CZ), code/tech identifiers in English. Bilingual structure for top-level docs.

[CZE](https://github.com/korczis/prismatic-platform/blob/main/.aiad/policies/cze-czech-language-excellence.policy.md) governs the bilingual nature of the platform's documentation. The rule:

- **Default language for prose, summaries, status updates, and section headings**: Czech (cs-CZ).
- **Always English**: code identifiers, [Elixir/Phoenix idioms](@/glossary/elixir.md) (`defmodule`, `@moduledoc`, etc.), package names, log severity tokens, conventional commit prefixes, technical terms with global meaning.
- **Bilingual governance docs**: Czech headlines/rationale + English technical body for CLAUDE.md, AGENTS.md, AIAD policies, top-level READMEs.
- **Mirror the user**: if a user writes in English, reply in English. User-supplied language directive in turn always wins.

The CZE pillar runs at Level 3 STRICT for P0 paths (CLAUDE.md, AGENTS.md, README.md, AGENT_REGISTRY.md), advisory for other governance docs. Bypass markers: `[skip-cze]` per commit, `<!-- cze-skip -->` per file, `CZE_BYPASS=1` for emergency.

**Related** · [#q-doctrine-overview](#q-doctrine-overview) · [Glossary: 3NL](@/glossary/3nl.md)

---

## 7. Color-Team Security Operations / Bezpečnostní operace barevných týmů

This section deep-dives into the color-team framework introduced in [#q-color-teams](#q-color-teams).

### 7.1 What does the Red team actually do? {#q-red-deep-dive}

**TL;DR** · Adversarial simulation of [epistemic attacks](@/glossary/adversarial-simulation.md) (truth distortion, confidence manipulation, signal poisoning, drift induction, salience hijacking) — sandboxed, synthetic data only, ethics-checked every 10–15 seconds.

The [Red team](@/teams/red.md) consists of 4 specialized agents that simulate adversarial attacks against the platform's epistemic and decision-making layers. The five primitive attack patterns:

1. **Truth distortion** — inject signals that subtly bias the [NABLA Signal Plurality](@/glossary/nabla-infinity.md) computation.
2. **Confidence manipulation** — force confidence scores into ranges that bypass [Trinity Gate](@/glossary/trinity-gate.md) thresholds.
3. **Signal poisoning** — submit malformed-but-plausible source data to test downstream resilience.
4. **Drift induction** — submit decision sequences calibrated to push [AI Drift](#q-ai-drift) detection into false-negative territory.
5. **Salience hijacking** — attempt to dominate the agent's attention mechanism with crafted prompts.

All Red operations run in sandboxes with synthetic data only. The Red team has **no network access** during operations and is monitored by the [Purple team](@/teams/purple.md) for closure — every adversarial finding becomes a defensive test case.

**Related** · [#q-color-teams](#q-color-teams) · [#q-blue-deep-dive](#q-blue-deep-dive) · [#q-purple-deep-dive](#q-purple-deep-dive) · [Teams: Red](@/teams/red.md)

### 7.2 What does the Blue team do? {#q-blue-deep-dive}

**TL;DR** · Defensive posture: aggregate signals, detect [drift](#q-ai-drift), maintain [evidence synthesis](@/capabilities/intelligence-synthesis.md) pipelines, surface anomalies to the [Purple team](@/teams/purple.md) for engagement.

The [Blue team](@/teams/blue.md) consists of 4 agents responsible for the defensive side of the color-team framework. Its responsibilities:

- **Signal aggregation** — collect telemetry, alerts, and [OSINT](@/glossary/osint.md) findings into the [intelligence synthesis](@/capabilities/intelligence-synthesis.md) pipeline.
- **Drift detection** — monitor [behavioral](@/glossary/behavioral-drift.md), [adversarial](@/glossary/adversarial-drift.md), [configuration](@/glossary/configuration-drift.md), and [anomaly](@/glossary/anomaly-detection.md) drift across all monitored systems.
- **Evidence synthesis** — compose multi-source evidence into NABLA-compliant belief structures.
- **Anomaly escalation** — surface unusual findings to the [Purple team](@/teams/purple.md) for engagement-loop closure.

Blue operates in active monitoring mode, distinct from Red's sandboxed mode. Its outputs feed the [`/perimeter` LiveView dashboard](@/architecture/phoenix-liveview.md) and the [DD case management](@/dd/case-management.md) workflow.

**Related** · [#q-color-teams](#q-color-teams) · [#q-red-deep-dive](#q-red-deep-dive) · [#q-purple-deep-dive](#q-purple-deep-dive) · [Teams: Blue](@/teams/blue.md)

### 7.3 What does the Purple team do? {#q-purple-deep-dive}

**TL;DR** · Synthesizes [Red](@/teams/red.md) and [Blue](@/teams/blue.md): every adversarial finding becomes a regression test; tracks closure rates, false-closure detection, and engagement metrics.

The [Purple team](@/teams/purple.md) (4 agents) operates as the orchestrator of the Red-Blue adversarial-defensive engagement loop. Its mission is to ensure that no Red finding is left without a Blue response, and no Blue defense is left without Red verification.

Concretely, the Purple team:

- **Tracks closure** — every Red finding has a Blue response logged; every Blue defense has a Red verification.
- **Detects false closures** — defensive responses that don't actually neutralize the attack pattern.
- **Manages regression traps** — converts Red findings into permanent test cases under the [TACH doctrine](#q-tach).
- **Reports synthesis** — emits engagement metrics (closure rate, false-closure rate, regression-trap count) on a [PubSub topic](@/architecture/pubsub.md) consumed by the [executive security dashboard](@/executive/security-dashboard.md).

The [Lab: Color Team Simulation](@/lab/color-team-simulation.md) experiment publishes weekly synthesis metrics.

**Related** · [#q-red-deep-dive](#q-red-deep-dive) · [#q-blue-deep-dive](#q-blue-deep-dive) · [Teams: Purple](@/teams/purple.md) · [Lab: Color Team Simulation](@/lab/color-team-simulation.md)

### 7.4 What about Gray, White, and Black teams? {#q-gwb-teams}

**TL;DR** · [Gray](@/teams/gray.md) explores boundaries (read-only), [White](@/teams/white.md) constructs formal proofs ([Lean 4](@/glossary/lean4.md) + property-based), [Black](@/teams/black.md) does abstract threat modelling under maximum isolation (no executable content).

The remaining three color teams cover edges of the engagement spectrum:

- **[Gray team](@/teams/gray.md)** (3 agents) — read-only [boundary exploration](@/glossary/_index.md) and edge-case discovery. Gray operates without changing system state; it's the "what if?" team. Findings feed the [Lab: Drift Detection](@/lab/drift-detection.md) pipeline.
- **[White team](@/teams/white.md)** (3 agents) — constructive verification through [property-based testing](@/glossary/assertion.md) and [Lean 4](@/glossary/lean4.md) formal proofs. White is the team that produces the "yes, this invariant holds" proofs that ground the [QEVE](@/glossary/qeve.md) verification engine. See [Academy: Formal Verification with Lean 4](@/academy/formal-verification-guide.md).
- **[Black team](@/teams/black.md)** (2 agents) — abstract threat modelling under maximum isolation. Black produces written threat models without ever generating executable code. Outputs feed [Strategic Risk Assessment](@/executive/strategic-risk-assessment.md) reports for board-level review.

> ⚠ **Black-team isolation** · Black operates in a network-isolated environment, generates only abstract documentation, and is reviewed by the [Purple team](@/teams/purple.md) before any output enters the broader platform. This is a deliberate safety choice for high-imagination, low-actionability threat work.

**Related** · [#q-color-teams](#q-color-teams) · [#q-red-deep-dive](#q-red-deep-dive) · [Capabilities: Color Teams](@/capabilities/color-teams.md) · [Academy: Color Team Security](@/academy/color-team-security.md)

---

## 8. Due Diligence and Investigations / Due diligence a vyšetřování

This section covers the [DD platform](@/dd/_index.md) workflow and the [Czech-registry](@/dd/czech-registries.md) integration depth.

### 8.1 How does case management work? {#q-case-mgmt}

**TL;DR** · A `cases/` directory per investigation with a structured layout (README.md, SOURCES.md, TIMELINE.md, EVIDENCE/), backed by [event-sourced](@/architecture/event-sourcing.md) database persistence and a real-time [dashboard](@/dd/case-management.md).

The [DD case-management workflow](@/dd/case-management.md) treats each investigation as a directory under `cases/` with a stable layout. Every state transition (entity discovery, evidence ingestion, source addition, finding promotion) emits an event into the audit log. The [real-time dashboard](@/architecture/phoenix-liveview.md) at `/investigations` lets analysts triage active cases, drill into the [graph view](@/dd/graph-analysis.md), and export a final report. Triple-verification ([NABLA Signal Plurality](@/glossary/nabla-infinity.md)) governs evidence admission: a finding is not admitted into the report unless ≥2 independent sources corroborate it.

**Related** · [#q-czech-registries](#q-czech-registries) · [#q-graph-analysis](#q-graph-analysis) · [DD: Case Management](@/dd/case-management.md)

### 8.2 What Czech registries are integrated? {#q-czech-registries}

**TL;DR** · 30+ Czech sources including [ARES](@/dd/czech-registries.md), [Justice.cz](@/dd/czech-registries.md), [ISIR](@/dd/czech-registries.md) (insolvency), RZP (trade licensing), [ČÚZK](@/dd/czech-registries.md) (cadastre), CEDR (subsidies), ČNB (central bank), CzechPOI / DataKO, the Trade Register, and more.

The [Czech registry integration](@/dd/czech-registries.md) is the platform's deepest country-specific intelligence stack. The 30+ integrated sources include:

- **ARES** (business register / IČO lookup)
- **Justice.cz** (commercial register, court files, sbírka listin)
- **ISIR** (insolvency register)
- **RZP** (trade licensing)
- **ČÚZK** (cadastre / land registry)
- **CEDR** (subsidies database)
- **ČNB** (central bank data, sanctions)
- **DataKO / Datové schránky** (electronic mailbox lookup)
- **VFZ ÚDHPSH** (political-party financial reports)
- **OFAC SDN, EU Consolidated, UN Security Council** (sanctions)

…plus specialized sources for regulated industries (SUKL for pharmaceuticals, Energetický regulační úřad for energy, etc.). Each source has its own [adapter](@/glossary/adapter-pattern.md) under `apps/prismatic_osint_*/lib/` and emits typed entity records into the [Postgres canonical store](@/architecture/postgresql-kuzudb.md).

**Related** · [#q-osint](#q-osint) · [#q-case-mgmt](#q-case-mgmt) · [DD: Czech Registries](@/dd/czech-registries.md)

### 8.3 How does graph analysis work in DD? {#q-graph-analysis}

**TL;DR** · [KuzuDB](@/glossary/kuzudb.md) holds the entity-relationship graph; queries traverse ownership chains, director networks, address co-occurrences, and infrastructure adjacency; the result feeds the LiveView graph visualizer.

The [DD graph analysis](@/dd/graph-analysis.md) capability uses [KuzuDB](@/glossary/kuzudb.md) as the relationship-graph store and Cypher-compatible queries for traversal. Typical questions answered:

- "Show every Czech company sharing a director with target X within three hops."
- "Which entities share a registered address with the target's beneficial owner?"
- "Which IP/domain assets are linked to the target through hosting, certificate co-occurrence, or DNS adjacency?"
- "What sanctioned entities appear within four hops of the target's ownership graph?"

Results are visualized through a [LiveView component](@/architecture/phoenix-liveview.md) integrated into the [case dashboard](@/dd/case-management.md). Graph updates flow from [Postgres](@/glossary/postgresql.md) via change-data capture, so the graph is consistent with the canonical entity store within seconds of an update.

**Related** · [#q-postgres-kuzu](#q-postgres-kuzu) · [#q-czech-registries](#q-czech-registries) · [DD: Graph Analysis](@/dd/graph-analysis.md)

### 8.4 How does the platform produce a DD report? {#q-dd-report}

**TL;DR** · Findings → [triple verification](@/dd/methodology.md) → [NABLA-compliant](@/glossary/nabla-infinity.md) belief synthesis → composite [risk score](@/dd/risk-assessment.md) → templated PDF/HTML report with full [provenance trail](@/glossary/audit-trail.md).

The [DD report-generation pipeline](@/dd/methodology.md) takes admitted findings and runs them through:

1. **Triple verification** — every finding corroborated across ≥2 independent sources, ideally 3+.
2. **NABLA belief synthesis** — assemble findings into NABLA-compliant belief structures with [provenance](@/glossary/audit-trail.md), confidence, and time-decay.
3. **Risk scoring** — apply the [seven-dimensional rubric](@/dd/risk-assessment.md) (PEP exposure, sanctions, AML, reputational, political, operational, financial) to produce a composite A-F grade on a 300–900 scale.
4. **Template rendering** — instantiate a structured report (executive summary, findings, evidence, risk matrix, open items, monitoring schedule, changelog) into PDF or HTML via [LiveView print mode](@/architecture/phoenix-liveview.md).
5. **Archive** — package the case as a tar.gz with a [SHA-256 manifest](@/glossary/audit-trail.md) for forensic chain-of-custody.

The report can be regenerated incrementally as new evidence arrives, with each generation versioned in the changelog (semver) so reviewers can diff successive iterations.

**Related** · [#q-case-mgmt](#q-case-mgmt) · [#q-graph-analysis](#q-graph-analysis) · [#q-ma-dd](#q-ma-dd) · [DD: Methodology](@/dd/methodology.md) · [DD: Risk Assessment](@/dd/risk-assessment.md)

---

## 9. Integration and API / Integrace a API

These questions cover programmatic access to the platform from external systems.

### 9.1 What is the API surface? {#q-api}

**TL;DR** · Auto-introspecting REST gateway with [OpenAPI 3.0 spec](@/api/openapi-spec.md) and Swagger UI; generic `{app, action}` dispatch; GraphQL (Absinthe) for typed reads; webhooks for events.

The [REST gateway](@/api/_index.md) auto-generates its surface from `@spec` and `@doc` annotations across the platform's umbrella apps. Key entry points:

- **[`/api/v1/health`](@/api/health.md)** — health check with component-level status, sub-10 ms response.
- **[`/api/v1/dispatch`](@/api/dispatch.md)** — generic `{app, action}` tuple dispatch with timeout.
- **[`/api/v1/perimeter/discover`](@/api/perimeter-discover.md)**, **`/rating`**, **`/compliance`** — EASM endpoints.
- **[`/api/v1/agents`](@/api/agents-list.md)** — list/status of the 1,110 agent definitions (~70 runtime).
- **[`/api/v1/openapi`](@/api/openapi-spec.md)** — OpenAPI spec.
- **[`/api/v1/swagger`](@/api/swagger-ui.md)** — Swagger UI for browsing.

Authentication uses Bearer tokens with [scope-based authorization](@/api/authentication.md); rate limiting per endpoint and per token is documented at [`/api/rate-limiting/`](@/api/rate-limiting.md). Errors follow a [taxonomy](@/api/error-handling.md) with stable codes and HTTP semantics. [Webhooks](@/api/webhooks.md) deliver real-time event notifications for security, quality, agents, and compliance topics.

A [GraphQL endpoint](@/architecture/graphql.md) (Absinthe + DataLoader + Phoenix subscriptions) covers typed-read use cases; the [MCP](@/glossary/mcp-service.md) endpoint exposes the same agent/command surface for Model Context Protocol consumers.

**Related** · [#q-mcp](#q-mcp) · [#q-webhooks](#q-webhooks) · [Academy: API Integration](@/academy/api-integration.md) · [API Reference](@/api/_index.md)

### 9.2 What is MCP and is it supported? {#q-mcp}

**TL;DR** · [Model Context Protocol](@/glossary/mcp-service.md) — Anthropic-defined standard for exposing tools/resources to LLM consumers. The platform exposes its [agent catalog](@/registry/agents.md) and [command surface](@/registry/commands.md) via MCP at `/api/v1/mcp` (currently feature-flagged).

The Model Context Protocol (MCP) is an open standard published by Anthropic for exposing tools, resources, and prompts to LLM-driven consumers (Claude, GPT, etc.). The Prismatic Platform exposes its [552-agent catalog](@/registry/agents.md) and [228-command surface](@/registry/commands.md) as MCP tools, plus a curated set of resources (glossary entries, capabilities pages, agent detail pages) for consumption by external LLM agents.

The MCP endpoint is currently feature-flagged (`mcp_enabled = false` in production), and is enabled selectively for partner integrations. The [`/mcp` slash command](@/commands/mcp.md) and [`/mcp-service`](@/commands/mcp-service.md) operate the local MCP server during development.

**Related** · [#q-api](#q-api) · [Glossary: MCP Service](@/glossary/mcp-service.md)

### 9.3 How do webhooks work? {#q-webhooks}

**TL;DR** · POST callbacks for security / quality / agent / compliance events. Configurable filters, retry on failure, signed HMAC for verification. Documented at [`/api/webhooks/`](@/api/webhooks.md).

[Webhooks](@/api/webhooks.md) deliver event notifications to external systems via HTTP POST. Subscribers register a callback URL and a filter (event type, severity, entity scope); the platform delivers JSON-encoded events with HMAC-SHA256 signatures for verification. Failures are retried with exponential backoff up to a configurable max-attempts; permanent failures are logged and the subscription is auto-paused. Common subscription topics: `perimeter.rating.changed`, `compliance.violation.detected`, `agent.status.changed`, `quality.score.degraded`.

**Related** · [#q-api](#q-api) · [#q-telemetry](#q-telemetry) · [API: Webhooks](@/api/webhooks.md)

### 9.4 What is the Telemetry & OTEL pillar? {#q-telemetry}

**TL;DR** · [`:telemetry`](@/glossary/telemetry.md) library is mandatory for [GenServer](@/glossary/genserver.md) emit, controller logging, rescue logging, supervisor startup, external API calls. [OTEL pillar](#q-doctrine-overview) enforces it.

The platform uses the [`:telemetry`](@/glossary/telemetry.md) library as its observability substrate. [Events](@/glossary/telemetry.md) are emitted from every significant action — [agent dispatch](@/glossary/agent-orchestration.md), [storage adapter](@/glossary/adapter-pattern.md) call, [DD pipeline](@/dd/pipeline-architecture.md) step, [LiveView mount](@/architecture/phoenix-liveview.md) — and consumed by metrics, alerting, and the [LiveDashboard](@/glossary/_index.md) admin UI.

The [OTEL doctrine pillar](#q-doctrine-overview) makes telemetry mandatory: every [GenServer](@/glossary/genserver.md) must emit lifecycle events, every controller/LiveView must log requests, every rescue block must log errors, every supervisor must log startup, every external API call must be instrumented. CI rejects commits that touch these surfaces without compliant instrumentation.

For consumers: telemetry events translate to Prometheus metrics, structured logs, and OpenTelemetry spans through configured handlers — the platform supports all three and ships sane defaults.

**Related** · [#q-audit](#q-audit) · [#q-doctrine-overview](#q-doctrine-overview) · [Capabilities: Telemetry Integration](@/capabilities/telemetry-integration.md) · [Glossary: Telemetry](@/glossary/telemetry.md)

---

## 10. Deployment and Operations / Nasazení a provoz

### 10.1 What are the deployment requirements? {#q-deployment}

**TL;DR** · Single BEAM node OK for most installs; [PostgreSQL](@/glossary/postgresql.md) required, [Redis](@/glossary/redis.md) + [Meilisearch](@/glossary/meilisearch.md) recommended; [Fly.io](@/glossary/_index.md) is the reference deployment target with [`just deploy-production`](@/commands/deploy.md).

A minimum-viable deployment runs on a single [BEAM node](@/glossary/beam.md) with [PostgreSQL](@/glossary/postgresql.md) for durable storage. For full capabilities, add [Redis](@/glossary/redis.md) (distributed cache, rate limiting), [Meilisearch](@/glossary/meilisearch.md) (full-text search), and [KuzuDB](@/glossary/kuzudb.md) (graph queries). The reference deployment target is [Fly.io](@/glossary/_index.md) with the [`just deploy-production`](@/commands/deploy.md) recipe driving the [three-phase production-validation doctrine](@/about/qeve-deep-dive.md) (pre-deploy validate → deploy → post-deploy validate). Disk: ~5 GB for the build artifact, plus storage for OSINT cache and audit log. Memory: 2 GB minimum, 8 GB recommended for full agent fleet.

**Related** · [#q-three-phase](#q-three-phase) · [Glossary: Deploy](@/commands/deploy.md)

### 10.2 What is the three-phase deployment doctrine? {#q-three-phase}

**TL;DR** · Phase 1 [pre-deploy validate](@/commands/deploy.md) (quality + doctrine + security), Phase 2 deploy + smoke test, Phase 3 [post-deploy validate](@/commands/deploy.md) (health + functional + performance). Recovery via [`just production-recover`](@/commands/deploy.md).

Production deployments follow a strict three-phase sequence enforced by `justfile` recipes:

1. **Phase 1: Pre-deploy validate** — `just pre-deploy-validate` runs the full quality-gate matrix, doctrine compliance check, and security scan against the local working copy. Failures block deployment.
2. **Phase 2: Deploy + smoke test** — `just deploy-production` ships the artifact to the target and runs a fast 4-endpoint smoke test post-boot. If smoke fails, automatic rollback engages.
3. **Phase 3: Post-deploy validate** — `just post-deploy-validate production` runs health + functional + performance checks against live endpoints. Subsuites report on [LiveView](@/architecture/phoenix-liveview.md) page-load times (must be <250 ms), [API](@/api/_index.md) latencies, [agent registry](@/registry/agents.md) reachability, and compliance-engine availability.

If post-deploy validation fails, `just production-recover` rolls back to the previous release. The full doctrine lives in [`.aiad/policies/production-validation-doctrine.policy.md`](https://github.com/korczis/prismatic-platform/blob/main/.aiad/policies/production-validation-doctrine.policy.md).

**Related** · [#q-deployment](#q-deployment) · [#q-quality-gates](#q-quality-gates) · [Capabilities: Zero-Downtime Operations](@/capabilities/zero-downtime-operations.md)

### 10.3 What is the recommended runtime configuration? {#q-runtime-config}

**TL;DR** · [`config/runtime.exs`](https://github.com/korczis/prismatic-platform/blob/main/config/runtime.exs) for prod env, [`fly.toml`](https://github.com/korczis/prismatic-platform/blob/main/fly.toml) for Fly.io, env vars for secrets. Defaults are production-safe.

The platform follows the standard [Phoenix](@/glossary/phoenix-liveview.md) configuration model: compile-time config in `config/config.exs`, environment-specific config in `config/{dev,test,prod}.exs`, and runtime config in `config/runtime.exs` (loaded at boot from environment variables for secrets). On [Fly.io](@/glossary/_index.md), `fly.toml` declares VM size, secrets injection, and health-check endpoints. The defaults are production-safe: SSL forced, secure cookies, [SEAL pillar](#q-seal) hardening, [PERF pillar](#q-perf) thresholds active.

For local development, copy `.env.example` to `.env` and fill in your [Claude](@/glossary/claude-ai.md), [Ollama](@/glossary/ollama.md), and database credentials. The [`just setup`](@/commands/_index.md) recipe handles the rest.

**Related** · [#q-deployment](#q-deployment) · [#q-three-phase](#q-three-phase) · [About: For Developers](@/about/for-developers.md)

---

## 11. Glossary and Conventions / Slovník a konvence

### 11.1 Where do I look up a term? {#q-glossary-lookup}

**TL;DR** · [`/glossary/`](@/glossary/_index.md) — 989 term files with cross-references, [`related_terms`](@/glossary/_index.md) arrays, JSON-LD `DefinedTerm` structured data. Search box, category filter, sort options.

The platform [glossary](@/glossary/_index.md) is organized into 7 categories ([Architecture](@/architecture/_index.md), Doctrine, [Agent](@/glossary/agent.md), [Intelligence](@/capabilities/intelligence-synthesis.md), [Security](@/about/for-security.md), Epistemic, [Technology](@/technologies/_index.md)) and contains ~989 entries. Each entry has structured front-matter with `description`, `category`, `abbreviation`, and a `related_terms` array driving the cross-link navigation. Pagination is 24/48/100 per page; search supports prefix and substring matching; sort by name, category, or related-term count.

> ℹ **Note** · Earlier references to "225+ terms" reflected the count of *defined* canonical terms; the current count of ~989 includes alternate spellings, synonyms, and stub entries that point to canonical pages. Both numbers describe the same glossary.

**Related** · [#q-platform](#q-platform) · [Glossary index](@/glossary/_index.md) · [Registry](@/registry/_index.md)

### 11.2 Slash commands vs Mix tasks vs skills — what's the difference? {#q-skills-vs-commands}

**TL;DR** · **Slash command** = user-invocable AIAD operation (`/<name>`, 228 of them). **Mix task** = Elixir build/test/validation command (`mix <name>`). **Skill** = Claude Code extension. Orthogonal concepts.

These three are commonly confused. Disambiguation table:

| Concept | Invocation | Source | Example | Count |
|---------|------------|--------|---------|-------|
| [**Slash command**](@/glossary/command.md) | `/<name>` in Claude Code | `.claude/commands/`, `.aiad/commands/` | `/mycelialize "task"` | 228 |
| [**Mix task**](@/glossary/mix-task.md) | `mix <name>` in shell | `lib/mix/tasks/<name>.ex` | `mix quality.gates` | 100+ |
| **Skill** | `/<skill-name>` (Claude-Code-specific) | `.claude/skills/`, plugins | `/loop`, `/schedule` | varies |
| **AIAD command** | subset of slash commands | `.aiad/commands/` | machine-readable spec | subset |
| **Just recipe** | `just <name>` in shell | `justfile` | `just deploy-production` | ~50 |

Slash commands and Mix tasks live at different abstraction levels: slash commands are AI-orchestration entry points, while Mix tasks are direct Elixir tooling. They sometimes wrap each other (a slash command may call a Mix task internally), but the registries are tracked separately. Skills are a Claude Code feature for extending the CLI; they don't live in the platform repository.

**Related** · [#q-create-command](#q-create-command) · [#q-aiad](#q-aiad) · [Registry: Commands](@/registry/commands.md) · [Glossary: Mix Task](@/glossary/mix-task.md)

### 11.3 Doctrine vs policy vs hook vs gate — how do they relate? {#q-doctrine-vs-policy}

**TL;DR** · **Doctrine** = principle. **Policy** = enforcement spec for that principle. **Hook** = git automation script. **Gate** = CI checkpoint. One doctrine pillar typically has one policy file, one or more hooks, and one or more CI gates.

Disambiguation:

- **Doctrine** — a philosophical principle governing platform behavior. Examples: NMND, NWB, ZERO. Formalised as one of the [19 pillars](#q-doctrine-overview).
- **Policy** — the explicit enforcement specification for a doctrine. Lives in `.aiad/policies/<acronym>-*.policy.md`. Defines the checks, the markers, the violations, the bypass rules.
- **Hook** — a git-automation script under `.githooks/pre-commit.d/<NN>-<name>` that executes one or more policy checks at commit time. Multiple hooks stack to enforce multiple doctrines.
- **Gate** — a validation checkpoint in the CI pipeline (typically via `mix check.doctrines` or a dedicated `mix <pillar>.validate`) that blocks deployment on failure. Gates execute after hooks, in stricter mode (some advisory hooks become blocking gates in CI).

Concrete example for the [SEAL pillar](#q-seal):

- **Doctrine**: SEAL = "Security Enforcement Absolute Lock"
- **Policy**: `.aiad/policies/seal-security-enforcement.policy.md`
- **Hook**: `.githooks/pre-commit.d/30-seal-grep`
- **Gates**: `mix seal.validate` (CI), `mix check.doctrines seal` (CI), `mix credo` custom checks (CI)

**Related** · [#q-doctrine-overview](#q-doctrine-overview) · [#q-seal](#q-seal) · [#q-quality-gates](#q-quality-gates)

---

## 12. Still have a question? / Máte další otázku? {#q-still-have-question}

This FAQ aims to answer the most frequently raised questions, but no FAQ is complete. If your question is not covered:

1. **Search the [glossary](@/glossary/_index.md)** — 989 term entries with cross-references.
2. **Browse the [Academy](@/academy/_index.md)** — 18 hands-on courses cover the major workflows in tutorial form.
3. **Check the [registry](@/registry/_index.md)** — every [agent](@/registry/agents.md) and [command](@/registry/commands.md) is catalogued with description, inputs, and authority level.
4. **Read [CLAUDE.md](https://github.com/korczis/prismatic-platform/blob/main/CLAUDE.md)** — the authoritative cross-reference document at the repository root.
5. **Open an issue or contact the author** — see "Connect & Contribute" below.

> 💬 **Specific contexts** · For executive / business questions, start at [/executive/](@/executive/_index.md). For security work, start at [/about/for-security/](@/about/for-security.md). For developer onboarding, start at [/about/for-developers/](@/about/for-developers.md) and [/academy/getting-started/](@/academy/getting-started.md).

---

## Conclusion and Further Reading / Závěr a další četba

This FAQ covers the most frequently encountered questions about the Prismatic Platform across 11 thematic sections and 57 questions. For deeper exploration of specific topics, consult:

- **[Architecture](@/architecture/_index.md)** — Technical deep-dive into [OTP supervision trees](@/architecture/supervision-trees.md), [storage adapters](@/architecture/storage-adapters.md), [event sourcing](@/architecture/event-sourcing.md), and the [epistemic pipeline](@/architecture/nabla-framework.md).
- **[Applications](@/applications/_index.md) and [Apps](@/apps/_index.md)** — Complete catalog of the 95 umbrella applications with their domains and capabilities.
- **[Agents](@/registry/agents.md)** — Documentation of the 552-agent ecosystem, [authority levels](@/glossary/authority-level.md), and [AIAD specification](@/capabilities/aiad-standard.md).
- **[OSINT Sources](@/osint/_index.md)** — Detailed reference for all 121+ intelligence source integrations.
- **[Capabilities](@/capabilities/_index.md)** — Platform doctrines, quality enforcement mechanisms, and evolution protocols.
- **[Teams](@/teams/_index.md)** — The six color-coded security teams with deep-dive descriptions.
- **[Technologies](@/technologies/_index.md)** — Technology stack reference covering [Elixir](@/glossary/elixir.md), [Phoenix](@/glossary/phoenix-liveview.md), [PostgreSQL](@/glossary/postgresql.md), and all supporting systems.
- **[Glossary](@/glossary/_index.md)** — Definitions for ~989 platform terms including [AIAD](@/glossary/aiad.md), [3NL](@/glossary/3nl.md), [NABLA](@/glossary/nabla-infinity.md), [OTP](@/glossary/otp.md), and [NMND](@/glossary/no-mercy-no-doubts.md).
- **[Lab](@/lab/_index.md)** — 16 experimental sandboxes for platform research.
- **[Philosophy](@/philosophy/_index.md)** — [Intellectual sovereignty](@/philosophy/intellectual-sovereignty.md), [epistemic integrity](@/philosophy/epistemic-integrity.md), and the [GHL framework](@/philosophy/ghl-framework.md).

For questions not addressed here, the platform's [CLAUDE.md](https://github.com/korczis/prismatic-platform/blob/main/CLAUDE.md) file (located at the repository root) serves as the authoritative reference for all platform conventions, protocols, and standards.

---

*FAQ content reflects the platform state as of 2026-05-03. Question count and technical details are updated to match the current codebase. Statistics (agent count, command count, app count) are dynamic and reported by [`mix truth.report`](@/glossary/quality-dna.md).*

---

## Connect & Contribute / Kontakt a přispívání

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL — General Honest License](@/philosophy/ghl-framework.md)

- [GitHub](https://github.com/korczis/prismatic-platform) · [GitLab](https://gitlab.com/korczis/prismatic-platform) · [LinkedIn](https://linkedin.com/in/korczis) · [Contact](mailto:korczis@gmail.com)
- [Developer Portal](@/developers/_index.md) · [Architecture](@/architecture/_index.md) · [Meet the Creator](@/about/author.md) · [Executive Overview](@/executive/_index.md)
