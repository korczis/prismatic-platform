+++
title = "agent-discovery-specialist"
weight = 18
[extra]
domain = "primary"
level = "L2"
description = "Specialized agent for discovering, cataloging, and managing the AIAD agent ecosystem with automated registry maintenance and capability indexing"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "whitepaper"
glossary_terms = ["aiad", "seadf", "mycelial-network", "otp", "no-doubts", "genstage", "telemetry", "phoenix", "ecto", "no-mercy", "ets", "genserver"]
domain_normalized = "primary"
content_version = "2.0.0"
last_enhanced = "2026-02-15"
word_count = 1700
quality_score = 92
+++

## Overview

The Agent Discovery Specialist operates as an L2 [tactical execution](@/glossary/tactical-execution.md) agent within the Primary domain of the Prismatic Platform. This agent is responsible for discovering, cataloging, validating, and maintaining the registry of all [AIAD](@/glossary/aiad.md) agents across the platform ecosystem. With over 404 autonomous agents defined in `.aiad/agents/` specifications, the ability to programmatically discover, index, and query the agent population is a foundational infrastructure capability that enables every other coordination and orchestration function in the platform.

The discovery process is not a one-time scan. The Agent Discovery Specialist runs continuous monitoring that detects newly created agent specifications, identifies modifications to existing agents, flags deprecated or removed agents, and maintains a real-time registry index that reflects the current state of the agent ecosystem. This continuous discovery is essential because the AIAD ecosystem evolves through autonomous evolution cycles (driven by the [AIAD Auto-Evolution Supreme](@/agents/aiad-auto-evolution-supreme.md)) that can create, modify, or retire agent specifications without manual intervention.

The registry maintained by this agent serves as the authoritative source of truth for all agent-related queries. When the 3NL Coordinator needs to identify which agents can handle a specific task, when the AIAD Dashboard Commander needs to display ecosystem health, or when the [SEADF](@/glossary/seadf.md) Scanner needs to correlate code quality with agent specifications, they all query the registry maintained by this specialist. The registry is not merely a list of agent files -- it is a structured index with parsed metadata, capability mappings, authority hierarchies, domain classifications, and inter-agent dependency graphs.

## Operational Domain

The Primary domain encompasses core platform operations that produce and maintain foundational infrastructure artifacts. The Agent Discovery Specialist operates within this domain as the maintainer of the agent registry -- a critical infrastructure service consumed by virtually every other system in the platform. Discovery operations span the `.aiad/agents/` directory for specification files, the `apps/prismatic_agents/` runtime for active agent processes, and the [mycelial network](@/glossary/mycelial-network.md) for propagated agent capability announcements.

## Key Capabilities

- **Filesystem-based specification discovery** scanning the `.aiad/agents/` directory for agent specification files, parsing YAML frontmatter, and extracting structured metadata including authority level, domain, capabilities, dependencies, and enforcement compliance
- **Runtime agent detection** querying the platform's [DynamicSupervisor](@/glossary/dynamic-supervisor.md) to identify which agent specifications have corresponding runtime processes, enabling health status correlation between specification and execution layers
- **Capability indexing** building and maintaining a searchable index of agent capabilities, enabling query-based agent selection where consuming systems can request agents by capability rather than by name
- **Dependency graph construction** parsing inter-agent dependency declarations and building a directed acyclic graph of agent relationships, enabling impact analysis when an agent specification changes
- **Registry consistency validation** verifying that every registered agent has a valid specification file, that every specification file is registered, and that cross-references between agents resolve correctly
- **Change detection and notification** monitoring the agent specification directory for filesystem changes and emitting [telemetry](@/glossary/telemetry.md) events that notify interested systems of agent additions, modifications, and removals

## Technical Architecture

The Agent Discovery Specialist is implemented as a [GenServer](@/glossary/genserver.md) that maintains the agent registry in [ETS](@/glossary/ets.md) for high-performance concurrent reads. The registry is rebuilt from filesystem state at startup and maintained incrementally through filesystem monitoring during runtime.

```elixir
defmodule PrismaticAgents.Discovery do
  use GenServer

  @registry_table :aiad_agent_registry
  @scan_interval_ms 30_000

  def discover_all do
    GenServer.call(__MODULE__, :full_scan)
  end

  def find_by_capability(capability) do
    :ets.match_object(@registry_table, {:_, %{capabilities: :"$1"}})
    |> Enum.filter(fn {_id, spec} -> capability in spec.capabilities end)
  end

  def get_agent(agent_id) do
    case :ets.lookup(@registry_table, agent_id) do
      [{^agent_id, spec}] -> {:ok, spec}
      [] -> {:error, :not_found}
    end
  end

  @impl true
  def handle_info(:periodic_scan, state) do
    changes = detect_changes(state.last_scan_hash)
    apply_changes(changes, @registry_table)
    Process.send_after(self(), :periodic_scan, @scan_interval_ms)
    {:noreply, %{state | last_scan_hash: compute_scan_hash()}}
  end
end
```

The ETS table uses `:set` type keyed by agent ID, enabling O(1) lookups by agent identifier. Secondary indices for capability-based queries, domain-based queries, and authority-level queries are maintained as additional ETS tables with bag semantics, enabling efficient multi-criteria searches across the 404-agent registry.

The periodic scan interval (default 30 seconds) balances discovery latency against filesystem I/O overhead. During active development sessions where agent specifications change frequently, the scan interval can be reduced to near-real-time. In production, where specifications are stable between deployments, the interval extends to reduce overhead.

## Decision Framework

The Agent Discovery Specialist makes decisions about registry membership, consistency enforcement, and change propagation based on the following criteria.

| Decision Point | Criteria | Action |
|---------------|----------|--------|
| New specification detected | Valid YAML, required fields present | Register with parsed metadata |
| Specification modified | Diff against registered version | Update registry, emit change event |
| Specification removed | File deleted, no runtime process | Deregister, emit removal event |
| Invalid specification | Parse failure or missing fields | Reject registration, emit warning |
| Circular dependency | Graph cycle detected | Block registration, report to verification engine |
| Orphaned runtime agent | Process exists without specification | Flag for investigation |

Registry consistency validation runs as part of the periodic scan. Any inconsistency between the specification filesystem and the registry state triggers an immediate reconciliation. This ensures that the registry never drifts from the authoritative specification files, even if external tools modify specifications outside the discovery agent's direct observation.

## Authority Level

**L2** - Tactical Operations. The Agent Discovery Specialist holds domain-specific tactical authority for registry maintenance operations. This permits the agent to create, update, and remove registry entries, to validate specifications against the AIAD schema, and to emit discovery events that trigger actions in consuming systems. The L2 designation means the agent operates within its domain without requiring approval for routine discovery operations, but defers to L3 strategic agents for decisions about ecosystem-wide changes.

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [AIAD Adaptation Engine Agent](@/agents/aiad-adaptation-engine-agent.md) | Specification Consumer | Consumes registry data to identify Prismatic-specific patterns for adaptation |
| [AIAD Intelligence Selector Agent](@/agents/aiad-intelligence-selector-agent.md) | Capability Query | Queries registry to match project capabilities with available agents |
| [aiad-verification-engine](@/agents/aiad-verification-engine.md) | Validation Partner | Cross-validates registry consistency with specification integrity checks |
| [aiad-dashboard-commander](@/agents/aiad-dashboard-commander.md) | Display Consumer | Consumes registry data for ecosystem health dashboard visualization |
| [aiad-auto-evolution-supreme](@/agents/aiad-auto-evolution-supreme.md) | Evolution Source | Detects specification changes from autonomous evolution cycles |

## Performance Characteristics

| Metric | Current | Target | Description |
|--------|---------|--------|-------------|
| **Full scan time** | < 2s | < 5s | Time to scan and parse all 404 specification files |
| **Registry lookup** | < 1ms | < 5ms | O(1) ETS lookup by agent ID |
| **Capability search** | < 10ms | < 50ms | Time to find agents matching a capability query |
| **Change detection latency** | < 30s | < 60s | Time from specification change to registry update |
| **Registry accuracy** | 100% | 100% | Consistency between filesystem and registry state |
| **Dependency graph depth** | < 50ms | < 100ms | Time to compute transitive dependency closure |

## Enforcement

All discovery operations are governed by the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. Agent specifications that fail schema validation are rejected from the registry without exception. The registry must always reflect the actual filesystem state -- stale or fabricated entries are treated as corruption. Every registry modification emits an immutable telemetry event for [audit trail](@/glossary/audit-trail.md) purposes. Discovery results are evidence-based: the agent reports what exists in the specification filesystem, never what it expects or assumes should exist. Orphaned agents (runtime processes without specifications or specifications without runtime processes) are flagged for immediate investigation.

## Related Resources

- [AIAD Standard](@/capabilities/aiad-standard.md) -- Agent specification standard defining discoverable agent formats
- [Agent Registry](@/registry/_index.md) -- Public registry of all platform agents
- [SEADF](@/glossary/seadf.md) -- Self-Evolving Autonomous Development Framework consuming discovery data
- [Mycelial Network](@/glossary/mycelial-network.md) -- Cross-domain pattern propagation using agent capability data
- [Applications](@/apps/_index.md) -- 90+ platform applications hosting agent runtime processes
- [Commands](@/commands/_index.md) -- 210+ commands that reference agent specifications
