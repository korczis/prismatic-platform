+++
title = "Telemetry"
weight = 44
[extra]
category = "elixir"
description = "Lightweight metrics and instrumentation library for BEAM applications"
related_terms = ["genserver", "otp", "quality-floor-guardian", "seadf", "timescaledb", "pubsub"]
+++

## Definition and Overview

Telemetry is a dynamic dispatching library for metrics and instrumentation in Elixir and Erlang applications. It provides a standardized mechanism for emitting events from library and application code, which can be consumed by any number of handlers for logging, metrics collection, monitoring, alerting, or custom processing. Events consist of a named path (a list of atoms), measurements (a map of numeric values), and metadata (a map of contextual information), enabling zero-overhead instrumentation that imposes negligible cost when no handlers are attached.

The library emerged from the Elixir community's need for a unified instrumentation standard. Before Telemetry, each library implemented its own metrics approach -- Phoenix had its own instrumentation, Ecto had separate logging, and application code used ad-hoc logging patterns. This fragmentation made it difficult to build consistent observability across an application. Telemetry solved this by establishing a single event emission mechanism that any library can adopt, and any monitoring system can consume.

The key architectural insight of Telemetry is the separation between event emission and event handling. Library authors emit events at significant points in their code (request received, query executed, cache hit/miss), and application operators attach handlers that process those events however they choose (send to StatsD, log to file, trigger alerts). This separation means that library authors do not need to know about monitoring infrastructure, and monitoring infrastructure does not need to know about library internals.

Telemetry events are dispatched synchronously in the emitting process, which means handlers execute in the context of the process that emitted the event. This design choice provides causal ordering (events from a single process are always in order) and simplicity (no message passing overhead), but requires that handlers execute quickly to avoid blocking the emitting process. Long-running event processing should dispatch to separate processes.

Within the Prismatic Platform, Telemetry is the universal observability layer across all 90 umbrella applications. Every significant operation -- from agent lifecycle transitions to quality gate executions to security rating calculations -- emits Telemetry events. The Quality Floor Guardian monitors these events for anomaly detection, SEADF subsystems use them for ecosystem health metrics, and the platform's CI/CD pipeline tracks performance regression through Telemetry-based benchmarks.

## Technical Deep Dive

### Event Emission

Telemetry events are emitted using `:telemetry.execute/3`:

```elixir
defmodule PrismaticPerimeter.Rating.Engine do
  @moduledoc """
  Security rating engine with comprehensive Telemetry instrumentation.
  Emits events at each stage of the rating calculation pipeline.
  """

  @spec calculate_rating(String.t()) :: {:ok, rating()} | {:error, term()}
  def calculate_rating(domain) do
    start_time = System.monotonic_time()

    :telemetry.execute(
      [:prismatic, :perimeter, :rating, :start],
      %{system_time: System.system_time()},
      %{domain: domain}
    )

    result = do_calculate(domain)

    duration = System.monotonic_time() - start_time

    :telemetry.execute(
      [:prismatic, :perimeter, :rating, :stop],
      %{duration: duration, system_time: System.system_time()},
      %{domain: domain, result: elem(result, 0)}
    )

    result
  end

  @spec do_calculate(String.t()) :: {:ok, rating()} | {:error, term()}
  defp do_calculate(domain) do
    with {:ok, evidence} <- collect_evidence(domain),
         {:ok, scores} <- calculate_dimension_scores(evidence),
         {:ok, grade} <- compute_grade(scores) do
      :telemetry.execute(
        [:prismatic, :perimeter, :rating, :computed],
        %{score: grade.score, dimensions: map_size(scores)},
        %{domain: domain, grade: grade.letter}
      )

      {:ok, grade}
    end
  end
end
```

### Event Handlers

Handlers are attached to event names and execute when those events are emitted:

```elixir
defmodule PrismaticTelemetry.Handlers do
  @moduledoc """
  Telemetry event handlers for the Prismatic Platform.
  Attached at application startup, processes events from all subsystems.
  """

  require Logger

  @spec attach_all() :: :ok
  def attach_all do
    handlers = [
      {"perimeter-rating-handler", [:prismatic, :perimeter, :rating, :stop],
        &handle_rating_complete/4, %{}},

      {"agent-lifecycle-handler", [:prismatic, :agents, :lifecycle],
        &handle_agent_lifecycle/4, %{}},

      {"quality-gate-handler", [:prismatic, :quality_gates, :check],
        &handle_quality_gate/4, %{}},

      {"supreme-commander-handler", [:prismatic, :supreme_commander, :orchestration_complete],
        &handle_orchestration/4, %{}}
    ]

    Enum.each(handlers, fn {id, event, handler, config} ->
      :telemetry.attach(id, event, handler, config)
    end)
  end

  @spec handle_rating_complete(
    [:prismatic, :perimeter, :rating, :stop],
    measurements :: map(),
    metadata :: map(),
    config :: map()
  ) :: :ok
  def handle_rating_complete(_event, measurements, metadata, _config) do
    duration_ms = System.convert_time_unit(measurements.duration, :native, :millisecond)

    Logger.info(
      "Rating calculated",
      domain: metadata.domain,
      duration_ms: duration_ms,
      result: metadata.result
    )

    # Forward to metrics system
    :telemetry.execute(
      [:prismatic, :metrics, :histogram],
      %{value: duration_ms},
      %{metric: "perimeter.rating.duration_ms", tags: %{domain: metadata.domain}}
    )
  end

  def handle_agent_lifecycle(_event, measurements, metadata, _config) do
    Logger.info(
      "Agent lifecycle event",
      agent: metadata.agent,
      transition: metadata.transition,
      duration_ms: Map.get(measurements, :duration_ms, 0)
    )
  end

  def handle_quality_gate(_event, measurements, metadata, _config) do
    if measurements.duration_ms > 60_000 do
      Logger.warning(
        "Quality gate exceeded 60s threshold",
        gate: metadata.gate,
        duration_ms: measurements.duration_ms
      )
    end
  end
end
```

### Telemetry.Metrics for Aggregation

`Telemetry.Metrics` defines metric types that reporters aggregate from raw events:

```elixir
defmodule PrismaticTelemetry.Metrics do
  @moduledoc """
  Defines platform-wide Telemetry metrics.
  Consumed by reporters (StatsD, Prometheus, console).
  """

  import Telemetry.Metrics

  @spec metrics() :: [Telemetry.Metrics.t()]
  def metrics do
    [
      # Counters - count occurrences
      counter("prismatic.perimeter.rating.stop.duration",
        tags: [:domain],
        description: "Number of rating calculations completed"
      ),

      # Distributions - track value distributions
      distribution("prismatic.perimeter.rating.stop.duration",
        unit: {:native, :millisecond},
        tags: [:domain],
        description: "Rating calculation duration distribution",
        reporter_options: [buckets: [100, 250, 500, 1000, 2500, 5000]]
      ),

      # Summaries - statistical summaries
      summary("prismatic.quality_gates.check.duration_ms",
        tags: [:gate],
        description: "Quality gate check duration"
      ),

      # Last value - gauge-like metrics
      last_value("prismatic.agents.pool.size",
        description: "Current agent pool size"
      ),

      # Sum - accumulating totals
      sum("prismatic.perimeter.scan.findings",
        tags: [:severity],
        description: "Total findings by severity"
      )
    ]
  end
end
```

### Span Events for Duration Tracking

Telemetry provides `span/3` for measuring operation duration with automatic start/stop events:

```elixir
defmodule PrismaticAgents.CommandDispatcher do
  @moduledoc """
  Dispatches commands to agents with automatic Telemetry span tracking.
  """

  @spec dispatch(atom(), map()) :: {:ok, term()} | {:error, term()}
  def dispatch(command, params) do
    :telemetry.span(
      [:prismatic, :agents, :command],
      %{command: command, params_count: map_size(params)},
      fn ->
        result = execute_command(command, params)

        measurements = %{
          result_size: estimate_size(result)
        }

        metadata = %{
          command: command,
          status: if(match?({:ok, _}, result), do: :success, else: :failure)
        }

        {result, Map.merge(measurements, metadata)}
      end
    )
  end
end
```

## Architecture and Implementation

### Platform Telemetry Event Catalog

The Prismatic Platform defines a comprehensive event catalog:

| Event Path | Measurements | Metadata | Source |
|------------|-------------|----------|--------|
| `[:prismatic, :perimeter, :rating, :*]` | duration, score | domain, grade | Rating Engine |
| `[:prismatic, :agents, :lifecycle]` | duration_ms | agent, transition | Agent Pool |
| `[:prismatic, :agents, :l2, :*]` | confidence, duration_ms | agent, team, severity | L2 Agents |
| `[:prismatic, :quality_gates, :check]` | duration_ms | gate, result | Quality Gates |
| `[:prismatic, :supreme_commander, :*]` | duration_ms, efficiency | objective, status | Supreme Commander |
| `[:prismatic_claude, :stack_conversation, :*]` | frame_count | operation | Stack Conversation |
| `[:prismatic_claude, :session_lifecycle, :*]` | hook_count | phase, status | Session Lifecycle |
| `[:prismatic, :compliance, :soc2, :*]` | control_count | criterion, status | SOC 2 Assessment |

### Handler Architecture

```
Application Code (emitters)
    |
    | :telemetry.execute/3
    |
    v
Telemetry Dispatch (ETS-backed handler registry)
    |
    +-- PrismaticTelemetry.Handlers (logging, structured output)
    |
    +-- PrismaticTelemetry.MetricsReporter (StatsD/Prometheus)
    |
    +-- PrismaticSafety.QualityFloorGuardian (anomaly detection)
    |
    +-- PrismaticSafety.PerformanceMonitor (latency tracking)
    |
    +-- Phoenix.LiveDashboard (real-time visualization)
```

### Cross-Application Event Flow

Telemetry events flow seamlessly across umbrella application boundaries because all applications share the same BEAM node:

```elixir
defmodule PrismaticTelemetry.CrossAppHandler do
  @moduledoc """
  Handles Telemetry events that cross application boundaries.
  Correlates events from different subsystems.
  """

  @spec attach_cross_app_handlers() :: :ok
  def attach_cross_app_handlers do
    # Events from prismatic_perimeter consumed by prismatic_safety
    :telemetry.attach(
      "cross-app-perimeter-to-safety",
      [:prismatic, :perimeter, :scan, :complete],
      &forward_to_quality_guardian/4,
      %{}
    )

    # Events from prismatic_agents consumed by prismatic_web
    :telemetry.attach(
      "cross-app-agents-to-web",
      [:prismatic, :agents, :command, :stop],
      &update_live_dashboard/4,
      %{}
    )

    :ok
  end

  defp forward_to_quality_guardian(_event, measurements, metadata, _config) do
    PrismaticSafety.QualityFloorGuardian.process_event(%{
      source: :perimeter,
      measurements: measurements,
      metadata: metadata,
      timestamp: DateTime.utc_now()
    })
  end

  defp update_live_dashboard(_event, measurements, metadata, _config) do
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "agent_events",
      {:agent_command_completed, measurements, metadata}
    )
  end
end
```

### Performance Characteristics

| Aspect | Characteristic | Impact |
|--------|---------------|--------|
| Dispatch mechanism | ETS lookup + function call | ~1-2 microseconds per event |
| No handlers attached | ETS lookup only | ~0.5 microseconds (negligible) |
| Multiple handlers | Sequential execution in emitter process | Handlers must be fast |
| Handler crash | Detached automatically, event logged | Self-healing, no cascading failure |
| Memory overhead | Minimal (event data is caller's stack) | No allocation for unhandled events |

## Usage in Prismatic Platform

### Application Startup

```elixir
defmodule PrismaticWeb.Application do
  use Application

  @impl true
  def start(_type, _args) do
    # Attach Telemetry handlers before starting supervised processes
    PrismaticTelemetry.Handlers.attach_all()
    PrismaticTelemetry.CrossAppHandler.attach_cross_app_handlers()

    children = [
      PrismaticWeb.Telemetry,
      PrismaticWeb.Endpoint
    ]

    Supervisor.start_link(children, strategy: :one_for_one)
  end
end
```

### LiveView Telemetry Integration

```elixir
defmodule PrismaticWeb.PerimeterLive.Dashboard do
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "perimeter_events")
    end

    {:ok, assign(socket, ratings: [], scan_count: 0)}
  end

  @impl true
  def handle_info({:rating_completed, measurements, metadata}, socket) do
    {:noreply, update(socket, :ratings, fn ratings ->
      [%{domain: metadata.domain, score: measurements.score} | Enum.take(ratings, 99)]
    end)}
  end
end
```

## Best Practices

1. **Emit events at meaningful boundaries**. Instrument the start and end of operations, not every internal step. Too many events create noise; too few leave blind spots. Focus on request boundaries, external calls, and state transitions.

2. **Keep handlers fast**. Handlers execute synchronously in the emitting process. Long-running handlers block the emitter. If processing takes more than a few microseconds, dispatch to a separate process via `GenServer.cast` or `send`.

3. **Use :telemetry.span for duration tracking**. The `span/3` function automatically handles start/stop events and exception reporting, reducing boilerplate and ensuring consistent duration measurement.

4. **Attach handlers at application startup**. Handler attachment should happen in `Application.start/2`, before any supervised processes begin emitting events. Late attachment means missed events during startup.

5. **Define a consistent event naming convention**. Use hierarchical atom lists that follow `[:app, :subsystem, :operation, :phase]`. Consistent naming enables pattern-based handler attachment and simplifies event discovery.

## Common Pitfalls

- **Blocking handlers**: A handler that makes an HTTP request or runs a database query blocks the emitting process. This is the most common Telemetry performance issue. Always delegate slow work to separate processes.

- **Handler crashes detaching silently**: When a handler crashes, Telemetry detaches it automatically and logs a warning. If handlers are not monitored, detachment can go unnoticed, creating observability blind spots.

- **Inconsistent event naming**: Events named ad-hoc without convention become difficult to discover and handle systematically. Establish naming conventions early and document the event catalog.

- **Emitting events in hot loops**: While individual events are cheap (~1-2 microseconds), emitting millions of events per second in a tight loop creates measurable overhead. Use sampling for high-frequency operations.

- **Not using Telemetry.Metrics**: Raw events are difficult to aggregate manually. `Telemetry.Metrics` provides counter, distribution, summary, and last_value abstractions that reporters can process efficiently.

## Related Concepts

- [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) -- Consumes Telemetry events for quality monitoring
- [SEADF](@/glossary/seadf.md) -- Ecosystem monitoring powered by Telemetry data
- [GenServer](@/glossary/genserver.md) -- Processes emitting and handling Telemetry events
- [OTP](@/glossary/otp.md) -- Framework providing Telemetry integration
- [PubSub](@/glossary/pubsub.md) -- Complementary broadcast mechanism for LiveView updates
- [TimescaleDB](@/glossary/timescaledb.md) -- Time-series storage for Telemetry metric persistence

## See Also

- [prismatic_telemetry](../../../apps/prismatic_telemetry/README.md) -- Platform telemetry infrastructure
- [prismatic_safety](../../../apps/prismatic_safety/README.md) -- Quality Floor Guardian consuming telemetry events
- [prismatic_agents](../../../apps/prismatic_agents/README.md) -- Agent lifecycle telemetry events
- [prismatic_web](../../../apps/prismatic_web/README.md) -- LiveView performance telemetry
- [prismatic_api](../../../apps/prismatic_api/README.md) -- API dispatch latency telemetry
- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Apps](@/apps/_index.md) -- Application directory with per-app Telemetry instrumentation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)