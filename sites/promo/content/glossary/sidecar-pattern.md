+++
title = "Sidecar Pattern"
weight = 52
[extra]
category = "architecture"
description = "Auxiliary process co-deployed alongside a primary service for cross-cutting concerns"
related_terms = ["docker", "microservices", "observability", "telemetry", "supervision-tree", "process-isolation"]
+++

## Definition and Overview

The Sidecar Pattern is a software architecture pattern where an auxiliary process is co-deployed alongside a primary application process to handle cross-cutting concerns such as logging, monitoring, configuration management, networking, security, or health checking. The sidecar shares the same lifecycle, network namespace, and often the same host or container as its parent, providing functionality transparently without requiring modifications to the primary application's code. This pattern enables separation of concerns at the deployment level while maintaining tight operational coupling.

The term "sidecar" originates from the motorcycle sidecar -- an attached compartment that travels alongside the motorcycle, sharing its journey without modifying the motorcycle itself. In software, this metaphor captures the essential property: the sidecar enhances the primary application's capabilities without the primary application needing awareness of the sidecar's existence. The sidecar can be developed, deployed, and updated independently, provided it maintains its interface contract with the primary application.

In container orchestration systems like Kubernetes, sidecars run as secondary containers within the same pod, sharing network and storage volumes. In the BEAM virtual machine ecosystem, the pattern maps naturally to co-supervised processes within OTP supervision trees -- a more elegant implementation than container-based sidecars because BEAM processes communicate through message passing with microsecond latency rather than through network protocols with millisecond overhead.

The Prismatic Platform implements the Sidecar Pattern at multiple levels: OTP supervision trees for in-process sidecars, Docker Compose for service-level sidecars, and conceptual sidecar relationships between umbrella applications that provide cross-cutting functionality to the broader platform.

## Technical Deep Dive

### BEAM-Native Sidecar Implementation

In the BEAM ecosystem, the Sidecar Pattern leverages OTP supervision trees rather than container-level isolation. A sidecar process is simply a child of the same supervisor as the primary process, started after the primary and configured with appropriate restart strategies:

```elixir
defmodule MyApp.PrimarySupervisor do
  @moduledoc """
  Supervision tree with sidecar processes for cross-cutting concerns.
  Sidecars share the supervisor's lifecycle with the primary worker.
  """

  use Supervisor

  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      # Primary application process
      {MyApp.PrimaryWorker, []},

      # Sidecar: Health check process
      {MyApp.HealthCheckSidecar, [target: MyApp.PrimaryWorker]},

      # Sidecar: Telemetry reporter
      {MyApp.TelemetryReporterSidecar, [source: MyApp.PrimaryWorker]},

      # Sidecar: Configuration watcher
      {MyApp.ConfigWatcherSidecar, [notify: MyApp.PrimaryWorker]}
    ]

    Supervisor.init(children, strategy: :rest_for_one)
  end
end
```

The `:rest_for_one` strategy is particularly well-suited for sidecar patterns: if the primary worker crashes, all sidecars restart with it. If a sidecar crashes, only sidecars started after it restart, leaving the primary worker and earlier sidecars undisturbed.

### Health Check Sidecar

A common sidecar implementation provides health checking for the primary process:

```elixir
defmodule MyApp.HealthCheckSidecar do
  @moduledoc """
  Sidecar process that periodically checks the health of a primary
  worker and reports status via Telemetry events.
  """

  use GenServer

  require Logger

  @check_interval :timer.seconds(30)

  @type health_status :: :healthy | :degraded | :unhealthy

  def start_link(opts) do
    target = Keyword.fetch!(opts, :target)
    GenServer.start_link(__MODULE__, %{target: target}, name: sidecar_name(target))
  end

  @impl true
  def init(state) do
    schedule_check()
    {:ok, Map.put(state, :status, :healthy)}
  end

  @impl true
  def handle_info(:check_health, state) do
    status = perform_health_check(state.target)

    if status != state.status do
      :telemetry.execute(
        [:sidecar, :health, :status_change],
        %{},
        %{target: state.target, from: state.status, to: status}
      )
      Logger.info("Health status change: #{state.target} #{state.status} -> #{status}")
    end

    schedule_check()
    {:noreply, %{state | status: status}}
  end

  defp perform_health_check(target) do
    case GenServer.call(target, :health_check, 5_000) do
      :ok -> :healthy
      {:degraded, _reason} -> :degraded
      _ -> :unhealthy
    end
  rescue
    _ -> :unhealthy
  end

  defp schedule_check, do: Process.send_after(self(), :check_health, @check_interval)
  defp sidecar_name(target), do: Module.concat(target, HealthSidecar)
end
```

### Telemetry Reporter Sidecar

Another common sidecar pattern collects and reports telemetry from the primary process:

```elixir
defmodule MyApp.TelemetryReporterSidecar do
  @moduledoc """
  Sidecar process that attaches to the primary worker's Telemetry
  events and aggregates metrics for external reporting.
  """

  use GenServer

  @flush_interval :timer.seconds(60)

  def start_link(opts) do
    source = Keyword.fetch!(opts, :source)
    GenServer.start_link(__MODULE__, %{source: source, buffer: []})
  end

  @impl true
  def init(state) do
    attach_telemetry_handlers(state.source)
    schedule_flush()
    {:ok, state}
  end

  @impl true
  def handle_info({:telemetry_event, event, measurements, metadata}, state) do
    entry = %{
      event: event,
      measurements: measurements,
      metadata: metadata,
      timestamp: DateTime.utc_now()
    }
    {:noreply, %{state | buffer: [entry | state.buffer]}}
  end

  @impl true
  def handle_info(:flush, state) do
    unless Enum.empty?(state.buffer) do
      flush_to_external(Enum.reverse(state.buffer))
    end
    schedule_flush()
    {:noreply, %{state | buffer: []}}
  end

  defp schedule_flush, do: Process.send_after(self(), :flush, @flush_interval)
end
```

### Container-Level Sidecars

For services that run outside the BEAM, Docker Compose provides sidecar deployment:

```yaml
# docker-compose.yml - Service-level sidecar pattern
services:
  prismatic:
    build: .
    ports:
      - "4000:4000"
    depends_on:
      - postgres
      - ollama

  # Ollama runs as a sidecar for AI inference
  ollama:
    image: ollama/ollama:latest
    ports:
      - "11434:11434"
    volumes:
      - ollama_data:/root/.ollama
    deploy:
      resources:
        reservations:
          memory: 8G

  # Meilisearch runs as a sidecar for full-text search
  meilisearch:
    image: getmeili/meilisearch:latest
    ports:
      - "7700:7700"
    volumes:
      - meili_data:/meili_data
```

## Architecture and Implementation

### Sidecar Pattern in Prismatic Platform

The Prismatic Platform uses sidecars at three architectural levels:

| Level | Example | Communication | Lifecycle |
|-------|---------|--------------|-----------|
| Process-level | Quality Floor Guardian alongside app supervisors | Message passing | OTP supervision |
| Application-level | `prismatic_safety` alongside `prismatic_web` | Function calls | Umbrella start order |
| Service-level | Ollama alongside Prismatic release | HTTP/REST | Docker Compose |

### Quality Floor Guardian as Platform Sidecar

The [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) is the most significant sidecar in the Prismatic Platform. It operates as a platform-wide sidecar that monitors quality metrics across all 90 umbrella applications:

```elixir
defmodule PrismaticSafety.Application do
  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Quality Floor Guardian - platform-wide quality sidecar
      PrismaticSafety.QualityFloorGuardian,

      # Risk pattern detector - scanning sidecar
      PrismaticSafety.RiskPatternDetector,

      # Predictive pre-commit - prevention sidecar
      PrismaticSafety.PredictivePreCommit
    ]

    opts = [strategy: :one_for_one, name: PrismaticSafety.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
```

### Sidecar vs. Library Pattern

An important architectural distinction is when to use a sidecar versus a library:

| Criterion | Sidecar | Library |
|-----------|---------|---------|
| Lifecycle | Independent process with own failure domain | Runs in caller's process |
| State | Maintains own state across calls | Stateless or borrows caller's state |
| Communication | Asynchronous messages | Synchronous function calls |
| Failure isolation | Crashes independently | Crashes caller's process |
| Resource usage | Own memory allocation | Shares caller's memory |
| Use when | Cross-cutting concern needs own lifecycle | Utility function without state |

## Usage in Prismatic Platform

### Implementing a Custom Sidecar

```elixir
defmodule MyApp.CustomSidecar do
  @moduledoc """
  Template for implementing a sidecar process in the Prismatic Platform.
  Sidecars must follow OTP conventions and emit Telemetry events.
  """

  use GenServer

  def start_link(opts) do
    primary = Keyword.fetch!(opts, :primary)
    GenServer.start_link(__MODULE__, %{primary: primary})
  end

  @impl true
  def init(state) do
    # Subscribe to primary's telemetry events
    :telemetry.attach(
      "#{__MODULE__}-handler",
      [:prismatic, state.primary, :event],
      &handle_telemetry/4,
      state
    )
    {:ok, state}
  end

  defp handle_telemetry(_event, measurements, metadata, state) do
    # Process telemetry from primary
    GenServer.cast(self(), {:telemetry, measurements, metadata})
  end
end
```

### Ollama AI Sidecar Configuration

```elixir
# config/config.exs - Ollama sidecar configuration
config :prismatic_agents, :ollama,
  base_url: System.get_env("OLLAMA_BASE_URL", "http://localhost:11434"),
  models: ["qwen3-coder", "gpt-oss:20b", "deepseek-coder"],
  timeout: :timer.seconds(30),
  retry_count: 3
```

## Best Practices

1. **Use `:rest_for_one` supervision for sidecar trees**. This ensures sidecars restart when their primary crashes while allowing independent sidecar recovery.

2. **Keep sidecars stateless when possible**. Stateless sidecars are easier to restart and do not require state recovery logic.

3. **Emit Telemetry events from sidecars**. Other systems can observe sidecar behavior without coupling to sidecar internals.

4. **Design for independent deployment**. Sidecars should be upgradeable without modifying the primary application.

5. **Set appropriate timeouts for sidecar health checks**. A sidecar checking a slow service should not block indefinitely.

## Common Pitfalls

- **Creating sidecars for simple utility functions**: If the concern does not need its own lifecycle, state, or failure domain, a library module is simpler and more appropriate than a sidecar process.

- **Tight coupling between sidecar and primary**: The sidecar should depend on the primary's interface, not its implementation. Reaching into the primary's internal state violates the pattern.

- **Ignoring sidecar resource consumption**: Each sidecar process consumes memory and CPU. In a platform with 90 applications, adding a sidecar to each creates 90 additional processes.

- **Not handling sidecar failures gracefully**: The primary application should function (possibly with degraded capability) even when its sidecars are temporarily unavailable.

## Related Concepts

- [Supervision Tree](@/glossary/supervision-tree.md) -- OTP hierarchy naturally modeling sidecar relationships
- [Docker](@/glossary/docker.md) -- Container runtime where sidecars run as secondary containers
- [Telemetry](@/glossary/telemetry.md) -- Metrics collection often implemented as a sidecar
- [Process Isolation](@/glossary/process-isolation.md) -- BEAM isolation ensuring sidecar fault containment
- [Observability](@/glossary/observability.md) -- Cross-cutting concern commonly delegated to sidecars
- [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) -- Platform-wide quality monitoring sidecar

## See Also

- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Technologies](@/technologies/_index.md) -- Technology stack details
- [Apps](@/apps/_index.md) -- Application directory

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)