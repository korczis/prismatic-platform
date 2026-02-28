# PrismaticTrinityNexus - Real-time AI-First Investigation Platform

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Version](https://img.shields.io/badge/version-1.0.0-blue.svg)]()
[![Status](https://img.shields.io/badge/status-production--ready-green.svg)]()

Real-time AI-first investigation platform that orchestrates multi-agent intelligence gathering, LLM-powered analysis, and live dashboard visualization. Converges OSINT automation, AI correlation, and multi-agent coordination into a unified investigative workflow.

## Navigation

- **[<- Apps Overview](../README.md)** - All applications
- **[<- Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

## Overview

`prismatic_trinity_nexus` implements the "Trinity" pattern -- three interconnected systems working in concert:

1. **OSINT Engine** - Multi-source intelligence gathering with per-source rate limiting (token bucket), circuit breakers, and batched result aggregation across domain, social, and financial sources
2. **AI Pipeline** - LLM-powered analysis using Claude 3, GPT-4, and Ollama with libgraph-based correlation engine, cost tracking with daily budget enforcement, and ETS-backed result caching
3. **Agent Orchestrator** - Multi-agent coordination across 14 specialized domains (370+ agents) with intelligent task routing, health monitoring, and cross-domain communication bridges

A fourth component -- the **Investigation Dashboard** -- provides Phoenix LiveView real-time visualization with WebSocket-driven status updates.

## Key Features

- **End-to-End Investigations** - 5 types (quick, standard, comprehensive, deep, targeted) with configurable agent limits and timeouts
- **Multi-Model AI Analysis** - Claude 3, GPT-4, and Ollama with automatic cost tracking and daily budget enforcement
- **Knowledge Graph Correlation** - libgraph-based cross-domain evidence correlation with confidence scoring
- **Real-time Dashboard** - Phoenix LiveView with WebSocket subscriptions for live investigation monitoring
- **Production-Grade Reliability** - Token bucket rate limiting, circuit breakers, connection pooling, batched operations
- **14 Agent Domains** - Intelligence, Security, Financial, Legal, Technical, Social, Cyber, Compliance, Reputation, Infrastructure, Expertise, Command, Analysis, Communication
- **Comprehensive Telemetry** - Events for investigations, OSINT queries, AI analyses, agent health, budget tracking

## Architecture

### High-Level Design

```
+---------------------+    +---------------------+    +---------------------+
|   OSINT Engine      |    |   AI Pipeline       |    | Agent Orchestrator  |
| - Multi-source      |<-->| - LLM Analysis      |<-->| - 14 Domains        |
| - Rate Limited      |    | - Correlation       |    | - 370+ Agents       |
| - Result Agg.       |    | - Cost Tracking     |    | - Task Distribution |
+---------------------+    +---------------------+    +---------------------+
           |                           |                           |
           +---------------------------+---------------------------+
                                       |
                         +---------------------+
                         | Investigation       |
                         | Dashboard (LiveView)|
                         +---------------------+
```

### Supervision Tree

```
PrismaticTrinityNexus.Supervisor
+-- Telemetry
+-- OSINTEngine.Supervisor
|   +-- DynamicSupervisor (investigations)
|   +-- RateLimiter
|   +-- ResultAggregator
+-- AIPipeline.Supervisor
|   +-- DynamicSupervisor (analysis tasks)
|   +-- CorrelationEngine
|   +-- CostTracker
|   +-- ResultCache
+-- AgentOrchestrator.Supervisor
|   +-- AgentOrchestrator
|   +-- HealthMonitor
|   +-- TaskDistributor
|   +-- DomainBridge
|   +-- MetricsCollector
+-- PrismaticTrinityNexusWeb.Endpoint (Phoenix)
```

### Investigation Types

| Type | Duration | Agent Limit | Use Case |
|------|----------|-------------|----------|
| `:quick` | 2-5 min | 10 | Initial assessment |
| `:standard` | 10-20 min | 25 | Regular investigation |
| `:comprehensive` | 30-60 min | 50 | Deep investigation |
| `:deep` | 1-4 hours | 75 | Forensic analysis |
| `:targeted` | Variable | Custom | Specific objectives |

### Performance

| Operation | Latency | Throughput |
|-----------|---------|------------|
| Start Investigation | 15ms | 66 ops/sec |
| OSINT Source Query | 250ms | 4 ops/sec |
| AI Analysis (Claude) | 1.2s | 0.83 ops/sec |
| Agent Task Execution | 85ms | 11.7 ops/sec |
| Status Check | 2ms | 500 ops/sec |

## Quick Start

```bash
mix deps.get && mix compile
mix test apps/prismatic_trinity_nexus/test
mix compile --warnings-as-errors --force
```

```elixir
# Start comprehensive investigation
spec = %{
  target: "suspicious-domain.com",
  type: :comprehensive,
  priority: :high,
  domains: [:osint, :security, :financial, :legal],
  timeout_ms: 600_000,
  max_agents: 50
}
{:ok, investigation_id} = PrismaticTrinityNexus.Investigation.start(spec)

# Monitor progress
{:ok, status} = PrismaticTrinityNexus.Investigation.get_status(investigation_id)
# => %{status: :executing, progress: 0.73, agents_active: 25, findings_count: 18}

# AI analysis of collected data
{:ok, analysis} = PrismaticTrinityNexus.AIPipeline.analyze(osint_result, "risk profile?")

# Correlate multiple results
{:ok, correlation} = PrismaticTrinityNexus.AIPipeline.correlate(
  [result_1, result_2, result_3], "comprehensive domain analysis"
)

# Health check
PrismaticTrinityNexus.health_check()
```

## Cross-References

### Related Apps

| App | Relationship |
|-----|-------------|
| [prismatic_osint_core](../prismatic_osint_core/README.md) | OSINT framework foundation for the OSINT Engine |
| [prismatic_osint_sources](../prismatic_osint_sources/README.md) | 120+ OSINT source adapters consumed by investigations |
| [prismatic_agents](../prismatic_agents/README.md) | Agent runtime (370+ agents) coordinated by Orchestrator |
| [prismatic_storage_core](../prismatic_storage_core/README.md) | Storage trait system for investigation persistence |
| [prismatic_web](../prismatic_web/README.md) | Main web interface - Trinity dashboard integrates here |
| [prismatic_api](../prismatic_api/README.md) | REST API gateway exposing investigation endpoints |
| [prismatic_dd](../prismatic_dd/README.md) | Due diligence investigations using Trinity capabilities |

### Glossary

| Term | Definition |
|------|-----------|
| [OSINT](../../sites/promo/content/glossary/osint.md) | Open Source Intelligence - core data gathering methodology |
| [Trinity Gate](../../sites/promo/content/glossary/trinity-gate.md) | Three-layer validation gate - namesake architectural pattern |
| [LiveView](../../sites/promo/content/glossary/liveview.md) | Phoenix LiveView - real-time dashboard technology |
| [GenServer](../../sites/promo/content/glossary/genserver.md) | OTP generic server - foundation for all subsystems |
| [ETS](../../sites/promo/content/glossary/ets.md) | Erlang Term Storage - backing AI result cache |
| [Backpressure](../../sites/promo/content/glossary/backpressure.md) | Flow control via rate limiting across OSINT sources |
| [Circuit Breaker](../../sites/promo/content/glossary/circuit-breaker.md) | Fault tolerance for external service calls |
| [Audit Trail](../../sites/promo/content/glossary/audit-trail.md) | Complete investigation operation logging |

### Academy Courses

| Course | Relevance |
|--------|----------|
| [LiveView Dashboards](../../sites/promo/content/academy/liveview-dashboards.md) | Building real-time investigation dashboards |
| [DD Investigation](../../sites/promo/content/academy/dd-investigation.md) | Due diligence workflows automated by this platform |
| [Agent Orchestration](../../sites/promo/content/academy/agent-orchestration.md) | Multi-agent coordination patterns |
| [OTP Fundamentals](../../sites/promo/content/academy/otp-fundamentals.md) | Supervision trees underlying all subsystems |

### Lab Experiments

| Lab | Description |
|-----|-------------|
| [OSINT Pipeline](../../sites/promo/content/lab/osint-pipeline.md) | OSINT pipeline experimentation and benchmarking |
| [Multi-Agent Coordination](../../sites/promo/content/lab/multi-agent-coordination.md) | Agent team composition and task distribution |
| [Architecture Validation](../../sites/promo/content/lab/architecture-validation.md) | Trinity architecture design and fault tolerance |

### AIAD Resources

| Resource | Type | Description |
|----------|------|-------------|
| [Trinity Bridge Commander](../../.aiad/agents/trinity-bridge-commander.agent.md) | Agent | Strategic commander for Trinity operations |
| [Trinity Bridge Coordinator](../../.aiad/agents/trinity-bridge-coordinator.agent.md) | Agent | Cross-system coordination |
| [Investigate Command](../../.aiad/commands/investigate.cmd.md) | Command | Investigation launcher |
| [NM/ND Doctrine](../../.aiad/doctrine/no-mercy-no-doubts.doctrine.md) | Doctrine | Quality enforcement |

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
