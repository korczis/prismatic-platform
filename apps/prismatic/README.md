# Aplikace prismatic — Jádro platformy a centrální orchestrace (Core Platform Orchestration & Business Logic Hub)

[![Status](https://img.shields.io/badge/status-active-success.svg)]()
[![Version](https://img.shields.io/badge/version-1.0.0-blue.svg)]()
[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

## 🇨🇿 Manažerské shrnutí

Aplikace `prismatic` představuje jádro celé Prismatic Platform — centrální orchestrační vrstvu a hub veškeré business logiky. Postavena na Elixir/OTP umbrella architektuře integruje a koordinuje osm hlavních domén: orchestraci LLM (OpenAI, Anthropic, Ollama, LMStudio s automatickým failover), komplexní OSINT operace nad 27 000+ zdroji, koordinaci multi-agentního systému, správu prompt templates, Blackboard Pattern pro sdílení znalostí, integraci s českými státními registry (ARES, Justice.cz, ČÚZK, ISIR), property intelligence a fault-tolerant storage subsystém.

Modul slouží jako **hlavní vstupní bod** pro většinu platform features — definuje fundamentální typy, schémata, behaviour kontrakty a supervision tree, ze kterých čerpají všechny ostatní `prismatic_*` aplikace. Implementuje Domain-Driven Design s ohraničenými kontexty, hierarchické supervision trees pro odolnost vůči chybám (`:one_for_one` strategy s nezávislou izolací failure), a actor model concurrency přes GenServers a DynamicSupervisors. Obsahuje rovněž epistemic verification system s 9-bodovým validačním frameworkem pro evidence chains a hot code upgrade infrastrukturu pro zero-downtime deployments.

Typické use-cases: spuštění komplexního DD vyšetřování (ARES + Justice.cz + ISIR + ČÚZK paralelně), orchestrace LLM chatu s persistentní pamětí přes ChatSessionSupervisor, správa OSINT pipeline s rate-limited HTTP klienty, koordinace specializovaných AI agentů přes PrismaticAgents runtime. Prismatic spolupracuje úzce s `prismatic_web` (UI vrstva), `prismatic_api` (REST gateway), `prismatic_agents` (agent runtime) a všemi `prismatic_storage_*` adaptéry pro persistenci dat.

## Abstract

`prismatic` serves as the central orchestration layer and business logic hub for the entire Prismatic Platform. Built on a robust Elixir/OTP foundation, it implements a sophisticated multi-domain system that integrates and coordinates diverse functionalities including Large Language Model (LLM) orchestration, comprehensive Open-Source Intelligence (OSINT) operations, multi-agent system coordination, and specialized data source management. Through its behaviour-based architecture and advanced concurrency patterns, this module forms the core of an enterprise-grade intelligence operations platform, ensuring fault tolerance, scalability, and intelligent automation of complex workflows.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Managing a complex ecosystem of specialized AI agents, diverse data sources, and advanced analytical tools within a single platform demands a powerful, resilient, and extensible core. Decentralized approaches often struggle with consistency and holistic oversight, while overly monolithic designs stifle agility. `prismatic` addresses these challenges by integrating principles from distributed systems, software architecture, and AI orchestration:

-   **Orchestration & Choreography in Distributed Systems:** `prismatic` primarily acts as an orchestrator, providing centralized control over complex, multi-step workflows involving various agents and services. This approach ensures consistent execution, simplifies error handling, and provides a single point of control for high-level business logic, complementing decentralized choreography patterns used in specific micro-interactions.
-   **Domain-Driven Design (DDD) & Bounded Contexts:** The application's structure around 8 major domains (e.g., `LLM Integration`, `Czech Intelligence`, `OSINT Operations`, `Agent Coordination`) directly applies DDD principles. Each domain represents a bounded context, managing its internal complexity and communicating with other domains via well-defined interfaces, enhancing modularity, maintainability, and scalability.
-   **Actor Model Concurrency & Fault Tolerance (Elixir/OTP):** Leveraging Elixir/OTP's actor model (implemented via GenServers) and hierarchical supervision trees, `prismatic` is inherently designed for high concurrency, resilience, and self-healing. Individual processes (actors) encapsulate state and communicate via messages, preventing shared-memory concurrency issues and enabling automatic recovery from failures without impacting the entire system.
-   **Knowledge Representation & Management (Blackboard Pattern):** The integration of the [Blackboard Pattern](#blackboard) and `Prompt Library` domains facilitates a shared knowledge space where various agents can contribute, retrieve, and refine information collaboratively, enabling complex problem-solving and continuous learning.
-   **Intelligent Automation & AI-Driven Workflows:** At its core, `prismatic` enables intelligent automation by orchestrating complex workflows that often involve human-like reasoning and decision-making by AI agents. This transforms multi-stage operational processes into coherent, AI-driven pipelines.

---

## 2. Architecture & Design

`prismatic` serves as the primary coordination layer, integrating disparate services and business logic under a robust Elixir/OTP umbrella application.

### 2.1 System Composition (High-Level Domain Architecture)

```mermaid
graph TD
    subgraph External Interfaces
        A[Prismatic API (/api)] -- Queries/Commands --> B{Prismatic Core Application};
        C[Prismatic Web (UI)] -- Interacts Via --> B;
        D[Prismatic IDE (Development)] -- Manages Workflows --> B;
    end

    subgraph "Prismatic Core Application (prismatic)"
        B -- Orchestrates --> E[LLM Integration Domain];
        B -- Orchestrates --> F[Czech Intelligence Domain];
        B -- Orchestrates --> G[OSINT Operations Domain];
        B -- Orchestrates --> H[Agent Coordination Domain];
        B -- Orchestrates --> I[Prompt Library Domain];
        B -- Orchestrates --> J[Blackboard Pattern Domain];
        B -- Orchestrates --> K[Property Intelligence Domain];
        B -- Orchestrates --> L[Storage & Crawlers Domain];
        E & F & G & H & I & J & K & L -- Utilizes --> M[Prismatic Core (Library)];
        E & F & G & H & I & J & K & L -- Persists Data To --> N[Prismatic Storage];
        H -- Deploys --> O[Prismatic Agents];
        B -- Ensures Safety & Alignment Via --> P[Prismatic AI Alignment Core];
    end

    subgraph External Services
        Q[LLM Providers (OpenAI, Anthropic)] <-- Connects To --> E;
        R[Czech Government APIs (ARES, ČÚZK)] <-- Connects To --> F;
        S[Global OSINT Sources] <-- Connects To --> G;
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
    style E fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style F fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style G fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style H fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style I fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style J fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style K fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style L fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style M fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style N fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style O fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style P fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
```elixir

### 2.2 OTP Supervision Tree

```elixir
Prismatic.Application (Supervisor, strategy: :one_for_one)
├── Prismatic.Repo (Ecto.Repo) - PostgreSQL connection pool
├── DNSCluster - Service discovery
├── {Phoenix.PubSub, name: Prismatic.PubSub} - Event broadcasting
├── {Registry, name: PrismaticWeb.LLM.ChatRegistry} - Process registry
├── Prismatic.OSINT.SourcesInitializer - 27K sources loader
│
├── Prismatic.Storage.Supervisor - Storage domain
│   ├── Storage adapters (ETS, Ecto, Meilisearch, KuzuDB)
│   └── Prismatic.Storage.TelemetrySupervisor - Metrics
│
├── Prismatic.LLM.Supervisor - LLM domain
│   ├── Prismatic.LLM.Orchestrator (GenServer) - Request routing
│   ├── Prismatic.LLM.MemoryManager (GenServer) - Memory management
│   └── Prismatic.LLM.ChatSessionSupervisor (DynamicSupervisor)
│       └── [ChatSession processes] - One per active conversation
│
├── Prismatic.Crawler.Supervisor - Web crawler domain
├── Prismatic.PropertyIntelligence.Supervisor - Property data domain
└── Prismatic.CrossDomain.Supervisor - Cross-cutting concerns
```text

**Supervision Strategy**: `:one_for_one` - Independent failure isolation. Each child can crash and restart without affecting siblings.

### 2.3 Key Features

-   **LLM Integration (20 modules)**: Multi-provider Large Language Model (LLM) orchestration with unified API, decorator patterns (Logger, Memory, Archive), multi-tier memory management, chat coordination, and automatic failover. Leverages [MCP (Model Context Protocol)](#mcp-model-context-protocol).
-   **Czech Intelligence (4 modules)**: Native clients for Czech government registries (ARES, ČÚZK, Justice.cz) providing a unified facade for comprehensive due diligence.
-   **OSINT Operations (15 modules)**: Advanced Open-Source Intelligence gathering and analysis from 27,000+ sources, including specialized Czech legal investigations, automated report generation, and link analysis.
-   **Agent Coordination (9 modules)**: Multi-agent orchestration system with protocol-based communication, a workflow engine, metrics collection, relationship management, and load balancing for `prismatic_agents`.
-   **Prompt Library (5 modules)**: Template management system with versioning, TimescaleDB-backed storage, and multiple storage adapters for prompt templates.
-   **Blackboard Pattern (6 modules)**: Implementation of the [Blackboard Pattern](#blackboard) for a collaborative knowledge space, facilitating centralized information sharing and frame management between agents.
-   **Property Intelligence (2 modules)**: Real estate and property data analysis, including ČÚZK integration for ownership analysis.
-   **Storage & Crawlers (4 modules)**: Domain supervision for fault-tolerant storage adapter management ([prismatic_storage](#prismatic_storage)), telemetry integration, web crawler framework, and respectful rate limiting.

---

## 3. Platform Integration & Usage

`prismatic` is the operational core, driving intelligence workflows and connecting all major components of the Prismatic Platform.

-   **[Prismatic API (`/api`)]**: The `prismatic_api` serves as the public-facing GraphQL interface, exposing all major functionalities and data orchestrated by `prismatic`, from LLM interactions to OSINT investigations.
-   **[Prismatic Academy (`/academy`)]**: The Academy offers comprehensive courses and practical workshops on understanding `prismatic`'s architecture, leveraging its LLM and OSINT capabilities, and developing advanced agent workflows.
-   **[Prismatic IDE (`/ide`)]**: Developers use the IDE to extend `prismatic`'s core business logic, develop new domain-specific modules, integrate external services, and build complex intelligence workflows.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is crucial for simulating and testing `prismatic`'s complex multi-domain workflows, evaluating the performance of LLM orchestrations, and validating agent coordination strategies under various scenarios.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic` relies heavily on `prismatic_core` for foundational utilities, shared schemas, and common behaviors, ensuring platform-wide consistency and robustness.
-   **[Prismatic Agents (`prismatic_agents`)]**: This module directly orchestrates and manages the lifecycle of specialized AI agents deployed via `prismatic_agents`, assigning tasks, monitoring performance, and coordinating their collective intelligence.
-   **[Prismatic OSINT Core (`prismatic_osint_core`)]**: `prismatic` integrates deeply with `prismatic_osint_core` to perform sophisticated OSINT operations, leveraging its extensive source base and analytical capabilities.
-   **[Prismatic Web (`prismatic_web`)]**: The main web interface provides dashboards and user interaction points for `prismatic`'s features, from monitoring LLM usage to reviewing OSINT investigation reports.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Ensures that all AI orchestration and decision-making driven by `prismatic` adheres to human values and ethical principles, providing critical oversight and intervention mechanisms.
-   **[App AI Evo Monitor (`app_ai_evo_monitor`)]**: Tracks the evolutionary progress of AI systems orchestrated by `prismatic`, detecting bifurcations and ensuring controlled adaptation.
-   **[App AI Interpretability (`app_ai_interpretability`)]**: Provides explanations for decisions and actions taken by `prismatic`'s AI components, fostering transparency and trust.
-   **[App AI Metacognitive (`app_ai_metacognitive`)]**: Analyzes the reasoning processes of `prismatic`'s AI, detecting biases and quantifying uncertainty to improve decision quality.
-   **[App AI Safety (`app_ai_safety`)]**: Enforces safety constraints on all AI components and workflows orchestrated by `prismatic`, triggering alerts or halts as necessary.
-   **[App AI Transparency (`app_ai_transparency`)]**: Maintains comprehensive audit trails and data provenance for all AI-driven operations orchestrated by `prismatic`, ensuring accountability.
-   **[App AI Value Align (`app_ai_value_align`)]**: Integrates specific human value models into `prismatic`'s orchestration, ensuring that AI decisions reflect desired ethical outcomes.
-   **[Prismatic Storage (`prismatic_storage`)]**: `prismatic` utilizes `prismatic_storage` to interact with various data stores, providing a unified abstraction for all persistence needs.

### 3.1 Quick Start

#### Installation

Add `prismatic` to your application dependencies:

```elixir
def deps do
  [
    {:prismatic, in_umbrella: true}
  ]
end
```text

### 3.2 Configuration

```elixir
# config/config.exs
config :prismatic, Prismatic.LLM,
  default_provider: :openai,
  fallback_providers: [:anthropic, :ollama],
  providers: %{
    openai: %{
      enabled: true,
      default_model: "gpt-4-turbo"
    },
    anthropic: %{
      enabled: true,
      default_model: "claude-3-5-sonnet-20241022"
    }
  }

config :prismatic, Prismatic.Repo,
  database: "prismatic_dev",
  username: "postgres",
  password: "postgres",
  hostname: "localhost"
```elixir

### 3.3 Environment Variables

```bash
# LLM Provider API Keys
export OPENAI_API_KEY="sk-..."
export ANTHROPIC_API_KEY="sk-ant-..."

# Czech Registry Access
export ARES_API_KEY="..."          # Optional: For ARES API access
export CUZK_USERNAME="..."          # Required for ČÚZK access
export CUZK_PASSWORD="..."

# OSINT Configuration
export OSINT_SOURCES_PATH=".claude/knowledge/06-osint/27k-sources"

# Database
export DATABASE_URL="postgres://user:pass@localhost/prismatic_dev"
```text

### 3.4 Usage Examples

#### LLM Chat Example

```elixir
# Simple chat with default provider (OpenAI GPT-4)
{:ok, response} = Prismatic.LLM.chat(
  "Explain functional programming in Elixir",
  %{},
  []
)
IO.puts(response)
# => "Functional programming in Elixir emphasizes immutable data..."

# Chat with specific provider (Claude)
{:ok, response} = Prismatic.LLM.chat(
  "Write a GenServer for rate limiting",
  %{},
  provider: :anthropic,
  model: "claude-3-5-sonnet-20241022"
)

# Streaming chat
{:ok, stream} = Prismatic.LLM.stream(
  "Generate a long essay",
  %{},
  provider: :openai
)

stream
|> Stream.each(&IO.write/1)
|> Stream.run()
```text

#### Czech Registry Lookup

```elixir
alias Prismatic.Registries.CzechRegistryClient

# Comprehensive due diligence search (all four registries, or pick some
# with registries: [:ares, :justice, :isir, :cuzk])
{:ok, results} = CzechRegistryClient.comprehensive_search("Martin Pavlik")

# One entry per registry, each %{status: :success, data: [...]} or
# %{status: :error, reason: reason}; an error is "not read", never "none":
# - :ares    ARES business registry
# - :justice public register (or.justice.cz)
# - :isir    insolvency proceedings
# - :cuzk    always {:error, :not_publicly_searchable}: ČÚZK has no public owner search
# - :summary registries_answered / registries_failed / total_matches

IO.inspect(results, label: "Due Diligence Results")

# Search specific registry. ARES returns at most 100 subjects; when it matched more, the
# answer is {:partial, first_100, total} with the total ARES stated (pocetCelkem).
{:ok, ares_data} = Prismatic.Registries.AresClient.search_by_name("ACME s.r.o.")
{:ok, register} = Prismatic.Registries.JusticeClient.search_commercial_register("ACME s.r.o.")
{:error, :not_publicly_searchable} = Prismatic.Registries.CuzkClient.search_by_owner("Jan Novák")
```text

#### OSINT Investigation

```elixir
alias Prismatic.OSINT.Investigation

# Start comprehensive OSINT investigation
{:ok, investigation} = Investigation.start(%{
  target_name: "ACME Corporation",
  target_location: "Prague, Czech Republic",
  investigation_type: "comprehensive"
})

# Investigation runs asynchronously via supervised agents
# Check status
{:ok, status} = Investigation.get_status(investigation.id)
IO.inspect(status)
# => %{status: "running", progress: 45, completed_sources: 127, total_sources: 283}

# Get results when completed
{:ok, report} = Investigation.get_report(investigation.id)

# Report includes:
# - Commercial register data
# - Court cases and legal proceedings
# - Insolvency records
# - Property ownership
# - Link analysis graph
# - Risk assessment
```text

---

## 4. Domain Overview

### 4.1 LLM Integration (`lib/prismatic/llm/`)

**Purpose**: Unified interface for multiple LLM providers with automatic failover.

**Key Modules**:
- `Prismatic.LLM` - Main API entry point
- `Prismatic.LLM.Behaviour` - Provider interface specification
- `Prismatic.LLM.Client.{OpenAI, Anthropic, Ollama, LMStudio}` - Provider implementations
- `Prismatic.LLM.MemoryManager` - GenServer for conversation memory
- `Prismatic.LLM.ChatSessionSupervisor` - DynamicSupervisor for chat sessions

**Integration Points**: `prismatic_web` (chat interface), `prismatic_agents` (agent runtime)

### 4.2 Czech Registry Integration (`lib/prismatic/registries/`)

**Purpose**: Native clients for Czech government data sources.

**Data Sources**:
- ARES: Business Registry API client (Administrativní registr ekonomických subjektů)
- Justice.cz: Commercial register, court cases, insolvency
- ČÚZK: Land registry, property ownership, cadastral maps

### 4.3 OSINT Operations (`lib/prismatic/osint/`)

**Purpose**: Intelligence gathering from 27K+ open sources.

**Capabilities**:
- Automated multi-source investigations
- Czech legal system specialization
- Parallel data gathering with supervised agents
- Report generation and risk assessment

### 4.4 Agent Coordination (`lib/prismatic/agent_coordination/`)

**Purpose**: Multi-agent system orchestration and communication.

**Patterns**:
- Protocol-based communication
- Workflow-driven execution
- Metrics-driven optimization
- Relationship-aware coordination

### 4.5 Prompt Library (`lib/prismatic/prompt_library/`)

**Purpose**: Template management system with versioning.

### 4.6 Blackboard Pattern (`lib/prismatic/blackboard/`)

**Purpose**: Collaborative knowledge space implementation.

### 4.7 Property Intelligence (`lib/prismatic/property_intelligence/`)

**Purpose**: Real estate and property data analysis.

### 4.8 Storage & Crawlers (`lib/prismatic/storage_crawlers/`)

**Purpose**: Domain supervision and data management.

---

## 5. Testing

```bash
# All tests
mix test

# With coverage
mix test --cover

# Watch mode
mix test.watch
```

---

## 6. AIAD Integration

This application is integrated with the **AIAD (AI-Assisted Development)** ecosystem.

### Related Agents

| Agent | Domain | Purpose |
|-------|--------|---------|
| **[supreme-commander](../../.aiad/agents/supreme-commander.agent.md)** | Platform | Platform-wide strategic authority |
| **[archer-supreme](../../.aiad/agents/archer-supreme.agent.md)** | Operations | Impossible mission execution |
| **[tactical-command](../../.aiad/agents/tactical-command.agent.md)** | Coordination | Multi-domain coordination |
| **[osint-intelligence-operative](../../.aiad/agents/osint-intelligence-operative.agent.md)** | OSINT | Intelligence gathering |
| **[risk-intelligence-commander](../../.aiad/agents/risk-intelligence-commander.agent.md)** | Analysis | Risk assessment |

### Related Commands

| Command | Purpose |
|---------|---------|
| `/orchestrate` | AI-powered task routing (10× efficiency) |
| `/investigate` | Comprehensive OSINT investigation |
| `/archer-supreme` | Ultimate authority for impossible missions |
| `/emergency` | Crisis response with supreme authority |

### Doctrine Compliance

-   **NO MERCY, NO DOUBTS** - Universal execution doctrine enforced
-   **Stack-Based Conversation Mode** - Epistemic architecture enabled
-   **Quality Gates** - 100/100 quality score maintained

---

## 7. References

-   [Orchestration vs. Choreography in Microservices - NGINX](https://www.nginx.com/blog/orchestration-vs-choreography-in-microservices/) (placeholder, link may vary)
-   [Domain-Driven Design - Wikipedia](https://en.wikipedia.org/wiki/Domain-driven_design)
-   [The Actor Model in Elixir - Elixir School](https://elixirschool.com/en/lessons/advanced/otp-concurrency/) (placeholder, link may vary)
-   [AI Alignment Problem - 80,000 Hours](https://80000hours.org/problem-profiles/ai-alignment/)
-   **[Back to Apps Overview](../README.md)**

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

## Benchmarks

See [bench/](bench/) for performance benchmarks and load tests.

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_agents`](../prismatic_agents/README.md)
- [`prismatic_bifurcation`](../prismatic_bifurcation/README.md)
- [`prismatic_core`](../prismatic_core/README.md)
- [`prismatic_dd`](../prismatic_dd/README.md)
- [`prismatic_intelligence`](../prismatic_intelligence/README.md)
- [`prismatic_ir_pvm`](../prismatic_ir_pvm/README.md)
- [`prismatic_kernel`](../prismatic_kernel/README.md)
- [`prismatic_mcp`](../prismatic_mcp/README.md)
- [`prismatic_nabla`](../prismatic_nabla/README.md)
- [`prismatic_osint_sources`](../prismatic_osint_sources/README.md)
- [`prismatic_power_graph`](../prismatic_power_graph/README.md)
- [`prismatic_quality_intelligence`](../prismatic_quality_intelligence/README.md)
- [`prismatic_storage`](../prismatic_storage/README.md)
- [`prismatic_storage_core`](../prismatic_storage_core/README.md)
- [`prismatic_storage_duckdb`](../prismatic_storage_duckdb/README.md)
- [`prismatic_storage_ecto`](../prismatic_storage_ecto/README.md)
- [`prismatic_storage_ets`](../prismatic_storage_ets/README.md)
- [`prismatic_storage_kuzudb`](../prismatic_storage_kuzudb/README.md)
- [`prismatic_storage_meilisearch`](../prismatic_storage_meilisearch/README.md)
- [`prismatic_storage_redis`](../prismatic_storage_redis/README.md)

### Used By

Apps that depend on this one:

- [`prismatic_academy`](../prismatic_academy/README.md)
- [`prismatic_agents`](../prismatic_agents/README.md)
- [`prismatic_api`](../prismatic_api/README.md)
- [`prismatic_claude`](../prismatic_claude/README.md)
- [`prismatic_compliance`](../prismatic_compliance/README.md)
- [`prismatic_crawler_core`](../prismatic_crawler_core/README.md)
- [`prismatic_czech_autocrawler`](../prismatic_czech_autocrawler/README.md)
- [`prismatic_czech_courts`](../prismatic_czech_courts/README.md)
- [`prismatic_hawkeye`](../prismatic_hawkeye/README.md)
- [`prismatic_intelligence_fusion`](../prismatic_intelligence_fusion/README.md)
- [`prismatic_ir_pvm_web`](../prismatic_ir_pvm_web/README.md)
- [`prismatic_labs`](../prismatic_labs/README.md)
- [`prismatic_perimeter_web`](../prismatic_perimeter_web/README.md)
- [`prismatic_presales`](../prismatic_presales/README.md)
- [`prismatic_system`](../prismatic_system/README.md)
- [`prismatic_visitor_intelligence`](../prismatic_visitor_intelligence/README.md)
- [`prismatic_web`](../prismatic_web/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `AIAD.AdaptationEngine`
- `AIAD.Adapters`
- `AIAD.Adapters.Aide`
- `AIAD.Adapters.Claude`
- `AIAD.Adapters.Generic`
- `AIAD.Adapters.Zed`
- `AIAD.BackupManager`
- `AIAD.Bootstrap`
- `AIAD.Bridge.Adapters.Behaviour`
- `AIAD.Bridge.Adapters.ClaudeCode`
- `AIAD.Bridge.Adapters.Generic`
- `AIAD.Bridge.Adapters.Zed`
- `AIAD.Bridge.ChangeDetector`
- `AIAD.Bridge.ConflictResolver`
- `AIAD.Bridge.Exporter`
- `AIAD.Bridge.FileWatcher`
- `AIAD.Bridge.Merger`
- `AIAD.Bridge.Parser`
- `AIAD.Bridge.RegistryParser`
- `AIAD.Bridge.Sync`
- `AIAD.Bridge.SyncProtocol`
- `AIAD.Bridge.ToolDetector`
- `AIAD.Bridge.Validator`
- `AIAD.Bridge.WriteBackEngine`
- `AIAD.Builder`
- `AIAD.DeploymentEngine`
- `AIAD.Detection`
- `AIAD.Doctor`
- `AIAD.ExecutionPlan`
- `AIAD.ExecutionPlan.AcceptanceCriteria`
- `AIAD.ExecutionPlan.Context`
- `AIAD.ExecutionPlan.ExecutionHints`
- `AIAD.ExecutionPlan.Intent`
- `AIAD.ExecutionPlan.Meta`
- `AIAD.ExecutionPlan.RiskFlag`
- `AIAD.ExecutionPlan.Test`
- `AIAD.Extractor`
- `AIAD.Indexer`
- `AIAD.InjectionCoordinator`
- `AIAD.IntelligenceSelector`
- `AIAD.Loader`
- `AIAD.MCPHordeBlackboard.Config`
- `AIAD.MCPHordeBlackboard.DistributedCoordinator`
- `AIAD.MergeStrategy`
- `AIAD.Parser`
- `AIAD.PlanFromConversation`
- `AIAD.ProjectAnalyzer`
- `AIAD.TemplateGenerator`
- `AIAD.VerificationEngine`
- `ActionPlan`
- `AgentFrame`
- `AgentMeta`
- `Alert`
- `Analysis`
- `Artifact`
- `Behaviour`
- `BenchmarkAction`
- `BlockedOperationError`
- `BridgeError`
- `CalibrationRecord`
- `ChatAction`
- `CommandFrame`
- `CompareAction`
- `CompleteAction`
- `CompositeEvaluator`
- `ConfigAction`
- `ContentArtifact`
- `Cycle`
- `CycleMetrics`
- `Decision`
- `Edge`
- `EntityModality`
- `EntityTrait`
- `Envelope`
- `EpistemicInvariant`
- `EstimateAction`
- `EventProcessor`
- `Evidence`
- `EvidenceNode`
- `ExecutionResult`
- `FeatureControl`
- `Fix`
- `Gate`
- `Hawkeye.Billing`
- `Hawkeye.Billing.DodoClient`
- `Hawkeye.Billing.DodoProvider`
- `Hawkeye.Billing.EnrichmentUsage`
- `Hawkeye.Billing.EntitlementEnforcer`
- `Hawkeye.Billing.Entitlements`
- `Hawkeye.Billing.LimitEvents`
- `Hawkeye.Billing.MonthlyUniqueVisitor`
- `Hawkeye.Billing.Provider`
- `Hawkeye.Billing.ProviderFactory`
- `Hawkeye.Billing.UsageTracker`
- `Hawkeye.Billing.WorkspaceSubscription`
- `HealthAction`
- `IR.Engine`
- `IdentityHypothesis`
- `Ingest`
- `IntentExtractor`
- `Issue`
- `JobState`
- `LearnedPattern`
- `LearningState`
- `Lesson`
- `Load`
- `LoopResult`
- `MCPServerFrame`
- `Message`
- `Metadata`
- `Metrics`
- `Mix.Tasks.Adr.Create`
- `Mix.Tasks.Adr.Impact`
- `Mix.Tasks.Adr.List`
- `Mix.Tasks.Adr.Report`
- `Mix.Tasks.Adr.Status`
- `Mix.Tasks.Adr.Validate`
- `Mix.Tasks.AgentDoctrine.Propagate`
- `Mix.Tasks.AiOptimization`
- `Mix.Tasks.Aiad.ApplyPlan`
- `Mix.Tasks.Aiad.Bootstrap`
- `Mix.Tasks.Aiad.Commands.ValidateOrchestration`
- `Mix.Tasks.Aiad.CommitGate`
- `Mix.Tasks.Aiad.Enhance`
- `Mix.Tasks.Aiad.Gates.Explain`
- `Mix.Tasks.Aiad.Health`
- `Mix.Tasks.Aiad.Import`
- `Mix.Tasks.Aiad.Incidents`
- `Mix.Tasks.Aiad.Index`
- `Mix.Tasks.Aiad.Inject.Test`
- `Mix.Tasks.Aiad.SixSigma`
- `Mix.Tasks.Aiad.Status`
- `Mix.Tasks.Aiad.Sync`
- `Mix.Tasks.Aiad.TamperGuard`
- `Mix.Tasks.Aiad.Tools`
- `Mix.Tasks.Aiad.Validate`
- `Mix.Tasks.Aiad.Watch`
- `Mix.Tasks.Archer.Swarm`
- `Mix.Tasks.AutoLoop`
- `Mix.Tasks.AutoTodoEngine`
- `Mix.Tasks.Autoevolve`
- `Mix.Tasks.Autoheal`
- `Mix.Tasks.Benchee.Dashboard`
- `Mix.Tasks.Benchmark`
- `Mix.Tasks.Benchmark.All`
- `Mix.Tasks.Benchmark.Apps`
- `Mix.Tasks.Benchmark.Baseline`
- `Mix.Tasks.Benchmark.Compare`
- `Mix.Tasks.Benchmark.Gate`
- `Mix.Tasks.Benchmark.Runtime`
- `Mix.Tasks.Benchmark.Startup`
- `Mix.Tasks.Benchmark.Unified`
- `Mix.Tasks.Benchmark.VisitorIntelligence`
- `Mix.Tasks.Blackboard`
- `Mix.Tasks.Blackboard.Backup`
- `Mix.Tasks.Blackboard.Benchmark`
- `Mix.Tasks.Blackboard.Debug`
- `Mix.Tasks.Blackboard.Export`
- `Mix.Tasks.Blackboard.Frame`
- `Mix.Tasks.Blackboard.Frame.Create`
- `Mix.Tasks.Blackboard.Frame.Delete`
- `Mix.Tasks.Blackboard.Frame.Export`
- `Mix.Tasks.Blackboard.Frame.List`
- `Mix.Tasks.Blackboard.Frame.Search`
- `Mix.Tasks.Blackboard.Frame.Show`
- `Mix.Tasks.Blackboard.Import`
- `Mix.Tasks.Blackboard.Interactive`
- `Mix.Tasks.Blackboard.Ks`
- `Mix.Tasks.Blackboard.Ks.Discover`
- `Mix.Tasks.Blackboard.Ks.List`
- `Mix.Tasks.Blackboard.Ks.Register`
- `Mix.Tasks.Blackboard.Ks.Show`
- `Mix.Tasks.Blackboard.Ks.Test`
- `Mix.Tasks.Blackboard.Ks.Unregister`
- `Mix.Tasks.Blackboard.Metrics`
- `Mix.Tasks.Blackboard.Restore`
- `Mix.Tasks.Blackboard.Status`
- `Mix.Tasks.Blackboard.Validate`
- `Mix.Tasks.Cache.Smart`
- `Mix.Tasks.Cascade.Apply`
- `Mix.Tasks.Cascade.Fix`
- `Mix.Tasks.Cascade.Scan`
- `Mix.Tasks.Chatgpt.Chat`
- `Mix.Tasks.Chatgpt.Status`
- `Mix.Tasks.Chatgpt.Sync`
- `Mix.Tasks.Check.Consistency`
- `Mix.Tasks.Check.Doctrines`
- `Mix.Tasks.Check.Doctrines.Ast.AstEnforcer`
- `Mix.Tasks.Check.Doctrines.Ast.PerfChecker`
- `Mix.Tasks.Check.Doctrines.Ast.SealChecker`
- `Mix.Tasks.Check.Doctrines.Ast.ZeroChecker`
- `Mix.Tasks.Check.Doctrines.Deps`
- `Mix.Tasks.Check.Doctrines.Docs`
- `Mix.Tasks.Check.Doctrines.DoctestAnalyzer`
- `Mix.Tasks.Check.Doctrines.Fllm`
- `Mix.Tasks.Check.Doctrines.Gitl`
- `Mix.Tasks.Check.Doctrines.Helpers`
- `Mix.Tasks.Check.Doctrines.Hygiene`
- `Mix.Tasks.Check.Doctrines.Know`
- `Mix.Tasks.Check.Doctrines.M5m`
- `Mix.Tasks.Check.Doctrines.Mloc`
- `Mix.Tasks.Check.Doctrines.Nclb`
- `Mix.Tasks.Check.Doctrines.Nllb`
- `Mix.Tasks.Check.Doctrines.Nmnd`
- `Mix.Tasks.Check.Doctrines.Nmsc`
- `Mix.Tasks.Check.Doctrines.Nwb`
- `Mix.Tasks.Check.Doctrines.Orch`
- `Mix.Tasks.Check.Doctrines.Otel`
- `Mix.Tasks.Check.Doctrines.Perf`
- `Mix.Tasks.Check.Doctrines.Rdme`
- `Mix.Tasks.Check.Doctrines.Seal`
- `Mix.Tasks.Check.Doctrines.Tach`
- `Mix.Tasks.Check.Doctrines.Team`
- `Mix.Tasks.Check.Doctrines.Zero`
- `Mix.Tasks.Claim.Validate`
- `Mix.Tasks.Complexity`
- `Mix.Tasks.Context.Chatgpt`
- `Mix.Tasks.Darwinize`
- `Mix.Tasks.Dd.Seed.All`
- `Mix.Tasks.Dd.Seed.AresSweep`
- `Mix.Tasks.Dd.Seed.CourtParties`
- `Mix.Tasks.Dd.Seed.Forbes`
- `Mix.Tasks.Dd.Seed.Isir`
- `Mix.Tasks.Dd.Seed.LocalGov`
- `Mix.Tasks.Dd.Seed.Parliament`
- `Mix.Tasks.Dd.Seed.Pep`
- `Mix.Tasks.Dd.Seed.Sanctions`
- `Mix.Tasks.Dd.Seed.Senate`
- `Mix.Tasks.Dd.Seed.Status`
- `Mix.Tasks.Dd.Seed.TopFirms`
- `Mix.Tasks.Deps.Health`
- `Mix.Tasks.Docs.Archive`
- `Mix.Tasks.Docs.FixLinks`
- `Mix.Tasks.Docs.Generate`
- `Mix.Tasks.Docs.Index`
- `Mix.Tasks.Docs.Sync`
- `Mix.Tasks.Docs.Validate`
- `Mix.Tasks.Doctor.McpBlackboard`
- `Mix.Tasks.Doctrine.AstCheck`
- `Mix.Tasks.Doctrine.Validate`
- `Mix.Tasks.DriftDetection`
- `Mix.Tasks.Dx.Brutal`
- `Mix.Tasks.Dx.Fix`
- `Mix.Tasks.Dx.Quick`
- `Mix.Tasks.Dx.Status`
- `Mix.Tasks.Epistemic.EnforceContracts`
- `Mix.Tasks.Evidence.Enforce`
- `Mix.Tasks.EvoStats`
- `Mix.Tasks.EvoStats.Benchmark`
- `Mix.Tasks.EvoStats.Evolve`
- `Mix.Tasks.EvoStats.Status`
- `Mix.Tasks.Evolution.Steroids`
- `Mix.Tasks.Evolve`
- `Mix.Tasks.EvolveMycelialize`
- `Mix.Tasks.EvolvePatterns`
- `Mix.Tasks.Feature.New`
- `Mix.Tasks.Feature.Report`
- `Mix.Tasks.Feature.Verify`
- `Mix.Tasks.Formal.Verify`
- `Mix.Tasks.Generate27kOsint`
- `Mix.Tasks.Genetics`
- `Mix.Tasks.GeoNames.Load`
- `Mix.Tasks.GeoNames.Stats`
- `Mix.Tasks.GitTrees`
- `Mix.Tasks.Gitlab.OsintAdapters`
- `Mix.Tasks.Glossary.Export`
- `Mix.Tasks.GoogleDorks.Load`
- `Mix.Tasks.Hawkeye.CreateUser`
- `Mix.Tasks.Hawkeye.Demo`
- `Mix.Tasks.Hawkeye.Dev.Reset`
- `Mix.Tasks.Hawkeye.SeedTestUser`
- `Mix.Tasks.Hawkeye.Server`
- `Mix.Tasks.Hawkeye.Simulate`
- `Mix.Tasks.Hawkeye.Smoke`
- `Mix.Tasks.Hawkeye.Verify`
- `Mix.Tasks.Heal`
- `Mix.Tasks.Healing.Autofix`
- `Mix.Tasks.Healing.Status`
- `Mix.Tasks.Healing.Trigger`
- `Mix.Tasks.Health.Monitor`
- `Mix.Tasks.Health.Report`
- `Mix.Tasks.Health.Score`
- `Mix.Tasks.Horde.MigrateEcosystem`
- `Mix.Tasks.Hygiene.Scan`
- `Mix.Tasks.Incident.Detect`
- `Mix.Tasks.Incident.Loop`
- `Mix.Tasks.Ingest.Dlq.Abandon`
- `Mix.Tasks.Ingest.Dlq.Replay`
- `Mix.Tasks.Invariants.Check`
- `Mix.Tasks.Investigate.Person`
- `Mix.Tasks.Issues`
- `Mix.Tasks.Livebook`
- `Mix.Tasks.Llm.Models`
- `Mix.Tasks.Llm.Providers.Health`
- `Mix.Tasks.Llm.Route`
- `Mix.Tasks.Llm.SmokeTest`
- `Mix.Tasks.Logs.Autoheal`
- `Mix.Tasks.Logs.Clean`
- `Mix.Tasks.Logs.Errors`
- `Mix.Tasks.Logs.Files`
- `Mix.Tasks.Logs.Search`
- `Mix.Tasks.Logs.Tail`
- `Mix.Tasks.Mcp.Autoboot`
- `Mix.Tasks.Mcp.Exec`
- `Mix.Tasks.Mcp.Info`
- `Mix.Tasks.Mcp.Service`
- `Mix.Tasks.Mcp.Status`
- `Mix.Tasks.Mcp.Vector.Backfill`
- `Mix.Tasks.Mcp.Vector.Setup`
- `Mix.Tasks.Mcp.Vector.Vacuum`
- `Mix.Tasks.Mendelize`
- `Mix.Tasks.MetaEvolution`
- `Mix.Tasks.MetaSelfEvolve`
- `Mix.Tasks.Mission.Status`
- `Mix.Tasks.Mycelialize`
- `Mix.Tasks.Mycelialize.Mcp`
- `Mix.Tasks.Mycelialize.Propagate`
- `Mix.Tasks.Mycelium`
- `Mix.Tasks.Mycelium.Discover`
- `Mix.Tasks.Mycelium.Network`
- `Mix.Tasks.Mycelium.Tasks`
- `Mix.Tasks.MycializeLiving`
- `Mix.Tasks.Navigation`
- `Mix.Tasks.Navigation.External`
- `Mix.Tasks.Navigation.Liveview`
- `Mix.Tasks.Navigation.Performance`
- `Mix.Tasks.Navigation.Performance.Gate`
- `Mix.Tasks.Navigation.Smoke`
- `Mix.Tasks.Navigation.Zola`
- `Mix.Tasks.Neuroevolve.Convert`
- `Mix.Tasks.Nmnd`
- `Mix.Tasks.Nmnd.Optimized`
- `Mix.Tasks.NoMercy`
- `Mix.Tasks.Observability.Reindex`
- `Mix.Tasks.Observability.Retention`
- `Mix.Tasks.Ollama.Chat`
- `Mix.Tasks.Orchestration.Demo`
- `Mix.Tasks.Osint`
- `Mix.Tasks.Osint.LoadSources`
- `Mix.Tasks.Osint.MvpSmoke`
- `Mix.Tasks.OsintEnrich.Enrich`
- `Mix.Tasks.OsintEnrich.Scan`
- `Mix.Tasks.OsintEnrich.Stats`
- `Mix.Tasks.OsintEnrich.Validate`
- `Mix.Tasks.OsintMvp.Coordinate`
- `Mix.Tasks.Pack`
- `Mix.Tasks.Pack.Chatgpt`
- `Mix.Tasks.Pack.Estimate`
- `Mix.Tasks.Pack.Fast`
- `Mix.Tasks.Pack.Full`
- `Mix.Tasks.Performance.Analyze`
- `Mix.Tasks.Performance.Benchmark`
- `Mix.Tasks.Performance.Check`
- `Mix.Tasks.Performance.Cleanup`
- `Mix.Tasks.Performance.Hardening`
- `Mix.Tasks.Performance.Monitor`
- `Mix.Tasks.Performance.Optimize`
- `Mix.Tasks.Prismatic.Db.Setup`
- `Mix.Tasks.Prismatic.Dd.Generate`
- `Mix.Tasks.Prismatic.Doctor`
- `Mix.Tasks.Prismatic.Registry.Search`
- `Mix.Tasks.Prismatic.Smoke`
- `Mix.Tasks.Prismatic.Stats.Validate`
- `Mix.Tasks.Prismatic.Sync.Modalities`
- `Mix.Tasks.Prismatic.Sync.Traits`
- `Mix.Tasks.Prismatic.Verify.Drift`
- `Mix.Tasks.Product.Test`
- `Mix.Tasks.Production.Deploy`
- `Mix.Tasks.Production.Health`
- `Mix.Tasks.Production.Rollback`
- `Mix.Tasks.Profile.Startup`
- `Mix.Tasks.Promo.CrossrefApplications`
- `Mix.Tasks.Promo.Enhance`
- `Mix.Tasks.Promo.EnhanceApplications`
- `Mix.Tasks.Promo.GlossaryData`
- `Mix.Tasks.Prompt.Run`
- `Mix.Tasks.Prompts.ConvertSources`
- `Mix.Tasks.Prompts.EnhanceMetadata`
- `Mix.Tasks.Quality.Adr`
- `Mix.Tasks.Quality.All`
- `Mix.Tasks.Quality.Benchmark`
- `Mix.Tasks.Quality.CredoEnforce`
- `Mix.Tasks.Quality.Dashboard`
- `Mix.Tasks.Quality.DatetimePrecision`
- `Mix.Tasks.Quality.Debt`
- `Mix.Tasks.Quality.Doctests`
- `Mix.Tasks.Quality.Doctests.AstAnalyzer`
- `Mix.Tasks.Quality.Doctests.DoctestGenerator`
- `Mix.Tasks.Quality.Doctests.PropertyTestGenerator`
- `Mix.Tasks.Quality.Doctests.Reporter`
- `Mix.Tasks.Quality.Doctests.TypespecInferrer`
- `Mix.Tasks.Quality.Dx`
- `Mix.Tasks.Quality.EnforceStandard`
- `Mix.Tasks.Quality.ForbiddenPatterns`
- `Mix.Tasks.Quality.Gates`
- `Mix.Tasks.Quality.GatesCi`
- `Mix.Tasks.Quality.GatesFast`
- `Mix.Tasks.Quality.GatesParallel`
- `Mix.Tasks.Quality.GatesSupreme`
- `Mix.Tasks.Quality.GuardFunctions`
- `Mix.Tasks.Quality.Hbfs`
- `Mix.Tasks.Quality.ImplCoverage`
- `Mix.Tasks.Quality.InvariantMetadata`
- `Mix.Tasks.Quality.MemorySafety`
- `Mix.Tasks.Quality.Monitor`
- `Mix.Tasks.Quality.Parallel`
- `Mix.Tasks.Quality.Reconnaissance`
- `Mix.Tasks.Quality.RegressionPrevention`
- `Mix.Tasks.Quality.SessionHygiene`
- `Mix.Tasks.Quality.StandardizeMix`
- `Mix.Tasks.Quality.TimingPatterns`
- `Mix.Tasks.Quality.TodoTriage`
- `Mix.Tasks.Quality.Trinity`
- `Mix.Tasks.Quality.UnsafeMapAccess`
- `Mix.Tasks.Quality.ValidateUrls`
- `Mix.Tasks.Ratchet.Check`
- `Mix.Tasks.Readme.Audit`
- `Mix.Tasks.Readme.Refresh`
- `Mix.Tasks.Readme.Scaffold`
- `Mix.Tasks.Rollback.Drill`
- `Mix.Tasks.Routes.Coverage`
- `Mix.Tasks.Routes.Scaffold`
- `Mix.Tasks.Routes.Snapshot`
- `Mix.Tasks.Seadf`
- `Mix.Tasks.Session.Health`
- `Mix.Tasks.SessionContext.Benchmark`
- `Mix.Tasks.SessionContext.Compress`
- `Mix.Tasks.Sparkline.Benchmark`
- `Mix.Tasks.Stats`
- `Mix.Tasks.Stats.UpdateDocs`
- `Mix.Tasks.Storage.Export`
- `Mix.Tasks.Storage.Import`
- `Mix.Tasks.Systematic.Integrate`
- `Mix.Tasks.Systematic.Plan`
- `Mix.Tasks.Test.Setup`
- `Mix.Tasks.Test.Supreme`
- `Mix.Tasks.Test.Supreme.BenchmarkRunner`
- `Mix.Tasks.Test.Supreme.ContractRunner`
- `Mix.Tasks.Test.Supreme.EndToEndRunner`
- `Mix.Tasks.Test.Supreme.IntegrationRunner`
- `Mix.Tasks.Test.Supreme.PropertyRunner`
- `Mix.Tasks.Test.Supreme.QualityEnforcer`
- `Mix.Tasks.Test.Supreme.RegressionRunner`
- `Mix.Tasks.Test.Supreme.UnitRunner`
- `Mix.Tasks.ThreeNl.Status`
- `Mix.Tasks.Todo.Audit`
- `Mix.Tasks.Todo.Scan`
- `Mix.Tasks.TrackingKeys.Manage`
- `Mix.Tasks.Trinity`
- `Mix.Tasks.Trinity.Delta`
- `Mix.Tasks.Trinity.Generate`
- `Mix.Tasks.Trinity.Health`
- `Mix.Tasks.Trinity.Hooks`
- `Mix.Tasks.Trinity.Report`
- `Mix.Tasks.Trinity.Status`
- `Mix.Tasks.Trinity.ThreeNl`
- `Mix.Tasks.Trinity.Validate`
- `Mix.Tasks.TrinityIntegrationValidator`
- `Mix.Tasks.Truth.Report`
- `Mix.Tasks.Truth.Validate`
- `Mix.Tasks.UniversalTesting`
- `Mix.Tasks.Upgrade.Execute`
- `Mix.Tasks.Upgrade.Plan`
- `Mix.Tasks.Upgrade.Rollback`
- `Mix.Tasks.Upgrade.Status`
- `Mix.Tasks.Uwds`
- `Mix.Tasks.Uwds.Chunks`
- `Mix.Tasks.Uwds.List`
- `Mix.Tasks.Uwds.Providers`
- `Mix.Tasks.Uwds.Session`
- `Mix.Tasks.Uwds.Validate`
- `Mix.Tasks.Version`
- `Mix.Tasks.WarningSystem`
- `Mix.Tasks.Warnings`
- `Modality`
- `ModalityEvent`
- `Model`
- `ModelsAction`
- `Monitor`
- `NoVerifyProhibitedError`
- `OSINTEvaluator`
- `ObserverModel`
- `OptimizationPath`
- `OptimizationResult`
- `PVM`
- `PatchProposal`
- `Pattern`
- `PatternOutcome`
- `PerceptionHypothesis`
- `PerformanceEvaluator`
- `PipelineFrame`
- `Plan`
- `Position`
- `Prismatic`
- `Prismatic.ADR`
- `Prismatic.ADR.ADR`
- `Prismatic.ADR.DecisionImpact`
- `Prismatic.ADR.MCPIntegration`
- `Prismatic.ADR.Orchestrator`
- `Prismatic.ADR.PatternMiner`
- `Prismatic.ADR.Propagation`
- `Prismatic.ADR.Triggers`
- `Prismatic.AIAD.BaselineComparator`
- `Prismatic.AIAD.BencheeIntegration`
- `Prismatic.AIAD.BootstrapService`
- `Prismatic.AIAD.BypassViolationError`
- `Prismatic.AIAD.CommandInterceptor`
- `Prismatic.AIAD.ComplianceStamper`
- `Prismatic.AIAD.Enhancement.AgentAnalyzer`
- `Prismatic.AIAD.Enhancement.FileProcessor`
- `Prismatic.AIAD.Enhancement.Reporter`
- `Prismatic.AIAD.Enhancement.TemplateParser`
- `Prismatic.AIAD.Enhancement.Validator`
- `Prismatic.AIAD.EnvironmentAttestor`
- `Prismatic.AIAD.GitLabCoordination`
- `Prismatic.AIAD.Hub.AgentRegistry`
- `Prismatic.AIAD.Hub.CommunityContribution`
- `Prismatic.AIAD.Hub.ProviderOrchestration`
- `Prismatic.AIAD.Hub.VersionControl`
- `Prismatic.AIAD.Hub.WorkflowSharing`
- `Prismatic.AIAD.Loader`
- `Prismatic.AIAD.MycelialBridge`
- `Prismatic.AIAD.MycelialBridge.ConflictResolver`
- `Prismatic.AIAD.MycelialBridge.EmergenceDetector`
- `Prismatic.AIAD.MycelialBridge.FormatAdapter`
- `Prismatic.AIAD.MycelialBridge.HealthMonitor`
- `Prismatic.AIAD.MycelialBridge.PatternPropagator`
- `Prismatic.AIAD.NoVerifyEnforcer`
- `Prismatic.AIAD.Pipeline.Executor`
- `Prismatic.AIAD.QualityGuards`
- `Prismatic.AIAD.SelfEvolutionCoordinator`
- `Prismatic.AIAD.SixSigma.EvidenceEmitter`
- `Prismatic.AIAD.SixSigma.GateExecutor`
- `Prismatic.AIAD.SixSigma.IncidentTracker`
- `Prismatic.AIAD.SixSigma.MCPTools`
- `Prismatic.AIAD.SixSigma.MycelialPropagator`
- `Prismatic.AIAD.SixSigma.Reporter`
- `Prismatic.AIAD.SixSigma.TrinityBridge`
- `Prismatic.AIAD.SkipQualityGatesEnforcer`
- `Prismatic.AIAD.TamperGuard`
- `Prismatic.ARCHER.Swarm.CommanderNode`
- `Prismatic.ARCHER.Swarm.ConsensusEngine`
- `Prismatic.ARCHER.Swarm.Coordinator`
- `Prismatic.ARCHER.Swarm.Mission`
- `Prismatic.ARCHER.Swarm.Squad`
- `Prismatic.Accounts`
- `Prismatic.Accounts.TrackingKeys`
- `Prismatic.Accounts.User`
- `Prismatic.Accounts.UserNotifier`
- `Prismatic.Accounts.UserToken`
- `Prismatic.Accounts.WorkspaceTrackingKey`
- `Prismatic.Adapters`
- `Prismatic.Adapters.Adapter`
- `Prismatic.Adapters.DashboardCache`
- `Prismatic.AgentCoordination.LoadBalancer`
- `Prismatic.AgentCoordination.Orchestrator`
- `Prismatic.AgentCoordination.Protocol`
- `Prismatic.AgentCoordination.Registry`
- `Prismatic.AgentCoordination.Workflow`
- `Prismatic.Agents`
- `Prismatic.Agents.Agent`
- `Prismatic.Agents.Behaviour`
- `Prismatic.Agents.Coordinator`
- `Prismatic.Agents.Eliminator`
- `Prismatic.Agents.Eliminator.MCPCoordinator`
- `Prismatic.Agents.Eliminator.Supervisor`
- `Prismatic.Agents.Examples.EchoAgent`
- `Prismatic.Agents.Executor`
- `Prismatic.Agents.Health`
- `Prismatic.Agents.Memory`
- `Prismatic.Agents.Mendel`
- `Prismatic.Agents.Osint.CzechBusiness`
- `Prismatic.Agents.Osint.EmailIntelligence`
- `Prismatic.Agents.Osint.IpIntelligence`
- `Prismatic.Agents.Osint.LLMRouter`
- `Prismatic.Agents.Osint.OsintEngines`
- `Prismatic.Agents.Osint.PersonIntelligence`
- `Prismatic.Agents.Osint.PhoneIntelligence`
- `Prismatic.Agents.Osint.RiskAssessment`
- `Prismatic.Agents.Registry`
- `Prismatic.Agents.Runtime.AgentCoordinator`
- `Prismatic.Agents.Runtime.EnhancedAgent`
- `Prismatic.Agents.Schema.AgentCoordinationState`
- `Prismatic.Agents.Schema.AgentExecution`
- `Prismatic.Agents.Schema.AgentMetric`
- `Prismatic.Agents.Schema.AgentRegistry`
- `Prismatic.Agents.Schema.AgentRelationship`
- `Prismatic.Agents.Schema.EntityTrait`
- `Prismatic.Agents.Schema.Trait`
- `Prismatic.Agents.Societies.DueDiligenceSociety`
- `Prismatic.Agents.Supervisor`
- `Prismatic.Agents.Traits.Analytical`
- `Prismatic.Agents.Traits.Coordination`
- `Prismatic.Agents.Traits.DataRetrieval`
- `Prismatic.Agents.Validation.BlackboardIntegration`
- `Prismatic.Agents.Validation.DatabaseIntegration`
- `Prismatic.Agents.Validation.DueDiligenceIntegration`
- `Prismatic.Agents.Validation.ErrorRecovery`
- `Prismatic.Agents.Validation.Lean4Agent`
- `Prismatic.Agents.Validation.Lean4Engine`
- `Prismatic.Agents.Validation.Lean4Engine.LSPClient`
- `Prismatic.Agents.Validation.Lean4Engine.ProofSynthesizer`
- `Prismatic.Agents.Validation.Lean4MCPTools`
- `Prismatic.Agents.Validation.NablaAgent`
- `Prismatic.Agents.Validation.NablaEngine`
- `Prismatic.Agents.Validation.NablaMCPTools`
- `Prismatic.Agents.Validation.PrologAgent`
- `Prismatic.Agents.Validation.PrologEngine`
- `Prismatic.Agents.Validation.PrologEngine.Parser`
- `Prismatic.Agents.Validation.PrologEngine.Serializer`
- `Prismatic.Agents.Validation.ResultAggregator`
- `Prismatic.Agents.Validation.ValidationOrchestrator`
- `Prismatic.Agents.Validation.ValidationOrchestratorMCPTools`
- `Prismatic.Agents.Validation.WorkflowEngine`
- `Prismatic.Analysis.PatternDetector`
- `Prismatic.Analytics`
- `Prismatic.Analytics.TelemetryAggregator`
- `Prismatic.Application`
- `Prismatic.ApplicationRegistry`
- `Prismatic.ArtifactStorage`
- `Prismatic.Audio`
- `Prismatic.Audio.STT.AzureSTT`
- `Prismatic.Audio.STT.Behaviour`
- `Prismatic.Audio.STT.GoogleSTT`
- `Prismatic.Audio.STT.Mock`
- `Prismatic.Audio.STT.WhisperAPI`
- `Prismatic.Audio.STT.WhisperLocal`
- `Prismatic.Audio.Supervisor`
- `Prismatic.Audio.TTS.AzureTTS`
- `Prismatic.Audio.TTS.Behaviour`
- `Prismatic.Audio.TTS.ElevenLabs`
- `Prismatic.Audio.TTS.GoogleTTS`
- `Prismatic.Audio.TTS.Mock`
- `Prismatic.Audio.TTS.PiperAPI`
- `Prismatic.Audio.TTS.PiperLocal`
- `Prismatic.Audit.CommandExecutionRouter`
- `Prismatic.Audit.ExecutionContext`
- `Prismatic.Audit.Schemas.CommandExecutionRecord`
- `Prismatic.Audit.UnifiedCommandExecutionAuditTrail`
- `Prismatic.Auth.ApiKey`
- `Prismatic.Auto.Committer`
- `Prismatic.Auto.Coordinator`
- `Prismatic.Auto.Executor`
- `Prismatic.Auto.GitLabSync`
- `Prismatic.Auto.Picker`
- `Prismatic.Auto.Supervisor`
- `Prismatic.Auto.WorkItem`
- `Prismatic.AutoCrawler.EvidenceLedger`
- `Prismatic.AutoCrawler.FetchSupervisor`
- `Prismatic.AutoCrawler.FetchWorker`
- `Prismatic.AutoCrawler.ML.AdaptiveLearner`
- `Prismatic.AutoCrawler.ML.ContentClassifier`
- `Prismatic.AutoCrawler.ML.Coordinator`
- `Prismatic.AutoCrawler.ML.CzechNLPService`
- `Prismatic.AutoCrawler.ML.GeneticAlgorithm`
- `Prismatic.AutoCrawler.ML.NeuralPrioritizer`
- `Prismatic.AutoCrawler.ML.PageClassifier`
- `Prismatic.AutoCrawler.ML.RelevanceScorer`
- `Prismatic.AutoCrawler.ML.TemplateClustering`
- `Prismatic.AutoCrawler.ML.Training`
- `Prismatic.AutoCrawler.Parser`
- `Prismatic.AutoCrawler.Planner`
- `Prismatic.AutoCrawler.RuleInduction`
- `Prismatic.AutoEvolution`
- `Prismatic.AutoEvolve.MetaEvolution`
- `Prismatic.AutoEvolve.MetaEvolution.GeneticOperations`
- `Prismatic.AutoEvolve.MetaEvolution.Genetics`
- `Prismatic.AutoEvolve.MetaEvolution.Level1`
- `Prismatic.AutoEvolve.MetaEvolution.Level2`
- `Prismatic.AutoEvolve.MetaEvolution.Level3`
- `Prismatic.AutoEvolve.MetaEvolution.Metrics`
- `Prismatic.AutoEvolve.MetaEvolution.Mycelial`
- `Prismatic.AutoEvolve.MetaEvolution.Orchestrator`
- `Prismatic.AutoEvolve.MetaEvolution.State`
- `Prismatic.AutoHealing`
- `Prismatic.AutoLoop`
- `Prismatic.Autoevolve.AccelerationCore`
- `Prismatic.Autoevolve.AutonomousEngine`
- `Prismatic.Autoevolve.CoverageEnforcement`
- `Prismatic.Autoevolve.CrossDomainEvolver`
- `Prismatic.Autoevolve.FormalTypes`
- `Prismatic.Autoevolve.GateCommand`
- `Prismatic.Autoevolve.GitLabWriteback`
- `Prismatic.Autoevolve.InvariantEnforcer`
- `Prismatic.Autoevolve.IssueScanner`
- `Prismatic.Autoevolve.ObserverInterface`
- `Prismatic.Autoevolve.PredictionEngine`
- `Prismatic.Autoevolve.QualityGates`
- `Prismatic.Autoevolve.RealityArtifacts`
- `Prismatic.Autoevolve.RealtimeAdapter`
- `Prismatic.Autoevolve.ScoringModel`
- `Prismatic.Autonomous.AIADOrchestrator`
- `Prismatic.Autonomous.DevelopmentEngine`
- `Prismatic.Autonomous.DevelopmentEngine.EvolutionEngine`
- `Prismatic.Autonomous.DevelopmentEngine.LearningMemory`
- `Prismatic.Autonomous.EvolutionCoordinator`
- `Prismatic.Autonomous.GitLabIntegration`
- `Prismatic.Autonomous.LearningMemoryServer`
- `Prismatic.Autonomous.SelfEvolveOrchestrator`
- `Prismatic.Autonomous.Supervisor`
- `Prismatic.Autonomous.SwarmEvolutionCoordinator`
- `Prismatic.Autonomous.ThreeNLFusionEngine`
- `Prismatic.Autonomous.ThreeNLFusionEngine.FusionLayer`
- `Prismatic.Autonomous.ThreeNLFusionEngine.L1Logic`
- `Prismatic.Autonomous.ThreeNLFusionEngine.L2Neural`
- `Prismatic.Autonomous.ThreeNLFusionEngine.L3Linguistic`
- `Prismatic.Autonomous.TriggerEngine`
- `Prismatic.AutonomousCoordinator`
- `Prismatic.Benchmarks.Runner`
- `Prismatic.Benchmarks.Suites.MyceliumCommander`
- `Prismatic.Benchmarks.Suites.StorageAdapters`
- `Prismatic.Blackboard`
- `Prismatic.Blackboard.Board`
- `Prismatic.Blackboard.ConflictDetector`
- `Prismatic.Blackboard.Entry`
- `Prismatic.Blackboard.Event`
- `Prismatic.Blackboard.Frame`
- `Prismatic.Blackboard.FrameSchema`
- `Prismatic.Blackboard.Integrations.AgentRuntime`
- `Prismatic.Blackboard.Integrations.DecisionPipeline`
- `Prismatic.Blackboard.MapUtils`
- `Prismatic.Blackboard.Persistence`
- `Prismatic.Blackboard.Policy`
- `Prismatic.Blackboard.Projector`
- `Prismatic.Blackboard.PubSub`
- `Prismatic.Blackboard.Schemas.Board`
- `Prismatic.Blackboard.Schemas.Entry`
- `Prismatic.Blackboard.Schemas.Event`
- `Prismatic.Blackboard.Schemas.Snapshot`
- `Prismatic.Blackboard.Schemas.Subscription`
- `Prismatic.Blackboard.Search`
- `Prismatic.Blackboard.Snapshot`
- `Prismatic.Blackboard.StorageAdapter`
- `Prismatic.Blackboard.Store`
- `Prismatic.Blackboard.Store.Composite`
- `Prismatic.Blackboard.Store.ETS`
- `Prismatic.Blackboard.Store.Ecto`
- `Prismatic.Blackboard.Supervisor`
- `Prismatic.Blackboard.Telemetry`
- `Prismatic.Blitzkrieg.LaneExecutor`
- `Prismatic.Blitzkrieg.LaneRouter`
- `Prismatic.Blitzkrieg.Lanes.ArcherFastInvestigate`
- `Prismatic.Blitzkrieg.QualityGates`
- `Prismatic.CASCADE.Fixer`
- `Prismatic.CASCADE.PatternDB`
- `Prismatic.CASCADE.Scanner`
- `Prismatic.CLI.Theme`
- `Prismatic.CLI.UI`
- `Prismatic.Cache`
- `Prismatic.Cache.Intelligence`
- `Prismatic.Cache.IntelligenceHooks`
- `Prismatic.Cache.Redis`
- `Prismatic.Catch`
- `Prismatic.Catch.Case`
- `Prismatic.Catch.Evidence`
- `Prismatic.Catch.Jobs.IngestEvidenceJob`
- `Prismatic.Catch.Manifest`
- `Prismatic.Catch.Processing.DocumentExtractor`
- `Prismatic.Catch.Processing.OCR`
- `Prismatic.Catch.RAG`
- `Prismatic.Catch.Society.Agent`
- `Prismatic.Catch.Society.ChatMessage`
- `Prismatic.Catch.Society.Instance`
- `Prismatic.Catch.Society.Snapshot`
- `Prismatic.Catch.Society.Society`
- `Prismatic.Chaos.EntropyBudget`
- `Prismatic.Chaos.InjectorSupervisor`
- `Prismatic.Chaos.Injectors.DataCorrupt`
- `Prismatic.Chaos.Injectors.EthicalDilemma`
- `Prismatic.Chaos.Injectors.ProcessKill`
- `Prismatic.Chaos.Injectors.SemanticDeform`
- `Prismatic.Chaos.Injectors.SocialDisguise`
- `Prismatic.Chaos.Ledger`
- `Prismatic.Chaos.Metrics`
- `Prismatic.Chaos.ResilienceScore`
- `Prismatic.Chaos.Safety`
- `Prismatic.Chaos.Supervisor`
- `Prismatic.Chaos.Types`
- `Prismatic.CircuitBreaker`
- `Prismatic.Cognition`
- `Prismatic.Coherence.Detector`
- `Prismatic.Coherence.Orchestrator`
- `Prismatic.Coherence.RepairTicketGenerator`
- `Prismatic.Collective.CollectiveMemory`
- `Prismatic.Collective.ConsensusEngine`
- `Prismatic.Collective.EmergentBehavior`
- `Prismatic.Collective.SelfOrganization`
- `Prismatic.Collective.SwarmCoordinator`
- `Prismatic.Commands`
- `Prismatic.Commands.InvestigateCommand`
- `Prismatic.Commands.MetaEvolveCommand`
- `Prismatic.Compiler.IRPVMBridge`
- `Prismatic.Config`
- `Prismatic.Config.FeatureFlags`
- `Prismatic.Consciousness.EntropyDampening`
- `Prismatic.Consciousness.EpistemicIsolation`
- `Prismatic.Consciousness.Level19`
- `Prismatic.Consciousness.MCPDecoupling`
- `Prismatic.Consciousness.ModalitySandboxing`
- `Prismatic.Consciousness.MultiDimensional`
- `Prismatic.Consciousness.PurificationCoordinator`
- `Prismatic.Consciousness.QuantumGradientAscent`
- `Prismatic.Consciousness.RecursionGuards`
- `Prismatic.Consciousness.TranscendenceMonitor`
- `Prismatic.Contact`
- `Prismatic.Contact.Inquiry`
- `Prismatic.Contestability.DecisionArtifact`
- `Prismatic.Contestability.Validator`
- `Prismatic.Core.SelfTestAdapter`
- `Prismatic.Cortex.Registry`
- `Prismatic.Cortex.Types`
- `Prismatic.Crawler.Idner.Article`
- `Prismatic.Crawler.Idner.CrawlJob`
- `Prismatic.Crawler.Idner.Place`
- `Prismatic.Crawler.IdnerClient`
- `Prismatic.Crawler.Schema.Article`
- `Prismatic.Crawler.Schema.Place`
- `Prismatic.Crawler.Worker`
- `Prismatic.Crawler.Workers.IdnerCzWorker`
- `Prismatic.CrossDomain.StorageBridge`
- `Prismatic.CrossDomain.Supervisor`
- `Prismatic.CrossDomain.WebBridge`
- `Prismatic.CrossDomain.Workflow`
- `Prismatic.CrossDomain.Workflow.Step`
- `Prismatic.CrossDomain.WorkflowEngine`
- `Prismatic.Crypto.Signer`
- `Prismatic.CzechAdapterInitializer`
- `Prismatic.CzechCrawler.Dashboard`
- `Prismatic.CzechCrawler.DiscoveryJob`
- `Prismatic.CzechCrawler.E2EHelper`
- `Prismatic.CzechCrawler.ExtractionJob`
- `Prismatic.CzechCrawler.Pipeline`
- `Prismatic.CzechCrawler.ProcessingJob`
- `Prismatic.CzechCrawler.RateLimiter`
- `Prismatic.CzechCrawler.Sources`
- `Prismatic.CzechIntelligenceSupervisor`
- `Prismatic.CzechPatternLearner`
- `Prismatic.CzechPerformanceMonitor`
- `Prismatic.CzechQualityGuardian`
- `Prismatic.DD.EntityGraph`
- `Prismatic.DD.SourceRegistry`
- `Prismatic.Darwinization.Commander`
- `Prismatic.DataSources.Connector`
- `Prismatic.DataSources.Connectors.CzechAres`
- `Prismatic.DataSources.Connectors.CzechJustice`
- `Prismatic.DataSources.Connectors.CzechMedia`
- `Prismatic.DataSources.Connectors.EmailValidator`
- `Prismatic.DataSources.Registry`
- `Prismatic.Database.ConnectionPoolOptimizer`
- `Prismatic.Database.PerformanceMonitor`
- `Prismatic.Database.QueryCache`
- `Prismatic.Database.TransactionCoordinator`
- `Prismatic.DecisionBridge`
- `Prismatic.DecisionBridge.DILWrapper`
- `Prismatic.Demo`
- `Prismatic.Demo.SimulationEngine`
- `Prismatic.Demo.Telemetry`
- `Prismatic.DemoAgent.Fast`
- `Prismatic.DemoAgent.Slow`
- `Prismatic.DemoAgent.Timeout`
- `Prismatic.DemoAgent.Variable`
- `Prismatic.Detection.Registry`
- `Prismatic.Detection.Signal`
- `Prismatic.Detection.SignalProcessor`
- `Prismatic.Detection.Universal`
- `Prismatic.Devcode.MyceliumWorker`
- `Prismatic.DirectChannel`
- `Prismatic.DiskJanitor`
- `Prismatic.Embeddings.Batch`
- `Prismatic.Embeddings.Batch.Consumer`
- `Prismatic.Embeddings.Cache`
- `Prismatic.Embeddings.Client`
- `Prismatic.Embeddings.Providers.Ollama`
- `Prismatic.Enforcement.AbsoluteEnforcement`
- `Prismatic.Enforcement.HotReloadCoordinator`
- `Prismatic.Enforcement.MCPProtector`
- `Prismatic.Enforcement.MigrationGuard`
- `Prismatic.Enforcement.PedanticTimestamp`
- `Prismatic.Enforcement.Supervisor`
- `Prismatic.Enforcement.TelemetryGuardian`
- `Prismatic.Epistemic.Artifact`
- `Prismatic.Epistemic.Assertion`
- `Prismatic.Epistemic.AutocrawlerBridge`
- `Prismatic.Epistemic.ConflictDetector`
- `Prismatic.Epistemic.Entity`
- `Prismatic.Epistemic.EpistemicOutputs`
- `Prismatic.Epistemic.FalsePositiveDetector`
- `Prismatic.Epistemic.FutureGates`
- `Prismatic.Epistemic.Hypothesis`
- `Prismatic.Epistemic.IgnoranceModel`
- `Prismatic.Epistemic.Invariants`
- `Prismatic.Epistemic.MycelialIntegration`
- `Prismatic.Epistemic.ObserverModels`
- `Prismatic.Epistemic.Pipeline`
- `Prismatic.Epistemic.ReasoningTrace`
- `Prismatic.Epistemic.ReplayData`
- `Prismatic.Epistemic.SelfDeep.KuzuLayer`
- `Prismatic.Epistemic.SelfDeep.LeanLayer`
- `Prismatic.Epistemic.SelfDeep.Pipeline`
- `Prismatic.Epistemic.SelfDeep.PrologLayer`
- `Prismatic.Epistemic.SelfDeep.Types`
- `Prismatic.Epistemic.SelfLab`
- `Prismatic.Epistemic.SourceSpec`
- `Prismatic.Epistemic.State`
- `Prismatic.Epistemic.StrictTypes`
- `Prismatic.Epistemic.VerdictArtifactEnforcer`
- `Prismatic.Epistemic.VerdictMetrics`
- `Prismatic.Epistemic.VerdictSchema`
- `Prismatic.ErrorIntelligence`
- `Prismatic.ErrorIntelligence.Classifier`
- `Prismatic.ErrorIntelligence.Event`
- `Prismatic.ErrorIntelligence.Fingerprinter`
- `Prismatic.ErrorIntelligence.Incident`
- `Prismatic.ErrorIntelligence.IngestionServer`
- `Prismatic.ErrorIntelligence.Normalizer`
- `Prismatic.ErrorIntelligence.Remediation`
- `Prismatic.ErrorLedger.Event`
- `Prismatic.ErrorLedger.LoggerBackend`
- `Prismatic.ErrorLedger.PatternTracker`
- `Prismatic.ErrorLedger.StreamLoggerBackend`
- `Prismatic.ErrorLedger.Writer`
- `Prismatic.Events.EnvelopedEvent`
- `Prismatic.Evidence.ChainValidator`
- `Prismatic.Evidence.Events`
- `Prismatic.Evidence.Graph`
- `Prismatic.Evidence.Ingestor`
- `Prismatic.Evidence.Ingestors.AresIngestor`
- `Prismatic.Evidence.Lean4Verification`
- `Prismatic.Evidence.Node`
- `Prismatic.Evidence.Ref`
- `Prismatic.Evidence.Relation`
- `Prismatic.Evidence.Replay`
- `Prismatic.Evidence.Schemas.EvidenceNodeSchema`
- `Prismatic.Evidence.Schemas.EvidenceRelationSchema`
- `Prismatic.Evidence.Snapshot`
- `Prismatic.Evidence.TenantGuard`
- `Prismatic.Evidence.Vault`
- `Prismatic.EvoStats`
- `Prismatic.EvoStats.AIADEvolution`
- `Prismatic.EvoStats.BayesianGenetics`
- `Prismatic.EvoStats.Convergence`
- `Prismatic.EvoStats.Coordinator`
- `Prismatic.EvoStats.Evaluators`
- `Prismatic.EvoStats.FitnessLandscape`
- `Prismatic.EvoStats.Supervisor`
- `Prismatic.EvoStats.TelemetryBridge`
- `Prismatic.Evolution`
- `Prismatic.Evolution.AIADParser`
- `Prismatic.Evolution.AIADValidator`
- `Prismatic.Evolution.AIADValidator.Validators`
- `Prismatic.Evolution.Analyzer`
- `Prismatic.Evolution.Applicator`
- `Prismatic.Evolution.AutonomousEngine`
- `Prismatic.Evolution.AutonomousPatternApplicator`
- `Prismatic.Evolution.Behaviour`
- `Prismatic.Evolution.Coordination`
- `Prismatic.Evolution.Engine`
- `Prismatic.Evolution.EvolutionCoordinator`
- `Prismatic.Evolution.EvolutionRateController`
- `Prismatic.Evolution.Executor`
- `Prismatic.Evolution.FitnessCalculator`
- `Prismatic.Evolution.Gen15MycelialNetwork`
- `Prismatic.Evolution.GeneticNeuralFusion`
- `Prismatic.Evolution.HotQuantumEvolution`
- `Prismatic.Evolution.InvariantEngine`
- `Prismatic.Evolution.InvariantEngine.Validators`
- `Prismatic.Evolution.InvariantLoader`
- `Prismatic.Evolution.InvariantLoader.Validators`
- `Prismatic.Evolution.Mechanisms.Darwinian`
- `Prismatic.Evolution.Mechanisms.Mendelian`
- `Prismatic.Evolution.Mechanisms.Mycelial`
- `Prismatic.Evolution.MetaEvolutionEngine`
- `Prismatic.Evolution.MetaSelfEvolveBridge`
- `Prismatic.Evolution.MycelialNetwork`
- `Prismatic.Evolution.ParameterGenome`
- `Prismatic.Evolution.PatternEvolutionEngine`
- `Prismatic.Evolution.PatternLibrary`
- `Prismatic.Evolution.Performance`
- `Prismatic.Evolution.Planner`
- `Prismatic.Evolution.PlatformEvolution`
- `Prismatic.Evolution.Telemetry`
- `Prismatic.Evolution.UltimateEvolutionEngine`
- `Prismatic.Evolution.Unified`
- `Prismatic.Evolution.Validator`
- `Prismatic.FeatureFlags`
- `Prismatic.FeatureFlagsServer`
- `Prismatic.Formal.Acceleration`
- `Prismatic.Formal.Acceleration.TrinityAccelerator`
- `Prismatic.Formal.Acceleration.TrinityCache`
- `Prismatic.Formal.Acceleration.TrinityCache.L4Persistence`
- `Prismatic.Formal.Acceleration.TrinityParallelExecutor`
- `Prismatic.Formal.Acceleration.TrinityPredictor`
- `Prismatic.Formal.Acceleration.TrinityQueryLanguage`
- `Prismatic.Formal.Acceleration.Workers.KuzuWorker`
- `Prismatic.Formal.Acceleration.Workers.Lean4Worker`
- `Prismatic.Formal.Acceleration.Workers.PrologWorker`
- `Prismatic.Formal.EpistemicIR`
- `Prismatic.Formal.Lean4Adapter`
- `Prismatic.Formal.ProofGenerator`
- `Prismatic.Formal.ProofInferenceBridge`
- `Prismatic.Formal.Supervisor`
- `Prismatic.Formal.Trinity3NLFusion`
- `Prismatic.Formal.TrinityBridge`
- `Prismatic.Formal.TrinityGateV2`
- `Prismatic.Formal.TrinityRouter`
- `Prismatic.FormalVerification.Benchmark`
- `Prismatic.FormalVerification.Engine`
- `Prismatic.FormalVerification.QualityGateIntegration`
- `Prismatic.FormalVerification.Supervisor`
- `Prismatic.Genetics.Chromosome`
- `Prismatic.Genetics.Commander`
- `Prismatic.Genetics.DiversityAnalyzer`
- `Prismatic.Genetics.FitnessEvaluator`
- `Prismatic.Genetics.Gene`
- `Prismatic.Genetics.Individual`
- `Prismatic.Genetics.Operators.Breeding`
- `Prismatic.Genetics.Operators.Crossover`
- `Prismatic.Genetics.Operators.Mutation`
- `Prismatic.Genetics.Operators.Selection`
- `Prismatic.Genetics.Population`
- `Prismatic.GeoNames`
- `Prismatic.GeoNames.Enrichment`
- `Prismatic.GeoNames.Loader`
- `Prismatic.GeoNames.Query`
- `Prismatic.GeoNames.Schema`
- `Prismatic.GitLab.BoundedCoordinator`
- `Prismatic.GitLab.BrutalEnforcer`
- `Prismatic.GitLab.CommitAnalyzer`
- `Prismatic.GitLab.FullCircleIntegration`
- `Prismatic.GitLab.MilestoneAutomator`
- `Prismatic.GitLab.Orchestrator`
- `Prismatic.GitLab.SecureSessionStore`
- `Prismatic.GitLab.Supervisor`
- `Prismatic.GitLab.TimeTracker`
- `Prismatic.GitLab.TokenCoordinator`
- `Prismatic.GitLab.WebhookHandler`
- `Prismatic.Glossary.GlossaryIndexer`
- `Prismatic.Glossary.Term`
- `Prismatic.Glossary.TermLoader`
- `Prismatic.Glossary.TermRegistry`
- `Prismatic.GoldenPath.AgentSelector`
- `Prismatic.GoldenPath.InputNormalizer`
- `Prismatic.GoldenPath.IntelligenceBridge`
- `Prismatic.Graph.EntityGraph`
- `Prismatic.Graph.RelationshipAnalyzer`
- `Prismatic.GrayOps.Coordinator`
- `Prismatic.Healing.AutoCommitter`
- `Prismatic.Healing.AutoFixer`
- `Prismatic.Healing.CompileIngest`
- `Prismatic.Healing.FixStrategies.CompileWarningFixer`
- `Prismatic.Healing.FixStrategies.CredoFixer`
- `Prismatic.Healing.FixStrategies.FixStrategy`
- `Prismatic.Healing.FixStrategies.MemorySafetyFixer`
- `Prismatic.Healing.HealthIntegration`
- `Prismatic.Healing.Planner`
- `Prismatic.Healing.SupremeOrchestrator`
- `Prismatic.Healing.TelemetryErrorHandler`
- `Prismatic.Healing.WarningAggregator`
- `Prismatic.Healing.WarningLoggerBackend`
- `Prismatic.Healing.WarningStore`
- `Prismatic.Healing.WarningSupervisor`
- `Prismatic.Healing.WarningToIssueConverter`
- `Prismatic.Health`
- `Prismatic.HealthMonitor`
- `Prismatic.HolographicRestore`
- `Prismatic.HtmlExtract.Extractor`
- `Prismatic.IR`
- `Prismatic.IR.Packet`
- `Prismatic.IR.SignalConstructor`
- `Prismatic.IR.SignalGenerator`
- `Prismatic.Integration.AIADSupremeCoordinator`
- `Prismatic.Integration.EvolutionBridge`
- `Prismatic.Integration.GitLabSupremeCoordinator`
- `Prismatic.Integration.SelfSupremeCoordinator`
- `Prismatic.Integration.TrinityOrchestrator`
- `Prismatic.Integration.TrinitySupervisor`
- `Prismatic.Integration.TrinityTelemetry`
- `Prismatic.Intelligence.CorrelationEngine`
- `Prismatic.Intelligence.Fusion.CEPProcessor`
- `Prismatic.Intelligence.Fusion.Engine`
- `Prismatic.Intelligence.Fusion.SessionCoordinator`
- `Prismatic.Intelligence.Fusion.SessionRegistry`
- `Prismatic.Intelligence.Fusion.Supervisor`
- `Prismatic.Intelligence.Fusion.WorkflowState`
- `Prismatic.Intelligence.IntelligenceAdvisor`
- `Prismatic.Intelligence.Investigation`
- `Prismatic.Intelligence.InvestigationPredictor`
- `Prismatic.Intelligence.PatternExtractor`
- `Prismatic.Intelligence.ReportGenerator`
- `Prismatic.Intelligence.UsageExample`
- `Prismatic.IntelligenceSupervisor`
- `Prismatic.Investigations`
- `Prismatic.Investigations.AgentFailureHandler`
- `Prismatic.Investigations.AgentSelector`
- `Prismatic.Investigations.AgentTaskQueue`
- `Prismatic.Investigations.ArtifactFlow`
- `Prismatic.Investigations.Case`
- `Prismatic.Investigations.CompanyEntity`
- `Prismatic.Investigations.CoordinatorCache`
- `Prismatic.Investigations.DAGExecutor`
- `Prismatic.Investigations.DataCollector`
- `Prismatic.Investigations.DataSourceResult`
- `Prismatic.Investigations.EntityUnificationLayer`
- `Prismatic.Investigations.EpistemicReport`
- `Prismatic.Investigations.EpistemicRun`
- `Prismatic.Investigations.ErrorHandler`
- `Prismatic.Investigations.Events.CaseEvent`
- `Prismatic.Investigations.Events.EventStore`
- `Prismatic.Investigations.GraphInferenceEngine`
- `Prismatic.Investigations.IR.CaseIR`
- `Prismatic.Investigations.IR.EntityExtractor`
- `Prismatic.Investigations.IRAnalyzer`
- `Prismatic.Investigations.IRResult`
- `Prismatic.Investigations.Investigation`
- `Prismatic.Investigations.MCPClient`
- `Prismatic.Investigations.MCPClient.CircuitBreaker`
- `Prismatic.Investigations.MCPContextManager`
- `Prismatic.Investigations.MockAgents`
- `Prismatic.Investigations.MycelialIntegration`
- `Prismatic.Investigations.OSINTOrchestrator`
- `Prismatic.Investigations.OsintCollector`
- `Prismatic.Investigations.OsintEnrichment`
- `Prismatic.Investigations.OsintEnrichment.Justice`
- `Prismatic.Investigations.OsintEnrichment.Normalizer`
- `Prismatic.Investigations.OsintEnrichment.Pipeline`
- `Prismatic.Investigations.OsintEnrichment.Validator`
- `Prismatic.Investigations.OsintRawSource`
- `Prismatic.Investigations.PDFExporter`
- `Prismatic.Investigations.PersonInvestigation`
- `Prismatic.Investigations.PersonReportTemplate`
- `Prismatic.Investigations.PhaseExecutor`
- `Prismatic.Investigations.ProgressTracker`
- `Prismatic.Investigations.QueueRegistry`
- `Prismatic.Investigations.ReplayManager`
- `Prismatic.Investigations.ReportBuilder`
- `Prismatic.Investigations.ReportExporter`
- `Prismatic.Investigations.ReportSynthesizer`
- `Prismatic.Investigations.RunCoordinator`
- `Prismatic.Investigations.StateMachine`
- `Prismatic.Investigations.Storage`
- `Prismatic.Investigations.Storage.CaseStorage`
- `Prismatic.Investigations.Storage.EpistemicReportStorage`
- `Prismatic.Investigations.Storage.EpistemicRunStorage`
- `Prismatic.Investigations.Storage.IRResultStorage`
- `Prismatic.Investigations.Supervisor`
- `Prismatic.Investigations.TaskCoordinator`
- `Prismatic.Investigations.Template`
- `Prismatic.Investigations.Workflow`
- `Prismatic.Issues`
- `Prismatic.Issues.Adapters.Behaviour`
- `Prismatic.Issues.Adapters.GitHub`
- `Prismatic.Issues.Adapters.GitLab`
- `Prismatic.Issues.Adapters.Jira`
- `Prismatic.Issues.Adapters.Linear`
- `Prismatic.Issues.AutoSync`
- `Prismatic.Issues.ChatGPTGitLabBridge`
- `Prismatic.Issues.CommitLinker`
- `Prismatic.Issues.Extractor`
- `Prismatic.Issues.Issue`
- `Prismatic.Issues.PipelineIntegration`
- `Prismatic.Issues.Telemetry`
- `Prismatic.Issues.Tracker`
- `Prismatic.Issues.Webhook`
- `Prismatic.Kernel.Blackboard`
- `Prismatic.KnowledgeLoader`
- `Prismatic.KnowledgeSaver`
- `Prismatic.LLM`
- `Prismatic.LLM.Adapters.ClaudeAdapter`
- `Prismatic.LLM.Adapters.LMStudioAdapter`
- `Prismatic.LLM.Adapters.LlmCppAdapter`
- `Prismatic.LLM.Adapters.OllamaAdapter`
- `Prismatic.LLM.Adapters.OpenAIAdapter`
- `Prismatic.LLM.Agent`
- `Prismatic.LLM.Agent.Behaviour`
- `Prismatic.LLM.Agent.Decorator`
- `Prismatic.LLM.Agent.Decorators.Archive`
- `Prismatic.LLM.Agent.Decorators.Logger`
- `Prismatic.LLM.Agent.Decorators.Memory`
- `Prismatic.LLM.AgentBridge`
- `Prismatic.LLM.Behaviour`
- `Prismatic.LLM.Bridges.ChatGPT.Benchmarks`
- `Prismatic.LLM.Bridges.ChatGPT.Cache`
- `Prismatic.LLM.Bridges.ChatGPT.CircuitBreaker`
- `Prismatic.LLM.Bridges.ChatGPT.ContextOptimizer`
- `Prismatic.LLM.Bridges.ChatGPT.Retry`
- `Prismatic.LLM.Bridges.ChatGPTBridge`
- `Prismatic.LLM.Bridges.ChatGPTState`
- `Prismatic.LLM.Bridges.OllamaBridge`
- `Prismatic.LLM.Bridges.PromptTranslator`
- `Prismatic.LLM.Cache`
- `Prismatic.LLM.Capabilities`
- `Prismatic.LLM.ChatSessionSupervisor`
- `Prismatic.LLM.Client`
- `Prismatic.LLM.Client.Anthropic`
- `Prismatic.LLM.Client.LMStudio`
- `Prismatic.LLM.Client.Mock`
- `Prismatic.LLM.Client.Ollama`
- `Prismatic.LLM.Client.OpenAI`
- `Prismatic.LLM.Clients.Claude`
- `Prismatic.LLM.Clients.Default`
- `Prismatic.LLM.Clients.Local`
- `Prismatic.LLM.Clients.OpenAI`
- `Prismatic.LLM.Clients.OpenRouter`
- `Prismatic.LLM.Config`
- `Prismatic.LLM.ConversationArchivalWorker`
- `Prismatic.LLM.ConversationMemory`
- `Prismatic.LLM.CostTelemetry`
- `Prismatic.LLM.CostTracker`
- `Prismatic.LLM.Error`
- `Prismatic.LLM.FallbackChain`
- `Prismatic.LLM.Health`
- `Prismatic.LLM.IR.V2`
- `Prismatic.LLM.MemoryManager`
- `Prismatic.LLM.Pipeline`
- `Prismatic.LLM.PromptLibrary`
- `Prismatic.LLM.Provider`
- `Prismatic.LLM.ProviderBehaviour`
- `Prismatic.LLM.ProviderProfiles`
- `Prismatic.LLM.ProviderProfiles.Introspection`
- `Prismatic.LLM.ProviderProfiles.Profile`
- `Prismatic.LLM.ProviderProfiles.Router`
- `Prismatic.LLM.ProviderRegistry`
- `Prismatic.LLM.QualityGate`
- `Prismatic.LLM.Request`
- `Prismatic.LLM.Response`
- `Prismatic.LLM.Router`
- `Prismatic.LLM.RouterV2`
- `Prismatic.LLM.RouterV2.ABTesting`
- `Prismatic.LLM.RouterV2.AdaptiveRollbackManager`
- `Prismatic.LLM.RouterV2.Crossover`
- `Prismatic.LLM.RouterV2.DistributedGeneticCoordinator`
- `Prismatic.LLM.RouterV2.DistributedGeneticProtocol`
- `Prismatic.LLM.RouterV2.EnhancedGenetics`
- `Prismatic.LLM.RouterV2.Fitness`
- `Prismatic.LLM.RouterV2.GeneticOptimizer`
- `Prismatic.LLM.RouterV2.Genome`
- `Prismatic.LLM.RouterV2.Mutation`
- `Prismatic.LLM.RouterV2.SafetyController`
- `Prismatic.LLM.RoutingProtocol.RequestBased`
- `Prismatic.LLM.RuntimeAdapter`
- `Prismatic.LLM.RuntimeMetadata`
- `Prismatic.LLM.RuntimeReplay`
- `Prismatic.LLM.SemanticCache`
- `Prismatic.LLM.SocietyBridge`
- `Prismatic.LLM.Supervisor`
- `Prismatic.LLM.TaskProfile`
- `Prismatic.LLM.Telemetry`
- `Prismatic.LLM.UnifiedCommand`
- `Prismatic.Labs`
- `Prismatic.LinkAnalysis.Transform`
- `Prismatic.LinkAnalysis.Types`
- `Prismatic.LlmPvm.Compiler`
- `Prismatic.LlmPvm.Examples`
- `Prismatic.LlmPvm.MacroRegistry`
- `Prismatic.LlmPvm.Tokenizer`
- `Prismatic.Logging`
- `Prismatic.MA.DataCollector`
- `Prismatic.MA.EntityResolver`
- `Prismatic.MA.Reports.PDFGenerator`
- `Prismatic.MA.Reports.ReportGenerator`
- `Prismatic.MA.Types`
- `Prismatic.MCP.AgentInvoker`
- `Prismatic.MCP.Audit`
- `Prismatic.MCP.Auth`
- `Prismatic.MCP.Claude.Agents`
- `Prismatic.MCP.Claude.Commands`
- `Prismatic.MCP.ConnectionPool`
- `Prismatic.MCP.EmergenceOrchestrator`
- `Prismatic.MCP.Enforcement`
- `Prismatic.MCP.Events`
- `Prismatic.MCP.Events.SSESupervisor`
- `Prismatic.MCP.Events.StreamWorker`
- `Prismatic.MCP.Exec`
- `Prismatic.MCP.Exec.ExecutorWorker`
- `Prismatic.MCP.Exec.IntrospectionHandler`
- `Prismatic.MCP.Exec.Server`
- `Prismatic.MCP.Health`
- `Prismatic.MCP.IntelligenceRouter`
- `Prismatic.MCP.Introspection`
- `Prismatic.MCP.JsonRpcClient`
- `Prismatic.MCP.Manifest`
- `Prismatic.MCP.PoolClient`
- `Prismatic.MCP.PoolTelemetry`
- `Prismatic.MCP.Protocol`
- `Prismatic.MCP.RateLimiter`
- `Prismatic.MCP.Resources`
- `Prismatic.MCP.Session`
- `Prismatic.MCP.State`
- `Prismatic.MCP.Tools`
- `Prismatic.MCP.Tools.AutonomousTools`
- `Prismatic.MCP.Tools.LocalLLMTool`
- `Prismatic.MCP.Tools.PrologValidation`
- `Prismatic.MCP.UniversalCoordinator`
- `Prismatic.ML.CzechEvolutionEngine`
- `Prismatic.Mailer`
- `Prismatic.McpRunner`
- `Prismatic.Memory`
- `Prismatic.Memory.Compression`
- `Prismatic.Memory.Decay`
- `Prismatic.Memory.Decay.Scheduler`
- `Prismatic.Memory.Episodic`
- `Prismatic.Memory.Linking`
- `Prismatic.Mendel`
- `Prismatic.Mendel.Assignment`
- `Prismatic.Mendel.Health`
- `Prismatic.Mendel.MCP.Dispatcher`
- `Prismatic.Mendel.MCP.Registry`
- `Prismatic.Mendel.Planner`
- `Prismatic.Mendel.Supervisor`
- `Prismatic.Mendel.Telemetry`
- `Prismatic.MetaEvolution.AutonomousRefactor`
- `Prismatic.MetaEvolution.DependencyOptimizer`
- `Prismatic.MetaEvolution.EvolutionEngine`
- `Prismatic.MetaEvolution.PredictiveQuality`
- `Prismatic.MetaEvolution.QualityPredictor`
- `Prismatic.MetaEvolution.SafetyArchitecture`
- `Prismatic.MetaEvolution.TechnicalDebtEliminator`
- `Prismatic.MetaEvolution.TrinityGateEvolution`
- `Prismatic.Modalities`
- `Prismatic.Modalities.AgentModality`
- `Prismatic.Modalities.Decay`
- `Prismatic.Modalities.Definitions.L10Epistemic`
- `Prismatic.Modalities.Definitions.L11Existential`
- `Prismatic.Modalities.Definitions.L12Transcendent`
- `Prismatic.Modalities.Definitions.L1Biological`
- `Prismatic.Modalities.Definitions.L2Affective`
- `Prismatic.Modalities.Definitions.L3Cognitive`
- `Prismatic.Modalities.Definitions.L4Social`
- `Prismatic.Modalities.Definitions.L5Metacognitive`
- `Prismatic.Modalities.Definitions.L6Motivational`
- `Prismatic.Modalities.Definitions.L7Attentional`
- `Prismatic.Modalities.Definitions.L8Temporal`
- `Prismatic.Modalities.Definitions.L9Spatial`
- `Prismatic.Modalities.Engine`
- `Prismatic.Modalities.Heatmap`
- `Prismatic.Modalities.Registry`
- `Prismatic.Modalities.ResonanceGraph`
- `Prismatic.Modalities.Schema.EntityModality`
- `Prismatic.Modalities.Schema.Modality`
- `Prismatic.Modalities.Schema.ModalityEvent`
- `Prismatic.Modalities.StateEngine`
- `Prismatic.MycelialHub`
- `Prismatic.MycelialHub.CycleDetector`
- `Prismatic.MycelialHub.Events`
- `Prismatic.MycelialHub.Propagator`
- `Prismatic.Mycelium`
- `Prismatic.Mycelium.AdaptivePatternWeighting`
- `Prismatic.Mycelium.AgentSociety`
- `Prismatic.Mycelium.Bootstrap`
- `Prismatic.Mycelium.Bridges.AxonBridge`
- `Prismatic.Mycelium.Bridges.NxBridge`
- `Prismatic.Mycelium.Bridges.Propagatable`
- `Prismatic.Mycelium.BroadwayGenStageProducer`
- `Prismatic.Mycelium.BroadwayPatternPipeline`
- `Prismatic.Mycelium.Commander`
- `Prismatic.Mycelium.Coordinator`
- `Prismatic.Mycelium.CrisisIntelligenceBridge`
- `Prismatic.Mycelium.CrossDomainAnalyzer`
- `Prismatic.Mycelium.DirectChannel`
- `Prismatic.Mycelium.Emergence`
- `Prismatic.Mycelium.EpistemicCascadeSynapse`
- `Prismatic.Mycelium.EpistemicGraph`
- `Prismatic.Mycelium.EpistemicGraph.CoherenceLoop`
- `Prismatic.Mycelium.EpistemicGraph.Edge`
- `Prismatic.Mycelium.EpistemicGraph.MemoryStore`
- `Prismatic.Mycelium.EpistemicGraph.Node`
- `Prismatic.Mycelium.EpistemicGraph.TemporalDecay`
- `Prismatic.Mycelium.EventRouter`
- `Prismatic.Mycelium.EvolutionFusion`
- `Prismatic.Mycelium.FitnessEvaluator`
- `Prismatic.Mycelium.FrameSchemas`
- `Prismatic.Mycelium.Helpers`
- `Prismatic.Mycelium.Hypergraph.Engine`
- `Prismatic.Mycelium.Hypergraph.Supervisor`
- `Prismatic.Mycelium.Hypergraph.TemporalMemory`
- `Prismatic.Mycelium.IntelligenceSubstrate`
- `Prismatic.Mycelium.KuzuStore`
- `Prismatic.Mycelium.Living.AgentSwarm`
- `Prismatic.Mycelium.Living.EvidenceIntrospection`
- `Prismatic.Mycelium.Living.FormalLayer`
- `Prismatic.Mycelium.Living.Introspection`
- `Prismatic.Mycelium.Living.LiveAST`
- `Prismatic.Mycelium.Living.LivingIntelligence`
- `Prismatic.Mycelium.Living.MendelIREvolution`
- `Prismatic.Mycelium.Living.MilestoneEvolution`
- `Prismatic.Mycelium.Living.SelfEvolution`
- `Prismatic.Mycelium.Living.Supervisor`
- `Prismatic.Mycelium.Living.SwarmTenantCoordinator`
- `Prismatic.Mycelium.MCPBridge`
- `Prismatic.Mycelium.MCPClient`
- `Prismatic.Mycelium.MCPCoordinator`
- `Prismatic.Mycelium.MCPStorage`
- `Prismatic.Mycelium.MycelialNetworkBridge`
- `Prismatic.Mycelium.Node`
- `Prismatic.Mycelium.PatternEncoder`
- `Prismatic.Mycelium.PatternLearningEngine`
- `Prismatic.Mycelium.PatternPropagator`
- `Prismatic.Mycelium.PatternStreamingPropagator`
- `Prismatic.Mycelium.Propagator`
- `Prismatic.Mycelium.ResourceOptimizer`
- `Prismatic.Mycelium.Signals`
- `Prismatic.Mycelium.StartupValidator`
- `Prismatic.Mycelium.StoreMigration`
- `Prismatic.Mycelium.StreamlinedFlow`
- `Prismatic.Mycelium.Supervisor`
- `Prismatic.Mycelium.Telemetry`
- `Prismatic.Mycelium.Transport`
- `Prismatic.Mycelium.UnifiedPubSub`
- `Prismatic.Mycelium.UnifiedPubSub.Migration`
- `Prismatic.NCLB.HealthScore`
- `Prismatic.NCLB.IncidentLoop`
- `Prismatic.NCLB.PlatformTruth`
- `Prismatic.NGAGeoname`
- `Prismatic.NGAGeonamesImportBatch`
- `Prismatic.NGAGeonamesLoader`
- `Prismatic.NanoPubSub`
- `Prismatic.Neural.PatternEngine`
- `Prismatic.Neural.QualityProphet`
- `Prismatic.Neural.Supervisor`
- `Prismatic.OSINT.Analytics.MetricsStore`
- `Prismatic.OSINT.Analytics.TelemetryCollector`
- `Prismatic.OSINT.Analytics.UsageExample`
- `Prismatic.OSINT.AutomaticTacticalResponder`
- `Prismatic.OSINT.CircuitBreaker`
- `Prismatic.OSINT.Core`
- `Prismatic.OSINT.CoreUsageExample`
- `Prismatic.OSINT.CzechIntelligence`
- `Prismatic.OSINT.CzechLegal.Agents.AggregatorAgent`
- `Prismatic.OSINT.CzechLegal.Agents.CourtCasesAgent`
- `Prismatic.OSINT.CzechLegal.Agents.ExecutorsAgent`
- `Prismatic.OSINT.CzechLegal.Agents.ISIRAgent`
- `Prismatic.OSINT.CzechLegal.Alert`
- `Prismatic.OSINT.CzechLegal.BlackboardPublisher`
- `Prismatic.OSINT.CzechLegal.Clients.Base`
- `Prismatic.OSINT.CzechLegal.Clients.Behaviour`
- `Prismatic.OSINT.CzechLegal.Clients.CommercialRegister`
- `Prismatic.OSINT.CzechLegal.Clients.CourtCases`
- `Prismatic.OSINT.CzechLegal.Clients.Executors`
- `Prismatic.OSINT.CzechLegal.Clients.ISIR`
- `Prismatic.OSINT.CzechLegal.Clients.RateLimiter`
- `Prismatic.OSINT.CzechLegal.CommercialRegisterResult`
- `Prismatic.OSINT.CzechLegal.Court`
- `Prismatic.OSINT.CzechLegal.CourtCase`
- `Prismatic.OSINT.CzechLegal.CourtDocument`
- `Prismatic.OSINT.CzechLegal.CrawlJob`
- `Prismatic.OSINT.CzechLegal.EnforcementProceeding`
- `Prismatic.OSINT.CzechLegal.ISIRProceeding`
- `Prismatic.OSINT.CzechLegal.Supervisor`
- `Prismatic.OSINT.CzechProviders.AdaptationEngine`
- `Prismatic.OSINT.CzechProviders.Autocrawler`
- `Prismatic.OSINT.CzechProviders.AutocrawlerSupreme`
- `Prismatic.OSINT.CzechProviders.DataValidator`
- `Prismatic.OSINT.CzechProviders.DeploymentManager`
- `Prismatic.OSINT.CzechProviders.ExtractionEngine`
- `Prismatic.OSINT.CzechProviders.ProviderRegistry`
- `Prismatic.OSINT.CzechProviders.ProviderSpecs`
- `Prismatic.OSINT.CzechProviders.ProviderSpecsComplete`
- `Prismatic.OSINT.CzechProviders.QualityMonitoring`
- `Prismatic.OSINT.CzechProviders.QualityScorer`
- `Prismatic.OSINT.DDFinding`
- `Prismatic.OSINT.DDInvestigation`
- `Prismatic.OSINT.Enrichment.Agents.BaseAgent`
- `Prismatic.OSINT.Enrichment.Agents.Coordinator`
- `Prismatic.OSINT.Enrichment.Agents.Legal`
- `Prismatic.OSINT.Enrichment.Agents.Researcher`
- `Prismatic.OSINT.Enrichment.Agents.Technical`
- `Prismatic.OSINT.Enrichment.Agents.UseCase`
- `Prismatic.OSINT.Enrichment.Agents.Validator`
- `Prismatic.OSINT.Enrichment.Checkpoint`
- `Prismatic.OSINT.Enrichment.ClaudeClient`
- `Prismatic.OSINT.Enrichment.DocumentBuilder`
- `Prismatic.OSINT.Enrichment.FileScanner`
- `Prismatic.OSINT.Enrichment.MetadataParser`
- `Prismatic.OSINT.Enrichment.Orchestrator`
- `Prismatic.OSINT.Enrichment.PromptBuilder`
- `Prismatic.OSINT.FeedbackLoopControls`
- `Prismatic.OSINT.Finding`
- `Prismatic.OSINT.Fulltext`
- `Prismatic.OSINT.GoogleDork`
- `Prismatic.OSINT.GoogleDorks`
- `Prismatic.OSINT.GoogleDorksLoader`
- `Prismatic.OSINT.Graph`
- `Prismatic.OSINT.IRReasoningBridge`
- `Prismatic.OSINT.IntelligenceFusionBridge`
- `Prismatic.OSINT.Investigation`
- `Prismatic.OSINT.InvestigationEvent`
- `Prismatic.OSINT.InvestigationFlow`
- `Prismatic.OSINT.InvestigationOrchestrator`
- `Prismatic.OSINT.InvestigationPlanner`
- `Prismatic.OSINT.InvestigationRelation`
- `Prismatic.OSINT.Investigations`
- `Prismatic.OSINT.MCPTacticalCoordinator`
- `Prismatic.OSINT.MeilisearchConfig`
- `Prismatic.OSINT.MeilisearchSyncWorker`
- `Prismatic.OSINT.Orchestrator`
- `Prismatic.OSINT.Person`
- `Prismatic.OSINT.PersonBusinessConnection`
- `Prismatic.OSINT.PersonCourtInvolvement`
- `Prismatic.OSINT.PersonFinancialDeclaration`
- `Prismatic.OSINT.PersonInvestigationEvidence`
- `Prismatic.OSINT.PersonInvestigationOrchestrator`
- `Prismatic.OSINT.PersonMediaMention`
- `Prismatic.OSINT.PersonMonitoringAlert`
- `Prismatic.OSINT.PersonPoliticalActivity`
- `Prismatic.OSINT.PersonProfile`
- `Prismatic.OSINT.PersonPropertyOwnership`
- `Prismatic.OSINT.PersonRelationship`
- `Prismatic.OSINT.PersonTimelineEvent`
- `Prismatic.OSINT.Provider`
- `Prismatic.OSINT.Providers.StubBasicProfile`
- `Prismatic.OSINT.RateLimiter`
- `Prismatic.OSINT.RealIntelligenceSources`
- `Prismatic.OSINT.ResponseCoordinator`
- `Prismatic.OSINT.SignalProcessor`
- `Prismatic.OSINT.SourceNormalizer`
- `Prismatic.OSINT.SourceRegistry`
- `Prismatic.OSINT.Sources.EmailIntelligenceAdapter`
- `Prismatic.OSINT.Sources.SourceBehaviour`
- `Prismatic.OSINT.SourcesInitializer`
- `Prismatic.OSINT.SourcesLoader`
- `Prismatic.OSINT.Summary`
- `Prismatic.OSINT.SyncValidator`
- `Prismatic.Observability`
- `Prismatic.Observability.AutohealBridge`
- `Prismatic.Observability.Bootstrap`
- `Prismatic.Observability.Context`
- `Prismatic.Observability.Defaults`
- `Prismatic.Observability.EctoTelemetry`
- `Prismatic.Observability.EventNormalizer`
- `Prismatic.Observability.FailureClassifier`
- `Prismatic.Observability.FileSink`
- `Prismatic.Observability.Fingerprint`
- `Prismatic.Observability.Formatter`
- `Prismatic.Observability.LogEvent`
- `Prismatic.Observability.LoggerHandler`
- `Prismatic.Observability.Metadata`
- `Prismatic.Observability.PhoenixTelemetry`
- `Prismatic.Observability.Queries`
- `Prismatic.Observability.Redactor`
- `Prismatic.Observability.RemediationHint`
- `Prismatic.Observability.RequestIdHeaderPlug`
- `Prismatic.Observability.Retention`
- `Prismatic.Observability.Sampler`
- `Prismatic.Observability.Supervisor`
- `Prismatic.Observability.Writer`
- `Prismatic.OperationExecutor`
- `Prismatic.Operations.Handler`
- `Prismatic.Ops.API`
- `Prismatic.Ops.API.Mock`
- `Prismatic.Orchestration`
- `Prismatic.Orchestration.APIAdapter`
- `Prismatic.Orchestration.Artifact`
- `Prismatic.Orchestration.Canonical.Artifact`
- `Prismatic.Orchestration.Canonical.IRCase`
- `Prismatic.Orchestration.Canonical.Orchestrator`
- `Prismatic.Orchestration.Canonical.PVMPlan`
- `Prismatic.Orchestration.Canonical.Storage`
- `Prismatic.Orchestration.Command`
- `Prismatic.Orchestration.CommandRouter`
- `Prismatic.Orchestration.Commands.OSINTCzechICO`
- `Prismatic.Orchestration.Dashboard`
- `Prismatic.Orchestration.Dashboard.MetricsCollector`
- `Prismatic.Orchestration.IRExecutor`
- `Prismatic.Orchestration.Job`
- `Prismatic.Orchestration.OSINTOrchestrationAdapter`
- `Prismatic.Orchestration.OrchestrationAdapter`
- `Prismatic.Orchestration.Session`
- `Prismatic.Orchestration.SessionManager`
- `Prismatic.Orchestration.UnifiedOrchestrator`
- `Prismatic.Orchestration.UnifiedOrchestrator.AgentDiscovery`
- `Prismatic.Orchestration.UnifiedOrchestrator.CommandSelector`
- `Prismatic.Orchestration.UnifiedOrchestrator.DashboardManager`
- `Prismatic.Orchestration.UnifiedOrchestrator.ExecutionEngine`
- `Prismatic.Orchestration.UnifiedOrchestrator.MissionAnalyzer`
- `Prismatic.Orchestration.UnifiedOrchestrator.StrategicPlanner`
- `Prismatic.Orchestration.UnifiedOrchestrator.TacticalPlanner`
- `Prismatic.Orchestration.Workflow.AgentBridge`
- `Prismatic.Orchestration.Workflow.DSL`
- `Prismatic.Orchestration.Workflow.ErrorHandler`
- `Prismatic.Orchestration.Workflow.Executor`
- `Prismatic.Orchestration.Workflow.PubSubEvents`
- `Prismatic.Orchestration.Workflow.Scheduler`
- `Prismatic.Orchestration.Workflow.State`
- `Prismatic.Orchestration.Workflow.Validator`
- `Prismatic.OrchestrationDemo`
- `Prismatic.OrchestrationHealth`
- `Prismatic.Orchestrator`
- `Prismatic.Orchestrator.AgentSelector`
- `Prismatic.Orchestrator.Artifact`
- `Prismatic.Orchestrator.ArtifactCollector`
- `Prismatic.Orchestrator.ArtifactInvariants`
- `Prismatic.Orchestrator.ArtifactSearch`
- `Prismatic.Orchestrator.ArtifactStore`
- `Prismatic.Orchestrator.ArtifactVersioning`
- `Prismatic.Orchestrator.BlackboardCoordinator`
- `Prismatic.Orchestrator.BlackboardFrames`
- `Prismatic.Orchestrator.DAGFlow`
- `Prismatic.Orchestrator.DAGRenderer`
- `Prismatic.Orchestrator.DAGScheduler`
- `Prismatic.Orchestrator.DependencyGraph`
- `Prismatic.Orchestrator.DeterministicUUID`
- `Prismatic.Orchestrator.DistributedOrchestrator`
- `Prismatic.Orchestrator.ErrorHandler`
- `Prismatic.Orchestrator.EventLogger`
- `Prismatic.Orchestrator.EventLoggerConsumer`
- `Prismatic.Orchestrator.EventProducer`
- `Prismatic.Orchestrator.EventStreamingAdapter`
- `Prismatic.Orchestrator.EventWriter`
- `Prismatic.Orchestrator.ExecutionPlanBuilder`
- `Prismatic.Orchestrator.ExportEngine`
- `Prismatic.Orchestrator.HealthChecker`
- `Prismatic.Orchestrator.IRExecutor`
- `Prismatic.Orchestrator.IRInvariants`
- `Prismatic.Orchestrator.Invariants`
- `Prismatic.Orchestrator.Job`
- `Prismatic.Orchestrator.JobDistributor`
- `Prismatic.Orchestrator.JobInvariants`
- `Prismatic.Orchestrator.JobScheduler`
- `Prismatic.Orchestrator.LearningSystem`
- `Prismatic.Orchestrator.MainOrchestrator`
- `Prismatic.Orchestrator.MetricsExporter`
- `Prismatic.Orchestrator.MycelialOrchestrator`
- `Prismatic.Orchestrator.NodeHealthMonitor`
- `Prismatic.Orchestrator.OrchestrationBridge`
- `Prismatic.Orchestrator.PVMExecutor`
- `Prismatic.Orchestrator.PVMInvariants`
- `Prismatic.Orchestrator.PlanTemplates`
- `Prismatic.Orchestrator.PlanValidator`
- `Prismatic.Orchestrator.PriorityQueue`
- `Prismatic.Orchestrator.ProgressTracker`
- `Prismatic.Orchestrator.RelationshipGraph`
- `Prismatic.Orchestrator.ReplayEngine`
- `Prismatic.Orchestrator.ResourceManager`
- `Prismatic.Orchestrator.RuntimeAdapter`
- `Prismatic.Orchestrator.Sequencer`
- `Prismatic.Orchestrator.Session`
- `Prismatic.Orchestrator.SessionCoordinator`
- `Prismatic.Orchestrator.SessionInvariants`
- `Prismatic.Orchestrator.SessionManager`
- `Prismatic.Orchestrator.SnapshotManager`
- `Prismatic.Orchestrator.StepRunner`
- `Prismatic.Orchestrator.Supervisor`
- `Prismatic.Orchestrator.TelemetryBroadcaster`
- `Prismatic.Orchestrator.TemplateCache`
- `Prismatic.Orchestrator.TemplateComposer`
- `Prismatic.Orchestrator.TemplateDiscovery`
- `Prismatic.Orchestrator.Workflow`
- `Prismatic.Orchestrator.WorkflowEngine`
- `Prismatic.Orchestrator.WorkflowStep`
- `Prismatic.Osint.CzechProviders.ProviderSpecs1000`
- `Prismatic.OsintMvp.TripleTrackCoordinator`
- `Prismatic.PVM.Compiler`
- `Prismatic.PVM.Engine`
- `Prismatic.PVM.Instructions`
- `Prismatic.PVM.Optimizer`
- `Prismatic.PVM.ProgramGenerator`
- `Prismatic.PVM.Replay`
- `Prismatic.PVM.Telemetry`
- `Prismatic.PVM.TelemetryHandler`
- `Prismatic.Parallel.CoordinatorV2`
- `Prismatic.Patterns`
- `Prismatic.Performance.AdaptiveConcurrency`
- `Prismatic.Performance.Benchmarks`
- `Prismatic.Performance.Benchmarks.StreamABenchmarks`
- `Prismatic.Performance.Config`
- `Prismatic.Performance.HealthMonitor`
- `Prismatic.Performance.MemoryBoundedProcessing`
- `Prismatic.Performance.NmndOptimizer`
- `Prismatic.Performance.Optimizer`
- `Prismatic.Performance.ParallelCoordinator`
- `Prismatic.Performance.PatternCache`
- `Prismatic.Performance.Patterns.AsyncQueue`
- `Prismatic.Performance.Patterns.CircuitBreaker`
- `Prismatic.Performance.Patterns.NonBlockingRetry`
- `Prismatic.Performance.Patterns.ScheduledExecution`
- `Prismatic.Performance.Patterns.TokenBucketRateLimiter`
- `Prismatic.Performance.PerformanceMonitor`
- `Prismatic.Performance.PerformanceSupervisor`
- `Prismatic.Performance.QueryOptimizer`
- `Prismatic.Performance.ResultCache`
- `Prismatic.Performance.Supervisor`
- `Prismatic.Performance.TelemetryCollector`
- `Prismatic.Perimeter.Asset`
- `Prismatic.Perimeter.Discovery`
- `Prismatic.Perimeter.DiscoveryRepository`
- `Prismatic.Perimeter.DiscoveryService`
- `Prismatic.Perimeter.HealthService`
- `Prismatic.Perimeter.SecurityRating`
- `Prismatic.Perimeter.SecurityRatingService`
- `Prismatic.Policy.MCPPrefer`
- `Prismatic.PostgreSQLHealth`
- `Prismatic.PostgresTypes`
- `Prismatic.Production.APM`
- `Prismatic.Production.Alerting`
- `Prismatic.Production.Deployment`
- `Prismatic.Production.HealthChecks`
- `Prismatic.Production.MetricsExporter`
- `Prismatic.Production.StructuredLogging`
- `Prismatic.Production.Supervisor`
- `Prismatic.PromptEngine`
- `Prismatic.PromptEngine.Executor`
- `Prismatic.PromptEngine.Registry`
- `Prismatic.PromptEngine.ResultStore`
- `Prismatic.PromptEngine.TemplateEngine`
- `Prismatic.PromptLibrary.PromptIndexer`
- `Prismatic.Prompts`
- `Prismatic.Prompts.Core.Types`
- `Prismatic.Prompts.Core.Types.Audit`
- `Prismatic.Prompts.Core.Types.Fragment`
- `Prismatic.Prompts.Core.Types.Overlay`
- `Prismatic.Prompts.Core.Types.Prompt`
- `Prismatic.Prompts.Core.Types.Variant`
- `Prismatic.Prompts.Core.Types.Version`
- `Prismatic.Prompts.DSL`
- `Prismatic.Prompts.Examples`
- `Prismatic.Prompts.Prompt`
- `Prismatic.Prompts.PromptExecutor`
- `Prismatic.Prompts.PromptQueue`
- `Prismatic.Prompts.PromptRun`
- `Prismatic.Prompts.QueueItem`
- `Prismatic.Prompts.QueueRun`
- `Prismatic.Prompts.Scorer`
- `Prismatic.Prompts.Storage.Adapter`
- `Prismatic.Prompts.Storage.Filesystem`
- `Prismatic.Prompts.Storage.PrismaticAdapter`
- `Prismatic.PropertyIntelligence.Supervisor`
- `Prismatic.PubSub.Bridge`
- `Prismatic.Quality.MutationScore`
- `Prismatic.Quality.PerformanceTracker`
- `Prismatic.Quality.QualityDNA`
- `Prismatic.Quality.WarningEliminator`
- `Prismatic.Quantum.KnowledgeSuperposition`
- `Prismatic.Quantum.Optimizer`
- `Prismatic.Quantum.QuantumRollback`
- `Prismatic.Quantum.SessionEntanglement`
- `Prismatic.Quantum.SuperpositionTesting`
- `Prismatic.Quantum.Supervisor`
- `Prismatic.Quantum.WisdomCrystallizer`
- `Prismatic.QueryPagination`
- `Prismatic.QueryPagination.Metrics`
- `Prismatic.QueryPagination.Stream`
- `Prismatic.Readme.SourceHierarchy`
- `Prismatic.RealtimeDemoGenerator`
- `Prismatic.RealtimeIntelligenceGenerator`
- `Prismatic.Reasoning.AbductiveReasoner`
- `Prismatic.Reasoning.CoherenceCalculator`
- `Prismatic.Reasoning.ConfidencePropagator`
- `Prismatic.Reasoning.ContradictionDetector`
- `Prismatic.Reasoning.DeductiveReasoner`
- `Prismatic.Reasoning.Engine`
- `Prismatic.Reasoning.InductiveReasoner`
- `Prismatic.ReferenceData.Cache`
- `Prismatic.ReferenceData.CountryInfo`
- `Prismatic.ReferenceData.Loader`
- `Prismatic.ReferenceData.Loaders.CountryDataLoader`
- `Prismatic.ReferenceData.Loaders.NgaGeonamesLoader`
- `Prismatic.ReferenceData.NgaGeoname`
- `Prismatic.ReferenceData.Parsers.CSVParser`
- `Prismatic.RegisteredApp.Core`
- `Prismatic.RegisteredApplication`
- `Prismatic.Registries.AresClient`
- `Prismatic.Registries.CuzkClient`
- `Prismatic.Registries.CzechRegistryClient`
- `Prismatic.Registries.JusticeClient`
- `Prismatic.Registries.ReqOptions`
- `Prismatic.Release`
- `Prismatic.Replay`
- `Prismatic.Repo`
- `Prismatic.Repo.Pagination`
- `Prismatic.Reports.Builder`
- `Prismatic.ResourceAllocator`
- `Prismatic.ResourceMetric`
- `Prismatic.ResourcePredictor`
- `Prismatic.RetryHelper`
- `Prismatic.Rollback.DrillReporter`
- `Prismatic.Rollback.DrillRunner`
- `Prismatic.Rollback.Scenarios`
- `Prismatic.Rollback.StateSnapshot`
- `Prismatic.Runtime.Alerting`
- `Prismatic.Runtime.Coordinator`
- `Prismatic.Runtime.MetricsExporter`
- `Prismatic.Runtime.ReplayManager`
- `Prismatic.Runtime.Telemetry`
- `Prismatic.SEADF.Application`
- `Prismatic.SEADF.AutonomousReporter`
- `Prismatic.SEADF.CrossDomainInnovator`
- `Prismatic.SEADF.EnhancedHealingCoordinator`
- `Prismatic.SEADF.FileWatcher`
- `Prismatic.SEADF.KnowledgeSync`
- `Prismatic.SEADF.Level3SelfHealing`
- `Prismatic.SEADF.Pipeline`
- `Prismatic.SEADF.QualityGuardian`
- `Prismatic.SEADF.Reporter`
- `Prismatic.SEADF.Scanner`
- `Prismatic.SEADF.SelfModification.CodeGenerator`
- `Prismatic.SEADF.SelfModification.EvolutionEngine`
- `Prismatic.SEADF.SelfModification.SafetyValidator`
- `Prismatic.SEADF.SelfModification.TestGenerator`
- `Prismatic.SafetyTheorems.CrossSessionInvariance`
- `Prismatic.SafetyTheorems.HumanOverridePreservation`
- `Prismatic.SafetyTheorems.MultiDimensionalBoundedness`
- `Prismatic.SafetyTheorems.PlanetaryConsensusConvergence`
- `Prismatic.SafetyTheorems.QualityPreservation`
- `Prismatic.SafetyTheorems.QuantumSafetyCoherence`
- `Prismatic.SafetyTheorems.RegressionPrevention`
- `Prismatic.SafetyTheorems.SafetyBoundedness`
- `Prismatic.SafetyTheorems.TerminationGuarantee`
- `Prismatic.SafetyTheorems.TheoremBehaviour`
- `Prismatic.SafetyTheorems.TheoremValidator`
- `Prismatic.SafetyTheorems.ZeroDowntimeGuarantee`
- `Prismatic.SandboxCoordinator`
- `Prismatic.Scoring`
- `Prismatic.Search.EventHandler`
- `Prismatic.Search.Events`
- `Prismatic.Search.Indexes.LLMMemory`
- `Prismatic.Search.Indexes.MCPBlackboard`
- `Prismatic.Search.Indexes.MCPExecutions`
- `Prismatic.Search.Indexes.MCPTools`
- `Prismatic.Search.Indexes.Societies`
- `Prismatic.Search.RAG`
- `Prismatic.Search.Service`
- `Prismatic.Search.VectorAdapter`
- `Prismatic.Session.GitLabEnforcer`
- `Prismatic.Session.LifecycleHooks`
- `Prismatic.Session.MandatoryTracker`
- `Prismatic.Session.ProgressCalculator`
- `Prismatic.Session.TimestampEnforcer`
- `Prismatic.SessionContext`
- `Prismatic.SessionContext.Cache`
- `Prismatic.SessionContext.DetectionBridge`
- `Prismatic.SessionContext.IRBridge`
- `Prismatic.SessionContext.MycelialCoordinator`
- `Prismatic.SessionContext.Store`
- `Prismatic.SessionSnapshot`
- `Prismatic.SignalBlackboard`
- `Prismatic.Singularity`
- `Prismatic.Singularity.EpistemicLayers`
- `Prismatic.Singularity.LessonsLearned`
- `Prismatic.Singularity.RemediationRegistry`
- `Prismatic.Singularity.SupervisionIntrospector`
- `Prismatic.Social.Loaders.LoadersSupervisor`
- `Prismatic.Social.Loaders.ModalitiesLoader`
- `Prismatic.Social.Loaders.TraitsLoader`
- `Prismatic.Social.ModalitiesRegistry`
- `Prismatic.Social.Modality`
- `Prismatic.Social.Persona`
- `Prismatic.Social.PersonaChannel`
- `Prismatic.Social.Post`
- `Prismatic.Social.RunLog`
- `Prismatic.Social.Search`
- `Prismatic.Social.Trait`
- `Prismatic.Social.TraitsRegistry`
- `Prismatic.Societies`
- `Prismatic.Societies.BlackboardBridge`
- `Prismatic.Societies.DecisionEngine`
- `Prismatic.Societies.Events`
- `Prismatic.Societies.IntegrationTestSociety`
- `Prismatic.Societies.InteractionLayer`
- `Prismatic.Societies.Orchestrator`
- `Prismatic.Societies.RepairQueue`
- `Prismatic.Societies.RepairSociety`
- `Prismatic.Societies.Runtime.Coordinator`
- `Prismatic.Societies.Runtime.Router`
- `Prismatic.Societies.Runtime.SocietyRegistry`
- `Prismatic.Societies.Runtime.SocietySupervisor`
- `Prismatic.Societies.Schema.Society`
- `Prismatic.Societies.Schema.SocietyArtifact`
- `Prismatic.Societies.Schema.SocietyMember`
- `Prismatic.Societies.Schema.SocietyRun`
- `Prismatic.Societies.Schema.SocietyTask`
- `Prismatic.Societies.TechTeam`
- `Prismatic.Societies.WhiteOpsSociety`
- `Prismatic.StackMode`
- `Prismatic.StackMode.Frame`
- `Prismatic.StackMode.FrameStack`
- `Prismatic.StackMode.Supervisor`
- `Prismatic.Storage.Meilisearch.Adapter`
- `Prismatic.Storage.Stream`
- `Prismatic.Storage.StreamProcessor`
- `Prismatic.Storage.Supervisor`
- `Prismatic.Storage.Telemetry.HeartbeatEmitter`
- `Prismatic.Storage.Telemetry.OperationCollector`
- `Prismatic.Storage.TelemetrySupervisor`
- `Prismatic.StrategicOps.Planner`
- `Prismatic.StreamProcessing.BackpressureManager`
- `Prismatic.StreamProcessing.Broadway.Pipeline`
- `Prismatic.StreamProcessing.Broadway.Producer`
- `Prismatic.StreamProcessing.EventConsumer`
- `Prismatic.StreamProcessing.EventProcessor`
- `Prismatic.StreamProcessing.EventProducer`
- `Prismatic.StreamProcessing.StreamEvent`
- `Prismatic.StreamProcessing.Supervisor`
- `Prismatic.StreamProcessing.TelemetryReporter`
- `Prismatic.Supervisors.ApplicationSupervisor`
- `Prismatic.Supervisors.ConsciousnessSupervisor`
- `Prismatic.Supervisors.InfrastructureSupervisor`
- `Prismatic.Supervisors.MCPSupervisor`
- `Prismatic.Supervisors.OSINTSupervisor`
- `Prismatic.Supervisors.RuntimeSupervisor`
- `Prismatic.System.SelfAwareness`
- `Prismatic.System.SelfTest`
- `Prismatic.TacticalOps.Commander`
- `Prismatic.TacticalOps.Supervisor`
- `Prismatic.Telemetry.Instrumentation`
- `Prismatic.Telemetry.IntelligenceFusion`
- `Prismatic.Telemetry.M3`
- `Prismatic.Telemetry.MetricsCollector`
- `Prismatic.Telemetry.NmndMonitor`
- `Prismatic.Timestamp`
- `Prismatic.Todo.Classifier`
- `Prismatic.Todo.Reporter`
- `Prismatic.Todo.Scanner`
- `Prismatic.Traits`
- `Prismatic.Traits.Definitions`
- `Prismatic.Traits.Engine`
- `Prismatic.Traits.Registry`
- `Prismatic.Transcendence.Application`
- `Prismatic.Transcendence.Dashboard`
- `Prismatic.Transcendence.EmergenceContainment`
- `Prismatic.Transcendence.EmergencyRecovery`
- `Prismatic.Transcendence.EmergencyRollback`
- `Prismatic.Transcendence.IntegrationDemo`
- `Prismatic.Transcendence.IntegrityPreservation`
- `Prismatic.Transcendence.MCPIntegration`
- `Prismatic.Transcendence.MetaEvolutionSafetyBridge`
- `Prismatic.Transcendence.Metrics`
- `Prismatic.Transcendence.Orchestrator`
- `Prismatic.Transcendence.Production.Alerting`
- `Prismatic.Transcendence.Production.Benchmarking`
- `Prismatic.Transcendence.Production.Deployment`
- `Prismatic.Transcendence.Production.Monitoring`
- `Prismatic.Transcendence.QualityFloor`
- `Prismatic.Transcendence.SafetyCoordinator`
- `Prismatic.Transcendence.SafetyModule`
- `Prismatic.Transcendence.Supervisor`
- `Prismatic.TrinityBridge.DeltaValidator`
- `Prismatic.TrinityBridge.ValidationCache`
- `Prismatic.Trust.ContradictionEngine`
- `Prismatic.Trust.DecayModel`
- `Prismatic.Trust.Prompts.ContradictionAnalyzer`
- `Prismatic.Turbo.Engine`
- `Prismatic.Turbo.Supervisor`
- `Prismatic.UWDS`
- `Prismatic.UWDS.Executor`
- `Prismatic.UWDS.Loader`
- `Prismatic.UWDS.MCPSync`
- `Prismatic.UWDS.SessionSync`
- `Prismatic.Upgrades.Executor`
- `Prismatic.Upgrades.Planner`
- `Prismatic.Upgrades.Safety`
- `Prismatic.Upgrades.TestModule`
- `Prismatic.Util.CSV`
- `Prismatic.Utils.AsyncRateLimiter`
- `Prismatic.Utils.DeterministicUUID`
- `Prismatic.Utils.GitLabClient`
- `Prismatic.Validation.Adapter`
- `Prismatic.Validation.Adapters.ReferenceLeanAdapter`
- `Prismatic.Validation.Adapters.ReferenceLeanAdapter.MyceliumIntegration`
- `Prismatic.Validation.Adapters.ReferenceLeanAdapter.Parser`
- `Prismatic.Validation.Adapters.ReferenceLeanAdapter.ProofChecker`
- `Prismatic.Validation.Adapters.ReferenceLeanAdapter.TypeChecker`
- `Prismatic.Validation.Adapters.ReferenceNablaAdapter`
- `Prismatic.Validation.Adapters.ReferenceNablaAdapter.EpistemicChecker`
- `Prismatic.Validation.Adapters.ReferenceNablaAdapter.Parser`
- `Prismatic.Validation.Adapters.ReferencePrologAdapter`
- `Prismatic.Validation.Adapters.ReferencePrologAdapter.Inferencer`
- `Prismatic.Validation.Adapters.ReferencePrologAdapter.Parser`
- `Prismatic.Validation.Adapters.ReferencePrologAdapter.Unifier`
- `Prismatic.Validation.Orchestrator`
- `Prismatic.Validation.Policy`
- `Prismatic.Validation.Supervisor`
- `Prismatic.Version`
- `Prismatic.VisitorIntelligence`
- `Prismatic.VisitorIntelligence.AiadIntegration`
- `Prismatic.VisitorIntelligence.AiadIntegration.KnowledgeBase`
- `Prismatic.VisitorIntelligence.AiadIntegration.MetaCognitiveBridge`
- `Prismatic.VisitorIntelligence.AiadIntegration.PatternRegistry`
- `Prismatic.VisitorIntelligence.AiadIntegration.PerformanceMonitor`
- `Prismatic.VisitorIntelligence.Benchmarks`
- `Prismatic.VisitorIntelligence.Broadway.EventProcessor`
- `Prismatic.VisitorIntelligence.Broadway.TelemetryReporter`
- `Prismatic.VisitorIntelligence.Broadway.WebSocketProducer`
- `Prismatic.VisitorIntelligence.Enrichment.IpinfoClient`
- `Prismatic.VisitorIntelligence.FeatureControl`
- `Prismatic.VisitorIntelligence.FeatureControl.AnalyticsTracker`
- `Prismatic.VisitorIntelligence.FeatureControl.ConfigStore`
- `Prismatic.VisitorIntelligence.FeatureControl.MLEngine`
- `Prismatic.VisitorIntelligence.Ingest`
- `Prismatic.VisitorIntelligence.IntentExtractor`
- `Prismatic.VisitorIntelligence.SafeCandidate`
- `Prismatic.VisitorIntelligence.Schemas.IpEnrichment`
- `Prismatic.VisitorIntelligence.Schemas.SessionEvent`
- `Prismatic.VisitorIntelligence.Schemas.VisitorSession`
- `Prismatic.VisitorIntelligence.Supervisor`
- `Prismatic.VisitorIntelligence.Telemetry`
- `Prismatic.VisitorIntelligence.Telemetry.AnalyticsEngine`
- `Prismatic.VisitorIntelligence.Telemetry.AnomalyDetector`
- `Prismatic.VisitorIntelligence.Telemetry.BehaviorAnalyzer`
- `Prismatic.VisitorIntelligence.Telemetry.MetricsStore`
- `Prismatic.VisitorIntelligence.Telemetry.PerformanceIntelligence`
- `Prismatic.VisitorIntelligence.Telemetry.StreamProcessor`
- `Prismatic.WebCrawl.MeilisearchIndexer`
- `Prismatic.WebCrawl.MicroCrawler`
- `Prismatic.WebCrawl.SearchQuery`
- `Prismatic.WebCrawl.UrlCanonicalizer`
- `Prismatic.WebCrawl.WebDocument`
- `Prismatic.WebFetch.Fetcher`
- `Prismatic.WebFetch.HttpClient`
- `Prismatic.WebFetch.RateLimiter`
- `Prismatic.WebFetch.RequestCache`
- `Prismatic.Workflows`
- `PrismaticBlackboard.MCP.Client`
- `PrismaticCrisis`
- `PrismaticCrisis.BadgeSystem`
- `PrismaticCrisis.CommunicationAnalyzer`
- `PrismaticCrisis.CommunicationHub`
- `PrismaticCrisis.Crisis`
- `PrismaticCrisis.EmergencyEngine`
- `PrismaticCrisis.ICSManager`
- `PrismaticCrisis.NegotiationEngine`
- `PrismaticCrisis.ProgressTracker`
- `PrismaticCrisis.PsychProfiler`
- `PrismaticCrisis.ReplaySystem`
- `PrismaticCrisis.ResourceManager`
- `PrismaticCrisis.ScenarioEngine`
- `PrismaticCrisis.Schemas.Decision`
- `PrismaticCrisis.Schemas.Exercise`
- `PrismaticCrisis.Schemas.Negotiation`
- `PrismaticCrisis.Schemas.Replay`
- `PrismaticCrisis.Schemas.ScenarioTemplate`
- `PrismaticCrisis.Schemas.UserBadge`
- `PrismaticCrisis.Schemas.UserProgress`
- `PrismaticCrisisIntelligence.AcademyIntegration`
- `PrismaticCrisisIntelligence.AlertDispatcher`
- `PrismaticCrisisIntelligence.Application`
- `PrismaticCrisisIntelligence.BriefingGenerator`
- `PrismaticCrisisIntelligence.ContextAnalyzer`
- `PrismaticCrisisIntelligence.CrisisPredictor`
- `PrismaticCrisisIntelligence.CrisisSystemBridge`
- `PrismaticCrisisIntelligence.FeedAggregator`
- `PrismaticCrisisIntelligence.HealthMonitor`
- `PrismaticCrisisIntelligence.IntelligenceStream`
- `PrismaticCrisisIntelligence.MetricsCollector`
- `PrismaticCrisisIntelligence.PowerGraphIntegration`
- `PrismaticCrisisIntelligence.ResponseOrchestrator`
- `PrismaticCrisisIntelligence.ScenarioEvolution`
- `PrismaticCrisisIntelligence.ScenarioGenerator`
- `PrismaticCrisisIntelligence.ScenarioMatcher`
- `PrismaticCrisisIntelligence.SourceCoordinator`
- `PrismaticCrisisIntelligence.ThreatCorrelator`
- `PrismaticPatterns.Adapters.NablaDomainAdapter`
- `PrismaticPatterns.Adapters.OsintDomainAdapter`
- `PrismaticPatterns.Adapters.StorageDomainAdapter`
- `PrismaticPatterns.ArcherSupreme`
- `PrismaticPatterns.ArcherSupreme.CrisisRecoveryProtocols`
- `PrismaticPatterns.ArcherSupreme.MultiAgentCoordination`
- `PrismaticPatterns.ArcherSupreme.QualityGateEnforcement`
- `PrismaticPatterns.ArcherSupreme.RiskStratifiedOperations`
- `PrismaticPatterns.ArcherSupreme.StrategicTacticalSynthesis`
- `Problem`
- `QuantumState`
- `RateLimitStatus`
- `RealityArtifact`
- `ReplayEvent`
- `ReplayState`
- `Report`
- `ReputationHypothesis`
- `RequirementParser`
- `ReviewVerdict`
- `RiskEvaluator`
- `RiskVector`
- `RoleHypothesis`
- `Routing`
- `SafeCandidate`
- `Search`
- `SelfEntity`
- `SelfModel`
- `SessionState`
- `Set`
- `Signal`
- `SignalFrame`
- `State`
- `Statistics`
- `Stats`
- `Step`
- `StopCondition`
- `StreamAction`
- `Sync`
- `TelemetryReporter`
- `Trait`
- `UIState`
- `UUID`
- `Validate`
- `VerificationResult`
- `Violation`
- `WeakSignal`
- `WebSocketProducer`
- `WisdomCrystal`
<!-- /RDME:MODULE-INDEX -->
