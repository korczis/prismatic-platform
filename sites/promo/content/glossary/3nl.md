+++
title = "3NL"
weight = 10
[extra]
category = "architecture"
description = "Three Nested Levels architecture organizing the platform into hierarchical layers of abstraction for agents, knowledge, and system operations."
acronym = "3NL"
related_terms = ["pvm", "nabla-infinity", "aiad", "three-nl", "bounded-context", "supervisor", "adapter-pattern", "epistemic-pipeline"]
+++

## Definition

3NL (Three Nested Levels) is the Prismatic Platform's foundational architectural framework that organizes all platform components into three hierarchical levels of abstraction. Derived from systems theory and layered architecture principles, 3NL establishes a strict separation of concerns where each level encapsulates the complexity of the level below while exposing a clean, well-defined interface to the level above. The framework governs how the platform's 90 umbrella applications communicate, how agents coordinate across domains, and how quality enforcement propagates through the system.

The three levels -- Strategic (L1), Tactical (L2), and Operational (L3) -- correspond to decreasing levels of abstraction and increasing levels of implementation detail. L1 defines what the system does (public APIs, agent commands, dashboard interfaces). L2 defines how components coordinate (inter-app protocols, pipeline orchestration, quality enforcement). L3 defines how things actually work (OTP processes, storage adapters, [BEAM](@/glossary/beam.md) primitives). This separation ensures that changes at one level do not cascade unnecessarily to others -- a storage adapter replacement at L3 does not affect the public API at L1.

The 3NL abbreviation serves as the commonly used shorthand for the full [Three Nested Levels](@/glossary/three-nl.md) concept. While the terms are interchangeable, 3NL appears in code, configuration, and technical documentation, while "Three Nested Levels" appears in architectural discussions and formal documentation. The [NABLA Infinity](@/glossary/nabla-infinity.md) epistemic framework operates at 3NL Level 3 integration, meaning it is embedded across all three levels with enforcement mechanisms at each.

## Context in Prismatic

3NL provides the structural foundation for the entire Prismatic Platform. Every umbrella application exposes a Level 1 (Strategic) public API through facade modules, coordinates with other apps through Level 2 (Tactical) internal protocols, and implements functionality through Level 3 (Operational) OTP processes and storage operations. The AIAD agent standard follows 3NL structure -- agents have public command interfaces (L1), inter-agent coordination protocols (L2), and GenServer implementation details (L3).

The framework also governs the platform's quality infrastructure. Quality gates operate at L2 (enforcing policies across apps) while individual quality checks (Credo, [Dialyzer](@/glossary/dialyzer.md), coverage) operate at L3. The dashboard presents quality metrics at L1. This layered approach means quality enforcement is both rigorous (L3 checks are thorough) and accessible (L1 dashboards are intuitive).

## The Three Levels

### Level 1: Strategic (Public Interface)

The outermost level visible to external consumers and high-level orchestration. L1 components define the platform's capabilities without exposing implementation mechanics.

| Component | L1 Manifestation | Example |
|-----------|-----------------|---------|
| **API** | [REST](@/glossary/rest-api.md) and [GraphQL](@/glossary/graphql.md) endpoints | `POST /api/v1/perimeter/discover` |
| **Agents** | Command interfaces | `/archer-supreme`, `/orchestrate` |
| **Dashboard** | [LiveView](@/glossary/liveview.md) pages | `/perimeter`, `/perimeter/assets` |
| **Quality** | Score display, grade output | Quality 100/100, 13/13 domains |
| **Integration** | External system adapters | [OpenAPI](@/glossary/openapi.md) spec, webhook endpoints |

### Level 2: Tactical (Internal Coordination)

The middle level handling coordination between platform components. L2 defines the protocols and patterns through which L1 capabilities are assembled from L3 primitives.

| Component | L2 Manifestation | Example |
|-----------|-----------------|---------|
| **Communication** | Inter-app messaging, [PubSub](@/glossary/pubsub.md) | Agent-to-agent event routing |
| **Pipelines** | [Data pipeline](@/glossary/data-pipeline.md) orchestration | OSINT source aggregation flow |
| **Quality** | Gate enforcement, QDP tracking | `mix quality.gates` pipeline |
| **Coordination** | [Domain-Driven Design](@/glossary/domain-driven-design.md) boundaries | [Bounded Context](@/glossary/bounded-context.md) protocols |
| **Evolution** | Autoevolve and autoheal cycles | `mix autoevolve.scan` |

### Level 3: Operational (Implementation)

The innermost level containing implementation details. L3 is where the actual work happens, using OTP primitives, storage operations, and BEAM capabilities.

| Component | L3 Manifestation | Example |
|-----------|-----------------|---------|
| **Processes** | GenServers, [Supervisors](@/glossary/supervisor.md), Tasks | Agent runtime processes |
| **Storage** | [Adapter pattern](@/glossary/adapter-pattern.md) implementations | ETS, Ecto, Meilisearch backends |
| **BEAM** | Process scheduling, message passing | [Message Passing](@/glossary/message-passing.md) |
| **Memory** | ETS tables, process heaps | O(1) pattern detection caches |
| **System** | OS interaction, file I/O, networking | Certificate transparency log queries |

## Integration Matrix

The following matrix shows how major platform subsystems manifest at each 3NL level:

| Subsystem | L1 (Strategic) | L2 (Tactical) | L3 (Operational) |
|-----------|----------------|----------------|-------------------|
| **Agents** | Command interface | Agent coordination | GenServer state |
| **Quality** | Quality score API | Gate pipeline | Credo/Dialyzer checks |
| **Storage** | Query API | [Adapter](@/glossary/adapter-pattern.md) routing | ETS/Ecto operations |
| **NABLA** | Confidence output | Axiom evaluation | Signal processing |
| **Perimeter** | EASM dashboard | Scanner orchestration | DNS/TLS probing |
| **Security** | Rating display (A-F) | [Color team](@/glossary/color-teams.md) coordination | Individual agent checks |
| **Evolution** | Status reporting | Evolution pipeline | Mutation/selection ops |

## Boundary Enforcement

3NL boundaries are enforced through Elixir's module system and architectural conventions:

```elixir
# L1: Public facade -- the ONLY module external consumers call
defmodule PrismaticPerimeter do
  @moduledoc "L1 Strategic API for External Attack Surface Management."

  @spec discover(String.t()) :: {:ok, [map()]} | {:error, atom()}
  defdelegate discover(domain), to: PrismaticPerimeter.Orchestrator

  @spec security_rating(String.t()) :: {:ok, map()} | {:error, atom()}
  defdelegate security_rating(domain), to: PrismaticPerimeter.Rating.Calculator
end

# L2: Internal coordination -- coordinates L3 components
defmodule PrismaticPerimeter.Orchestrator do
  @moduledoc "L2 Tactical orchestration for discovery pipeline."
  use GenServer

  def discover(domain) do
    # Coordinates multiple L3 scanners
    with {:ok, dns} <- Scanner.DNS.scan(domain),
         {:ok, tls} <- Scanner.TLS.scan(domain),
         {:ok, ports} <- Scanner.Port.scan(domain) do
      {:ok, merge_results(dns, tls, ports)}
    end
  end
end

# L3: Implementation -- actual scanning logic
defmodule PrismaticPerimeter.Scanner.DNS do
  @moduledoc "L3 Operational DNS scanning implementation."

  def scan(domain) do
    # Direct DNS resolution, zone transfer attempts, etc.
  end
end
```

## Relationship to NABLA and Epistemic Pipeline

The [NABLA Infinity](@/glossary/nabla-infinity.md) framework operates at "3NL Level 3 integration," meaning its epistemic axioms are enforced at all three levels:

| Level | NABLA Integration | Enforcement |
|-------|-------------------|-------------|
| **L1** | Confidence scores in API responses | [Confidence threshold](@/glossary/confidence-threshold.md) validation |
| **L2** | [Trinity Gate](@/glossary/trinity-gate.md) at pipeline boundaries | All three gates must pass for claims |
| **L3** | Signal processing, [contradiction preservation](@/glossary/contradiction-preservation.md) | Individual axiom enforcement |

The [Epistemic Pipeline](@/glossary/epistemic-pipeline.md) (16 levels, L0-L13 + Meta + Consciousness) is itself organized according to 3NL principles: lower epistemic levels (L0-L4) correspond to 3NL L3, middle levels (L5-L9) to 3NL L2, and upper levels (L10-L13 + Meta) to 3NL L1.

## Design Principles

| Principle | Description | Enforcement |
|-----------|-------------|-------------|
| **Encapsulation** | Each level hides complexity from the level above | Module visibility rules |
| **Interface Stability** | L1 interfaces change rarely; L3 changes freely | Semantic versioning at L1 |
| **Dependency Direction** | Dependencies flow inward (L1 -> L2 -> L3, never reverse) | Compilation dependency checks |
| **Single Level Crossing** | Components should only communicate with adjacent levels | Code review enforcement |
| **Level-Appropriate Abstraction** | Each level uses vocabulary appropriate to its concerns | Naming conventions |

## Related Terms

- [Three-NL](@/glossary/three-nl.md) - Full name of the Three Nested Levels framework
- [PVM](@/glossary/pvm.md) - Platform Virtual Machine organized by 3NL
- [NABLA Infinity](@/glossary/nabla-infinity.md) - Epistemic framework at 3NL Level 3 integration
- [Bounded Context](@/glossary/bounded-context.md) - Domain boundaries aligned with 3NL levels
- [Adapter Pattern](@/glossary/adapter-pattern.md) - L3 pattern for pluggable implementations
- [Supervisor](@/glossary/supervisor.md) - OTP primitive at L3 providing process management
- [Epistemic Pipeline](@/glossary/epistemic-pipeline.md) - Knowledge processing organized by 3NL
- [Domain-Driven Design](@/glossary/domain-driven-design.md) - Design methodology complementing 3NL
- [AIAD](@/glossary/aiad.md) - Agent standard following 3NL structure
- [REST API](@/glossary/rest-api.md) - L1 interface pattern for external access

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture and 3NL design
- [Applications](@/apps/_index.md) - Umbrella applications organized by 3NL
