# Prismatic Agents - Enterprise Agent Runtime

[![Status](https://img.shields.io/badge/status-production-green.svg)]()
[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)]()
[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

> Enterprise-grade agent registry, runtime, and coordination system managing **393+ specialized AI agents** across hierarchical command structures.

## 📑 Navigation

- **[← Apps Overview](../README.md)** - All applications
- **[← Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AGENTS.md](./AGENTS.md)** - Agent deployment patterns
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

## Overview

**Prismatic Agents** is a production-ready OTP-based agent management system providing lifecycle management, intelligent task routing, health monitoring, and multi-agent coordination for complex intelligence and operational workflows.

Built on Elixir/OTP foundations with GenServer, DynamicSupervisor, Registry, and Broadway, it delivers enterprise-grade reliability, scalability, and fault tolerance for distributed agent systems.

## Key Features

### Agent Registry (393+ Specialized Agents)
- Dynamic agent registration and discovery
- Hierarchical organization (Supreme → Strategic → Tactical → Domain → Specialized)
- ETS-backed metadata storage for sub-millisecond lookups
- Capability-based agent search and filtering
- Real-time health status tracking

### Hierarchical Coordination
- **Supreme Command**: Platform-wide authority (ARCHER Supreme, Prismatic Supreme Commander)
- **Strategic Command**: Intelligence gathering and strategic planning
- **Tactical Command**: Multi-squad coordination and tactical operations
- **Elite Commandos**: Hit-and-Run Specialist, Search-and-Destroy Commando
- **Tactical Squads**: Alpha (Critical Ops), Bravo (Rapid Response), Charlie (Intelligence), Delta (Specialized)

### OTP-Based Runtime
- GenServer agent processes with supervised lifecycle
- DynamicSupervisor for fault-tolerant agent spawning
- Registry for process registration and discovery
- Automatic restart strategies and error recovery
- Heartbeat system for liveness detection

### Health Monitoring
- System-wide health aggregation
- Per-agent health checks (60-second intervals)
- Stale agent detection (90-second threshold)
- Performance metrics collection (30-second intervals)
- Automatic alerting for critical issues

### Telemetry & Metrics
- Comprehensive telemetry events for all operations
- Task execution metrics (count, duration, success/failure rates)
- Agent performance tracking
- System-wide performance aggregation
- Integration with Prometheus, StatsD, DataDog

## Quick Start

### Installation

Add `prismatic_agents` to your dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:prismatic_agents, "~> 0.1.0"}
  ]
end
```

### Basic Usage

```elixir
# Start an agent
{:ok, pid} = PrismaticAgents.start_agent(%{
  id: "osint_specialist",
  type: "intelligence",
  capabilities: ["osint", "data_analysis", "web_scraping"],
  config: %{max_concurrent_tasks: 5}
})

# Execute a task on a specific agent
task = %{type: "analyze", data: %{target: "example.com"}}
{:ok, result} = PrismaticAgents.execute_task("osint_specialist", task)

# Route task to best available agent
task = %{
  type: "osint_analysis",
  requirements: ["osint", "data_analysis"],
  priority: :high
}
{:ok, result} = PrismaticAgents.route_task(task)

# Check agent health
{:ok, health} = PrismaticAgents.health_check("osint_specialist")
# => %{status: :healthy, last_heartbeat: ~U[...], task_count: 42}

# Get system-wide health
{:ok, system_health} = PrismaticAgents.system_health()
# => %{total_agents: 105, healthy: 103, degraded: 2, unhealthy: 0}

# List all registered agents
{:ok, agents} = PrismaticAgents.list_agents()
```

### Loading Agent Specifications

```elixir
# Load all agents from .claude/agents/ directory
{:ok, count} = PrismaticAgents.load_agent_specs()
# => {:ok, 105}
```

## Agent Hierarchy

```
SUPREME COMMANDER (Platform Authority)
├── STRATEGIC COMMAND (Intelligence & Planning)
│   ├── Intelligence Analysts
│   ├── Platform Architects
│   ├── Requirements Engineers
│   └── Technology Scouts
│
└── TACTICAL COMMAND (Operations Coordination)
    ├── ELITE COMMANDOS
    │   ├── ARCHER SUPREME (Impossible Missions)
    │   ├── Hit-and-Run Specialist (Lightning Strikes)
    │   ├── Search-and-Destroy Commando (Systematic Elimination)
    │   └── OSINT Intelligence Operative (Intelligence Ops)
    │
    ├── ALPHA SQUAD (Critical Operations)
    │   ├── Storage Core Architect (Leader)
    │   ├── Database Core Specialist
    │   ├── Performance Engineer
    │   └── QA Specialist
    │
    ├── BRAVO SQUAD (Rapid Response)
    │   ├── Hit-and-Run Specialist (Leader)
    │   ├── Search-and-Destroy Commando
    │   └── Performance Optimizer
    │
    ├── CHARLIE SQUAD (Intelligence Operations)
    │   ├── Intelligence Operations Specialist (Leader)
    │   ├── OSINT Analyst
    │   └── Reconnaissance Specialist
    │
    └── DELTA SQUAD (Specialized Operations)
        ├── Specialized Operations Commander (Leader)
        ├── Siege Operations Specialist
        └── Infiltration Specialist
```

## Architecture

### OTP Supervision Tree

```elixir
PrismaticAgents.Application
├── PrismaticAgents.DynamicSupervisor (one_for_one)
│   └── [Agent Processes...] (restart: :transient)
│
├── PrismaticAgents.Registry (via Registry)
│
├── PrismaticAgents.Coordination.TaskRouter (GenServer)
│
└── PrismaticAgents.Health.Monitor (GenServer)
```

### Agent Lifecycle

```mermaid
stateDiagram-v2
    [*] --> Initialization: start_agent/1
    Initialization --> Idle: Registered
    Idle --> Busy: execute_task/2
    Busy --> Idle: Task Complete
    Idle --> Unhealthy: Health Check Failed
    Unhealthy --> Idle: Recovery
    Idle --> [*]: stop_agent/1
    Unhealthy --> [*]: Termination
```

### Task Routing Flow

```
Task Submitted
    ↓
Routing Strategy Selection
    ↓
    ├── Capability Match → Find agents with required capabilities
    ├── Load Balancing → Select least-loaded agent
    ├── Priority → High-priority tasks get preference
    └── Affinity → Route similar tasks to same agent
    ↓
Agent Selection
    ↓
Task Execution
    ↓
    ├── Success → Return result
    └── Failure → Retry logic (3 attempts)
```

## Agent Types

### Supreme Command
- **Supreme Commander**: Ultimate mission orchestration, impossible problem resolution
- **Strategic Command**: Strategic intelligence, platform analysis, solution architecture
- **Tactical Command**: Multi-squad coordination, tactical mission execution

### Elite Commandos
- **ARCHER SUPREME**: Impossible mission execution with unlimited tactical authority
- **Hit-and-Run Specialist**: Lightning-fast tactical strikes with immediate extraction
- **Search-and-Destroy Commando**: Systematic target identification and methodical destruction
- **OSINT Intelligence Operative**: Comprehensive OSINT operations and intelligence analysis

### Tactical Squads
- **Alpha Squad**: Mission-critical system operations (99.99% uptime, <15min RTO)
- **Bravo Squad**: High-speed tactical strikes (<2min response, <30min resolution)
- **Charlie Squad**: OSINT, reconnaissance, intelligence gathering (24/7 surveillance)
- **Delta Squad**: High-precision specialized missions (surgical accuracy)

### Domain Specialists (300+)
- Storage Domain: Storage Core Architect, Database Specialist, Migration Orchestrator
- Web Interface: Phoenix LiveView Specialist, UI Flowbite Specialist
- Analytics: Analytics Intelligence Commander, Performance Engineer
- Czech Intelligence: 15+ specialized agents for Czech market operations
- OSINT: 20+ specialized intelligence gathering agents
- Financial Analysis: 10+ financial intelligence agents
- Legal Intelligence: 10+ legal research and analysis agents

## AIAD Integration

This application is the **runtime foundation** for the AIAD (AI-Assisted Development) ecosystem.

### Agent Hierarchy Levels

| Level | Authority | Examples |
|-------|-----------|----------|
| **Supreme** | Platform-wide | supreme-commander, archer-supreme |
| **Strategic** | Multi-domain | tactical-command, strategic-command |
| **Domain** | Single domain | osint-commander, storage-architect |
| **Specialized** | Specific tasks | email-osint, risk-assessor |

### Key Agents

| Agent | Purpose | Tools |
|-------|---------|-------|
| **[archer-supreme](../../.aiad/agents/archer-supreme.agent.md)** | Impossible missions | All tools |
| **[tactical-command](../../.aiad/agents/tactical-command.agent.md)** | Multi-squad coordination | Task, Bash, Read, Write |
| **[osint-intelligence-operative](../../.aiad/agents/osint-intelligence-operative.agent.md)** | Intelligence gathering | WebFetch, Grep, Task |

### Related Commands

| Command | Purpose |
|---------|---------|
| `/agents` | Agent registry browser |
| `/orchestrate` | AI-powered task routing |
| `/archer-supreme` | Ultimate authority operations |

### Doctrine Compliance

- **NO MERCY, NO DOUBTS** - Universal execution doctrine
- **Generation 18** - Full Autonomy with Mathematical Safety Proofs
- **Mycelial Network** - 100% agent coverage (393/393)

## Documentation

- **[CLAUDE.md](./CLAUDE.md)** - Complete development guide with API reference
- **[AGENTS.md](./AGENTS.md)** - Comprehensive 393+ agent registry and specifications
- **[Root Documentation](../../CLAUDE.md)** - Platform-wide documentation
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - Complete agent hierarchy
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** - 189+ slash commands
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development framework

## Related Resources

### Agent Specifications
- [Agent Registry](../../.claude/AGENT_REGISTRY.md) - Complete hierarchical structure
- [Agent Specifications](../../.claude/agents/) - Individual agent markdown files
- [Coordinator Patterns](../../.claude/coordinators/) - Coordination frameworks

### Integration Points
- **[prismatic](../prismatic/)** - Main coordination layer consuming agent services
- **[prismatic_web](../prismatic_web/)** - Web interface for agent management UI
- **[prismatic_storage_core](../prismatic_storage_core/)** - Storage system integration

### Patterns & Workflows
- [Cross-Domain Integration](../../.claude/agents/workflows/cross-domain-integration-orchestrator.md)
- [Performance Optimization](../../.claude/agents/workflows/performance-optimization-conductor.md)
- [Coordination Patterns](../../.claude/patterns/) - Reusable coordination patterns

## Contributing

See the main [CLAUDE.md](./CLAUDE.md) for development setup, creating custom agents, and contribution guidelines.

## License

[License information to be added]

---

**Part of the [Prismatic Platform](../../README.md)** - Enterprise-grade unified storage abstraction and intelligence operations platform.
