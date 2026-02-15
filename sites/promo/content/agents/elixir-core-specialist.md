+++
title = "elixir-core-specialist"
weight = 146
[extra]
domain = "ecosystem-engineer"
level = "L3"
description = "Deep Elixir and OTP expertise - implements biological architecture as code"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["mycelial-network", "seadf", "aiad", "supervision-tree", "dynamic-supervisor", "process-isolation", "message-passing", "otp", "no-doubts", "telemetry"]
domain_normalized = "ecosystem"
content_version = "2.0.0"
last_enhanced = "2026-02-15"
word_count = 2100
quality_score = 85
+++

## Overview

The [Elixir](@/glossary/elixir.md) Core Specialist operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the Ecosystem Engineer domain of the Prismatic Platform. This agent provides deep Elixir and [OTP](@/glossary/otp.md) expertise, implementing biological architecture as code through the platform's [mycelial network](@/glossary/mycelial-network.md) patterns, [supervision tree](@/glossary/supervision-tree.md) ecosystems, and process-based organism models. Where the Elixir Architect enforces patterns from above, the Core Specialist works at the implementation level, translating biological metaphors into production Elixir code that is both conceptually coherent and operationally robust.

The biological architecture approach treats each OTP process as a living organism within a larger ecosystem. Supervision trees become ecological niches with resource constraints and survival pressures. [Message passing](@/glossary/message-passing.md) becomes the nervous system of the platform. The Elixir Core Specialist ensures that these biological patterns are not merely metaphorical but are implemented with the rigor that OTP demands -- proper [process isolation](@/glossary/process-isolation.md), crash recovery semantics, and resource budgeting that mirrors biological homeostasis.

This agent bridges the gap between the platform's biological design philosophy and the concrete requirements of production Elixir/OTP code. The platform's 430+ autonomous agents, self-healing capabilities, evolutionary adaptation, and mycelial pattern propagation all depend on OTP primitives: GenServers, Supervisors, DynamicSupervisors, ETS tables, and GenStage pipelines. The Core Specialist ensures these primitives are used correctly, efficiently, and in ways that support the biological architecture's emergent properties.

## Operational Domain

The Ecosystem Engineer domain focuses on building the foundational biological infrastructure that enables the platform's [self-healing](@/glossary/self-healing.md), self-evolving capabilities. The Elixir Core Specialist implements the low-level OTP patterns that higher-level evolution and healing agents depend upon, including [DynamicSupervisor](@/glossary/dynamic-supervisor.md) configurations, process isolation boundaries, and message-passing protocols optimized for the mycelial network substrate.

The domain's biological metaphor is not decorative -- it drives concrete implementation decisions. Process lifetimes model organism lifecycles. Supervision restart strategies model ecological resilience. Message routing through the mycelial network models nutrient distribution in fungal networks. The Core Specialist translates each biological concept into specific OTP configurations with defined behavioral properties.

## Key Capabilities

The Elixir Core Specialist provides six core implementation capabilities that underpin the platform's biological architecture.

**Supervision tree implementation** designs and builds hierarchical process structures that mirror biological ecosystem organization. Each supervision tree defines a microecosystem with explicit restart strategies, maximum restart intensity, and shutdown ordering. The specialist implements `one_for_one` strategies for independent organism processes, `one_for_all` for tightly coupled process groups, and `rest_for_one` for processes with ordered dependencies. Every supervision tree includes documented justification for its strategy choice and restart intensity configuration.

**Mycelial network coding** implements the biological-inspired communication layer that enables cross-domain pattern propagation through asynchronous message passing. The mycelial network is built on Phoenix.PubSub for event distribution, GenStage for backpressure-aware data flow, and custom routing protocols that direct patterns to applicable destinations. The specialist ensures that mycelial messages carry metadata including origin domain, pattern type, propagation priority, and provenance information required by the [NABLA Infinity](@/glossary/nabla-infinity.md) epistemic framework.

**Process isolation enforcement** ensures that each stateful entity operates within its own process boundary, preventing shared-state contamination and enabling independent failure recovery. The specialist reviews process interactions to verify that no process directly accesses another process's state, that all inter-process communication occurs through message passing, and that process failures are contained within their supervision boundary. Isolation verification includes testing that a process crash does not corrupt the state of any sibling or parent process.

**Dynamic supervisor management** configures and optimizes DynamicSupervisor instances that spawn and manage agent processes with configurable lifecycle policies. The platform's 430+ agents are managed through DynamicSupervisors that handle process spawning, crash recovery, and graceful shutdown. The specialist configures `max_children` limits to prevent resource exhaustion, implements process registration through the platform's registry system, and designs shutdown sequences that preserve process state through [ETS](@/glossary/ets.md) persistence or database serialization.

**Message [protocol](@/glossary/protocol.md) design** creates efficient, well-typed message-passing protocols between OTP processes. Each protocol defines message format, delivery semantics (synchronous call vs. asynchronous cast), timeout behavior, and error response patterns. The specialist uses tagged tuples (`{:ok, result}` / `{:error, reason}`) consistently, designs protocols that are compatible with distributed Erlang messaging, and ensures that message serialization is efficient for the expected payload sizes.

**[Hot code reload](@/glossary/hot-code-reload.md) integration** leverages [BEAM](@/glossary/beam.md)'s hot code reloading capability to enable evolutionary updates without process restarts. The specialist designs GenServer state structures that support code version transitions through proper `code_change/3` callbacks, ensuring that running processes can adopt new code without losing their accumulated state. This capability is essential for the platform's evolutionary operations, which must update agent behavior without disrupting ongoing operations.

## Biological Architecture Mapping

The Core Specialist maintains explicit mappings between biological concepts and OTP implementations.

| Biological Concept | OTP Implementation | Properties |
|-------------------|-------------------|------------|
| Organism | GenServer process | Independent lifecycle, internal state, message interface |
| Ecosystem | Supervision tree | Hierarchical organization, resource boundaries, failure recovery |
| Nervous system | Message passing | Asynchronous communication, signal routing, stimulus-response |
| Nutrient network | Mycelial network | Cross-domain resource distribution, pattern propagation |
| Homeostasis | Health monitoring | Process health checks, resource budgets, self-regulation |
| Reproduction | DynamicSupervisor spawning | New process creation from templates with configuration |
| Evolution | Hot code reload | Behavioral adaptation without organism death |
| Symbiosis | Process linking | Mutual dependency, coordinated lifecycle |

## Implementation Patterns

The specialist implements several recurring OTP patterns that support the biological architecture.

```elixir
# Organism pattern: GenServer with lifecycle management
defmodule Prismatic.Organism do
  use GenServer

  def start_link(genome) do
    GenServer.start_link(__MODULE__, genome, name: via_registry(genome.id))
  end

  def init(genome) do
    schedule_heartbeat()
    {:ok, %{genome: genome, health: 1.0, generation: 0}}
  end

  def handle_info(:heartbeat, state) do
    new_health = compute_health(state)
    schedule_heartbeat()
    {:noreply, %{state | health: new_health}}
  end
end
```

## Performance Considerations

The Core Specialist optimizes OTP implementations for the platform's scale requirements.

| Concern | Strategy | Rationale |
|---------|----------|-----------|
| Process count | DynamicSupervisor with max_children | Prevent BEAM scheduler overload |
| Message queue depth | Backpressure via GenStage | Prevent mailbox overflow |
| ETS table count | Shared tables with access control | Reduce table proliferation |
| Memory per process | Hibernate on idle | Reduce memory footprint for inactive agents |
| Scheduling fairness | Avoid long reductions | Maintain scheduler preemption |

## Authority Level

**L3** - Strategic Command - Multi-domain coordination and specialized operational command. The Elixir Core Specialist has authority to define OTP implementation patterns, mandate process design standards, and review all core infrastructure code changes.

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [elixir-architect](@/agents/elixir-architect.md) | Architectural Authority | Provides pattern guidance and reviews core implementations |
| [ecosystem-biologist-coordinator](@/agents/ecosystem-biologist-coordinator.md) | Biological Design | Supplies biological models that drive implementation decisions |
| [database-core-specialist](@/agents/database-core-specialist.md) | Data Layer | Coordinates on [Ecto](@/glossary/ecto.md) and database-level implementation patterns |
| [evolution-executor-specialist](@/agents/evolution-executor-specialist.md) | Evolution Integration | Consumes OTP primitives for evolutionary operations |

## Testing Standards

All core OTP implementations require comprehensive testing that verifies both normal operation and failure behavior.

| Test Category | Requirement | Tooling |
|--------------|-------------|---------|
| Process lifecycle | Start, operation, shutdown verification | ExUnit |
| Crash recovery | Supervisor restart behavior verification | ExUnit + process killing |
| Message protocol | Request-response contract testing | ExUnit + GenServer.call |
| State persistence | ETS backup and recovery verification | ExUnit + ETS inspection |
| Concurrency | Race condition detection | StreamData + concurrent tests |
| Hot reload | Code change transition verification | ExUnit + code_change |

## Enforcement

All Elixir core implementations operate under [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. Every process must have a defined supervision strategy. No shared mutable state between processes. All message protocols must be explicitly typed with tagged tuples. Code that does not leverage OTP capabilities is rejected under the meta-rule: if the same solution could be written identically in Node.js, it is wrong. Biological architecture patterns must be implemented with OTP rigor, not just named with biological metaphors.
