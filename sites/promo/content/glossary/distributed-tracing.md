+++
title = "Distributed Tracing"
weight = 36
[extra]
category = "quality"
description = "Technique tracking request flow across multiple services and processes with correlation IDs"
related_terms = ["observability", "structured-logging", "metrics", "distributed-system", "distributed-tracing"]
+++

## Definition

Distributed tracing is an [observability](@/glossary/observability.md) technique that tracks the flow of a single request as it traverses multiple services, processes, and components in a distributed system. Each discrete operation along the request path is recorded as a **span** -- a named, timed unit of work with metadata. Spans are linked by a shared **trace ID** and organized into parent-child relationships that form a complete request tree (or directed acyclic graph). This tree reveals the full anatomy of a request: which services were called, in what order, how long each operation took, where failures occurred, and how parallelism was exploited.

Without distributed tracing, debugging issues in systems with many concurrent processes is extremely difficult. A single user request to the Prismatic Platform might involve DNS resolution, asset discovery across multiple data sources, security rating calculation, compliance assessment, database persistence, and real-time dashboard updates -- all happening across different OTP processes and potentially different [cluster](@/glossary/cluster.md) nodes. Traditional logging captures events at individual points but cannot reconstruct the causal chain connecting them. Distributed tracing solves this by threading a trace context through the entire request lifecycle.

The dominant industry standard for distributed tracing is OpenTelemetry, which defines a vendor-neutral API for creating and propagating trace context. In the Elixir ecosystem, the `:telemetry` library provides the instrumentation foundation, with OpenTelemetry libraries building the full distributed tracing story on top of it.

## Trace, Span, and Context

The three fundamental concepts of distributed tracing form a hierarchy:

| Concept | Definition | Analogy |
|---------|-----------|---------|
| **Trace** | Complete record of a request's journey through the system | A detective's complete case file |
| **Span** | Single named operation within a trace, with start/end time | One step in the investigation |
| **Span Context** | Trace ID + Span ID + flags propagated between operations | The case reference number passed between detectives |

```
Trace: assess_domain("example.com")
|
+-- Span: discover_assets (120ms)
|   +-- Span: dns_resolution (15ms)
|   +-- Span: certificate_fetch (45ms)
|   +-- Span: subdomain_enum (60ms)
|
+-- Span: rate_assets (80ms)
|   +-- Span: vulnerability_scan (50ms)
|   +-- Span: config_analysis (30ms)
|
+-- Span: compliance_check (40ms)
|   +-- Span: nis2_assessment (25ms)
|   +-- Span: zkb_assessment (15ms)
|
+-- Span: store_results (20ms)
    +-- Span: ecto_insert (18ms)
```

## Telemetry-Based Tracing in Elixir

Elixir's `:telemetry` library provides the foundation for tracing through span events:

```elixir
defmodule AssetDiscovery do
  @spec discover(String.t()) :: {:ok, list()} | {:error, term()}
  def discover(domain) do
    metadata = %{domain: domain, source: :asset_discovery}

    :telemetry.span(
      [:prismatic, :asset_discovery, :discover],
      metadata,
      fn ->
        case do_discover(domain) do
          {:ok, assets} = result ->
            {result, Map.put(metadata, :asset_count, length(assets))}

          {:error, _} = error ->
            {error, Map.put(metadata, :error, true)}
        end
      end
    )
  end
end

# Telemetry handler that captures spans for trace visualization
defmodule TraceHandler do
  def handle_event(
        [:prismatic, :asset_discovery, :discover, :stop],
        %{duration: duration},
        metadata,
        _config
      ) do
    Logger.info("Asset discovery completed",
      domain: metadata.domain,
      duration_ms: System.convert_time_unit(duration, :native, :millisecond),
      asset_count: Map.get(metadata, :asset_count, 0),
      trace_id: metadata[:trace_id]
    )
  end
end
```

## Span Attributes and Metadata

Spans carry rich metadata that enables filtering, grouping, and analysis:

| Attribute Category | Examples | Analysis Use |
|-------------------|----------|-------------|
| **Identity** | `trace_id`, `span_id`, `parent_span_id` | Reconstructing request tree |
| **Timing** | `start_time`, `end_time`, `duration` | Latency analysis, SLA monitoring |
| **Status** | `ok`, `error`, `timeout` | Error rate tracking |
| **Source** | `service`, `module`, `function` | Service dependency mapping |
| **Business** | `domain`, `agent_name`, `quality_score` | Domain-specific analysis |
| **Infrastructure** | `node`, `pid`, `scheduler_id` | Resource utilization tracking |

## Context Propagation

Trace context must be propagated across process boundaries for end-to-end visibility. In BEAM systems, this means propagating through message passing, task spawning, and GenServer calls:

```elixir
defmodule TracedTaskRunner do
  @doc """
  Spawns a task that inherits the current trace context,
  ensuring child spans link back to the parent trace.
  """
  def run_traced(fun) do
    # Capture current trace context before spawning
    trace_ctx = get_trace_context()

    Task.async(fn ->
      # Restore trace context in the new process
      set_trace_context(trace_ctx)
      fun.()
    end)
  end

  defp get_trace_context do
    %{
      trace_id: Logger.metadata()[:trace_id],
      parent_span_id: Logger.metadata()[:span_id],
      request_id: Logger.metadata()[:request_id]
    }
  end

  defp set_trace_context(ctx) do
    Logger.metadata(
      trace_id: ctx.trace_id,
      parent_span_id: ctx.parent_span_id,
      request_id: ctx.request_id
    )
  end
end
```

## Implementation in Prismatic Platform

The Prismatic Platform implements distributed tracing through Elixir telemetry spans, providing end-to-end visibility across its 89 umbrella applications:

- **Agent Execution Traces**: Each [agent](@/glossary/agent.md) execution emits telemetry spans under `[:prismatic_agents, :execute, ...]`. Spans include agent name, tier, task type, and duration, enabling per-agent performance analysis.
- **Storage Adapter Traces**: Every storage operation ([Ecto](@/glossary/ecto.md), ETS, Meilisearch, KuzuDB) emits span events with query details and timing, revealing storage layer performance characteristics.
- **Quality Gate Traces**: Quality checks emit spans for each domain check (Dialyzer, Credo, compilation, typespecs), enabling identification of slow quality gates.
- **API Request Traces**: The [REST API](@/glossary/rest-api.md) dispatches requests through a traced pipeline: authentication, endpoint resolution, parameter validation, function dispatch, and response formatting each produce spans.
- **SessionLifecycle Hooks**: The SessionLifecycle GenServer propagates session context through hook chains, enabling end-to-end trace reconstruction from API request through agent execution to storage write.
- **[Broadway](@/glossary/broadway.md) Pipeline Traces**: Data pipeline processing emits spans for each stage (producer, processor, batcher), revealing pipeline throughput and bottleneck locations.
- **Cross-Node Traces**: In [clustered](@/glossary/cluster.md) deployments, trace context propagates through distributed Erlang messages, maintaining end-to-end visibility across nodes.

## Tracing vs. Logging vs. Metrics

| Aspect | Distributed Tracing | [Structured Logging](@/glossary/structured-logging.md) | [Metrics](@/glossary/metrics.md) |
|--------|-------------------|-------------------|---------|
| **Granularity** | Per-request path | Per-event | Aggregated over time |
| **Cardinality** | High (unique trace per request) | High (event per occurrence) | Low (predefined metric names) |
| **Storage Cost** | High (full span trees) | Medium (text/JSON entries) | Low (numeric time series) |
| **Query Pattern** | "Show me request X's full path" | "Show me errors in module Y" | "What is p99 latency?" |
| **Best For** | Debugging specific requests | Understanding event sequences | Alerting and trend analysis |
| **Retention** | Days to weeks | Days to months | Months to years |

## Sampling Strategies

In high-traffic systems, tracing every request is prohibitively expensive. Sampling strategies balance visibility with resource consumption:

| Strategy | Description | Use Case |
|----------|-------------|----------|
| **Head-based** | Decide at request entry whether to trace | Simple, predictable overhead |
| **Tail-based** | Decide after completion (keep errors, slow requests) | Captures interesting requests, higher overhead |
| **Rate-based** | Trace N requests per second | Predictable resource usage |
| **Priority-based** | Always trace high-priority operations | Ensures visibility for critical paths |
| **Debug flag** | Trace when debug header is present | On-demand deep debugging |

## Best Practices

**Propagate Context Across Boundaries**: Explicitly propagate trace context through Task spawns, GenServer calls, and message passing. BEAM processes do not inherit trace context automatically.

**Use Tail-Based Sampling**: For production deployments, use tail-based sampling that retains traces for errors and slow requests while sampling normal requests at a configurable rate. This ensures interesting traces are always available for investigation.

**Include Business Metadata**: Attach domain-specific attributes (agent name, domain, quality score) to spans alongside infrastructure metadata. Business context is essential for diagnosing domain-level issues.

**Correlate with Logs and Metrics**: Include trace_id and span_id in structured log entries so that log searches can link directly to trace visualizations, and vice versa.

## Use Cases

- **Latency Debugging**: Identifying which stage of a multi-step operation (asset discovery, enrichment, storage, notification) is causing elevated response times
- **Error Root Cause Analysis**: Tracing a failed API request through endpoint dispatch, parameter validation, function execution, and storage to identify the exact failure point
- **Dependency Mapping**: Visualizing which umbrella applications and external services participate in handling specific request types
- **Performance Optimization**: Identifying parallelization opportunities by analyzing span trees for sequential operations that could execute concurrently
- **Cross-Node Debugging**: Tracking requests that span multiple cluster nodes in distributed deployments

## Related Concepts

- [Observability](@/glossary/observability.md) - Tracing is one of the three observability pillars
- [Structured Logging](@/glossary/structured-logging.md) - Logs enriched with trace IDs for correlation
- [Metrics](@/glossary/metrics.md) - Complementary numeric measurements for aggregate analysis
- [Distributed System](@/glossary/distributed-system.md) - Systems where tracing provides cross-node visibility
- [Cluster](@/glossary/cluster.md) - BEAM clusters where trace context propagates across nodes
- [Broadway](@/glossary/broadway.md) - Data pipelines with per-stage span instrumentation
- [Ecto](@/glossary/ecto.md) - Database queries with traced execution spans
- [REST API](@/glossary/rest-api.md) - API layer where traces originate from incoming requests
- [Process Isolation](@/glossary/process-isolation.md) - Process boundaries requiring explicit context propagation
- [PubSub](@/glossary/pubsub.md) - Event distribution requiring trace context propagation

## See Also

- [Architecture](@/architecture/_index.md) - Platform tracing and observability architecture
- [Technologies](@/technologies/_index.md) - Telemetry library and OpenTelemetry integration
- [Capabilities](@/capabilities/_index.md) - Diagnostic and debugging capabilities

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)