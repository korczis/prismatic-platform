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
-   **[App AI Drift (`app_ai_drift`)]**: Monitors the behavior of AI components managed by `prismatic` for drift, ensuring their long-term reliability and performance.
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

# Comprehensive due diligence search
{:ok, results} = CzechRegistryClient.comprehensive_search("Martin Pavlik")

# Results include:
# - ARES business registry data
# - Justice.cz commercial register entries
# - ISIR insolvency proceedings
# - ČÚZK property ownership records
# - Consolidated summary report

IO.inspect(results, label: "Due Diligence Results")

# Search specific registry
{:ok, ares_data} = Prismatic.Registries.AresClient.search_by_name("ACME s.r.o.")
{:ok, property_data} = Prismatic.Registries.CuzkClient.search_by_owner("Jan Novák")
{:ok, court_cases} = Prismatic.Registries.JusticeClient.search_court_cases("ACME s.r.o.")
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
- [`sparkline`](../sparkline/README.md)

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

