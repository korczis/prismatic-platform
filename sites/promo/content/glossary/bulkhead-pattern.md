+++
title = "Bulkhead Pattern"
weight = 18
[extra]
category = "architecture"
description = "Failure isolation through resource compartmentalization preventing cascade failures"
related_terms = ["circuit-breaker", "supervision-tree", "fault-tolerance", "process-isolation", "let-it-crash", "backpressure"]
+++

## Definition and Overview

The Bulkhead pattern isolates system components into independent compartments so that a failure in one compartment does not cascade to others. Named after ship hull bulkheads that contain flooding to individual compartments, the pattern applies resource limits (thread pools, connection pools, process budgets) to prevent a failing component from consuming all shared resources. Bulkheads complement circuit breakers: while circuit breakers stop requests to failing services, bulkheads ensure a failing service cannot starve healthy services of resources.

The pattern originates from naval architecture, where watertight compartments in a ship's hull prevent a breach in one section from flooding the entire vessel. The Titanic, for example, had 16 watertight compartments and could survive flooding in up to four of them. Software systems face analogous risks: a single failing component can consume all available threads, connections, memory, or CPU, effectively sinking the entire system even though most components are healthy.

In distributed systems and microservice architectures, bulkheads are essential because failure is not a possibility but an inevitability. Network partitions, database overloads, third-party API timeouts, and resource exhaustion occur regularly. Without bulkheads, these localized failures propagate through shared resource pools, turning minor incidents into system-wide outages. The Bulkhead pattern accepts that failures will occur and focuses on containing their blast radius.

## Technical Deep Dive

### Types of Bulkheads

| Type | Mechanism | Isolation Level | Overhead |
|------|-----------|----------------|----------|
| Thread Pool | Dedicated thread pools per component | Moderate | Memory for threads |
| Process Pool | Dedicated BEAM processes per component | Strong | Minimal (lightweight processes) |
| Connection Pool | Separate connection pools per service | Moderate | Connection slots |
| Semaphore | Bounded concurrency permits per component | Light | Counter overhead |
| Container | Separate OS containers per component | Complete | Full container overhead |
| Node | Separate BEAM nodes per component | Complete | Full VM overhead |

### Resource Isolation Strategies

The bulkhead pattern can be applied at multiple granularity levels:

```
System Level
  |
  +-- Node Bulkheads (separate BEAM VMs)
       |
       +-- Application Bulkheads (separate OTP apps)
            |
            +-- Supervision Bulkheads (separate supervisor subtrees)
                 |
                 +-- Pool Bulkheads (separate connection/task pools)
                      |
                      +-- Process Bulkheads (individual process limits)
```

### Mathematical Model

The effectiveness of bulkheads can be modeled probabilistically. Given:
- `P(f)` = probability of a single component failure
- `n` = number of components
- `k` = number of bulkhead compartments

Without bulkheads (shared resources):
- `P(system_failure) = 1 - (1 - P(f))^n` (any failure affects all)

With bulkheads (isolated compartments):
- `P(total_failure) = P(f)^k` (all compartments must fail)
- `P(partial_failure) = 1 - (1 - P(f))^(n/k)` (per compartment)

For a system with 10 components and `P(f) = 0.01`:
- Without bulkheads: `P(total) = 9.6%` chance any failure affects everything
- With 5 bulkheads: `P(total) = 0.0000001%` chance all bulkheads fail simultaneously

### Bulkhead Sizing

Properly sizing bulkheads requires balancing isolation against resource efficiency:

| Factor | Consideration |
|--------|--------------|
| Max Concurrency | Maximum simultaneous requests a component should handle |
| Failure Rate | Historical failure rate determines compartment size |
| Recovery Time | Time to recover from failure affects minimum pool size |
| Dependencies | Components sharing dependencies may need coordinated limits |
| Cost | More granular bulkheads cost more resources |

## Architecture and Implementation

### BEAM Process Bulkheads

The BEAM virtual machine provides natural bulkhead semantics through its process model. Each process has its own heap, garbage collector, and failure domain:

```elixir
defmodule PrismaticPerimeter.BulkheadedScanner do
  @moduledoc """
  EASM scanner with bulkhead isolation per scan type.
  Each scan type runs in its own Task.Supervisor with bounded concurrency.
  """

  def start_link(_opts) do
    children = [
      # Each scanner type gets its own Task.Supervisor (bulkhead)
      {Task.Supervisor, name: __MODULE__.DNSScanner, max_children: 50},
      {Task.Supervisor, name: __MODULE__.CertScanner, max_children: 20},
      {Task.Supervisor, name: __MODULE__.PortScanner, max_children: 30},
      {Task.Supervisor, name: __MODULE__.WebScanner, max_children: 25}
    ]

    Supervisor.start_link(children, strategy: :one_for_one)
  end

  def scan_dns(target) do
    # DNS scans are isolated in their own bulkhead
    # If DNS scanning fails, cert/port/web scanning continues
    Task.Supervisor.async_nolink(__MODULE__.DNSScanner, fn ->
      PrismaticPerimeter.DNS.enumerate(target)
    end)
  end

  def scan_certificates(target) do
    Task.Supervisor.async_nolink(__MODULE__.CertScanner, fn ->
      PrismaticPerimeter.Certificates.query_ct_logs(target)
    end)
  end
end
```

### Connection Pool Bulkheads

```elixir
# config/config.exs
# Each service gets its own connection pool - failure in one
# cannot exhaust connections for others

config :prismatic, Prismatic.Repo,
  pool_size: 20  # PostgreSQL bulkhead

config :prismatic, :redis_pool,
  pool_size: 10  # Redis bulkhead

config :prismatic, :meilisearch_pool,
  pool_size: 5   # Meilisearch bulkhead

config :prismatic, :ollama_pool,
  pool_size: 3   # Ollama inference bulkhead
```

### Supervision Tree Bulkheads

```elixir
defmodule PrismaticSupervisor.DomainSupervisor do
  @moduledoc """
  Groups related applications into isolated domain supervisors.
  Each domain is a bulkhead that cannot affect other domains.
  """

  use Supervisor

  def start_link(domain_config) do
    Supervisor.start_link(__MODULE__, domain_config,
      name: :"#{domain_config.name}_supervisor"
    )
  end

  @impl true
  def init(domain_config) do
    children = domain_config.applications
    |> Enum.map(fn app ->
      %{
        id: app,
        start: {app, :start_link, [[]]},
        restart: :permanent,
        shutdown: 30_000
      }
    end)

    # rest_for_one: if a foundational app crashes,
    # dependent apps in this domain restart too,
    # but other domains are unaffected
    Supervisor.init(children, strategy: :rest_for_one)
  end
end
```

### Monitoring Bulkhead Health

```elixir
defmodule PrismaticSupervisor.BulkheadMonitor do
  @moduledoc """
  Monitors bulkhead utilization and alerts on approaching capacity.
  """

  use GenServer

  @warning_threshold 0.8  # 80% utilization triggers warning
  @critical_threshold 0.95 # 95% utilization triggers alert

  def check_bulkhead(supervisor_name) do
    info = Supervisor.count_children(supervisor_name)
    specs = info[:specs]
    active = info[:active]

    utilization = if specs > 0, do: active / specs, else: 0.0

    cond do
      utilization >= @critical_threshold ->
        {:critical, utilization, "Bulkhead #{supervisor_name} at #{Float.round(utilization * 100, 1)}% capacity"}
      utilization >= @warning_threshold ->
        {:warning, utilization, "Bulkhead #{supervisor_name} approaching capacity"}
      true ->
        {:ok, utilization, "Bulkhead #{supervisor_name} healthy"}
    end
  end
end
```

## Usage in Prismatic Platform

The Prismatic Platform implements bulkhead isolation at multiple levels through OTP's process model:

### Application-Level Bulkheads

Each of the 89 umbrella applications runs under its own supervision tree, creating natural bulkheads that prevent failures in one application from affecting others:

| Domain | Applications | Isolation |
|--------|-------------|-----------|
| Storage | prismatic_storage_core, _ets, _ecto, _meilisearch, _kuzu | Per-backend pools |
| Security | prismatic_perimeter, prismatic_dark, prismatic_safety | Per-scanner limits |
| Intelligence | prismatic_agents, prismatic_osint | Per-provider pools |
| Web | prismatic_web, prismatic_api | Per-endpoint limits |
| Infrastructure | prismatic_supervisor, prismatic_claude | Per-service pools |

### Ollama Inference Bulkhead

The Ollama AI inference pipeline uses bounded task supervisors as bulkheads, preventing a flood of AI requests from consuming all BEAM schedulers:

```elixir
defmodule PrismaticAgents.OllamaBulkhead do
  @max_concurrent_inferences 3
  @max_queue_depth 10

  def infer(prompt, opts \\ []) do
    case check_capacity() do
      :available ->
        Task.Supervisor.async_nolink(
          __MODULE__.TaskSupervisor,
          fn -> PrismaticAgents.Ollama.complete(prompt, opts) end
        )
      :at_capacity ->
        {:error, :bulkhead_full}
    end
  end

  defp check_capacity do
    children = Supervisor.count_children(__MODULE__.TaskSupervisor)
    if children[:active] < @max_concurrent_inferences, do: :available, else: :at_capacity
  end
end
```

## Best Practices

1. **Size bulkheads based on failure modes** -- Analyze historical failure patterns to determine appropriate compartment sizes. Undersized bulkheads reject legitimate traffic; oversized bulkheads fail to contain failures.

2. **Monitor utilization** -- Track bulkhead utilization metrics. Consistently high utilization indicates the need for capacity increases or performance optimization.

3. **Combine with circuit breakers** -- Bulkheads prevent resource exhaustion; circuit breakers prevent repeated calls to failing services. Use both for comprehensive failure management.

4. **Use BEAM processes as natural bulkheads** -- Elixir/OTP's lightweight processes provide built-in isolation. Leverage Task.Supervisor's `max_children` option for bounded concurrency.

5. **Test failure scenarios** -- Deliberately exhaust one bulkhead compartment and verify that other compartments continue operating normally.

6. **Document bulkhead boundaries** -- Make it clear which components share resources and which have isolated pools. This documentation is critical during incident response.

## Common Pitfalls

- **Shared database connections**: Even with process-level bulkheads, a shared connection pool creates a single point of failure. Use per-service connection pools.

- **Undersized bulkheads**: Setting limits too low causes legitimate requests to be rejected during normal operation. Base limits on measured peak throughput plus headroom.

- **Leaked resources**: A process that crashes within a bulkhead may leak connections or file handles. Ensure resource cleanup in terminate callbacks.

- **Cross-bulkhead dependencies**: If compartment A synchronously calls compartment B, a failure in B can block A's bulkhead. Use async patterns or timeouts for cross-bulkhead communication.

- **Monitoring blind spots**: Not monitoring bulkhead utilization means you discover capacity issues only when users report errors.

## Related Concepts

- [Circuit Breaker](@/glossary/circuit-breaker.md) -- Complementary pattern that stops requests to failing services
- [Supervision Tree](@/glossary/supervision-tree.md) -- OTP hierarchy providing natural bulkhead boundaries
- [Fault Tolerance](@/glossary/fault-tolerance.md) -- System property that bulkheads help achieve
- [Process Isolation](@/glossary/process-isolation.md) -- BEAM isolation model underlying bulkhead implementation
- [Let It Crash](@/glossary/let-it-crash.md) -- Philosophy that bulkheads make safe by containing crash impact
- [Backpressure](@/glossary/backpressure.md) -- Flow control mechanism complementing bulkhead capacity limits

## Further Reading

- [Release It! by Michael Nystrom](https://pragprog.com/titles/mnee2/release-it-second-edition/) -- Definitive reference for stability patterns including bulkheads
- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Technologies](@/technologies/_index.md) -- Technology stack details
- [Apps](@/apps/_index.md) -- Umbrella applications with bulkhead isolation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)