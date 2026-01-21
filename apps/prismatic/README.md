# Prismatic - Core Platform

[![Status](https://img.shields.io/badge/status-active-success.svg)]()
[![Version](https://img.shields.io/badge/version-1.0.0-blue.svg)]()
[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

## 📑 Navigation

- **[← Apps Overview](../README.md)** - All applications
- **[← Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AGENTS.md](./AGENTS.md)** - Agent deployment patterns
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

## Overview

**Prismatic** is the central coordination layer and business logic hub for the Prismatic Platform. It implements a sophisticated **multi-domain system** leveraging advanced Elixir/OTP patterns with **32,698 lines of code** across **81 modules**, organized into 8 major domains.

This is a production-grade Elixir application demonstrating:

- **Domain-Driven Design** with clear domain boundaries
- **Advanced OTP Supervision Trees** for fault-tolerant hierarchical process supervision
- **Behaviour-Based Architecture** for extensible protocol implementations
- **Actor Model Concurrency** with GenServer-based state management
- **Event-Driven Communication** via Phoenix.PubSub
- **Type-Safe Interfaces** with comprehensive `@spec` and `@type` annotations

## Key Features

### 🤖 LLM Integration (20 modules)

Multi-provider LLM orchestration with unified API:

- **4 LLM Providers**: OpenAI (GPT-4), Anthropic (Claude), Ollama, LM Studio
- **Decorator Pattern**: Logger, Memory, Archive decorators
- **Memory Management**: Multi-tier memory system (short/long/vector/episodic)
- **Chat Coordination**: DynamicSupervisor for per-conversation processes
- **Automatic Failover**: Provider health monitoring and automatic fallback

### 🇨🇿 Czech Intelligence (4 modules)

Native clients for Czech government registries:

- **ARES**: Business Registry API client (Administrativní registr ekonomických subjektů)
- **ČÚZK**: Land Registry API client (Český úřad zeměměřický a katastrální)
- **Justice.cz**: Justice Portal client (Commercial Register, Court Records, ISIR)
- **Unified Facade**: Single interface for comprehensive due diligence

### 🔍 OSINT Operations (15 modules)

Open-Source Intelligence gathering and analysis:

- **27,000+ Intelligence Sources**: Comprehensive global OSINT database
- **Czech Legal Investigation**: Specialized Czech legal system integration
- **Report Generation**: Automated investigation report creation
- **Email Intelligence**: Email analysis and tracking
- **Link Analysis**: Network relationship mapping and graph analysis

### 👥 Agent Coordination (9 modules)

Multi-agent orchestration system:

- **Protocol-Based Communication**: Structured message passing between agents
- **Workflow Engine**: Complex multi-agent workflow coordination
- **Metrics Collection**: Comprehensive agent performance tracking
- **Relationship Management**: Agent dependency and collaboration mapping
- **Load Balancing**: Intelligent task distribution across agents

### 📝 Prompt Library (5 modules)

Template management system with versioning:

- **TimescaleDB-Backed Storage**: Scalable prompt template storage
- **Template Management**: Create, version, and organize prompt templates
- **Version Control**: Track prompt template evolution over time
- **Multiple Storage Adapters**: Filesystem and database storage options

### 🗂️ Blackboard Pattern (6 modules)

Collaborative knowledge space implementation:

- **Shared Knowledge Space**: Centralized information sharing between agents
- **Frame Management**: Structured knowledge representation
- **Document Collaboration**: Multi-agent document editing and annotation

### 🏘️ Property Intelligence (2 modules)

Real estate and property data analysis:

- **ČÚZK Integration**: Land registry data crawling and analysis
- **Ownership Analysis**: Property ownership tracking and investigation

### 💾 Storage & Crawlers (4 modules)

Domain supervision and data management:

- **Storage Supervision**: Fault-tolerant storage adapter management
- **Telemetry Integration**: Comprehensive metrics collection
- **Web Crawler Framework**: Supervised crawling processes
- **Rate Limiting**: Respectful external API interaction

## Quick Start

### Installation

Add `prismatic` to your application dependencies:

```elixir
def deps do
  [
    {:prismatic, in_umbrella: true}
  ]
end
```

### Configuration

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
```

### Environment Variables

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
```

## Usage Examples

### LLM Chat Example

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
```

### Czech Registry Lookup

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
```

### OSINT Investigation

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
```

## Architecture

### High-Level Domain Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                     Prismatic Application                        │
│                  (OTP Application Supervisor)                    │
└─────────────────────────────────────────────────────────────────┘
                                │
                ┌───────────────┴───────────────┐
                │                               │
         ┌──────▼──────┐                ┌──────▼──────┐
         │  Foundation │                │   Domains   │
         │   Services  │                │ Supervisors │
         └─────────────┘                └─────────────┘
                │                               │
    ┌───────────┼───────────┐          ┌───────┴────────┬──────────┐
    │           │           │          │                │          │
┌───▼───┐  ┌───▼───┐  ┌───▼───┐  ┌───▼───┐      ┌────▼────┐ ┌──▼──┐
│ Repo  │  │PubSub │  │ DNS   │  │  LLM  │ ...  │  OSINT  │ │Agent│
│ Pool  │  │Events │  │Cluster│  │Domain │      │ Domain  │ │Coord│
└───────┘  └───────┘  └───────┘  └───┬───┘      └────┬────┘ └──┬──┘
                                      │               │         │
                          ┌───────────┼───────────┐   │         │
                          │           │           │   │         │
                     ┌────▼────┐ ┌───▼────┐ ┌───▼───▼──┐   ┌──▼──┐
                     │Memory   │ │Chat    │ │Czech     │   │Work │
                     │Manager  │ │Session │ │Legal     │   │flow │
                     │GenServer│ │DynSup  │ │Agents    │   │Eng  │
                     └─────────┘ └────────┘ └──────────┘   └─────┘
```

### OTP Supervision Tree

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
│   ├── PrismaticWeb.LLM.Orchestrator (GenServer) - Request routing
│   ├── PrismaticWeb.LLM.MemoryManager (GenServer) - Memory management
│   └── Prismatic.LLM.ChatSessionSupervisor (DynamicSupervisor)
│       └── [ChatSession processes] - One per active conversation
│
├── Prismatic.Crawler.Supervisor - Web crawler domain
├── Prismatic.PropertyIntelligence.Supervisor - Property data domain
└── Prismatic.CrossDomain.Supervisor - Cross-cutting concerns
```

**Supervision Strategy**: `:one_for_one` - Independent failure isolation. Each child can crash and restart without affecting siblings.

## Domain Overview

### 1. LLM Integration (`lib/prismatic/llm/`)

**Purpose**: Unified interface for multiple LLM providers with automatic failover.

**Key Modules**:
- `Prismatic.LLM` - Main API entry point
- `Prismatic.LLM.Behaviour` - Provider interface specification
- `Prismatic.LLM.Client.{OpenAI, Anthropic, Ollama, LMStudio}` - Provider implementations
- `Prismatic.LLM.MemoryManager` - GenServer for conversation memory
- `Prismatic.LLM.ChatSessionSupervisor` - DynamicSupervisor for chat sessions

**Integration Points**: `prismatic_web` (chat interface), `prismatic_agents` (agent runtime)

### 2. Czech Registry Integration (`lib/prismatic/registries/`)

**Purpose**: Native clients for Czech government data sources.

**Data Sources**:
- ARES: Company registrations, ownership, financial data
- Justice.cz: Commercial register, court cases, insolvency
- ČÚZK: Land registry, property ownership, cadastral maps

### 3. OSINT Operations (`lib/prismatic/osint/`)

**Purpose**: Intelligence gathering from 27K+ open sources.

**Capabilities**:
- Automated multi-source investigations
- Czech legal system specialization
- Parallel data gathering with supervised agents
- Report generation and risk assessment

### 4. Agent Coordination (`lib/prismatic/agent_coordination/`)

**Purpose**: Multi-agent system orchestration and communication.

**Patterns**:
- Protocol-based communication
- Workflow-driven execution
- Metrics-driven optimization
- Relationship-aware coordination

### 5-8. Additional Domains

See [CLAUDE.md](./CLAUDE.md) for complete domain documentation.

## Integration Points

### Storage Layer
- **prismatic_storage_core**: Trait system and core abstractions
- **prismatic_storage_ecto**: PostgreSQL adapter for persistent storage
- **prismatic_storage_ets**: In-memory adapter for caching

### Agent Runtime
- **prismatic_agents**: Agent execution environment and lifecycle management

### Web Interface
- **prismatic_web**: Phoenix LiveView dashboards and user interface

### External Services
- **OpenAI API**: GPT-4 and GPT-3.5 models
- **Anthropic API**: Claude 3 models
- **Ollama**: Local LLM runtime
- **Czech Government APIs**: ARES, Justice.cz, ČÚZK
- **TimescaleDB**: Time-series data for prompts

## Testing

```bash
# All tests
mix test

# With coverage
mix test --cover

# Watch mode
mix test.watch
```

## AIAD Integration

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

- **NO MERCY, NO DOUBTS** - Universal execution doctrine enforced
- **Stack-Based Conversation Mode** - Epistemic architecture enabled
- **Quality Gates** - 100/100 quality score maintained

## Documentation

- **[CLAUDE.md](./CLAUDE.md)** - Complete technical reference with OTP architecture deep-dive
- **[AGENTS.md](./AGENTS.md)** - Agent deployment guide and coordination patterns
- **[Root Documentation](../../CLAUDE.md)** - Platform-wide guidelines and policies
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - 393+ specialized agents
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** - 189+ slash commands
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development framework
- **[OSINT Sources](../../.claude/knowledge/06-osint/)** - 27K+ intelligence sources

## Contributing

See [CONTRIBUTING.md](../../CONTRIBUTING.md) for development guidelines.

## License

Copyright (c) 2024 Prismatic Platform

---

**Built with Elixir/OTP** | **Powered by Phoenix** | **Designed for Scale**
