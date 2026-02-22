---
title: "Prismatic Core - Agent Specifications"
application: "prismatic"
category: "agents"
version: "1.0.0"
status: "active"
tags: [agents, coordination, llm, czech-intelligence, osint, multi-agent, orchestration]
last_updated: "2025-10-01"
---

# Prismatic Core - Agent Deployment Guide

**Purpose**: This document specifies agent deployment patterns, coordination workflows, and best practices for developing features in the Prismatic core application.

**Scope**: 81 modules across 8 domains (LLM, OSINT, Czech Intelligence, Agent Coordination, Prompts, Blackboard, Property Intelligence, Storage/Crawlers)

**Agent Ecosystem**: 38+ specialized agents available for deployment (see [Agent Registry](../../.claude/AGENT_REGISTRY.md))

---

## Table of Contents

- [Agent Deployment Matrix](#agent-deployment-matrix)
- [Domain-Specific Agents](#domain-specific-agents)
- [Deployment Patterns](#deployment-patterns)
- [Coordination Workflows](#coordination-workflows)
- [Agent Registry References](#agent-registry-references)

---

## Agent Deployment Matrix

### Supreme Command (Strategic Decisions)

Use these agents for platform-wide architectural decisions, cross-domain coordination, and strategic planning.

#### `/prismatic_supreme_commander`
**When to Deploy**:
- Major architectural changes affecting multiple domains
- Cross-domain feature integration (LLM + OSINT + Czech Intelligence)
- Platform-wide performance optimization initiatives
- Critical production deployments

**Example Scenario**: Integrating new LLM provider with OSINT investigation workflow

#### `/strategic_command`
**When to Deploy**:
- Domain architecture redesign (supervision trees, module organization)
- Performance bottleneck analysis across domains
- Security and compliance architecture
- Technology stack evaluation and migration

**Example Scenario**: Redesigning agent coordination protocol for improved scalability

#### `/tactical_command`
**When to Deploy**:
- Implementation coordination across multiple teams/domains
- Tactical execution of strategic initiatives
- Multi-stage feature rollout coordination
- Cross-functional team collaboration

**Example Scenario**: Coordinating Czech legal investigation feature with OSINT and storage layers

---

## Domain-Specific Agents

### 1. LLM Integration Development

#### Primary Agents

**`/ai_coordination_expert`** - Multi-Agent LLM Systems
- **Use Cases**:
  - LLM provider integration (OpenAI, Anthropic, Ollama, LM Studio)
  - Memory manager enhancement (multi-tier memory systems)
  - Chat session coordination (DynamicSupervisor patterns)
  - Provider failover and health monitoring
  - Decorator pattern implementation (Logger, Memory, Archive)

**`/ai_cognitive_specialist`** - Cognitive Architecture
- **Use Cases**:
  - Memory system design (short-term, long-term, vector, episodic)
  - Cognitive modeling for LLM agents
  - Theory of mind implementation for agent interactions
  - Consciousness research framework integration

**`/llm_integration_specialist`** - Provider Integration
- **Use Cases**:
  - Adding new LLM provider implementations
  - API client development for LLM services
  - Streaming response handling
  - Token usage optimization

#### Supporting Agents

**`/backend_performance_engineer`** - Performance Optimization
- **Use Cases**:
  - Connection pool optimization (Finch)
  - Concurrent request handling
  - Memory usage profiling
  - Latency reduction strategies

**`/elixir_core_specialist`** - Elixir/OTP Patterns
- **Use Cases**:
  - GenServer implementation for memory manager
  - DynamicSupervisor for chat sessions
  - Registry pattern for process discovery
  - Behaviour-based provider abstraction

#### Deployment Pattern: Adding New LLM Provider

```elixir
# Step-by-step with agent coordination

1. Deploy `/strategic_command` - Evaluate provider fit and architecture impact
   Output: Architecture decision document, integration strategy

2. Deploy `/llm_integration_specialist` - Implement provider behaviour
   Tasks:
   - Create lib/prismatic/llm/client/new_provider.ex
   - Implement Prismatic.LLM.Client.Behaviour callbacks
   - Add provider configuration schema
   - Implement health check logic

3. Deploy `/ai_coordination_expert` - Integrate with orchestration
   Tasks:
   - Update LLM.Orchestrator for provider routing
   - Configure failover logic
   - Add provider metrics collection
   - Update provider selection algorithm

4. Deploy `/backend_performance_engineer` - Optimize and benchmark
   Tasks:
   - Connection pool configuration
   - Request batching optimization
   - Latency benchmarking
   - Concurrent load testing

5. Deploy `/qa_testing_specialist` - Comprehensive testing
   Tasks:
   - Unit tests for provider implementation
   - Integration tests with orchestrator
   - Failover scenario testing
   - Performance regression tests
```

**Example Code**:
```elixir
defmodule Prismatic.LLM.Client.NewProvider do
  @behaviour Prismatic.LLM.Client.Behaviour

  @impl true
  def chat(prompt, context, opts) do
    # Implementation with agent guidance
  end

  @impl true
  def stream(prompt, context, opts) do
    # Streaming implementation
  end

  @impl true
  def health_check(opts) do
    # Provider health check
  end
end
```

---

### 2. Czech Registry Integration

#### Primary Agents

**`/czech_business_intelligence_specialist`** - Business Registry
- **Use Cases**:
  - ARES API client development and enhancement
  - Business registry data parsing and normalization
  - Company search optimization
  - Ownership structure analysis

**`/czech_property_intelligence_analyst`** - Property Registry
- **Use Cases**:
  - ČÚZK API integration
  - Land registry data extraction
  - Property ownership investigation
  - Cadastral map integration

**`/czech_legal_intelligence_specialist`** - Legal Systems
- **Use Cases**:
  - Justice.cz portal integration
  - Commercial register client development
  - ISIR insolvency data integration
  - Court case tracking implementation

#### Supporting Agents

**`/intel_osint_specialist`** - OSINT Integration
- **Use Cases**:
  - Integrating Czech registries with OSINT investigations
  - Cross-referencing registry data with public sources
  - Intelligence report generation

**`/database_core_specialist`** - Data Persistence
- **Use Cases**:
  - Ecto schema design for Czech registry data
  - Database migration strategies
  - Query optimization for large datasets

#### Deployment Pattern: Czech Registry Integration

```elixir
# Comprehensive Czech due diligence feature

1. Deploy `/strategic_command` - Architecture planning
   Output: Integration architecture, data flow design

2. Deploy `/czech_business_intelligence_specialist` - ARES integration
   Tasks:
   - Implement Prismatic.Registries.AresClient
   - Add search_by_name/1, search_by_ico/1 functions
   - Parse XML/JSON responses to structured data
   - Implement caching strategy

3. Deploy `/czech_property_intelligence_analyst` - ČÚZK integration
   Tasks:
   - Implement Prismatic.Registries.CuzkClient
   - Add authentication handling
   - Parse property ownership data
   - Implement rate limiting

4. Deploy `/czech_legal_intelligence_specialist` - Justice.cz integration
   Tasks:
   - Implement Prismatic.Registries.JusticeClient
   - Add commercial register search
   - Parse insolvency proceedings
   - Handle court case data

5. Deploy `/database_core_specialist` - Data persistence
   Tasks:
   - Create schemas for Czech registry data
   - Design migration scripts
   - Implement data validation
   - Add indexes for performance

6. Deploy `/intel_osint_specialist` - OSINT integration
   Tasks:
   - Create unified CzechRegistryClient facade
   - Implement comprehensive_search/1
   - Generate consolidated reports
   - Cross-reference with OSINT sources
```

**Example Implementation**:
```elixir
defmodule Prismatic.Registries.CzechRegistryClient do
  @moduledoc """
  Unified client for Czech registry due diligence.

  Agent Guidance:
  - /czech_business_intelligence_specialist: ARES integration
  - /czech_property_intelligence_analyst: ČÚZK integration
  - /czech_legal_intelligence_specialist: Justice.cz integration
  """

  alias Prismatic.Registries.{AresClient, CuzkClient, JusticeClient}

  def comprehensive_search(query) do
    tasks = [
      Task.async(fn -> AresClient.search_by_name(query) end),
      Task.async(fn -> CuzkClient.search_by_owner(query) end),
      Task.async(fn -> JusticeClient.search_court_cases(query) end)
    ]

    results = Task.await_many(tasks, 30_000)

    {:ok, consolidate_results(results)}
  end

  defp consolidate_results(results) do
    # Agent: /intel_osint_specialist - Report generation
    %{
      ares: Enum.at(results, 0),
      cuzk: Enum.at(results, 1),
      justice: Enum.at(results, 2),
      summary: generate_summary(results)
    }
  end
end
```

---

### 3. OSINT Operations

#### Primary Agents

**`/intel_osint_specialist`** - OSINT Coordination
- **Use Cases**:
  - OSINT investigation workflow design
  - 27K+ sources management
  - Intelligence report generation
  - Source credibility assessment

**`/osint_intelligence_operative`** - Tactical OSINT
- **Use Cases**:
  - Open-source intelligence gathering
  - Web scraping and data extraction
  - Social media intelligence (SOCMINT)
  - Dark web monitoring

**`/czech_legal_osint_specialist`** - Czech Legal OSINT
- **Use Cases**:
  - Czech legal system specialization
  - Court record analysis
  - Insolvency investigation
  - Enforcement proceeding tracking

#### Supporting Agents

**`/email_intelligence_specialist`** - Email Intelligence
- **Use Cases**:
  - Email address investigation
  - Email pattern analysis
  - Breach database integration

**`/link_analysis_specialist`** - Network Analysis
- **Use Cases**:
  - Relationship graph construction
  - Network visualization
  - Connection discovery
  - Influence mapping

#### Deployment Pattern: OSINT Feature Development

```elixir
# Comprehensive OSINT investigation system

1. Deploy `/strategic_command` - Investigation architecture
   Output: Agent-based investigation framework design

2. Deploy `/intel_osint_specialist` - Core investigation logic
   Tasks:
   - Design Investigation schema
   - Implement investigation orchestrator
   - Create agent coordination for parallel searches
   - Design report generation pipeline

3. Deploy `/osint_intelligence_operative` - Source integration
   Tasks:
   - Load 27K+ OSINT sources from .claude/knowledge/
   - Implement source prioritization
   - Create HTTP client with rate limiting
   - Handle source-specific parsing

4. Deploy `/czech_legal_osint_specialist` - Czech specialization
   Tasks:
   - Implement Czech legal clients (ISIR, Court Cases, Executors)
   - Create supervised agent processes
   - Design aggregation strategy
   - Implement data normalization

5. Deploy `/link_analysis_specialist` - Relationship mapping
   Tasks:
   - Extract entities from investigation results
   - Build relationship graph
   - Implement graph traversal algorithms
   - Create visualization data structures

6. Deploy `/ai_coordination_expert` - Multi-agent coordination
   Tasks:
   - Design agent communication protocol
   - Implement workflow engine for investigations
   - Create metrics collection
   - Add load balancing for agent tasks
```

**Example Investigation Flow**:
```elixir
defmodule Prismatic.OSINT.Investigation do
  @moduledoc """
  OSINT investigation orchestration.

  Agent Deployment:
  - /intel_osint_specialist: Core orchestration
  - /osint_intelligence_operative: Source integration
  - /czech_legal_osint_specialist: Czech legal sources
  - /link_analysis_specialist: Relationship mapping
  """

  use Ecto.Schema
  import Ecto.Changeset

  schema "osint_investigations" do
    field :investigation_id, :string
    field :target_name, :string
    field :target_location, :string
    field :investigation_type, :string
    field :status, :string, default: "pending"
    field :started_at, :utc_datetime_usec
    field :completed_at, :utc_datetime_usec
    field :metadata, :map

    has_many :commercial_register_results, Prismatic.OSINT.CzechLegal.CommercialRegisterResult
    has_many :isir_proceedings, Prismatic.OSINT.CzechLegal.ISIRProceeding
    has_many :court_cases, Prismatic.OSINT.CzechLegal.CourtCase

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Start comprehensive OSINT investigation.

  Agent: /intel_osint_specialist
  """
  def start(params) do
    # Create investigation record
    # Start supervised agent processes
    # Execute parallel source searches
    # Aggregate and analyze results
  end
end
```

---

### 4. Agent Coordination System

#### Primary Agents

**`/ai_coordination_expert`** - Multi-Agent Orchestration
- **Use Cases**:
  - Agent communication protocol design
  - Workflow engine implementation
  - Message routing and delivery
  - Agent lifecycle management

**`/tactical_command`** - Tactical Coordination
- **Use Cases**:
  - Multi-stage workflow design
  - Agent task distribution
  - Dependency management
  - Progress monitoring

**`/performance_optimization_conductor`** - Performance Tuning
- **Use Cases**:
  - Load balancing algorithms
  - Task queue optimization
  - Concurrency tuning
  - Resource allocation

#### Supporting Agents

**`/database_core_specialist`** - State Persistence
- **Use Cases**:
  - Agent registry schema design
  - Execution state tracking
  - Metrics storage and querying

**`/elixir_core_specialist`** - OTP Implementation
- **Use Cases**:
  - GenServer coordination processes
  - DynamicSupervisor for agents
  - Registry for agent discovery

#### Deployment Pattern: Agent Coordination Enhancement

```elixir
# Multi-agent workflow engine

1. Deploy `/strategic_command` - Coordination architecture
   Output: Protocol specification, workflow engine design

2. Deploy `/ai_coordination_expert` - Protocol implementation
   Tasks:
   - Design AgentCoordination.Protocol
   - Implement message types and routing
   - Create quality-of-service levels
   - Add priority-based message delivery

3. Deploy `/tactical_command` - Workflow engine
   Tasks:
   - Implement AgentCoordination.Workflow
   - Create workflow definition DSL
   - Add stage execution logic
   - Implement dependency resolution

4. Deploy `/elixir_core_specialist` - Orchestrator GenServer
   Tasks:
   - Create AgentCoordination.Orchestrator
   - Implement agent registration
   - Add task routing logic
   - Handle agent health monitoring

5. Deploy `/performance_optimization_conductor` - Load balancing
   Tasks:
   - Implement AgentCoordination.LoadBalancer
   - Create task distribution algorithms
   - Add resource monitoring
   - Optimize queue management
```

**Example Protocol**:
```elixir
defmodule Prismatic.AgentCoordination.Protocol do
  @moduledoc """
  Agent communication protocol.

  Agent Design:
  - /ai_coordination_expert: Protocol design and implementation
  - /tactical_command: Workflow coordination patterns
  """

  defmodule Message do
    @enforce_keys [:id, :type, :sender, :timestamp, :payload]
    defstruct [
      :id, :type, :sender, :receiver, :timestamp,
      :correlation_id, :reply_to, :ttl, :priority,
      :payload, :metadata
    ]

    @type t :: %__MODULE__{
      id: String.t(),
      type: message_type(),
      sender: agent_id(),
      receiver: agent_id() | nil,
      timestamp: DateTime.t(),
      priority: qos_level(),
      payload: map()
    }
  end

  @type message_type :: :task_request | :task_response |
                        :coordination_request | :status_query |
                        :health_check | :delegation

  @type qos_level :: :critical | :high | :normal | :low
  @type agent_id :: String.t()
end
```

---

### 5. Prompt Library Development

#### Primary Agents

**`/prompt_engineering_specialist`** - Prompt Design
- **Use Cases**:
  - Prompt template design
  - Version control strategy
  - Template parameterization
  - Prompt optimization

**`/database_core_specialist`** - TimescaleDB Integration
- **Use Cases**:
  - Prompt storage schema design
  - Version tracking implementation
  - Query optimization for prompt retrieval

#### Supporting Agents

**`/storage_architecture_expert`** - Storage Abstraction
- **Use Cases**:
  - Storage adapter pattern implementation
  - Filesystem vs database storage
  - Caching strategies

#### Deployment Pattern: Prompt Library Enhancement

```elixir
1. Deploy `/prompt_engineering_specialist` - Template design
   Tasks:
   - Design prompt template structure
   - Create parameterization system
   - Implement version control schema

2. Deploy `/database_core_specialist` - TimescaleDB integration
   Tasks:
   - Create prompts table with TimescaleDB
   - Implement version tracking
   - Add temporal queries

3. Deploy `/storage_architecture_expert` - Adapter implementation
   Tasks:
   - Create Prompts.Storage.Adapter behaviour
   - Implement PrismaticAdapter (TimescaleDB)
   - Implement Filesystem adapter
   - Add adapter switching logic
```

---

### 6. Storage Integration

#### Primary Agents

**`/storage_architecture_expert`** - Storage Architecture
- **Use Cases**:
  - Storage adapter design
  - Multi-backend coordination
  - Trait-based storage abstraction

**`/database_core_specialist`** - Database Operations
- **Use Cases**:
  - Ecto adapter implementation
  - Migration strategies
  - Query optimization

**`/performance_optimization_conductor`** - Performance Tuning
- **Use Cases**:
  - Connection pool optimization
  - Caching strategies
  - Telemetry integration

#### Deployment Pattern: Storage Integration

```elixir
1. Deploy `/storage_architecture_expert` - Architecture design
2. Deploy `/database_core_specialist` - Ecto integration
3. Deploy `/performance_optimization_conductor` - Optimization
```

---

## Coordination Workflows

### Multi-Agent Workflow: Comprehensive Due Diligence

**Scenario**: Investigate Czech company with OSINT integration

**Workflow**:
```elixir
# Workflow definition with agent assignments

%Workflow{
  id: "czech-due-diligence",
  stages: [
    # Stage 1: Parallel data gathering
    %Stage{
      name: :gather_czech_registries,
      parallel: true,
      agents: [
        # Agent: /czech_business_intelligence_specialist
        {:ares_search, AresClient, :search_by_name},

        # Agent: /czech_property_intelligence_analyst
        {:cuzk_search, CuzkClient, :search_by_owner},

        # Agent: /czech_legal_intelligence_specialist
        {:justice_search, JusticeClient, :search_court_cases}
      ]
    },

    # Stage 2: OSINT enrichment
    %Stage{
      name: :osint_enrichment,
      parallel: true,
      agents: [
        # Agent: /intel_osint_specialist
        {:osint_investigation, OSINT.Investigation, :run_investigation},

        # Agent: /email_intelligence_specialist
        {:email_analysis, EmailIntelligence, :analyze_company_emails}
      ],
      depends_on: [:gather_czech_registries]
    },

    # Stage 3: Analysis and risk assessment
    %Stage{
      name: :analysis,
      parallel: false,
      agents: [
        # Agent: /link_analysis_specialist
        {:relationship_graph, LinkAnalysis, :build_graph},

        # Agent: /risk_analysis_specialist
        {:risk_assessment, RiskAnalysis, :assess_company_risk}
      ],
      depends_on: [:gather_czech_registries, :osint_enrichment]
    },

    # Stage 4: Report generation
    %Stage{
      name: :report_generation,
      parallel: false,
      agents: [
        # Agent: /intel_osint_specialist
        {:generate_report, ReportGenerator, :create_comprehensive_report}
      ],
      depends_on: [:analysis]
    }
  ]
}
```

**Execution**:
```elixir
{:ok, execution_id} = Prismatic.AgentCoordination.Orchestrator.execute_workflow(
  "czech-due-diligence",
  %{target: "ACME s.r.o.", investigation_id: investigation.id}
)

# Monitor progress
Orchestrator.subscribe_to_execution(execution_id)

receive do
  {:stage_completed, :gather_czech_registries, results} ->
    Logger.info("Czech registry data gathered: #{inspect(results)}")

  {:stage_completed, :osint_enrichment, results} ->
    Logger.info("OSINT enrichment complete: #{inspect(results)}")

  {:workflow_completed, ^execution_id, final_report} ->
    Logger.info("Due diligence complete: #{inspect(final_report)}")
end
```

---

## Agent Registry References

### Platform-Wide Agent Registry

**Location**: [../../.claude/AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md)

**Categories**:
- Supreme Command (2 agents)
- Strategic/Tactical Command (2 agents)
- Domain Specialists (20+ agents)
- Elite Commandos (6 agents)
- Tactical Squads (4 agents)
- Czech Intelligence (4 agents)

### Agent Specifications

**Location**: [../../.claude/agents/registry.md](../../.claude/agents/registry.md)

**Detailed Specifications**:
- Agent capabilities and expertise
- When to deploy each agent
- Example usage scenarios
- Integration patterns

### Coordinator Agents

**Location**: [../../.claude/coordinators/](../../.claude/coordinators/)

**Available Coordinators**:
- Supreme Coordinator
- Strategic Command
- Tactical Command
- Czech Intelligence Fusion Center
- OSINT Operations Center

---

## Best Practices

### 1. Always Start with Supreme Coordinators

For major features or architectural decisions, always deploy supreme coordinators first:

```
/prismatic_supreme_commander → /strategic_command → Domain Specialists
```

### 2. Use Domain Specialists for Specific Tasks

Deploy domain specialists for focused implementation work within their expertise area.

### 3. Multi-Agent Collaboration

Complex features benefit from multiple agents working in coordination:

```elixir
# Example: Adding Czech legal investigation
1. /strategic_command - Architecture
2. /czech_legal_intelligence_specialist - Legal client implementation
3. /intel_osint_specialist - OSINT integration
4. /database_core_specialist - Data persistence
5. /qa_testing_specialist - Testing and validation
```

### 4. Document Agent Usage

Always document which agents were involved in feature development:

```elixir
defmodule Prismatic.NewFeature do
  @moduledoc """
  New feature implementation.

  Agent Development:
  - /strategic_command: Architecture design
  - /domain_specialist: Core implementation
  - /performance_optimization_conductor: Optimization
  - /qa_testing_specialist: Testing strategy
  """
end
```

### 5. Continuous Agent Coordination

Use agents not just for initial development, but for:
- Code reviews (`/qa_review_specialist`)
- Performance optimization (`/performance_optimization_conductor`)
- Security audits (`/security_specialist`)
- Documentation updates (`/documentation_specialist`)

---

## Agent Deployment Checklist

Before deploying agents for a feature, ensure:

- [ ] Supreme coordinator consultation for architecture
- [ ] Domain specialists identified for implementation
- [ ] Supporting agents selected for cross-cutting concerns
- [ ] Coordination workflow defined
- [ ] Agent responsibilities documented
- [ ] Success criteria defined
- [ ] Testing strategy planned with QA agents

---

## Related Documentation

- [Prismatic Core README](./README.md) - Application overview
- [Prismatic CLAUDE.md](./CLAUDE.md) - Technical deep-dive
- [Platform Agent Registry](../../.claude/AGENT_REGISTRY.md) - Complete agent catalog
- [Agent Specifications](../../.claude/agents/registry.md) - Detailed agent specs
- [Coordinators](../../.claude/coordinators/) - Coordination agents

---

**Last Updated**: 2025-10-01
**Version**: 1.0.0
**Maintained By**: Prismatic Platform Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
