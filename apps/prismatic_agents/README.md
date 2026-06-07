# Aplikace Prismatic Agents — Podnikový agentní runtime (Prismatic Agents - Enterprise Agent Runtime)

## 🇨🇿 Manažerské shrnutí

`prismatic_agents` je páteří autonomních operací platformy — runtime na bázi OTP, který spravuje, vykonává a koordinuje rozsáhlé hierarchické portfolio specializovaných AI agentů. Aplikace propojuje principy systémů více agentů (MAS) s hierarchickou kontrolou a odolností proti chybám: nadřízené, strategické, taktické, doménové a specializované agenty supervizuje stromová struktura `DynamicSupervisor` + `Registry`, takže každý proces je izolovaný, samoléčící a dynamicky objevitelný v souladu s filozofií „Let It Crash".

Klíčové schopnosti zahrnují dynamickou registraci agentů (393+ specialistů), inteligentní směrování úloh dle deklarovaných capabilities a aktuální zátěže, kontinuální monitoring zdraví (heartbeat každých 60 s, agregace stavu celé platformy) a komplexní telemetrii s integrací na Prometheus a DataDog. Agenti obsluhují celý životní cyklus úlohy — od přijetí přes provedení až po reportování metrik (úspěšnost, doba trvání, chybovost) — a navzájem komunikují přes blackboard nebo PostgreSQL informační vrstvu.

V doméně AIAD (AI-Assisted Development) je tato aplikace přímým runtime základem pro `.agent.md` specifikace a vynucuje doktrínu „NO MERCY, NO DOUBTS" napříč všemi ekosystémovými agenty (např. `archer-supreme` pro nemožné mise, `tactical-command` pro multi-squad koordinaci). Generace 18 přináší plnou autonomii s matematickými důkazy bezpečnosti a 100% pokrytí myceliální sítě (393/393 agentů).

## Original English content

# Prismatic Agents - Enterprise Agent Runtime

[![Status](https://img.shields.io/badge/status-production-green.svg)](https://github.com/korczis/prismatic-platform)
[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)](https://github.com/korczis/prismatic-platform)
[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

## Abstract

`prismatic_agents` provides an enterprise-grade, OTP-based runtime and coordination system for managing, executing, and orchestrating a diverse ecosystem of specialized AI agents within the Prismatic Platform. It implements principles of Multi-Agent Systems (MAS) and Hierarchical Control to enable scalable, reliable, and fault-tolerant execution of complex intelligence and operational workflows. With capabilities spanning dynamic registration, intelligent task routing, real-time health monitoring, and inter-agent communication, it forms the backbone of the platform's autonomous operational capabilities.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

The increasing complexity of autonomous systems and the need for adaptive, intelligent automation necessitate robust frameworks for managing and coordinating multiple, specialized software agents. `prismatic_agents` addresses this by drawing on established theoretical constructs:

- **Multi-Agent Systems (MAS):** This module embodies MAS principles by providing an infrastructure for agents to coexist, communicate, and collaboratively achieve system-level goals. It facilitates decentralized decision-making while maintaining centralized oversight through coordination mechanisms.
- **Hierarchical Control Systems:** The agent hierarchy (Supreme, Strategic, Tactical, Domain, Specialized) is a direct application of hierarchical control theory. This structure decomposes complex problems into manageable sub-problems, delegates authority, and provides clear lines of command and communication, enhancing scalability and robustness.
- **Fault-Tolerant Distributed Systems:** Built on Elixir/OTP, `prismatic_agents` leverages the Erlang Virtual Machine's capabilities for building highly concurrent and fault-tolerant distributed systems. GenServer, DynamicSupervisor, and Registry are utilized to ensure agents are self-healing, isolated, and efficiently discoverable, adhering to the "Let It Crash" philosophy.
- **Capability-Based Routing & Coordination:** Agents declare their capabilities, which are then used as the basis for intelligent task routing. This mechanism is a form of dynamic resource allocation, ensuring tasks are assigned to the most suitable and available agents, optimizing efficiency and system responsiveness.

---

## 2. Architecture & Design

### 2.1 System Composition

The `prismatic_agents` runtime is composed of several interlocking layers that manage the full lifecycle of an autonomous agent.

```mermaid
graph TD
    subgraph "Agent Runtime"
        A[DynamicSupervisor] --> B[Agent Process 1]
        A --> C[Agent Process 2]
        A --> D[Agent Process N]
    end
    subgraph "Coordination Layer"
        E[Registry] <--> F[TaskRouter]
        F <--> G[HealthMonitor]
    end
    subgraph "Information Layer"
        H[MCP Blackboard] <--> F
        I[PostgreSQL] <--> F
    end
```elixir

### 2.2 Functional Blocks

- **Agent Registry (393+ Specialized Agents)**: Dynamic agent registration and discovery organizzation from Supreme to Specialized levels.
- **Hierarchical Coordination**: Orchestrates work across Command levels and Tactical Squads.
- **OTP-Based Runtime**: Supervised GenServer processes with automatic restart strategies and isolated failure domains.
- **Health Monitoring**: System-wide health aggregation with heartbeat detection (60s intervals) and automatic alerting.
- **Telemetry & Metrics**: Comprehensive event tracking for performance analysis and bottleneck detection, integrating with Prometheus and DataDog.

### 2.3 Agent Hierarchy & Squads

```text
SUPREME COMMANDER (Platform Authority)
├── STRATEGIC COMMAND (Intelligence & Planning)
│   ├── Intelligence Analysts
│   ├── Platform Architects
│   └── Requirements Engineers
│
└── TACTICAL COMMAND (Operations Coordination)
    ├── ELITE COMMANDOS
    │   ├── ARCHER SUPREME (Impossible Missions)
    │   └── Hit-and-Run Specialist (Lightning Strikes)
    │
    ├── ALPHA SQUAD (Critical Operations)
    │   ├── Storage Core Architect
    │   └── Performance Engineer
    │
    └── BRAVO SQUAD (Rapid Response)
        ├── Search-and-Destroy Commando
        └── Performance Optimizer
```

---

## 3. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

---

## 4. Implementation & Usage

### 4.1 Key Modules

- `PrismaticAgents.Agent`: Defines the `@behaviour` for all agents.
- `PrismaticAgents.Registry`: ETS-backed process registry.
- `PrismaticAgents.DynamicSupervisor`: Manages agent process lifecycles.
- `PrismaticAgents.Coordination.TaskRouter`: Intelligent task routing logic.
- `PrismaticAgents.Health.Monitor`: Periodic health and liveness checks.

### 4.2 Basic Usage

```elixir
# Start an agent
{:ok, pid} = PrismaticAgents.start_agent(%{
  id: "osint_specialist",
  type: "intelligence",
  capabilities: ["osint", "data_analysis", "web_scraping"],
  config: %{max_concurrent_tasks: 5}
})

# Execute a task
task = %{type: "analyze", data: %{target: "example.com"}}
{:ok, result} = PrismaticAgents.execute_task("osint_specialist", task)

# Route task to best available agent
task = %{
  type: "osint_analysis",
  requirements: ["osint", "data_analysis"],
  priority: :high
}
{:ok, result} = PrismaticAgents.route_task(task)
```text

---

## 5. AIAD Integration & Doctrine

This application is the **runtime foundation** for the AIAD (AI-Assisted Development) ecosystem. It natively supports agent specifications defined in `.agent.md` files and enforces the platform's execution doctrine.

### 5.1 Key Agents

| Agent | Purpose | Tools |
|-------|---------|-------|
| **[archer-supreme](../../.aiad/agents/archer-supreme.agent.md)** | Impossible missions | All tools |
| **[tactical-command](../../.aiad/agents/tactical-command.agent.md)** | Multi-squad coordination | Task, Bash, Read, Write |

### 5.2 Doctrine Compliance

- **NO MERCY, NO DOUBTS**: Universal execution doctrine.
- **Generation 18**: Full Autonomy with Mathematical Safety Proofs.
- **Mycelial Network**: 100% agent coverage (393/393).

---

## 6. Testing

```bash
cd apps/prismatic_agents
mix test
mix test --cover
```

---

## 7. References

- [Multi-Agent Systems - Wikipedia](https://en.wikipedia.org/wiki/Multi-agent_system)
- [Fault-Tolerant System - Wikipedia](https://en.wikipedia.org/wiki/Fault-tolerant_system)
- [Erlang/OTP Documentation](https://www.erlang.org/doc/man/otp_design_principles.html)
- **[Back to Apps Overview](../README.md)**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
[GHL License](../../docs/ghl/README.md)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Benchmarks

See [bench/](bench/) for performance benchmarks and load tests.

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic`](../prismatic/README.md)
- [`prismatic_core`](../prismatic_core/README.md)
- [`prismatic_logic_prolog`](../prismatic_logic_prolog/README.md)
- [`prismatic_mcp`](../prismatic_mcp/README.md)

### Used By

Apps that depend on this one:

- [`prismatic`](../prismatic/README.md)
- [`prismatic_manipulation`](../prismatic_manipulation/README.md)
- [`prismatic_presales`](../prismatic_presales/README.md)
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

- `Config`
- `Mix.Tasks.Agents.Discover`
- `Mix.Tasks.Agents.DslList`
- `Mix.Tasks.Agents.Runtime`
- `Mix.Tasks.Agents.Validate`
- `Mix.Tasks.Agents.Version`
- `PrismaticAgents`
- `PrismaticAgents.Agent`
- `PrismaticAgents.AgentMesh`
- `PrismaticAgents.Application`
- `PrismaticAgents.Benchmarks.StrategicCommandBenchmark`
- `PrismaticAgents.Capability`
- `PrismaticAgents.Capability.Registry`
- `PrismaticAgents.Capability.Router`
- `PrismaticAgents.Capability.SelfRegistration`
- `PrismaticAgents.Capability.Supervisor`
- `PrismaticAgents.Coordination.AgentBehaviour`
- `PrismaticAgents.Coordination.ConsensusBuilder`
- `PrismaticAgents.Coordination.LoadBalancer`
- `PrismaticAgents.Coordination.Orchestrator`
- `PrismaticAgents.Coordination.QueryRefinementCoordinator`
- `PrismaticAgents.Coordination.TaskRouter`
- `PrismaticAgents.DSL`
- `PrismaticAgents.DSL.AgentDefinition`
- `PrismaticAgents.DSL.Registry`
- `PrismaticAgents.Ecosystem.DistributedRegistry`
- `PrismaticAgents.Ecosystem.DistributedSupervisor`
- `PrismaticAgents.Evolution.DistributedEvolution`
- `PrismaticAgents.Health.Monitor`
- `PrismaticAgents.Integration`
- `PrismaticAgents.Integration.EventBus`
- `PrismaticAgents.Integration.Gateway`
- `PrismaticAgents.Integration.Supervisor`
- `PrismaticAgents.Integration.UnifiedTelemetry`
- `PrismaticAgents.Investigation`
- `PrismaticAgents.Investigation.Orchestrator`
- `PrismaticAgents.Investigation.Planner`
- `PrismaticAgents.MCPBridge`
- `PrismaticAgents.McpCoordinator`
- `PrismaticAgents.MissionOrchestrator`
- `PrismaticAgents.Mycelium`
- `PrismaticAgents.Orchestrator`
- `PrismaticAgents.Organism`
- `PrismaticAgents.Pool`
- `PrismaticAgents.Pool.AgentPool`
- `PrismaticAgents.Pool.PoolMetrics`
- `PrismaticAgents.Pool.PoolSupervisor`
- `PrismaticAgents.Prolog.ReasoningAgent`
- `PrismaticAgents.Protocol`
- `PrismaticAgents.Protocol.Handler`
- `PrismaticAgents.Protocol.Message`
- `PrismaticAgents.Registry`
- `PrismaticAgents.Retry`
- `PrismaticAgents.Runtime.Agent`
- `PrismaticAgents.Runtime.ExecutionEngine`
- `PrismaticAgents.Runtime.Factory`
- `PrismaticAgents.Runtime.LifecycleManager`
- `PrismaticAgents.Runtime.Loader`
- `PrismaticAgents.Schema.Frontmatter`
- `PrismaticAgents.Schema.Validator`
- `PrismaticAgents.StateMachine`
- `PrismaticAgents.SupremeCoordination.StrategicCommand`
- `PrismaticAgents.SupremeCoordination.TacticalCommand`
- `PrismaticAgents.SwarmIntelligence`
- `PrismaticAgents.SwarmRegistry`
- `PrismaticAgents.Telemetry`
- `PrismaticAgents.Telemetry.Handler`
- `PrismaticAgents.Telemetry.MetricsCollector`
- `PrismaticAgents.Tooling.AgentDiscovery`
- `PrismaticAgents.Versioning.SpecLineage`
- `PrismaticAgents.Versioning.SpecVersioner`
<!-- /RDME:MODULE-INDEX -->
