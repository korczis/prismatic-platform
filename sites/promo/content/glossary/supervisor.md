+++
title = "Supervisor"
weight = 15
[extra]
category = "otp"
description = "OTP behavior that monitors and automatically restarts child processes according to configurable restart strategies."
related_terms = ["supervision-tree", "genserver", "dynamic-supervisor", "otp", "umbrella", "fault-tolerance", "let-it-crash", "process-isolation", "self-healing", "beam", "agent"]
+++

## Definition

A Supervisor is an OTP behavior responsible for starting, monitoring, and restarting child processes. It implements fault tolerance by defining restart strategies that determine how failures propagate and how recovery occurs. Supervisors form the backbone of the "let it crash" philosophy central to Erlang/Elixir systems: rather than writing defensive error-handling code in every function, developers delegate recovery responsibility to supervisors that observe failures and apply structured recovery strategies.

Supervisors can manage both worker processes (GenServers, Tasks, Agents) and other supervisors, creating hierarchical supervision trees of arbitrary depth. This hierarchical composition is what gives OTP systems their characteristic resilience -- failures are contained at the lowest possible level, with escalation occurring only when local recovery strategies are exhausted.

The Supervisor behavior is not merely a convenience pattern. It is a fundamental building block that makes the [BEAM](@/glossary/beam.md) virtual machine's fault tolerance guarantees practical. Without supervisors, the [process isolation](@/glossary/process-isolation.md) that the BEAM provides would be useful for preventing corruption but insufficient for maintaining system availability. Supervisors bridge the gap between isolation (preventing cascading damage) and availability (ensuring crashed components are replaced).

## Supervision Strategies

The three core supervision strategies define how a supervisor responds when one of its children fails. Choosing the correct strategy requires understanding the dependency relationships between child processes.

### one_for_one

When a child process terminates abnormally, only that specific child is restarted. Other children are unaffected. This strategy is appropriate when children are independent -- the failure of one has no impact on the correctness of others.

```elixir
defmodule PrismaticWeb.EndpointSupervisor do
  use Supervisor

  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl Supervisor
  def init(_opts) do
    children = [
      {PrismaticWeb.Telemetry, []},
      {PrismaticWeb.MetricsCollector, []},
      {PrismaticWeb.HealthCheck, []}
    ]

    # Each child is independent - restart only the failed one
    Supervisor.init(children, strategy: :one_for_one)
  end
end
```

**Use when**: Children do not share state, do not communicate directly, and one child's failure does not invalidate another child's state. Example: a pool of independent HTTP request handlers.

### rest_for_one

When a child process terminates abnormally, that child and all children started **after** it in the child specification list are restarted. Children started before the failed child are unaffected. This strategy is appropriate when children have ordered dependencies.

```elixir
defmodule PrismaticStorage.PipelineSupervisor do
  use Supervisor

  @impl Supervisor
  def init(_opts) do
    children = [
      # Registry must start first - others depend on it
      {PrismaticStorage.Registry, []},
      # Cache depends on Registry for adapter lookup
      {PrismaticStorage.Cache, [registry: PrismaticStorage.Registry]},
      # Writer depends on both Registry and Cache
      {PrismaticStorage.Writer, [cache: PrismaticStorage.Cache]}
    ]

    # If Registry crashes, restart it AND Cache AND Writer
    # If Cache crashes, restart it AND Writer (Registry stays)
    Supervisor.init(children, strategy: :rest_for_one)
  end
end
```

**Use when**: Children have a linear dependency chain where later children depend on earlier ones. Example: a data pipeline where the registry must exist before the cache, and the cache must exist before the writer.

### one_for_all

When any child process terminates abnormally, all children are terminated and then all are restarted. This strategy is appropriate when children are tightly coupled and maintaining consistency requires that all operate from the same starting state.

```elixir
defmodule PrismaticAgents.ConsensusGroup do
  use Supervisor

  @impl Supervisor
  def init(_opts) do
    children = [
      {PrismaticAgents.ProposalCollector, []},
      {PrismaticAgents.VoteCounter, []},
      {PrismaticAgents.DecisionPublisher, []}
    ]

    # If any participant fails, restart the entire consensus group
    Supervisor.init(children, strategy: :one_for_all)
  end
end
```

**Use when**: Children maintain coordinated state where a partial group is worse than a fully restarted group. Example: a distributed consensus group where all participants must agree on the current state.

### Strategy Comparison

| Strategy | Restart Scope | Dependency Model | State Impact | Best For |
|----------|--------------|------------------|-------------|----------|
| **one_for_one** | Only failed child | Independent | Minimal | Worker pools, independent services |
| **rest_for_one** | Failed + later children | Linear dependency | Moderate | Ordered pipelines, layered services |
| **one_for_all** | All children | Mutual dependency | Maximum | Consensus groups, coordinated actors |

## Process Topology Design

Designing a supervision tree is one of the most consequential architectural decisions in an OTP application. The tree structure determines failure isolation boundaries, restart scopes, and startup ordering. The Prismatic Platform mandates that process topology is documented before code is written -- this is an enforcement requirement, not a suggestion.

Key design principles for supervision topology:

**Separate concerns vertically**: Each branch of the supervision tree should handle a distinct operational concern. The storage layer, the web layer, the agent layer, and the intelligence layer each have their own top-level supervisor. A failure in storage should not restart web processes.

**Place volatile processes deep**: Processes that crash frequently (external API callers, file system watchers, network monitors) should be deep in the tree with narrow restart scope. Their crashes should not propagate to stable infrastructure processes.

**Place stable processes shallow**: Core infrastructure (registries, ETS table owners, configuration servers) should be near the top of the tree. They rarely crash, and when they do, dependent processes should restart to pick up the new state.

**Minimize restart blast radius**: Each supervisor's child list should contain the minimum set of processes that must restart together. If only two of five processes are coupled, put those two under a sub-supervisor with `one_for_all` and the remaining three under a separate supervisor with `one_for_one`.

## PrismaticSupervisor: Compositional Model

The PrismaticSupervisor module extends OTP's standard Supervisor with dependency-aware startup and domain-based process organization. It addresses a limitation of standard supervision: in a large umbrella application with 90+ apps, manually specifying startup ordering and dependency relationships is error-prone and unmaintainable.

PrismaticSupervisor provides:

- **Auto-Discovery**: Scans all umbrella applications, classifies them into domains (storage, web, intelligence, security, etc.), and builds a dependency graph automatically
- **Dependency Resolution**: Topologically sorts applications by their dependencies, ensuring that dependent applications start only after their dependencies are available
- **Domain Supervisors**: Groups related applications under domain-specific supervisors, providing failure isolation at the domain level
- **Health Monitoring**: Integrates with the HealthMonitor to track supervision tree health and trigger [self-healing](@/glossary/self-healing.md) when persistent failures are detected

```elixir
defmodule PrismaticSupervisor do
  @moduledoc """
  Compositional supervisor with dependency-aware startup ordering.
  Auto-discovers umbrella apps and builds the supervision tree.
  """
  use Supervisor

  alias PrismaticSupervisor.DependencyResolver
  alias PrismaticSupervisor.DomainSupervisor

  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl Supervisor
  def init(_opts) do
    {:ok, apps} = PrismaticSupervisor.AutoDiscovery.discover()
    {:ok, ordered} = DependencyResolver.resolve(apps)

    children =
      ordered
      |> DomainSupervisor.group_by_domain()
      |> Enum.map(&DomainSupervisor.child_spec/1)

    Supervisor.init(children, strategy: :one_for_one)
  end
end
```

## Max Restarts and Escalation

Every supervisor is configured with `max_restarts` and `max_seconds` parameters that define an intensity threshold. If a child crashes more than `max_restarts` times within `max_seconds` seconds, the supervisor itself terminates. This propagates the failure upward to the supervisor's own supervisor, creating an escalation chain.

| Configuration | Default | Prismatic Default | Purpose |
|--------------|---------|-------------------|---------|
| `max_restarts` | 3 | 5 | Maximum crashes before escalation |
| `max_seconds` | 5 | 30 | Time window for counting crashes |

The escalation mechanism ensures that persistently failing processes do not consume resources indefinitely through rapid restart loops. Instead, the failure escalates to a higher-level supervisor that can apply a broader recovery strategy -- perhaps restarting an entire subsystem or triggering the platform's [self-healing](@/glossary/self-healing.md) system.

## Dynamic Supervisor

The [Dynamic Supervisor](@/glossary/dynamic-supervisor.md) variant allows children to be started and stopped at runtime rather than being defined in the `init/1` callback. This is essential for use cases where the number and type of child processes is not known at compile time.

In the Prismatic Platform, Dynamic Supervisors manage:

- **Agent pools**: The number of active [agents](@/glossary/agent.md) varies based on workload and configuration
- **Task execution**: One-off tasks spawned in response to user requests or scheduled events
- **Connection handlers**: WebSocket connections, LiveView sessions, and API request processors
- **Pipeline workers**: Data processing workers that scale with input volume

```elixir
# Starting a dynamic agent process at runtime
{:ok, pid} = DynamicSupervisor.start_child(
  PrismaticAgents.DynamicSupervisor,
  {PrismaticAgents.Worker, agent_spec: spec, task: task}
)
```

## Supervision and the NO MERCY Doctrine

The NO MERCY doctrine mandates specific supervision requirements that go beyond OTP defaults:

| Requirement | Enforcement | Consequence of Violation |
|-------------|-------------|-------------------------|
| Every GenServer MUST have a supervisor | Pre-commit quality gate | L2 BLOCK -- commit rejected |
| Process topology documented before code | Code review requirement | L2 BLOCK -- PR rejected |
| No orphan processes | Runtime monitoring | L1 WARNING -- investigation triggered |
| Supervision strategy justified in comments | Code review requirement | L1 WARNING -- correction requested |

These requirements ensure that supervision is not an afterthought but a first-class architectural concern. In many Elixir projects, supervision is added after the fact. In Prismatic, the supervision tree is designed first, and the worker processes are implemented to fit within it.

## Related Terms

- [Supervision Tree](@/glossary/supervision-tree.md) -- The hierarchical structure formed by nested supervisors
- [GenServer](@/glossary/genserver.md) -- The most common type of supervised child process
- [Dynamic Supervisor](@/glossary/dynamic-supervisor.md) -- Variant allowing runtime child management
- [OTP](@/glossary/otp.md) -- Framework providing the Supervisor behavior
- [BEAM](@/glossary/beam.md) -- Virtual machine providing process isolation that supervisors build upon
- [Let It Crash](@/glossary/let-it-crash.md) -- Philosophy that supervisors make practical
- [Fault Tolerance](@/glossary/fault-tolerance.md) -- System property that supervisors provide
- [Process Isolation](@/glossary/process-isolation.md) -- Memory isolation enabling safe supervised restarts
- [Self-Healing](@/glossary/self-healing.md) -- Platform-level recovery building on supervisor infrastructure
- [Agent](@/glossary/agent.md) -- Autonomous entities that run as supervised processes
- [Circuit Breaker](@/glossary/circuit-breaker.md) -- Complementary resilience pattern for external dependencies
- [Backpressure](@/glossary/backpressure.md) -- Flow control for supervised pipeline processes

## See Also

- [Architecture](@/architecture/_index.md) -- Platform supervision architecture
- [Technologies](@/technologies/_index.md) -- OTP and BEAM technology details
- [Capabilities](@/capabilities/_index.md) -- Platform fault tolerance capabilities

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)