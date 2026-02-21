+++
title = "Structured Logging"
weight = 35
[extra]
category = "quality"
description = "Logging practice using machine-parseable formats with consistent key-value metadata"
related_terms = ["observability", "distributed-tracing", "metrics", "structured-logging"]
+++

## Definition

Structured logging is the practice of emitting log entries as machine-parseable data structures -- typically JSON objects or key-value pairs -- with consistent, typed fields rather than free-form text strings. Each log entry contains standardized metadata (timestamp, severity level, source module, correlation IDs) alongside event-specific fields, enabling automated analysis, filtering, aggregation, and alerting by log management systems without the need for fragile regular expression parsing.

The distinction between structured and unstructured logging is fundamental to operational capability at scale. An unstructured log entry like `"User alice logged in from 192.168.1.1 at 2026-02-14T10:30:00Z"` contains all the relevant information but requires custom parsing logic to extract individual fields. A structured equivalent like `{"event": "user_login", "user": "alice", "ip": "192.168.1.1", "timestamp": "2026-02-14T10:30:00Z"}` makes every field directly queryable, filterable, and aggregatable without any parsing. This difference becomes critical when processing millions of log entries per hour across dozens of services.

Structured logging also enforces discipline in what gets logged and how. By defining explicit schemas for log entries, teams establish contracts about what information is available for debugging and monitoring. Fields like `request_id`, `session_id`, and `trace_id` become standard metadata that can be used to correlate events across process boundaries, nodes, and services -- bridging the gap between logging and [distributed tracing](@/glossary/distributed-tracing.md).

## Log Structure Anatomy

A well-structured log entry in an Elixir application contains several layers of information:

| Field Category | Examples | Purpose |
|---------------|----------|---------|
| **Timestamp** | `timestamp`, `utc_time` | When the event occurred (microsecond precision) |
| **Severity** | `level` (debug, info, warning, error) | Event importance for filtering and alerting |
| **Source** | `module`, `function`, `line` | Where in the code the event originated |
| **Correlation** | `request_id`, `session_id`, `trace_id` | Linking related events across boundaries |
| **Domain** | `agent_name`, `domain`, `quality_score` | Business context for the event |
| **Event** | `event`, `action`, `status` | What happened |
| **Payload** | `params`, `result`, `error` | Event-specific data |

## Elixir Logger Configuration

Elixir's built-in Logger supports structured metadata natively:

```elixir
# Application-level Logger configuration
config :logger, :console,
  format: {LogFormatter, :format},
  metadata: [:request_id, :session_id, :agent_name, :domain, :trace_id]

# Custom JSON formatter for structured output
defmodule LogFormatter do
  @spec format(Logger.level(), Logger.message(), Logger.Formatter.time(), keyword()) ::
          IO.chardata()
  def format(level, message, timestamp, metadata) do
    entry = %{
      timestamp: format_timestamp(timestamp),
      level: level,
      message: IO.chardata_to_string(message),
      module: Keyword.get(metadata, :module),
      function: Keyword.get(metadata, :function),
      line: Keyword.get(metadata, :line),
      request_id: Keyword.get(metadata, :request_id),
      session_id: Keyword.get(metadata, :session_id),
      agent_name: Keyword.get(metadata, :agent_name),
      node: node()
    }

    [Jason.encode_to_iodata!(entry), "\n"]
  rescue
    _ -> [inspect({level, message, metadata}), "\n"]
  end
end
```

### Setting Metadata in Context

```elixir
defmodule AgentExecutor do
  require Logger

  def execute(agent_spec) do
    # Set metadata that persists for all log calls in this process
    Logger.metadata(
      agent_name: agent_spec.name,
      agent_tier: agent_spec.tier,
      session_id: agent_spec.session_id
    )

    Logger.info("Agent execution started",
      task: agent_spec.task,
      priority: agent_spec.priority
    )

    case run_agent(agent_spec) do
      {:ok, result} ->
        Logger.info("Agent execution completed",
          duration_ms: result.duration_ms,
          findings_count: length(result.findings)
        )
        {:ok, result}

      {:error, reason} ->
        Logger.error("Agent execution failed",
          error: inspect(reason),
          retry_count: agent_spec.retry_count
        )
        {:error, reason}
    end
  end
end
```

## Process-Local Metadata

One of Elixir Logger's most powerful features is process-local metadata. Because each [BEAM](@/glossary/beam.md) process has its own isolated memory space, Logger metadata set in one process does not affect any other process. This property enables clean contextual logging without global state pollution:

```elixir
defmodule PrismaticWeb.RequestContext do
  @moduledoc """
  Sets structured logging context for the duration of an HTTP request.
  All log entries within this process automatically include request metadata.
  """

  import Plug.Conn
  require Logger

  def init(opts), do: opts

  def call(conn, _opts) do
    request_id = get_resp_header(conn, "x-request-id") |> List.first()

    Logger.metadata(
      request_id: request_id,
      remote_ip: conn.remote_ip |> :inet.ntoa() |> to_string(),
      method: conn.method,
      path: conn.request_path
    )

    conn
  end
end
```

When a [Plug](@/glossary/plug.md) sets metadata early in the request pipeline, every subsequent log call within that process -- through controllers, business logic, storage adapters, and error handlers -- automatically includes the request context. This is how a single `request_id` can appear in every log entry for a given HTTP request without passing it explicitly through every function call.

### Cross-Process Metadata Propagation

The process isolation that makes Logger metadata clean also creates a challenge: when work is delegated to other processes (via `Task.async`, `GenServer.call`, or message passing), the metadata does not automatically propagate. This must be handled explicitly:

```elixir
defmodule TracedTask do
  require Logger

  @doc """
  Spawns a task that inherits the parent's Logger metadata,
  ensuring log correlation across process boundaries.
  """
  def async(fun) do
    parent_metadata = Logger.metadata()

    Task.async(fn ->
      Logger.metadata(parent_metadata)
      fun.()
    end)
  end
end
```

## Log Levels and Usage Guidelines

| Level | Purpose | Examples | Alerting |
|-------|---------|----------|----------|
| **`:debug`** | Detailed diagnostic information | Function entry/exit, variable values, query plans | Never |
| **`:info`** | Normal operational events | Agent started, scan completed, user logged in | Optional dashboards |
| **`:warning`** | Unexpected but handled conditions | Retry triggered, cache miss, deprecated API used | Monitor trends |
| **`:error`** | Failures requiring attention | Database connection lost, agent crash, validation failure | Immediate alert |

### Log Level Configuration

```elixir
# config/config.exs -- base configuration
config :logger, level: :info

# config/dev.exs -- verbose for development
config :logger, level: :debug

# config/prod.exs -- only important events
config :logger, level: :info

# Per-module level override (runtime)
Logger.configure(level: :warning)

# Compile-time purge of debug logs from production builds
config :logger, compile_time_purge_matching: [
  [level_lower_than: :info]
]
```

The compile-time purge is particularly important for performance. When configured, the Elixir compiler removes debug log calls entirely from the compiled bytecode, ensuring zero runtime overhead from debug logging in production builds.

## Implementation in Prismatic Platform

The Prismatic Platform uses Elixir's Logger with structured metadata across all 89 umbrella applications. The logging architecture is designed to support the platform's [observability](@/glossary/observability.md) requirements while maintaining the zero-warning quality standard:

- **Uniform Schema**: All apps emit logs with consistent metadata fields (`module`, `function`, `line`, `request_id`, `session_id`), enabling cross-app log correlation.
- **Agent Context**: Agent execution logs include `agent_name`, `agent_tier`, and `task_id` metadata, enabling per-agent log filtering and analysis.
- **Quality Gate Logging**: Quality checks log their domain, check name, and result status, feeding into the Quality DNA trend analysis system.
- **Telemetry Integration**: [Telemetry](@/glossary/observability.md) events are bridged to structured logs through telemetry handlers, ensuring that metric events also appear in the log stream with full context.
- **Zero-Warning Policy**: The platform treats compilation warnings as errors (`--warnings-as-errors`), keeping runtime logs free of noise. Only meaningful operational events appear in production logs.
- **Session Lifecycle**: The SessionLifecycle GenServer logs each hook execution with timing data and status, providing a structured trace of session operations.
- **[Distributed Tracing](@/glossary/distributed-tracing.md) Correlation**: Trace IDs from telemetry spans are included in log metadata, enabling seamless navigation between log entries and trace visualizations.

## Structured Logging vs. Unstructured Logging

| Aspect | Structured Logging | Unstructured Logging |
|--------|-------------------|---------------------|
| **Format** | JSON / key-value pairs | Free-form text strings |
| **Querying** | Direct field access (`level: error AND agent: scanner`) | Regex patterns (fragile, slow) |
| **Aggregation** | Group by any field, compute statistics | Manual parsing required |
| **Schema Evolution** | Add fields without breaking consumers | Any change may break parsers |
| **Storage Efficiency** | Compressible columnar storage | Text compression only |
| **Alerting** | Field-based rules | Pattern-based rules |
| **Cross-Service Correlation** | Shared field names (request_id, trace_id) | Hope that formats align |

## Log Pipeline Architecture

```
Application Code
    |
    v
Elixir Logger (process-local metadata)
    |
    v
Logger Backend (JSON formatter)
    |
    v
Log Aggregator (stdout -> container runtime)
    |
    v
Log Management System (indexing, search, alerting)
    |
    v
Dashboards & Alerts
```

## Log Rotation and Retention

In production environments, log management extends beyond formatting to include rotation, retention, and archival strategies:

| Concern | Strategy | Configuration |
|---------|----------|---------------|
| **Rotation** | Size-based or time-based file rotation | Container runtime handles stdout rotation |
| **Retention** | Keep recent logs for debugging, archive old logs | 7 days hot, 30 days warm, 1 year cold |
| **Compression** | Compress archived logs for storage efficiency | gzip or zstd compression on rotation |
| **Sampling** | Reduce debug log volume in high-traffic scenarios | Rate-limit debug entries per module |
| **Redaction** | Remove sensitive data before storage | PII scrubbing in Logger backend |

## Sensitive Data Handling

Structured logging requires careful attention to data sensitivity. Log entries must never contain credentials, personally identifiable information (PII), or other sensitive data:

```elixir
defmodule SafeLogger do
  require Logger

  @sensitive_keys [:password, :token, :secret, :api_key, :credit_card]

  @doc "Log with automatic redaction of sensitive fields"
  def info(message, metadata \\ []) do
    Logger.info(message, redact(metadata))
  end

  defp redact(metadata) do
    Enum.map(metadata, fn
      {key, _value} when key in @sensitive_keys -> {key, "[REDACTED]"}
      pair -> pair
    end)
  end
end
```

## Anti-Patterns

| Anti-Pattern | Problem | Solution |
|-------------|---------|----------|
| **String interpolation in logs** | `Logger.info("User #{user_id} action")` defeats structure | Use metadata: `Logger.info("User action", user_id: user_id)` |
| **Logging sensitive data** | PII, credentials in log entries | Scrub sensitive fields; use allowlists |
| **Excessive debug logging** | High-volume debug logs in production | Use `Logger.debug` (disabled in prod by default) |
| **Missing correlation IDs** | Cannot trace request across processes | Set `request_id` in Plug pipeline; propagate via metadata |
| **Inconsistent field names** | `user_id` in one app, `userId` in another | Enforce naming convention via shared Logger config |
| **Exception as string** | `Logger.error("Error: #{inspect(e)}")` loses structure | Use `Logger.error(Exception.message(e), stacktrace: ...)` |

## Best Practices

**Use Metadata, Not String Interpolation**: Always pass contextual data as Logger metadata keywords rather than interpolating into the message string. This preserves queryability and enables automated analysis. The message should describe what happened; metadata should describe the context.

**Set Metadata Early in the Pipeline**: In HTTP request processing, set `request_id`, `trace_id`, and other correlation metadata at the earliest [Plug](@/glossary/plug.md) in the pipeline. All downstream log entries will automatically include this context.

**Propagate Metadata Across Process Boundaries**: When spawning Tasks or making GenServer calls, explicitly capture and restore Logger metadata in the child process. This ensures log correlation works across the concurrent process model.

**Use Compile-Time Log Purging**: Configure `compile_time_purge_matching` to remove debug-level log calls from production bytecode. This eliminates the runtime overhead of evaluating debug log arguments even when the log level would filter them out.

## Related Terms

- [Observability](@/glossary/observability.md) - Logging is one of the three observability pillars
- [Distributed Tracing](@/glossary/distributed-tracing.md) - Trace IDs embedded in structured log entries for correlation
- [Metrics](@/glossary/metrics.md) - Complementary numeric measurements alongside structured logs
- [Clean Run](@/glossary/clean-run.md) - Zero-warning compilation enabling clean runtime log output
- [Stream Processing](@/glossary/stream-processing.md) - Processing log streams in real-time
- [Plug](@/glossary/plug.md) - HTTP middleware that injects request_id into Logger metadata
- [Broadway](@/glossary/broadway.md) - Pipeline stages with structured logging at each processing step
- [Ecto](@/glossary/ecto.md) - Database query logging with structured timing and parameter metadata
- [Phoenix](@/glossary/phoenix.md) - Web framework with built-in structured request logging
- [Redis](@/glossary/redis.md) - Potential log buffering layer for high-throughput scenarios

## See Also

- [Architecture](@/architecture/_index.md) - Platform logging and observability architecture
- [Technologies](@/technologies/_index.md) - Elixir Logger and telemetry configuration
- [Capabilities](@/capabilities/_index.md) - Operational visibility capabilities

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)