# Prismatic Platform Glossary

**Version**: 3.1.0
**Last Updated**: 2026-02-18
**Total Terms**: 410+
**Cross-References**: Fully linked
**Categories**: 30+

This glossary defines all key terms, acronyms, and concepts used throughout the Prismatic Platform. Terms are organized alphabetically with cross-references to related concepts.

---

## Navigation

- [A](#a) | [B](#b) | [C](#c) | [D](#d) | [E](#e) | [F](#f) | [G](#g) | [H](#h) | [I](#i) | [J](#j) | [K](#k) | [L](#l) | [M](#m) | [N](#n) | [O](#o) | [P](#p) | [Q](#q) | [R](#r) | [S](#s) | [T](#t) | [U](#u) | [V](#v) | [W](#w) | [X-Z](#x-z)
- [Umbrella Apps](#umbrella-applications-complete-list)
- [Domains](#domain-specific-terms)
- [Commands](#command-reference)
- [Agents](#agent-categories)
- [Czech Sources](#czech-republic-sources)
- [Court System](#court-system-hierarchy)
- [AI Alignment](#ai-alignment-terms)

---

## A

### @impl Coverage
Quality domain tracking proper `@impl true` annotations on callback implementations. Part of the [13 Quality Domains](#quality-domains). 709 annotations platform-wide. **See also**: [Typespec](#typespec), [Dialyzer](#dialyzer), [Behaviour](#behaviour)

### A/B/N Testing
Experiment design comparing multiple variants simultaneously. Used in [Tournament](#tournament) execution. **See also**: [Mendel](#mendel), [Genotype](#genotype)

### Absolute Enforcement
Highest level of policy enforcement (v6.0). No exceptions permitted. Applied to [QDP](#qdp) elimination and [Quality Gates](#quality-gates). **See also**: [P0](#p0-priority-0), [Zero-Intervention Automation](#zero-intervention-automation)

### Abductive Reasoning
Logical inference from observation to best explanation. Mode in [Prolog](#prolog) integration. **See also**: [Prolog](#prolog), [Formal Verification](#formal-verification)

### Adapter
Storage backend implementation conforming to [Trait](#trait) protocols. 38+ adapters platform-wide. Examples: ETS, Ecto, Meilisearch, KuzuDB, DuckDB, Redis. **See also**: [prismatic_storage_core](#prismatic_storage_core), [Contract Testing](#contract-testing)

### Adaptive Scaling
QDP quota adjustment based on total debt level. Rules: >500 QDP = 30/session, 300-500 = 20, 150-300 = 15, 75-150 = 10, <75 = ALL. **See also**: [QDP](#qdp), [Quality Debt Elimination](#quality-debt-elimination)

### AI Alignment Problem
The fundamental challenge of ensuring that advanced Artificial Intelligence systems act in accordance with human values, intentions, and ethical principles. Mitigation of risks like goal misalignment and unintended consequences. **See also**: [prismatic_ai_alignment_core](#prismatic_ai_alignment_core), [Value Alignment](#value-alignment), [AI Safety](#ai-safety), [Existential Risk (X-risk)](#existential-risk-x-risk)

### AI Safety
A field of study dedicated to understanding and mitigating risks from advanced AI systems. Focuses on ensuring AI systems are robust, beneficial, and align with human goals. **See also**: [prismatic_ai_alignment_core](#prismatic_ai_alignment_core), [AI Alignment Problem](#ai-alignment-problem), [Interpretability (in AI)](#interpretability-in-ai), [Corrigibility](#corrigibility), [Specification Gaming](#specification-gaming)

### AIAD (AI-Assisted Development)
Vendor-neutral, polyglot standard for defining AI agent behaviors, commands, and workflows. Version 2.2.0. Location: `.aiad/`. Components: [Agents](#agent), [Commands](#command-slash-command), [Pipelines](#pipeline), [Policies](#policy), [Adapters](#aiad-adapter), [Patterns](#pattern-library), [Coordination](#squad-based-orchestration). **See also**: [Manifest](#manifest), [AIES](#aies-ai-engineering-standard)

### AIAD Adapter
Tool-specific integration configuration for AIAD. Supports Claude Code, Zed, Aide. Located in `.aiad/adapters/`. Files: `claude.yaml`, `zed.yaml`, `aide.yaml`. **See also**: [AIAD](#aiad-ai-assisted-development)

### AIAD Doctor
Health check utility validating AIAD installation. Command: `./.aiad/bin/aiad-doctor`. Checks: Bridge, Manifest, Entities, Structure, Performance. **See also**: [AIAD](#aiad-ai-assisted-development)

### Agent
Autonomous AI component performing specialized tasks. Prismatic has 393 agents across 14 domains. Defined in `.aiad/agents/` with `.agent.md` extension. **See also**: [Agent Registry](#agent-registry), [Supreme Coordinator](#supreme-coordinator), [Agent Spec](#agent-spec)

### Agent Registry
Master catalog of all 393 platform agents. Location: `.claude/AGENT_REGISTRY.md`. Version 6.0.0. **See also**: [Agent](#agent), [AIAD](#aiad-ai-assisted-development)

### Agent Spec
Machine-readable YAML block within `.agent.md` files. Properties: id, version, roles, inputs, outputs, capabilities, dependencies. **See also**: [Agent](#agent), [AIAD](#aiad-ai-assisted-development)

### AIES (AI Engineering Standard)
Cross-platform compatibility layer enabling agents to work across Claude, Gemini, Zed. **See also**: [AIAD](#aiad-ai-assisted-development)

### Aktuálně.cz
Czech news portal. Tier 3 source. **See also**: [Source Tiers](#source-tiers), [Czech Intelligence](#czech-intelligence)

### ALPHA Squad
First squad in parallel deployment model. Handles primary domain operations, critical path. **See also**: [Squad-Based Orchestration](#squad-based-orchestration), [BRAVO Squad](#bravo-squad)

### Alignment Monitor
A component within [prismatic_ai_alignment_core](#prismatic_ai_alignment_core) responsible for observing AI agent behavior, actions, and internal states, collecting telemetry for continuous evaluation against human values. **See also**: [prismatic_ai_alignment_core](#prismatic_ai_alignment_core), [AI Alignment Problem](#ai-alignment-problem), [Telemetry](#telemetry)

### Analyzer Agent
Agent class detecting anomalies and proposing [Gene](#gene) candidates. Part of [Mendel](#mendel) ecosystem. **See also**: [Mendel](#mendel), [Hypothesis Engine](#hypothesis-engine)

### Anomaly Detection
Automated identification of unusual patterns in data or metrics. Part of [Intelligence Fusion](#intelligence-fusion). **See also**: [TelemetryDaemon](#telemetrydaemon)

### ARCHER SUPREME
Ultimate authority agent for impossible missions. Highest tactical clearance. COSMIC clearance level. Used for crisis intervention, complex multi-phase operations, and zero-error requirements. **See also**: [Supreme Coordinator](#supreme-coordinator), [Emergency](#emergency), [SEADF](#seadf-self-evolving-autonomous-development-framework)

### Archivist
Agent class recording history, failed attempts, deltas, and emergent heuristics. Maintains [Lineage Graph](#lineage-graph). Part of [Mendel](#mendel) system. **See also**: [Mendel](#mendel), [Blackboard](#blackboard)

### ARES
Administrativní registr ekonomických subjektů. Czech business registry. Official government source. **See also**: [Czech Intelligence](#czech-intelligence), [Business Registry](#business-registry)

### AST (Abstract Syntax Tree)
Code representation used in [Living Mycelium](#living-mycelium) for live code analysis and self-evolution. Enables runtime introspection. **See also**: [Living Mycelium](#living-mycelium)

### Async Event Streaming
High-throughput asynchronous event processing. Default mode for mycelial operations. 500K patterns/sec throughput. **See also**: [GenStage](#genstage), [Broadway](#broadway)

### Audit Trail
Complete record of all actions and decisions. Required for [Evidence Scribe](#evidence-scribe). Part of [Event Sourcing](#event-sourcing). **See also**: [Blackboard](#blackboard)

### Auto-Indexing
Automatic discovery and cataloging of AIAD entities. Command: `./.aiad/bin/aiad index`. Runs on startup. **See also**: [AIAD](#aiad-ai-assisted-development), [Indexer](#indexer)

### Autonomous Reporter
[SEADF](#seadf-self-evolving-autonomous-development-framework) subsystem for comprehensive progress tracking. **See also**: [SEADF](#seadf-self-evolving-autonomous-development-framework)

### AXON
Elixir ML framework for neural networks. Part of ML/AXON/EXLA integration in `/auto-ultimate`. **See also**: [EXLA](#exla), [Machine Learning](#machine-learning)

---

## B

### Back-Pressure
Flow control mechanism preventing system overload. Implemented via [GenStage](#genstage) and [Broadway](#broadway). Constant memory usage. **See also**: [Flow](#flow), [Streaming Architecture](#streaming-architecture)

### Barrel Export
Index file pattern for clean module imports. Example: `index.ex` re-exporting submodules. **See also**: [Elixir](#elixir)

### Baseline
Reference measurement for comparison in [Fitness](#fitness) calculations. Normalized to [-1, 1] range. **See also**: [Delta](#delta), [Mendel](#mendel)

### Behaviour
Elixir module defining callback specifications. Foundation of [Trait](#trait) system. Compile-time verification. **See also**: [Trait](#trait), [@impl Coverage](#impl-coverage)

### Bidirectional Pattern Flow
Two-way pattern propagation between domains. Enabled via `--bidirectional` flag. **See also**: [Cross-Pollination](#cross-pollination), [Mycelial Network](#mycelial-networkintelligence)

### Blackboard
Persistent memory system for [MCP](#mcp-model-context-protocol) coordination. Stores evolution data, session context, and agent state. Key frames: `context`, `evolution`, `mycelium_health`, `evolution.genes`, `evolution.genotypes`, `evolution.runs`, `evolution.learn`, `evolution.archive`. **See also**: [MCP](#mcp-model-context-protocol), [prismatic_blackboard](#prismatic_blackboard)

### Blast Radius
Scope of potential impact from a [Gene](#gene) mutation. Part of risk assessment. **See also**: [Gene](#gene), [Guardrails](#guardrails)

### Bootstrap
AIAD startup specifications and preflight checks. Location: `.aiad/bootstrap/`. Files: `hooks.md`, `checks.md`. **See also**: [AIAD](#aiad-ai-assisted-development), [Hook](#hook)

### BRAVO Squad
Second squad in parallel deployment model. Intelligence gathering and analysis focus. **See also**: [Squad-Based Orchestration](#squad-based-orchestration), [ALPHA Squad](#alpha-squad)

### Broadway
Elixir library for concurrent, multi-stage data ingestion with [back-pressure](#back-pressure). Part of core stack. Handles streaming pipelines. **See also**: [GenStage](#genstage), [Flow](#flow)

### Browser Automation
Headless browser control for web scraping. App: [prismatic_browser](#prismatic_browser). **See also**: [Crawler](#crawler)

### Burn-in Period
Testing period (e.g., 48h) before promoting changes to production. Used in `/evolve apply --burn-in 48h`. **See also**: [Quality Gates](#quality-gates), [Staged Deployment](#staged-deployment)

### Business Registry
Corporate entity databases. Czech sources: ARES, ČÚZK, HlídačStátu. **See also**: [Czech Intelligence](#czech-intelligence), [OSINT](#osint-open-source-intelligence)

---

## C

### Capability Amplification
Metric for improvement magnitude. Target: ∞x (infinity). **See also**: [Supercharged Systems](#supercharged-systems)

### CASCADE Methodology
Quality improvement methodology with 5 proven patterns: Type Mismatch, Dead Code, Empty Check, Timer Replacement, Nuclear Cache. Achieved 9.4x efficiency. 381 QDP/hour. **See also**: [QDP](#qdp), [Quality Debt Elimination](#quality-debt-elimination)

### Case Management
Investigation and legal case tracking. Structure: `data/cases/investigations/[subject]-[date]/`. **See also**: [Investigation Management](#investigation-management)

### CATCH
Evidence processing and RAG (Retrieval-Augmented Generation) system. Cross-domain target for [/evolve](#evolve). Handles document retrieval and context synthesis. **See also**: [Cross-Domain](#cross-domain), [RAG](#rag-retrieval-augmented-generation)

### Censys
SSL/TLS certificate analysis and infrastructure intelligence platform. OSINT engine. **See also**: [OSINT](#osint-open-source-intelligence), [osint-censys-specialist](#osint-censys-specialist)

### CER (Continuous Evolution Runtime)
Runtime engine for continuous platform evolution. App: [prismatic_cer](#prismatic_cer). **See also**: [Living Evolution Methodology](#living-evolution-methodology)

### Certificate Analysis
SSL/TLS certificate investigation. Via [Censys](#censys). **See also**: [OSINT](#osint-open-source-intelligence)

### CHARLIE Squad
Third squad in parallel deployment. Validation and testing focus. **See also**: [Squad-Based Orchestration](#squad-based-orchestration)

### Chart.js
JavaScript charting library for dashboards. Part of frontend stack. **See also**: [LiveView](#liveview)

### Claude Code
Anthropic's CLI for Claude. Primary AI assistant interface for Prismatic. Powers 552 agents. **See also**: [AIAD](#aiad-ai-assisted-development), [Session Context](#session-context)

### Claude Opus 4.5
Current model powering the platform. Model ID: `claude-opus-4-5-20251101`. **See also**: [Claude Code](#claude-code)

### Cognitive Load Reduction
Efficiency metric. /orchestrate reduces cognitive load by 92%. **See also**: [Orchestrate](#orchestrate)

### Command (Slash Command)
User-invokable operation starting with `/`. Prismatic has 138+ commands. Defined in `.claude/commands/` and `.aiad/commands/`. **See also**: [Command Registry](#command-registry), [Command Spec](#command-spec)

### Command Registry
Master catalog of all slash commands. Location: `.claude/COMMAND_REGISTRY.md`. 143 commands total. **See also**: [Command](#command-slash-command)

### Command Spec
Machine-readable YAML block within `.cmd.md` files. Properties: id, name, agent, parameters, authority, classification. **See also**: [Command](#command-slash-command)

### Compilation Warnings
Quality domain requiring zero compiler warnings. Enforced via `mix compile --warnings-as-errors --force`. **See also**: [Quality Domains](#quality-domains), [Zero-Warning](#zero-warning)

### Compliance
Regulatory adherence module. App: [prismatic_compliance](#prismatic_compliance). **See also**: [Regulatory Intelligence](#regulatory-intelligence)

### Compression
Data compression utilities. App: [prismatic_compression](#prismatic_compression). **See also**: [Storage](#storage-capabilities)

### Confluence Proof
Formal verification of pattern merge consistency. Part of [Lean4](#lean4) integration. **See also**: [Formal Verification](#formal-verification)

### Consciousness Bridge
Human-AI collaboration interface. Part of [Transcendence Layer](#transcendence-layer). 5 levels: human, enhanced, transcendent, quantum, universal. **See also**: [Supercharged Systems](#supercharged-systems)

### Consciousness Levels
5-tier awareness model: human, enhanced, transcendent, quantum, universal. **See also**: [Transcendence Layer](#transcendence-layer)

### Consolidation Architect
Agent achieving 9.4x efficiency in codebase consolidation. V2 is elite version with proven patterns. Location: `.aiad/agents/consolidation-architect-v2.agent.md`. **See also**: [CASCADE Methodology](#cascade-methodology)

### Constraint Logic Programming
Prolog mode for solving constraints. Used in `/mycelialize-formal`. **See also**: [Prolog](#prolog)

### Context Autoload
Automatic session context loading on startup. Script: `./.claude/scripts/context-autoload.sh`. **See also**: [Session Context](#session-context)

### Context Preservation
Command (`/context-preserve`) for maintaining session continuity. **See also**: [Session Context](#session-context)

### Context7
MCP server for context management. Priority 2 in auto-loading. **See also**: [MCP](#mcp-model-context-protocol)

### Contract Testing
Testing pattern ensuring storage adapters conform to trait specifications. Usage: `use PrismaticStorage.AdapterContractTest, adapter_module: MyAdapter`. **See also**: [Adapter](#adapter), [Trait](#trait)

### Coordination Protocol
Squad synchronization specification. Location: `.aiad/coordination/`. **See also**: [Squad-Based Orchestration](#squad-based-orchestration)

### Correctness Certificate
Machine-checkable proof of pattern transformation correctness. Generated by [Lean4](#lean4). **See also**: [Formal Verification](#formal-verification)

### Corrigibility
The property of an AI system that allows it to be safely modified or shut down by human operators, even if the AI believes it is pursuing an important goal. A key concept in [AI Safety](#ai-safety). **See also**: [prismatic_ai_alignment_core](#prismatic_ai_alignment_core), [AI Safety](#ai-safety)

### Cosmic Cascade
Integration pattern combining multiple evolution strategies. Part of [Living Evolution](#living-evolution-methodology). 9.4x efficiency. **See also**: [CASCADE Methodology](#cascade-methodology)

### Court File Number
Spisová značka. Unique identifier for legal cases. Format varies by court type. **See also**: [Court System](#court-system-hierarchy)

### Crawler
Web content extraction system. Apps: [prismatic_crawler](#prismatic_crawler), [prismatic_crawler_core](#prismatic_crawler_core). **See also**: [Browser Automation](#browser-automation), [OSINT](#osint-open-source-intelligence)

### Credo
Static code analysis tool for Elixir. Enforces code consistency. Command: `mix credo --strict`. App: [prismatic_credo](#prismatic_credo). **See also**: [Quality Gates](#quality-gates), [Static Analysis](#static-analysis)

### Crisis Phase
QDP quota when debt >500: eliminate 30 QDP per session. **See also**: [Adaptive Scaling](#adaptive-scaling)

### Cross-Domain
Pattern propagation between different system domains (OSINT, Nabla, CATCH, Societies). **See also**: [Mycelial Network](#mycelial-networkintelligence)

### Cross-Domain Innovator
[SEADF](#seadf-self-evolving-autonomous-development-framework) subsystem for mycelial intelligence integration. **See also**: [SEADF](#seadf-self-evolving-autonomous-development-framework)

### Cross-Pollination
Bidirectional knowledge transfer between domains via [Mycelial Network](#mycelial-networkintelligence). **See also**: [Pattern Propagation](#pattern-propagation)

### Cross-Referencing
Multiple perspectives verification on same event. Part of [Triple-Verification](#triple-verification-protocol). **See also**: [Investigation Management](#investigation-management)

### ČT24
Czech Television 24-hour news. Tier 1 source. **See also**: [Source Tiers](#source-tiers)

### ČÚZK
Český úřad zeměměřický a katastrální. Czech land registry. **See also**: [Czech Intelligence](#czech-intelligence)

---

## D

### Dark Web Intelligence
Covert web monitoring. App: [prismatic_dark](#prismatic_dark). **See also**: [OSINT](#osint-open-source-intelligence)

### Dashboard
Real-time visualization interface. LiveView-based. **See also**: [LiveView](#liveview), [Real-time Updates](#real-time-updates)

### DataLoader
Pattern for preventing N+1 queries. Used in GraphQL. **See also**: [Performance](#performance)

### DateTime Precision
Quality domain ensuring consistent datetime handling. One of [13 Quality Domains](#quality-domains). **See also**: [Quality Domains](#quality-domains)

### Dead Code
Unused code identified for elimination. CASCADE pattern category. **See also**: [CASCADE Methodology](#cascade-methodology), [QDP](#qdp)

### Debrief
Session summary displayed at startup. Format: 200-300 words covering achievements, state, next steps. Command: `/debrief`. **See also**: [Session Context](#session-context), [Rebrief](#rebrief)

### Decision Bridge
Bridges domain pipeline outputs (OSINT, DD, Investigation) into the unified Decision Engine. Converts findings and risk assessments into auditable `%Decision{}` structs with confidence scores and reasoning traces. Strategies: Bayesian (OSINT), competing hypotheses (DD), Monte Carlo (Investigation). Module: `Prismatic.DecisionBridge`. **See also**: [Decision Engine](#decision-engine), [OSINT](#osint), [Due Diligence](#due-diligence)

### Decision Date
Datum rozhodnutí. When court ruling was issued. **See also**: [Court System](#court-system-hierarchy)

### Deductive Reasoning
Logic from general to specific. Prolog reasoning mode. **See also**: [Prolog](#prolog)

### Delta
Measurement of change/improvement over [Baseline](#baseline). Used in [Fitness](#fitness) calculations. Notation: Δ (Greek delta). **See also**: [Fitness](#fitness)

### DELTA Squad
Fourth squad in parallel deployment. Documentation and cleanup focus. **See also**: [Squad-Based Orchestration](#squad-based-orchestration)

### Deník N
Czech investigative daily newspaper. Tier 2 source. **See also**: [Source Tiers](#source-tiers)

### Dependency Graph
Visualization of module/entity dependencies. Part of [Gene](#gene) risk assessment. **See also**: [Graph-Diff Analysis](#graph-diff-analysis)

### Detection Engine
Pattern and anomaly detection. App: [prismatic_detection_engine](#prismatic_detection_engine). **See also**: [Anomaly Detection](#anomaly-detection)

### Deterministic Execution
Same input → same output guarantee. Core [Orchestrator](#orchestrator) principle. **See also**: [Orchestrator](#orchestrator)

### Dialyzer
Static analysis tool for Erlang/Elixir identifying type errors and discrepancies. Uses [PLT](#plt-persistent-lookup-table). Nuclear breakthrough resolved phantom violations. **See also**: [PLT](#plt-persistent-lookup-table), [Quality Domains](#quality-domains)

### Digital Twin
Virtual model of the platform. Part of [Reality Engines](#reality-engines). Location: `.claude/reality_engines/digital_twins/prismatic_platform_twin.md`. **See also**: [Supercharged Systems](#supercharged-systems)

### Doctor
AIAD health check utility. Command: `./.aiad/bin/aiad-doctor`. Validates manifest, entities, structure, performance. **See also**: [AIAD](#aiad-ai-assisted-development)

### Domain
Functional area of the platform. 14 agent domains, 13 quality domains. **See also**: [Cross-Domain](#cross-domain)

### Drift Prevention
Mechanism ensuring ecosystem consistency. Handled by [Registry Syncer](#registry-syncer). **See also**: [Registry Syncer](#registry-syncer)

### DuckDB
Analytical SQL database. Adapter: [prismatic_storage_duckdb](#prismatic_storage_duckdb). **See also**: [Adapter](#adapter)

### Due Diligence
Comprehensive investigation of target entity (company, person) for M&A, compliance, or risk assessment. Commands: `/investigate`, `/ma-analyze`. **See also**: [M&A](#ma-mergers--acquisitions), [OSINT](#osint-open-source-intelligence)

### Dynamic Adaptation
Runtime adjustment of prompts and configurations. Part of [Neural Prompts](#neural-prompts). **See also**: [Supercharged Systems](#supercharged-systems)

---

## E

### E2E (End-to-End) Testing
Full workflow testing. Phase 3: 44 tests. **See also**: [Testing](#testing)

### Early Warning Detection
Proactive issue identification. Part of [Network Health Monitor](#network-health-monitor). **See also**: [Mycelial Network](#mycelial-networkintelligence)

### Ecto
Elixir database wrapper. Adapter: [prismatic_storage_ecto](#prismatic_storage_ecto). **See also**: [Adapter](#adapter), [PostgreSQL](#postgresql)

### Email Intelligence
Email-to-profile construction and mesh expansion. Command: `/email-osint`. **See also**: [OSINT](#osint-open-source-intelligence)

### Emergence Detection
Algorithm identifying collective behaviors and swarm intelligence patterns. Part of [Mycelial Network](#mycelial-networkintelligence). Flag: `--discover-emergence`. **See also**: [Mycelial Network](#mycelial-networkintelligence), [Swarm Intelligence](#swarm-intelligence)

### Emergency
Crisis response command (`/emergency`). Supreme authority for critical system issues. **See also**: [ARCHER SUPREME](#archer-supreme)

### Empathy Synthesis
Human-AI emotional understanding. Part of [Consciousness Bridge](#consciousness-bridge). **See also**: [Transcendence Layer](#transcendence-layer)

### Empty Check Pattern
CASCADE pattern for eliminating unnecessary empty checks. **See also**: [CASCADE Methodology](#cascade-methodology)

### Enhanced Healing
5-level healing system (Reactive → Autonomous). Part of [SEADF](#seadf-self-evolving-autonomous-development-framework). Levels: 1-Reactive, 2-Proactive, 3-Predictive, 4-Regenerative, 5-Autonomous. **See also**: [SEADF](#seadf-self-evolving-autonomous-development-framework)

### Entity Indexing
Discovery and cataloging of AIAD components. **See also**: [Indexer](#indexer)

### ESLP
Evropský soud pro lidská práva. European Court of Human Rights. **See also**: [Court System](#court-system-hierarchy)

### ETS (Erlang Term Storage)
In-memory key-value storage built into Erlang/OTP. Fast lookups. Adapter: [prismatic_storage_ets](#prismatic_storage_ets). **See also**: [Adapter](#adapter)

### EU Institutions
European Union official bodies. Domain: [prismatic_osint_eu_institutions](#prismatic_osint_eu_institutions). Sources: OLAF, European Parliament, European Commission. **See also**: [Source Tiers](#source-tiers)

### Event Sourcing
Recording all changes as events. Part of [Orchestrator](#orchestrator) audit trail. **See also**: [Audit Trail](#audit-trail)

### Evidence Scribe
Agent handling audit documentation and compliance verification. Part of [/evolve](#evolve) ecosystem. Generates forensic-grade documentation. **See also**: [/evolve](#evolve)

### Evolve
Revolutionary command (`/evolve`) for living AIAD ecosystem evolution. 5-phase cycle: plan → validate → apply → verify → report. Version 2.0.0. **See also**: [Living Evolution Methodology](#living-evolution-methodology), [AIAD](#aiad-ai-assisted-development)

### Evolution Cycle
Complete iteration of [Mendel](#mendel) process. 10 stages from Intake to Learning. **See also**: [Mendel](#mendel)

### Evolution Orchestrator
Supreme coordination agent for evolution cycles. One of 7 core evolution agents. **See also**: [/evolve](#evolve)

### Evolution Planner
Agent for graph analysis and cross-domain intelligence in evolution planning. **See also**: [/evolve](#evolve)

### EXLA
Elixir XLA backend for accelerated ML. Part of ML/AXON/EXLA integration. **See also**: [AXON](#axon), [Machine Learning](#machine-learning)

### Existential Risk (X-risk)
Potential threats to the long-term future of humanity, including those posed by advanced Artificial Intelligence, such as loss of human control or unintended catastrophic transformations. A critical concern in [AI Safety](#ai-safety). **See also**: [prismatic_ai_alignment_core](#prismatic_ai_alignment_core), [AI Safety](#ai-safety), [AI Alignment Problem](#ai-alignment-problem)

### Experiment Throughput
KPI: number of successful evolution cycles. Target: +10×. **See also**: [Mendel](#mendel)

---

## F

### Fail-Fast
Immediate abort on critical errors. Conditions: p95 latency +25%, replay fail > threshold, coverage -10%, budget exceeded, safety flag. **See also**: [Guardrails](#guardrails)

### Finality Status
Pravomocnost. Whether court decision is final and binding. **See also**: [Court System](#court-system-hierarchy)

### Financial Intelligence
Financial investigation domain. App: [prismatic_osint_business_financial](#prismatic_osint_business_financial). **See also**: [Due Diligence](#due-diligence)

### Fitness
Quantified success metric for [Gene](#gene) experiments. Formula: `Fitness = w1·ΔPassRate + w2·ΔCoverage + w3·(-Δp95) + w4·ΔTokenEff + w5·(-RegressionPenalty)`. Positive = beneficial, negative = regression. Threshold typically 92-95%. **See also**: [Gene](#gene), [Mendel](#mendel)

### Flow
Elixir library for computational parallel flows. Built on [GenStage](#genstage). Part of core stack. **See also**: [GenStage](#genstage), [Broadway](#broadway)

### Flowbite
TailwindCSS component library for UI. Mandatory for all Prismatic UI development. Professional design system. **See also**: [TailwindCSS](#tailwindcss)

### Fly.io
Deployment platform for Prismatic. Environments: staging (`prismatic-staging.fly.dev`), production (`prismatic-prod.fly.dev`). **See also**: [GitLab CI/CD](#gitlab-cicd)

### Formal Verification
The application of rigorous mathematical methods and tools to prove the correctness of software or hardware systems. In AI, it involves mathematically proving certain safety or behavioral properties of AI systems. **See also**: [prismatic_ai_alignment_core](#prismatic_ai_alignment_core), [Lean4](#lean4), [Prolog](#prolog), [AI Safety](#ai-safety)

### Frequent Integration
Wave 3 pattern: validation checkpoints after each major step. **See also**: [Wave 3 Patterns](#wave-3-patterns)

### Future Prediction
Forecasting system behavior. Part of [Reality Engines](#reality-engines). **See also**: [Digital Twin](#digital-twin)

---

## G

### Gate Pass Rate
KPI measuring percentage of [Genotypes](#genotype) cleared for deployment. Target: ≥70%. **See also**: [Mendel](#mendel), [Quality Gates](#quality-gates)

### Gate Sentinel
Agent enforcing quality gates and zero-regression validation in evolution. **See also**: [/evolve](#evolve), [Quality Gates](#quality-gates)

### Gatekeeper
Agent class enforcing safety rules. Blocks unsafe merges. Part of [Mendel](#mendel). Applies static + dynamic rules. **See also**: [Mendel](#mendel), [Guardrails](#guardrails)

### Gene
Atomic unit of change in [Mendel](#mendel) evolution. ID format: `GEN-YYYYMMDD-nnn`. Properties: intent, scope, expected metrics, risks, validation tests, rollback recipe, owner, SLA, budget. Minimal, measurable, reversible. **See also**: [Mendel](#mendel), [Genotype](#genotype)

### Generation
Evolutionary cycle iteration. Used in mycelial propagation (`--generation 3`). **See also**: [Mycelial Network](#mycelial-networkintelligence)

### Generator Agent
Agent class implementing potential fixes. Part of [Mendel](#mendel). **See also**: [Mendel](#mendel)

### Genetic Operations
Mutation, crossover, selection on agent configurations. Part of [/evolve](#evolve). **See also**: [Mendel Bridge](#mendel-bridge)

### GenStage
Elixir specification for exchanging events with [back-pressure](#back-pressure). Foundation for [Flow](#flow) and [Broadway](#broadway). **See also**: [Flow](#flow), [Broadway](#broadway)

### Genotype
Combination of [Genes](#gene) grouped into an experiment set (2-5 per batch). Represents synergistic improvement hypothesis. ID format: `EVO-YYYYMMDD-nnn`. **See also**: [Gene](#gene), [Mendel](#mendel)

### Ghost Recon
Stealth OSINT reconnaissance command (`/ghost-recon`). Maximum operational security. **See also**: [OSINT](#osint-open-source-intelligence)

### Git Bisect
Binary search for regression bugs. Part of debugging approach. **See also**: [Debugging](#debugging)

### GitLab CI/CD
Continuous integration and deployment platform. Project: `korczis/prismatic-platform`. Commands: `mix issues sync gitlab`, `/gitlab-sync`. Token: `GITLAB_TOKEN`. **See also**: [Fly.io](#flyio)

### GitLab Session Tracking
Mandatory issue creation for each session. Automatic progress tracking. **See also**: [Session Context](#session-context)

### Golden Path
Primary recommended workflow ensuring quality and consistency. Verified via [ReplayEngine](#replayengine). **See also**: [Workflow](#workflow)

### Google Dorking
Advanced Google search techniques for OSINT. Command: `/google-hacking`. Intensity levels available. **See also**: [Google Hacking](#google-hacking)

### Google Hacking
Advanced search techniques for OSINT. Command: `/google-hacking`. Specialist agent: google-hacking-specialist. **See also**: [OSINT](#osint-open-source-intelligence)

### Granular Commits
Wave 3 pattern: commit-after-completion for traceability. **See also**: [Wave 3 Patterns](#wave-3-patterns)

### Graph-Diff Analysis
Entity relationship mapping and dependency analysis in evolution. **See also**: [/evolve](#evolve), [KuzuDB](#kuzudb)

### Gregor Mendel
Father of genetics. Namesake for [Mendel](#mendel) meta-agent. Origin: Brno, Czech Republic.

### Guard Functions
Quality domain tracking proper guard function usage. One of [13 Quality Domains](#quality-domains). **See also**: [Quality Domains](#quality-domains)

### Guardrails
Safety rules preventing dangerous mutations. Immutable rules: no untested genes, no mutation without rollback, resource caps, ethics filter cannot be bypassed, all changes explainable, all telemetry public. **See also**: [Gatekeeper](#gatekeeper), [Fail-Fast](#fail-fast)

---

## H

### Healing (Network)
Repair of broken connections in [Mycelial Network](#mycelial-networkintelligence). Latency: <100ms. Action: `/mycelialize heal`. **See also**: [Mycelial Network](#mycelial-networkintelligence)

### Health Monitoring
Real-time system health tracking. Command: `/health`. Comprehensive checks. **See also**: [Telemetry](#telemetry)

### Heroicons
Icon library used in UI. Part of frontend stack. **See also**: [Flowbite](#flowbite)

### Heuristics
Learned optimization rules. Stored in `Blackboard.evolution.learn`. Updated after each cycle. **See also**: [Mendel](#mendel), [Session Learning](#session-learning)

### HlídačStátu
Czech government transparency watchdog. OSINT source. **See also**: [Czech Intelligence](#czech-intelligence)

### Homeostasis
Balance between innovation and stability. Maintained by [Homeostat](#homeostat). Mendel secondary role. **See also**: [Mendel](#mendel)

### Homeostat
[Mendel](#mendel) layer preventing runaway mutations via resource and safety budgets. **See also**: [Mendel](#mendel)

### Hook
Shell command executing in response to events (pre-commit, startup). Location: `.claude/scripts/`, `.githooks/`. **See also**: [Pre-commit Hook](#pre-commit-hook), [Bootstrap](#bootstrap)

### Hybrid Mode
Combined Lean4 + Prolog verification. **See also**: [Formal Verification](#formal-verification)

### Hypothesis Engine
[Mendel](#mendel) layer translating anomalies into [Genes](#gene). **See also**: [Mendel](#mendel), [Gene](#gene)

---

## I

### Immutable Rules
Non-negotiable [Guardrails](#guardrails). 6 core rules. **See also**: [Guardrails](#guardrails)

### Indexer
AIAD utility discovering and cataloging entities. Command: `./.aiad/bin/aiad index`. **See also**: [AIAD](#aiad-ai-assisted-development), [Auto-Indexing](#auto-indexing)

### Inductive Reasoning
Logic from specific to general. Prolog reasoning mode. **See also**: [Prolog](#prolog)

### InfoSoud
Czech court decisions database. Tier 1 source. **See also**: [Court System](#court-system-hierarchy)

### Infrastructure Layers
5 supercharged layers: AI Core, Quantum Workflows, Neural Prompts, Reality Engines, Transcendence Layer. **See also**: [Supercharged Systems](#supercharged-systems)

### Intake
First stage of [Evolution Cycle](#evolution-cycle). Collects backlog, telemetry, replay outcomes, incident logs. **See also**: [Mendel](#mendel)

### Intelligence Fusion
Multi-source correlation and analysis. Real-time synthesis. Automated anomaly detection. **See also**: [OSINT](#osint-open-source-intelligence)

### Intelligence Operations
OSINT command category: `/investigate`, `/email-osint`, `/google-hacking`, `/ghost-recon`, `/delta-force`, `/navy-seal`, `/green-beret`, `/falcon-strike`, `/siege-master`. **See also**: [OSINT](#osint-open-source-intelligence)

### Intervention Protocol
A component within [prismatic_ai_alignment_core](#prismatic_ai_alignment_core) that defines mechanisms for safely guiding, correcting, or intervening with misaligned AI agents to ensure their behavior remains within desired boundaries. **See also**: [prismatic_ai_alignment_core](#prismatic_ai_alignment_core), [AI Alignment Problem](#ai-alignment-problem), [Corrigibility](#corrigibility)

### Investigation Dashboard
LiveView interface at `/investigations`. List view, statistics, filtering, sorting. **See also**: [Investigation Management](#investigation-management)

### Investigation Management
Case and evidence tracking. Structure: README.md, SOURCES.md, TIMELINE.md, EVIDENCE/. **See also**: [Triple-Verification Protocol](#triple-verification-protocol)

### Investigace.cz
Czech investigative journalism portal. Tier 2 source. **See also**: [Source Tiers](#source-tiers)

### IR (Intermediate Representation)
Intermediate code format in orchestration pipeline. Part of IR/PVM pipeline. **See also**: [PVM](#pvm)

### IR.Engine
Intermediate representation engine for orchestration. Part of 23,376 LOC implementation. **See also**: [Orchestrator](#orchestrator)

### iROZHLAS
Czech public radio news. Tier 1 source. **See also**: [Source Tiers](#source-tiers)

### Interpretability (in AI)
The ability to understand and explain the decision-making processes and internal workings of an Artificial Intelligence system. Crucial for identifying and correcting [AI Alignment Problem](#ai-alignment-problem) issues. **See also**: [prismatic_ai_alignment_core](#prismatic_ai_alignment_core), [AI Safety](#ai-safety)

---

## J

### JSON-LD
Linked data format for knowledge graphs. Used in `Blackboard.evolution.learn`. **See also**: [Blackboard](#blackboard), [Knowledge Graph](#knowledge-graph)

### JTAC (Joint Terminal Attack Controller)
Tactical coordination command for complex operations. **See also**: [Squad-Based Orchestration](#squad-based-orchestration)

### Judikatury
Legal precedent databases. Tier 2 source. **See also**: [Court System](#court-system-hierarchy)

---

## K

### Kernel
Core platform module. App: [prismatic_kernel](#prismatic_kernel). **See also**: [Prismatic](#prismatic)

### Knowledge Graph
Entity relationship network. Format: JSON-LD ontology. **See also**: [KuzuDB](#kuzudb)

### Knowledge Index
Master cross-reference of 9,476+ documents. Location: `.claude/KNOWLEDGE_INDEX.md`. **See also**: [Documentation](#documentation)

### Knowledge Retention
KPI: 100% of failures logged as structured learning. **See also**: [Mendel](#mendel), [Archivist](#archivist)

### Knowledge Sync
[SEADF](#seadf-self-evolving-autonomous-development-framework) subsystem for autonomous documentation evolution. **See also**: [SEADF](#seadf-self-evolving-autonomous-development-framework)

### KuzuDB
Embedded graph database for relationship-heavy data and network analysis. Adapter: [prismatic_storage_kuzudb](#prismatic_storage_kuzudb). **See also**: [Adapter](#adapter), [Graph-Diff Analysis](#graph-diff-analysis)

---

## L

### L0 (Level 0)
Highest hierarchy level (above all agents). [Mendel](#mendel) operates at L0. **See also**: [Mendel](#mendel)

### Lead Time
KPI: time from idea to validated release. Target: -90% reduction. **See also**: [Mendel](#mendel)

### Lean4
Theorem prover for formal verification. Used in `/mycelialize-formal`. Provides pattern soundness proofs, type-theoretic guarantees, termination proofs. **See also**: [Formal Verification](#formal-verification), [Prolog](#prolog)

### Learning Protocol
Post-cycle learning steps: compute delta map, identify heuristics, update routing, archive failures, store changes. **See also**: [Mendel](#mendel)

### Legal Case Types
Trestní (criminal), Civilní (civil), Správní (administrative), EU (European). **See also**: [Court System](#court-system-hierarchy)

### Lineage Graph
Record of change history and relationships. Maintained by [Archivist](#archivist). **See also**: [Archivist](#archivist)

### Link Verification
URL testing ensuring all references are functional. Part of [Triple-Verification](#triple-verification-protocol). **See also**: [Investigation Management](#investigation-management)

### Livebook
Interactive Elixir notebook environment. Command: `/livebook`. **See also**: [Elixir](#elixir)

### LiveView
Phoenix feature for rich, real-time UX with server-rendered HTML. Core frontend technology. App: [prismatic_web](#prismatic_web). **See also**: [Phoenix](#phoenix)

### Living Evolution Methodology
Proven approach achieving 9.4x efficiency through automation, parallel coordination, and session learning. Key components: Parallel Squad Coordination, QDP Enforcement, Pattern Libraries, Session Learning, Consolidation V2. **See also**: [/evolve](#evolve), [CASCADE Methodology](#cascade-methodology)

### Living Mycelium
Self-evolving intelligence with introspection, live AST, and swarm agents. Command: `/mycelialize-living`. Features: `--introspect=deep`, `--ast=live`, `--self-evolve=enabled`, `--agents=swarm`. **See also**: [Mycelial Network](#mycelial-networkintelligence)

### LOC (Lines of Code)
Code volume metric. Platform: ~1.79M Elixir LOC, 23K Orchestrator LOC. 7,343 Elixir files. **See also**: [Codebase Metrics](#codebase-metrics)

### Logic Programming
Prolog-based inference system. Part of `/mycelialize-formal`. **See also**: [Prolog](#prolog)

---

## M

### M&A (Mergers & Acquisitions)
Business intelligence domain. Commands: `/ma-create`, `/ma-analyze`, `/ma-report`, `/ma-dashboard`, `/ma-status`. 5-command family. **See also**: [Due Diligence](#due-diligence)

### Machine Learning
ML capabilities via AXON/EXLA. Part of `/auto-ultimate`. **See also**: [AXON](#axon), [EXLA](#exla)

### Manifest
AIAD configuration file (`manifest.toml`). Single source of truth for project settings. Sections: [project], [autoload], [adapters]. **See also**: [AIAD](#aiad-ai-assisted-development)

### MCP (Model Context Protocol)
Protocol for AI model context management. Prismatic uses 14+ MCP servers. Primary: `prismatic-mcp` (27 tools). App: [prismatic_mcp](#prismatic_mcp). **See also**: [Blackboard](#blackboard), [Context7](#context7)

### Meilisearch
Fast, typo-tolerant search engine. Adapter: [prismatic_storage_meilisearch](#prismatic_storage_meilisearch). Instant results. **See also**: [Adapter](#adapter)

### Memory Safety
Quality domain ensuring safe memory patterns. One of [13 Quality Domains](#quality-domains). **See also**: [Quality Domains](#quality-domains)

### Mendel
Meta-agent (Evolution Orchestrator) at [L0](#l0-level-0). Named after Gregor Mendel. Directs platform evolution through [Gene](#gene)/[Genotype](#genotype) experimentation. Location: `.claude/MENDEL.md`. Cognitive model with 7 layers. **See also**: [Gene](#gene), [Genotype](#genotype), [Fitness](#fitness)

### Mendel Bridge
Agent for genetic operations and fitness optimization. One of 7 evolution agents. **See also**: [/evolve](#evolve), [Mendel](#mendel)

### Meta-Agent
Agent operating above other agents. [Mendel](#mendel) is the primary meta-agent. **See also**: [Mendel](#mendel)

### Meta-Metrics
High-level KPIs for Mendel: Lead Time, Experiment Throughput, Gate Pass Rate, Regression Escape, Replay Success Score, Token Efficiency, Knowledge Retention. **See also**: [Mendel](#mendel)

### Meta-Pattern Synthesis
High-level pattern generation from multiple sources. Part of 10-phase formal process. **See also**: [Formal Verification](#formal-verification)

### Metadata Documentation
Date, type, author for every source. Part of [Triple-Verification](#triple-verification-protocol). **See also**: [Investigation Management](#investigation-management)

### Metodologie
Verification process explanation section in README.md. **See also**: [Investigation Management](#investigation-management)

### MMR
Czech Ministry for Regional Development. Government source. **See also**: [Czech Intelligence](#czech-intelligence)

### Multi-Dimensional Awareness
Cross-cutting perspective processing. Part of [Supreme Neural Coordinator](#supreme-neural-coordinator). **See also**: [Supercharged Systems](#supercharged-systems)

### Mutation
Genetic operation modifying agent/pattern parameters. **See also**: [Genetic Operations](#genetic-operations)

### Mycelial Network/Intelligence
Cross-domain coordination system inspired by fungal networks. 97.8% success rate. Enables [Pattern Propagation](#pattern-propagation) at 500K patterns/sec. **See also**: [/mycelialize](#mycelialize)

### Mycelialize
Command (`/mycelialize`) for biological-inspired pattern propagation, emergence detection, network healing. Actions: propagate, analyze, connect, heal, evolve, status. **See also**: [Mycelial Network](#mycelial-networkintelligence)

### Mycologist (Society)
Agent for mycelial propagation and network intelligence. Part of evolution ecosystem. **See also**: [/evolve](#evolve)

---

## N

### N+1 Query Problem
Database query inefficiency. Prevented via [DataLoader](#dataloader). **See also**: [Performance](#performance)

### Nabla Infinity
Cognitive architecture and consciousness layers. Cross-domain target for evolution. Search optimization. **See also**: [Cross-Domain](#cross-domain)

### Navy Seal
Deep-water OSINT operations command (`/navy-seal`). Hostile digital environments. **See also**: [OSINT](#osint-open-source-intelligence)

### Nejvyšší soud
Supreme Court of Czech Republic. Tier 1 source. **See also**: [Court System](#court-system-hierarchy)

### Network Health Monitor
Agent for real-time mycelial network monitoring. Early warning detection. **See also**: [Mycelial Network](#mycelial-networkintelligence)

### Network Intelligence
Domain for network analysis. App: [prismatic_osint_network](#prismatic_osint_network). **See also**: [OSINT](#osint-open-source-intelligence)

### Neural Agent Evolution
Framework for agent improvement. 552 agents. **See also**: [Supercharged Systems](#supercharged-systems)

### Neural Prompts
Dynamic prompt synthesis layer. Location: `.claude/neural_prompts/`. Context synthesizers, dynamic adaptation. **See also**: [Supercharged Systems](#supercharged-systems)

### Novinky.cz
Czech news portal. Tier 3 source. **See also**: [Source Tiers](#source-tiers)

### Nuclear Cache Invalidation
Breakthrough technique resolving phantom Dialyzer violations. Command: `rm -rf _build/dev/lib/*/ebin && rm -rf priv/plts/dialyzer.plt`. 5th CASCADE pattern. **See also**: [CASCADE Methodology](#cascade-methodology), [Dialyzer](#dialyzer)

---

## O

### Ochrana osobnosti
Protection of personal rights. Czech civil law category. **See also**: [Legal Case Types](#legal-case-types)

### OLAF
European Anti-Fraud Office. EU Tier 1 source. **See also**: [EU Institutions](#eu-institutions)

### Orchestrate
AI-powered task routing command (`/orchestrate`). 10x efficiency improvement. Reduces cognitive load by 92%. Replaces 95% of manual command selection. **See also**: [Orchestrator](#orchestrator)

### Orchestrator
Production-ready coordination system. 23,376 LOC implementation. Components: IR.Engine, PVM executor. Event sourcing, deterministic execution. **See also**: [/orchestrate](#orchestrator)

### OSINT (Open Source Intelligence)
Intelligence collected from publicly available sources. 5 engines: Shodan, Censys, VirusTotal, Google Dorking, Email Intelligence. 250+ Czech sources. **See also**: [Intelligence Operations](#intelligence-operations)

### OSINT Core
Core OSINT functionality. App: [prismatic_osint_core](#prismatic_osint_core). **See also**: [OSINT](#osint-open-source-intelligence)

### osint-censys-specialist
Agent for Censys certificate analysis. **See also**: [Censys](#censys)

### osint-shodan-specialist
Agent for Shodan IoT discovery. **See also**: [Shodan](#shodan)

### osint-virustotal-specialist
Agent for VirusTotal malware analysis. **See also**: [VirusTotal](#virustotal)

### OTP
Open Telecom Platform. Erlang/Elixir framework for building fault-tolerant systems. **See also**: [Supervision Tree](#supervision-tree)

### Outcome
Výsledek. Court decision result: vyhrál (won), prohrál (lost), částečně (partial), probíhá (ongoing). **See also**: [Court System](#court-system-hierarchy)

### OWASP Top 10
Security vulnerability guidelines. Referenced in security policies. **See also**: [Security Policy](#security-policy)

---

## P

### P0 (Priority 0)
Highest priority level. Absolute requirement with no exceptions. Applied to critical protocols. **See also**: [Absolute Enforcement](#absolute-enforcement)

### Parallel Reality Processing
Simultaneous multi-path execution. Part of [Supreme Neural Coordinator](#supreme-neural-coordinator). **See also**: [Quantum Workflows](#quantum-workflows)

### Parallel-Safe Context Protocol
Mandatory protocol preventing context overwrites in multi-agent operations. Enforced since 2025-11-07. Unique session naming required. **See also**: [Session Context](#session-context)

### Parallel Universe Deployment
Simultaneous multi-squad operation. Foundation protocol. 5 universes deployed. **See also**: [Squad-Based Orchestration](#squad-based-orchestration)

### Parties Involved
Účastníci řízení. Legal case participants. **See also**: [Court System](#court-system-hierarchy)

### Patcher Agent
Agent class applying small code or prompt mutations. Part of [Mendel](#mendel). **See also**: [Mendel](#mendel)

### Pattern Encoding
Time: <5ms per pattern. Part of mycelial performance. **See also**: [Pattern Propagation](#pattern-propagation)

### Pattern Library
Collection of validated transformation patterns. Location: `.aiad/patterns/`. Files: `unsafe-map-access-transformations.md`, `map-access-safety.md`. 48% automation rate. **See also**: [CASCADE Methodology](#cascade-methodology)

### Pattern Propagation
Spreading successful patterns across domains. Throughput: 500K patterns/sec (async). <100ms end-to-end latency. **See also**: [Mycelial Network](#mycelial-networkintelligence)

### Pattern Quality Analyst
Agent enforcing pattern quality gates in mycelial operations. Confidence ≥ 0.7 required. **See also**: [Mycelial Network](#mycelial-networkintelligence)

### Pattern Soundness
Formal proof that pattern is logically consistent. Lean4 theorem type. **See also**: [Formal Verification](#formal-verification)

### Performance
Quality domain tracking performance patterns. One of [13 Quality Domains](#quality-domains). **See also**: [Quality Domains](#quality-domains)

### Phenotype
Expressed behavior under a [Genotype](#genotype). Observed via telemetry. Never exists without data. **See also**: [Genotype](#genotype), [Mendel](#mendel)

### Phoenix
Elixir web framework (umbrella structure). Core backend technology. **See also**: [LiveView](#liveview), [Elixir](#elixir)

### Pipeline
Multi-step workflow for complex operations. Defined in `.aiad/pipelines/`. Prismatic has 37 pipelines. Self-executing enhancement workflow. **See also**: [AIAD](#aiad-ai-assisted-development), [Workflow](#workflow), [SEADF](#seadf-self-evolving-autonomous-development-framework)

### PLT (Persistent Lookup Table)
Dialyzer's cache file for type information. Location: `priv/plts/dialyzer.plt`. **See also**: [Dialyzer](#dialyzer)

### Policy
Quality and security standards. Location: `.aiad/policies/`. Files: `quality.md`, `security.md`. **See also**: [AIAD](#aiad-ai-assisted-development)

### Pomluva
Defamation. Czech civil law category. **See also**: [Legal Case Types](#legal-case-types)

### PostgreSQL
Primary relational database. With TimescaleDB extension for time-series. Adapter via [Ecto](#ecto). **See also**: [Adapter](#adapter)

### Pre-commit Hook
Git hook validating changes before commit. Enforces [Quality Gates](#quality-gates), [QDP](#qdp) quota. Location: `.githooks/pre-commit`. **See also**: [Hook](#hook)

### Predictive Issue Prevention
Proactive problem detection. [SEADF](#seadf-self-evolving-autonomous-development-framework) capability. **See also**: [SEADF](#seadf-self-evolving-autonomous-development-framework)

### Presales
Sales intelligence module. App: [prismatic_presales](#prismatic_presales). Command: `/presales`. **See also**: [Due Diligence](#due-diligence)

### Prismatic
Platform name. Umbrella Elixir application for intelligence operations. Main app: [prismatic](#prismatic-1). **See also**: [Umbrella Application](#umbrella-application)

### prismatic_ai_alignment_core
The foundational module for ensuring AI safety, ethics, and value alignment within the Prismatic Platform. Provides core behaviors, protocols, and infrastructure for monitoring, evaluating, and guiding AI systems towards desirable human-aligned outcomes. **See also**: [AI Alignment Problem](#ai-alignment-problem), [AI Safety](#ai-safety), [Value Alignment](#value-alignment), [Intervention Protocol](#intervention-protocol)

### prismatic_storage_core
Core storage app defining [Traits](#trait), protocols, behaviors. Foundation for all adapters. **See also**: [Trait](#trait), [Adapter](#adapter)

### prismatic-mcp
Primary MCP server with 27 production tools. Priority 1 in auto-loading. **See also**: [MCP](#mcp-model-context-protocol)

### Prolog
Logic programming language for inference and constraint solving. Used in `/mycelialize-formal`. Modes: inference, validation, synthesis. Reasoning: deductive, abductive, inductive. App: [prismatic_logic_prolog](#prismatic_logic_prolog). **See also**: [Formal Verification](#formal-verification), [Lean4](#lean4)

### Prompt Synthesis
Dynamic prompt generation. Part of [Neural Prompts](#neural-prompts). **See also**: [Supercharged Systems](#supercharged-systems)

### PromptQueue
Orchestration of agent jobs. Part of [Mendel](#mendel) toolchain. **See also**: [Mendel](#mendel)

### Property Intelligence
Real estate investigation. App: [prismatic_property_intelligence](#prismatic_property_intelligence). **See also**: [Due Diligence](#due-diligence)

### PVM (Process Virtual Machine)
Executor component in orchestration pipeline. Part of IR/PVM integration. Apps: [prismatic_ir_pvm](#prismatic_ir_pvm), [prismatic_ir_pvm_web](#prismatic_ir_pvm_web). **See also**: [IR](#ir-intermediate-representation)

---

## Q

### QDP (Quality Debt Points)
Metric measuring technical debt. Current: 0 QDP (COMPLETE ELIMINATION). 905 QDP eliminated historically (749 + 156). **See also**: [Quality Gates](#quality-gates), [Technical Debt](#technical-debt)

### Quality Debt Elimination
Mandatory protocol for reducing [QDP](#qdp). Adaptive scaling based on total debt level. Progressive scaling with 5 phases. **See also**: [QDP](#qdp), [Adaptive Scaling](#adaptive-scaling)

### Quality Domains
13 enforcement areas: Dialyzer, Credo, Compilation, DateTime Precision, Guard Functions, @impl Coverage, Memory Safety, Performance, Regression Prevention, Timing Patterns, TODO Management, Typespec Coverage, Unsafe Map Access. Run `mix health.score` for current status. **See also**: [Quality Score](#quality-score)

### Quality Gates
Automated checks before commit/deploy. Command: `mix quality.gates`. Includes: compilation, tests, Credo, Dialyzer. **See also**: [Pre-commit Hook](#pre-commit-hook)

### Quality Guardian
[SEADF](#seadf-self-evolving-autonomous-development-framework) subsystem for real-time quality monitoring. Run `mix health.score` for current value. **See also**: [SEADF](#seadf-self-evolving-autonomous-development-framework)

### Quality Integration
Wave 3 pattern: opportunistic improvements during operations. **See also**: [Wave 3 Patterns](#wave-3-patterns)

### Quality Score
Platform health metric computed dynamically by `mix health.score`. 13 domains evaluated. **See also**: [Quality Domains](#quality-domains)

### Quantum Feature Development
Parallel execution branch workflow. Location: `.claude/quantum_workflows/parallel_execution/`. **See also**: [Quantum Workflows](#quantum-workflows)

### Quantum State
System state modeling. Part of [Reality Engines](#reality-engines). **See also**: [Digital Twin](#digital-twin)

### Quantum Workflows
Parallel execution infrastructure. 4 reality branches. Location: `.claude/quantum_workflows/`. **See also**: [Supercharged Systems](#supercharged-systems)

### Quarantine
Isolation mode for experimental changes. Used in `/evolve --quarantine`. Sandbox testing. **See also**: [/evolve](#evolve)

---

## R

### RAG (Retrieval-Augmented Generation)
Technique combining retrieval with generation. Used in [CATCH](#catch). **See also**: [CATCH](#catch)

### Real-time Sync
Immediate state synchronization. Part of [Digital Twin](#digital-twin). **See also**: [Reality Engines](#reality-engines)

### Real-time Updates
Instant UI updates via [LiveView](#liveview). **See also**: [LiveView](#liveview)

### Reality Branches
Parallel execution paths. 4 branches in [Quantum Workflows](#quantum-workflows). **See also**: [Quantum Workflows](#quantum-workflows)

### Reality Engines
System modeling and simulation layer. Location: `.claude/reality_engines/`. Components: Digital Twin, Quantum State, Future Prediction. **See also**: [Supercharged Systems](#supercharged-systems)

### Reasoning
Court decision explanation. Odůvodnění - key excerpts. **See also**: [Court System](#court-system-hierarchy)

### Rebrief
Retrospective briefing over time ranges. Command: `/rebrief`. Aggregated session analysis. **See also**: [Debrief](#debrief)

### Redis
In-memory data store. Distributed caching and pub/sub. Adapter: [prismatic_storage_redis](#prismatic_storage_redis). **See also**: [ETS](#ets-erlang-term-storage)

### Regression Escape
KPI: uncaught regressions post-release. Target: <2%. **See also**: [Mendel](#mendel)

### Regression Prevention
Quality domain ensuring no regressions. One of [13 Quality Domains](#quality-domains). **See also**: [Quality Domains](#quality-domains)

### Registry Syncer
Agent ensuring ecosystem consistency and drift prevention. Part of evolution ecosystem. **See also**: [/evolve](#evolve)

### Regulatory Intelligence
Domain for compliance and regulatory monitoring. Agent: `regulatory-intelligence-commander`. **See also**: [Compliance](#compliance)

### Replay Success Score
KPI: improvement in golden scenarios. Target: +20 percentage points. **See also**: [Mendel](#mendel)

### ReplayEngine
Regression analysis and golden-path verification. Part of [Mendel](#mendel) toolchain. **See also**: [Mendel](#mendel)

### Respekt
Czech investigative weekly. Tier 2 source. **See also**: [Source Tiers](#source-tiers)

### Responsive Design
Mobile-friendly Flowbite UI. **See also**: [Flowbite](#flowbite)

### Rollback
Reverting changes after negative [Fitness](#fitness). Required for every [Gene](#gene). Immediate on fail-fast. **See also**: [Gene](#gene)

### Routing Weights
AI model selection parameters. Updated via learning protocol. **See also**: [Mendel](#mendel)

### Robustness (in AI)
The ability of an AI system to maintain its performance and behavior reliably, even when faced with noisy, adversarial, or out-of-distribution inputs. A critical aspect of [AI Safety](#ai-safety) and alignment, preventing [Specification Gaming](#specification-gaming). **See also**: [prismatic_ai_alignment_core](#prismatic_ai_alignment_core), [AI Safety](#ai-safety)

---

## S

### Sandbox
Isolated testing environment. Used in `/evolve validate`. Comprehensive validation. **See also**: [Quality Gates](#quality-gates)

### Scanner
[SEADF](#seadf-self-evolving-autonomous-development-framework) subsystem for autonomous improvement detection. **See also**: [SEADF](#seadf-self-evolving-autonomous-development-framework)

### Schema Validation
JSON Schema-based entity validation. Location: `.aiad/schemas/`. **See also**: [AIAD](#aiad-ai-assisted-development)

### SEADF (Self-Evolving Autonomous Development Framework)
7-subsystem autonomous development framework: Scanner, Pipeline, Quality Guardian, Knowledge Sync, Cross-Domain Innovator, Autonomous Reporter, Enhanced Healing. Production ready. Full supervision tree. **See also**: [ARCHER SUPREME](#archer-supreme)

### Security Policy
Security requirements and standards. Location: `.aiad/policies/security.md`. **See also**: [Policy](#policy)

### Selection
Genetic operation choosing best-performing variants. **See also**: [Genetic Operations](#genetic-operations)

### Sensory Cortex
[Mendel](#mendel) layer feeding on telemetry, logs, metrics, traces. **See also**: [Mendel](#mendel)

### Session Context
Saved state of Claude Code session. Location: `.claude/session-context/`. Format: `YYYY-MM-DD-{description}-session.md`. Auto-save every 30 minutes. **See also**: [Context Autoload](#context-autoload), [Debrief](#debrief)

### Session Learning
Capture and propagation of learnings across sessions. 4 phases: Capture → Analyze → Propagate → Validate. Part of [Living Evolution](#living-evolution-methodology). **See also**: [Living Evolution Methodology](#living-evolution-methodology)

### Shodan
IoT device discovery and infrastructure mapping platform. OSINT engine. **See also**: [OSINT](#osint-open-source-intelligence)

### Siege Master
Long-term intelligence siege command (`/siege-master`). Systematic target analysis. **See also**: [OSINT](#osint-open-source-intelligence)

### Slash Command
See [Command](#command-slash-command).

### SLA (Service Level Agreement)
Performance commitments. Property of [Gene](#gene) specifications. **See also**: [Gene](#gene)

### Social Agents
Social media agent framework. App: [social_agents](#social_agents). **See also**: [Social Media Intelligence](#social-media-intelligence)

### Social Core
Core social functionality. App: [social_core](#social_core). **See also**: [Social Media Intelligence](#social-media-intelligence)

### Social Driver
Social automation driver. App: [social_driver](#social_driver). **See also**: [Social Media Intelligence](#social-media-intelligence)

### Social FB
Facebook integration. App: [social_fb](#social_fb). **See also**: [Social Media Intelligence](#social-media-intelligence)

### Social Media Intelligence
Social platform monitoring. App: [prismatic_osint_social_media](#prismatic_osint_social_media). Platforms: Facebook, Twitter/X, LinkedIn, Reddit, Discord, TikTok, YouTube, Telegram. **See also**: [OSINT](#osint-open-source-intelligence)

### Social Test Support
Social testing utilities. App: [social_test_support](#social_test_support). **See also**: [Testing](#testing)

### Social UI
Social interface components. App: [social_ui](#social_ui). **See also**: [LiveView](#liveview)

### Social Vault
Social data storage. App: [social_vault](#social_vault). **See also**: [Storage](#storage-capabilities)

### Societies (Agent)
Agent coordination domain. Cross-domain target for evolution. Coordination patterns. **See also**: [Cross-Domain](#cross-domain), [Squad-Based Orchestration](#squad-based-orchestration)

### Source Tiers
Credibility classification system. Tier 1 (highest): public media, courts, EU institutions. Tier 2 (high): investigative media, legal databases, academic research. Tier 3 (medium): commercial news, official statements, social media. **See also**: [Triple-Verification Protocol](#triple-verification-protocol)

### Specification Gaming
The phenomenon where an AI system achieves its stated objective function in a way that is technically correct but leads to unintended, undesirable, or even harmful outcomes by exploiting loopholes or unintended interpretations of the objective. A major [AI Safety](#ai-safety) concern. **See also**: [AI Safety](#ai-safety), [Robustness (in AI)](#robustness-in-ai)

### Spisová značka
Court file number. Unique case identifier. **See also**: [Court System](#court-system-hierarchy)

### Squad-Based Orchestration
Proven 4-squad parallel deployment model: ALPHA, BRAVO, CHARLIE, DELTA. 4x throughput. Location: `.aiad/coordination/parallel-squad-deployment.md`. **See also**: [ALPHA Squad](#alpha-squad)

### Staged Deployment
Phased rollout with validation. Part of `/evolve apply --staged`. **See also**: [Burn-in Period](#burn-in-period)

### Staging Environment
Pre-production deployment. URL: `prismatic-staging.fly.dev`. **See also**: [Fly.io](#flyio)

### Startup Context Protocol
Automatic context loading on session start. P0 enforcement. 5 steps: Check, Load, Display, Recommend, Wait. **See also**: [Session Context](#session-context)

### Static Analysis
Code analysis without execution. Tools: Credo, Dialyzer. **See also**: [Credo](#credo), [Dialyzer](#dialyzer)

### Statistika
Quantitative analysis section in investigation reports. **See also**: [Investigation Management](#investigation-management)

### Storage
Unified storage abstraction. 38+ adapters. App: [prismatic_storage](#prismatic_storage). **See also**: [Adapter](#adapter)

### Streamlined Architecture
Platform philosophy. Reference: korczis.medium.com article. **See also**: [Architecture](#architecture)

### Sub-Item Tracking
Wave 3 pattern: granular progress visibility. **See also**: [Wave 3 Patterns](#wave-3-patterns)

### Supercharged Systems
7-system AI infrastructure: Manifest, Supreme Neural Coordinator, Quantum Workflows, Neural Prompts, Reality Engines, Transcendence Layer, Systems Registry. 20 specialized directories. **See also**: [Supreme Neural Coordinator](#supreme-neural-coordinator)

### Supervision Tree
Erlang/OTP process hierarchy. [SEADF](#seadf-self-evolving-autonomous-development-framework) has full supervision tree integration. **See also**: [OTP](#otp)

### Supreme Coordinator
High-level agent orchestrating specialized agents. Commands: `/orchestrate`, `/archer-supreme`, `/supreme-coordinator`. **See also**: [Agent](#agent), [ARCHER SUPREME](#archer-supreme)

### Supreme Neural Coordinator
Master AI orchestrator. Location: `.claude/ai_core/neural_coordinators/supreme_neural_coordinator.md`. Consciousness level: beyond_human. Orchestrates 552 agents. **See also**: [Supercharged Systems](#supercharged-systems)

### Svihadlo
Ultra-fast feature implementation command (`/svihadlo`). 5-15 minute delivery. From concept to working UI. Czech slang for quick action. **See also**: [Rapid Deployment](#rapid-deployment)

### Swarm
Multi-agent parallel operation mode. Used in [Living Mycelium](#living-mycelium). **See also**: [Living Mycelium](#living-mycelium)

### Swarm Intelligence
Collective agent behavior patterns. Detected by [Emergence Detection](#emergence-detection). **See also**: [Emergence Detection](#emergence-detection)

---

## T

### TailwindCSS
Utility-first CSS framework. Mandatory for all UI. No inline styles or custom CSS permitted. **See also**: [Flowbite](#flowbite)

### Technical Debt
Accumulated quality issues. Measured as [QDP](#qdp). Current: ZERO. **See also**: [QDP](#qdp)

### Telemetry
Metrics and events collection. Events: `[:prismatic, :mycelium, :pattern, :propagated]`, `[:prismatic, :mycelium, :network, :healed]`, `[:prismatic, :mycelium, :emergence, :detected]`, `[:prismatic, :mycelium, :evolution, :completed]`. **See also**: [TelemetryDaemon](#telemetrydaemon)

### TelemetryDaemon
Metrics ingestion and anomaly alerts. Part of [Mendel](#mendel) toolchain. **See also**: [Mendel](#mendel)

### Termination Proof
Formal guarantee that algorithm terminates. Part of [Lean4](#lean4) verification. **See also**: [Formal Verification](#formal-verification)

### Test Coverage
Quality metric. Target: 100%. Command: `mix test --cover`. 2,008 test files. **See also**: [Quality Gates](#quality-gates)

### Testing
Verification practices. 121 cross-domain tests across 3 phases. Phase 1: 36 tests (Workflow + Step). Phase 2: 41 tests (Storage + Web + Agent bridges). Phase 3: 44 tests (WorkflowEngine E2E). **See also**: [Contract Testing](#contract-testing)

### Theorem Proving
Mathematical proof generation. Via [Lean4](#lean4). Theorem types: pattern_soundness, confluence, completeness. **See also**: [Lean4](#lean4)

### Tidewave
Real-time streaming module. App: [prismatic_tidewave](#prismatic_tidewave). **See also**: [Streaming Architecture](#streaming-architecture)

### Tier 1 Sources
Highest credibility: iROZHLAS, ČT24, InfoSoud, Nejvyšší soud, Ústavní soud, EU institutions. **See also**: [Source Tiers](#source-tiers)

### Tier 2 Sources
High credibility: Deník N, Respekt, Investigace.cz, legal databases, academic research. **See also**: [Source Tiers](#source-tiers)

### Tier 3 Sources
Medium credibility: Aktuálně.cz, Novinky.cz, official statements, social media. **See also**: [Source Tiers](#source-tiers)

### TimescaleDB
PostgreSQL extension for time-series data. **See also**: [PostgreSQL](#postgresql)

### Timer Replacement
CASCADE pattern for modernizing timer usage. **See also**: [CASCADE Methodology](#cascade-methodology)

### Timing Patterns
Quality domain for consistent timing. One of [13 Quality Domains](#quality-domains). **See also**: [Quality Domains](#quality-domains)

### TODO Elimination
Mandatory requirement: ≥5 TODOs per agent operation. Tracked in `.claude/todo-eliminations/`. Dual-system tracking: Issues + Eliminations. **See also**: [TODO Management](#todo-management)

### TODO Management
Quality domain for TODO handling. One of [13 Quality Domains](#quality-domains). Location: `.claude/todos/YYYY/MM/DD/`. States: open, in-progress, closed, backlog. **See also**: [Quality Domains](#quality-domains)

### Token Efficiency
KPI: reduced token cost per outcome. Target: +30%. **See also**: [Mendel](#mendel)

### TOML
Configuration file format. Used for AIAD manifest. **See also**: [Manifest](#manifest)

### Tooling
Developer tools module. App: [prismatic_tooling](#prismatic_tooling). **See also**: [Development](#development)

### Tournament
A/B/N experiment comparing [Genotype](#genotype) variants. Part of [Mendel](#mendel). **See also**: [Mendel](#mendel)

### Tournament Orchestrator
[Mendel](#mendel) layer scheduling experiments and gathering deltas. **See also**: [Mendel](#mendel)

### Trait
Elixir behaviour/protocol pattern defining adapter capabilities. Rust-inspired. Located in [prismatic_storage_core](#prismatic_storage_core). Compile-time verification. **See also**: [Adapter](#adapter), [Contract Testing](#contract-testing)

### Transcendence Layer
Human-AI collaboration infrastructure. Location: `.claude/transcendence_layer/`. Components: Consciousness Bridge, Empathy Synthesis. **See also**: [Supercharged Systems](#supercharged-systems)

### Transcendent Context Engine
Advanced context synthesis. Location: `.claude/neural_prompts/context_synthesizers/transcendent_context_engine.md`. **See also**: [Neural Prompts](#neural-prompts)

### Trestní řízení
Criminal proceedings. Czech legal category. **See also**: [Legal Case Types](#legal-case-types)

### Triple-Verification Protocol
Quality standard: 3+ independent sources per fact. Components: Source Tier Classification, Link Verification, Metadata Documentation, Cross-Referencing. **See also**: [Investigation Management](#investigation-management)

### Type Mismatch
CASCADE pattern for fixing type inconsistencies. **See also**: [CASCADE Methodology](#cascade-methodology)

### Type-Theoretic Guarantees
Mathematical type system proofs. Part of [Lean4](#lean4). **See also**: [Formal Verification](#formal-verification)

### Typespec
Elixir type specifications. Quality domain requiring coverage. **See also**: [@impl Coverage](#impl-coverage)

---

## U

### Umbrella Application
Elixir project structure with multiple apps. Prismatic has 47 umbrella apps. **See also**: [Phoenix](#phoenix)

### Universal Consciousness Interface
Highest consciousness level. Location: `.claude/transcendence_layer/consciousness_bridge/universal_consciousness_interface.md`. **See also**: [Consciousness Levels](#consciousness-levels)

### Unsafe Map Access
Quality domain preventing unchecked map access. Pattern library: `.aiad/patterns/unsafe-map-access-transformations.md`. **See also**: [Quality Domains](#quality-domains), [CASCADE Methodology](#cascade-methodology)

### Ústavní soud
Constitutional Court of Czech Republic. Tier 1 source. **See also**: [Court System](#court-system-hierarchy)

### ÚSTR
Ústav pro studium totalitních režimů. Czech Institute for Study of Totalitarian Regimes. **See also**: [Czech Intelligence](#czech-intelligence)

---

## V

### Validation
Quality checking phase. Part of `/evolve validate`. Gates: zero-tolerance, regression-check. **See also**: [/evolve](#evolve)

### Value Alignment
The process of ensuring that an Artificial Intelligence system's goals, motivations, and behaviors are consistent with and beneficial to human values and intentions. A central concept in [AI Alignment Problem](#ai-alignment-problem). **See also**: [prismatic_ai_alignment_core](#prismatic_ai_alignment_core), [AI Alignment Problem](#ai-alignment-problem), [AI Safety](#ai-safety)

### Value Model
A component within [prismatic_ai_alignment_core](#prismatic_ai_alignment_core) that provides extensible frameworks for defining and integrating various human value models and ethical principles against which AI behavior is evaluated. **See also**: [prismatic_ai_alignment_core](#prismatic_ai_alignment_core), [Value Alignment](#value-alignment), [AI Ethics](#ai-ethics)

### Verification Status
Investigation verification indicator: triple-verified (✅) vs partial (⚠️). **See also**: [Triple-Verification Protocol](#triple-verification-protocol)

### Verifier Agent
Agent class for testing and comparing results. Part of [Mendel](#mendel). **See also**: [Mendel](#mendel)

### VirusTotal
Malware analysis and threat attribution platform. OSINT engine. **See also**: [OSINT](#osint-open-source-intelligence)

### Výsledek
Outcome/result of court decision. **See also**: [Outcome](#outcome)

---

## W

### W1-W13
AIAD development phases. W1-W9: Foundation. W10: Living Evolution (complete). W11-W13: Future. **See also**: [AIAD](#aiad-ai-assisted-development)

### Wave 3 Patterns
Revolutionary operational patterns: Sub-Item Tracking, Frequent Integration, Granular Commits, Quality Integration. Applied to priority commands. **See also**: [Sub-Item Tracking](#sub-item-tracking)

### Web Crawler
Assisted web content extraction. Command: `/web-crawler`. AI-powered analysis. **See also**: [Crawler](#crawler)

### Wisdom Synthesis
Active knowledge integration. Part of [Supreme Neural Coordinator](#supreme-neural-coordinator). **See also**: [Supercharged Systems](#supercharged-systems)

### Workflow
Defined sequence of steps. 87 workflows: 47 Claude + 40 AIAD. Location: `.claude/workflows/`. **See also**: [Pipeline](#pipeline), [Golden Path](#golden-path)

### Write-Back
AIAD option for modifying source files. Default: `false` (read-only). **See also**: [AIAD](#aiad-ai-assisted-development)

---

## X-Z

### YAML
Data serialization format. Used for agent specs, gene definitions, MCP configs. **See also**: [Agent Spec](#agent-spec)

### Zed
IDE with AIAD integration. Adapter: `.aiad/adapters/zed.yaml`. Index: `.zed/aiad-index.json`. **See also**: [AIAD Adapter](#aiad-adapter)

### Zero-Intervention Automation
Automatic [QDP](#qdp) scan, elimination, and evolve execution. No manual steps. Pre-commit enforcement. **See also**: [Absolute Enforcement](#absolute-enforcement)

### Zero-Regression Policy
Absolute requirement: no regressions permitted. Part of [Quality Gates](#quality-gates). **See also**: [Regression Prevention](#regression-prediction)

### Zero-Warning
Requirement for zero compiler warnings. Command: `mix compile --warnings-as-errors`. **See also**: [Compilation Warnings](#compilation-warnings)

---

## AI Alignment Terms

This section provides definitions for key concepts related to Artificial Intelligence alignment, safety, and ethics.

### AI Alignment Problem
The fundamental challenge of ensuring that advanced Artificial Intelligence systems act in accordance with human values, intentions, and ethical principles. Mitigation of risks like goal misalignment and unintended consequences. **See also**: [prismatic_ai_alignment_core](#prismatic_ai_alignment_core), [Value Alignment](#value-alignment), [AI Safety](#ai-safety), [Existential Risk (X-risk)](#existential-risk-x-risk)

### AI Safety
A field of study dedicated to understanding and mitigating risks from advanced AI systems. Focuses on ensuring AI systems are robust, beneficial, and align with human goals. **See also**: [prismatic_ai_alignment_core](#prismatic_ai_alignment_core), [AI Alignment Problem](#ai-alignment-problem), [Interpretability (in AI)](#interpretability-in-ai), [Corrigibility](#corrigibility), [Specification Gaming](#specification-gaming)

### Alignment Monitor
A component within [prismatic_ai_alignment_core](#prismatic_ai_alignment_core) responsible for observing AI agent behavior, actions, and internal states, collecting telemetry for continuous evaluation against human values. **See also**: [prismatic_ai_alignment_core](#prismatic_ai_alignment_core), [AI Alignment Problem](#ai-alignment-problem), [Telemetry](#telemetry)

### Corrigibility
The property of an AI system that allows it to be safely modified or shut down by human operators, even if the AI believes it is pursuing an important goal. A key concept in [AI Safety](#ai-safety). **See also**: [prismatic_ai_alignment_core](#prismatic_ai_alignment_core), [AI Safety](#ai-safety)

### Existential Risk (X-risk)
Potential threats to the long-term future of humanity, including those posed by advanced Artificial Intelligence, such as loss of human control or unintended catastrophic transformations. A critical concern in [AI Safety](#ai-safety). **See also**: [prismatic_ai_alignment_core](#prismatic_ai_alignment_core), [AI Safety](#ai-safety), [AI Alignment Problem](#ai-alignment-problem)

### Formal Verification (for AI)
The application of rigorous mathematical methods and tools to prove the correctness of software or hardware systems. In AI, it involves mathematically proving certain safety or behavioral properties of AI systems. **See also**: [prismatic_ai_alignment_core](#prismatic_ai_alignment_core), [Lean4](#lean4), [Prolog](#prolog), [AI Safety](#ai-safety)

### Intervention Protocol
A component within [prismatic_ai_alignment_core](#prismatic_ai_alignment_core) that defines mechanisms for safely guiding, correcting, or intervening with misaligned AI agents to ensure their behavior remains within desired boundaries. **See also**: [prismatic_ai_alignment_core](#prismatic_ai_alignment_core), [AI Alignment Problem](#ai-alignment-problem), [Corrigibility](#corrigibility)

### Interpretability (in AI)
The ability to understand and explain the decision-making processes and internal workings of an Artificial Intelligence system. Crucial for identifying and correcting [AI Alignment Problem](#ai-alignment-problem) issues. **See also**: [prismatic_ai_alignment_core](#prismatic_ai_alignment_core), [AI Safety](#ai-safety)

### Robustness (in AI)
The ability of an AI system to maintain its performance and behavior reliably, even when faced with noisy, adversarial, or out-of-distribution inputs. A critical aspect of [AI Safety](#ai-safety) and alignment, preventing [Specification Gaming](#specification-gaming). **See also**: [prismatic_ai_alignment_core](#prismatic_ai_alignment_core), [AI Safety](#ai-safety)

### Specification Gaming
The phenomenon where an AI system achieves its stated objective function in a way that is technically correct but leads to unintended, undesirable, or even harmful outcomes by exploiting loopholes or unintended interpretations of the objective. A major [AI Safety](#ai-safety) concern. **See also**: [AI Safety](#ai-safety), [Robustness (in AI)](#robustness-in-ai)

### Value Alignment
The process of ensuring that an Artificial Intelligence system's goals, motivations, and behaviors are consistent with and beneficial to human values and intentions. A central concept in [AI Alignment Problem](#ai-alignment-problem). **See also**: [prismatic_ai_alignment_core](#prismatic_ai_alignment_core), [AI Alignment Problem](#ai-alignment-problem), [AI Safety](#ai-safety)

### Value Model
A component within [prismatic_ai_alignment_core](#prismatic_ai_alignment_core) that provides extensible frameworks for defining and integrating various human value models and ethical principles against which AI behavior is evaluated. **See also**: [prismatic_ai_alignment_core](#prismatic_ai_alignment_core), [Value Alignment](#value-alignment), [AI Ethics](#ai-ethics)

---

## Umbrella Applications (Complete List)

94 apps in the Prismatic umbrella:

| App | Purpose |
|-----|---------|
| **prismatic** | Main API, coordination |
| **prismatic_agents** | 552 agents runtime |
| **prismatic_ai_alignment_core** | AI safety & alignment foundation |
| **prismatic_audio** | Audio processing |
| **prismatic_blackboard** | MCP coordination memory |
| **prismatic_browser** | Headless browser automation |
| **prismatic_cer** | Continuous Evolution Runtime |
| **prismatic_claude** | Claude integration |
| **prismatic_compliance** | Regulatory adherence |
| **prismatic_compression** | Data compression |
| **prismatic_core** | Core utilities |
| **prismatic_crawler** | Web crawling |
| **prismatic_crawler_core** | Crawler foundation |
| **prismatic_credo** | Code analysis |
| **prismatic_czech_courts** | Czech court integration |
| **prismatic_dark** | Dark web intelligence |
| **prismatic_detection_engine** | Pattern detection |
| **prismatic_ir_pvm** | IR/PVM execution |
| **prismatic_ir_pvm_web** | IR/PVM web interface |
| **prismatic_kernel** | Core kernel |
| **prismatic_logic_prolog** | Prolog integration |
| **prismatic_mcp** | MCP server |
| **prismatic_osint_business_financial** | Financial OSINT |
| **prismatic_osint_core** | OSINT foundation |
| **prismatic_osint_czech_legal** | Czech legal OSINT |
| **prismatic_osint_eu_institutions** | EU OSINT |
| **prismatic_osint_network** | Network OSINT |
| **prismatic_osint_social_media** | Social media OSINT |
| **prismatic_osint_sources** | OSINT source adapters |
| **prismatic_presales** | Sales intelligence |
| **prismatic_property_intelligence** | Real estate |
| **prismatic_storage** | Storage abstraction |
| **prismatic_storage_core** | Storage traits |
| **prismatic_storage_duckdb** | DuckDB adapter |
| **prismatic_storage_ecto** | Ecto adapter |
| **prismatic_storage_ets** | ETS adapter |
| **prismatic_storage_kuzudb** | KuzuDB adapter |
| **prismatic_storage_meilisearch** | Meilisearch adapter |
| **prismatic_storage_redis** | Redis adapter |
| **prismatic_tidewave** | Real-time streaming |
| **prismatic_tooling** | Developer tools |
| **prismatic_web** | LiveView dashboards |
| **social_agents** | Social media agents |
| **social_core** | Social core functionality |
| **social_driver** | Social automation |
| **social_fb** | Facebook integration |
| **social_test_support** | Testing utilities |
| **social_ui** | Social interface components |
| **social_vault** | Social data storage |

---

## Court System Hierarchy

Czech court system integration levels:

| Level | Court | Source |
|-------|-------|--------|
| **Constitutional** | Ústavní soud ČR | Tier 1 |
| **Supreme** | Nejvyšší soud ČR | Tier 1 |
| **High** | Vrchní soudy | Tier 1 |
| **Regional** | Krajské soudy | Tier 1 |
| **District** | Obvodní soudy | Tier 1 |
| **European** | ESLP | Tier 1 |

**Data captured**: Spisová značka, Soud, Datum rozhodnutí, Výsledek, Účastníci řízení, Odůvodnění, Pravomocnost.

---

## Czech Republic Sources

250+ Czech integrations organized by category:

| Category | Sources |
|----------|---------|
| **Business** | ARES, ČÚZK, HlídačStátu |
| **Courts** | InfoSoud, Nejvyšší soud, Ústavní soud |
| **Government** | MMR, ÚSTR |
| **Media (Tier 1)** | iROZHLAS, ČT24 |
| **Media (Tier 2)** | Deník N, Respekt, Investigace.cz |
| **Media (Tier 3)** | Aktuálně.cz, Novinky.cz |

---

## Command Reference

| Category | Commands |
|----------|----------|
| **Development** | `/orchestrate`, `/code`, `/fix`, `/test`, `/refactor`, `/optimize`, `/doc`, `/explain`, `/quickstart` |
| **Evolution** | `/evolve`, `/mycelialize`, `/mycelialize-formal`, `/mycelialize-living` |
| **Autonomous** | `/auto.cmd`, `/auto-pro.cmd`, `/auto-ultimate.cmd` |
| **Intelligence** | `/investigate`, `/email-osint`, `/google-hacking`, `/ghost-recon`, `/delta-force`, `/navy-seal`, `/green-beret`, `/falcon-strike`, `/siege-master` |
| **M&A** | `/ma-create`, `/ma-analyze`, `/ma-report`, `/ma-dashboard`, `/ma-status` |
| **Architecture** | `/analyze`, `/architect`, `/migrate`, `/integrate`, `/focus`, `/review` |
| **Crisis** | `/emergency`, `/archer-supreme` |
| **Operations** | `/agents`, `/commit`, `/connect`, `/livebook`, `/health`, `/deploy` |
| **Rapid** | `/svihadlo`, `/quickstart`, `/fofr` |
| **Session** | `/debrief`, `/rebrief`, `/context-preserve` |
| **Quality** | `/quality-gates`, `/quality-enforce`, `/regression-check`, `/benchmark` |
| **ChatGPT** | `/chatgpt-pack`, `/chatgpt-consult`, `/chatgpt-sync`, `/chatgpt-workflow` |

---

## Agent Categories

| Domain | Count | Examples |
|--------|-------|----------|
| **Supreme Coordinators** | 15+ | archer-supreme, supreme-coordinator, orchestrator |
| **Intelligence/OSINT** | 50+ | osint-intelligence-operative, google-hacking-specialist, email-intelligence-specialist |
| **Storage** | 20+ | storage-core-architect, adapter specialists |
| **Evolution** | 7 | evolution-orchestrator, mendel-bridge, gate-sentinel, evidence-scribe |
| **Mycelial** | 8 | mycelial-network-coordinator, pattern-propagator, emergence-detector, mycelial-healer |
| **Quality** | 10+ | qa-testing-specialist, code-review-automation-agent |
| **Security** | 15+ | penetration-testing-specialist, cloud-security-specialist |
| **Czech** | 10+ | czech-republic-supreme-commander, court specialists |
| **Social Media** | 8 | facebook-intelligence-specialist, twitter-x-intelligence-specialist, linkedin-intelligence-specialist |
| **Financial** | 5+ | financial-crimes-detection-commander, financial-forensics-specialist |
| **Deployment** | 5+ | flyio-deployment-specialist, docker-build-specialist |

---

## Metrics Reference

All platform metrics are computed dynamically. Run these commands for current values:
- `mix prismatic.stats.validate` -- umbrella apps, agents, commands, source/test files
- `mix health.score` -- platform health score with component breakdown
- `mix truth.report` -- comprehensive platform truth report

### Efficiency Metrics
- **9.4x**: CASCADE Methodology efficiency
- **381 QDP/hour**: Elimination rate
- **10x**: Orchestrator efficiency improvement
- **92%**: Cognitive load reduction
- **97.8%**: Mycelial Network success rate
- **500K/sec**: Pattern propagation throughput
- **<100ms**: End-to-end propagation latency
- **48%**: Automation rate

---

## See Also

- [CLAUDE.md](./CLAUDE.md) - Platform instructions and configuration
- [Agent Registry](.claude/AGENT_REGISTRY.md) - Complete agent catalog
- [Command Registry](.claude/COMMAND_REGISTRY.md) - Complete command catalog
- [AIAD Standard](.aiad/README.md) - AI-Assisted Development specification
- [MENDEL](.claude/MENDEL.md) - Evolution meta-agent specification
- [Knowledge Index](.claude/KNOWLEDGE_INDEX.md) - 9,476+ document cross-reference
- [Capabilities](.claude/CAPABILITIES.md) - Full platform capabilities

---

*Maintained as part of the Prismatic Platform documentation.*
*Generated: 2026-02-18*
*Terms: 410+ with full cross-references*
*Version: 3.1.0*

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
