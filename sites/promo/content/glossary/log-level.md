+++
title = "Log Level"
weight = 50
[extra]
description = "A log level is a severity classification assigned to log messages that determines their importance, visibility, and routing in a logging system, enabling operators to filter signal from noise during debugging, monitoring, and incident response"
category = "platform"
related_terms = ["logging", "profiling", "kpi", "audit-logging", "telemetry"]
tags = ["glossary", "log-level", "logging", "severity", "debugging", "monitoring", "observability", "operations"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "10 min"
difficulty = "beginner"
quality_score = 85
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Elixir's Logger levels (emergency through debug) enable Prismatic Platform to enforce clean runtime output with zero info/debug messages in production while preserving full diagnostic capability"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["log level", "logging severity", "debug level", "info level", "warning level", "error level", "log filtering", "structured logging"]
image = "/images/sections/glossary.png"
image_alt = "Log Level - Prismatic Platform"
word_count = 900
see_also = ["capabilities", "architecture", "audit-logging"]
+++

## Definition

A log level is a categorical severity label attached to each log message that indicates its importance and intended audience. Standard log levels, ordered from most to least severe, are: emergency (system unusable), alert (immediate action required), critical (critical conditions), error (error conditions), warning (potentially harmful), notice (normal but significant), info (informational), and debug (detailed diagnostic). This hierarchy enables runtime filtering: setting the log level to `warning` suppresses all `info` and `debug` messages, reducing output volume while retaining actionable signals.

Log levels serve two distinct purposes: during development, low-severity levels (debug, info) provide detailed execution traces for understanding behavior; in production, high-severity levels (warning, error, critical) surface only actionable conditions that require attention. The ability to adjust log levels at runtime -- without redeployment -- is a critical operational capability that enables detailed investigation during incidents without permanent verbosity.

## Technical Deep Dive

Elixir's built-in Logger module implements the Syslog severity scale (RFC 5424) with eight levels. Logger uses compile-time purging: log calls below a configured level are removed at compilation, producing zero runtime overhead. This means `Logger.debug/1` calls in production code cost nothing when the compile-time purge level is set to `:info` or above -- the call is literally not present in the compiled bytecode.

At runtime, Logger supports per-module level overrides via `Logger.put_module_level/2`, domain-based filtering via `:logger` metadata, and multiple backends with independent level configurations. This enables patterns like: console backend at `:warning` (quiet), file backend at `:info` (detailed), and external aggregator at `:error` (critical alerts only).

Structured logging -- where log messages carry machine-parseable metadata alongside human-readable text -- has become standard practice. In Elixir, `Logger.metadata/1` attaches key-value pairs to all subsequent log calls in the current process, enabling correlation across distributed traces without modifying individual log calls.

## Usage in Prismatic Platform

The Prismatic Platform enforces a Clean Run policy: zero runtime warnings, zero info/debug logs in production output. The `--warnings-as-errors` compilation flag ensures no Elixir warnings exist, and the Logger configuration sets production level to `:warning`. This means only actionable signals appear in production logs -- no noise from informational messages or debug traces.

During development and testing, the log level drops to `:debug`, enabling full visibility into OSINT tool execution, DD pipeline processing, and agent coordination. The OSINT tool execution pipeline uses structured metadata (tool slug, execution ID, input hash) in all log calls, enabling correlation of log entries across async PubSub-streamed results. Telemetry events (via `:telemetry`) complement logging for metrics that need aggregation rather than individual inspection.

## Code Examples

```elixir
defmodule PrismaticOsintCore.ToolExecutor do
  @moduledoc "Executes OSINT tools with structured logging at appropriate levels."

  require Logger

  @spec execute(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def execute(tool_slug, params) do
    execution_id = Ecto.UUID.generate()
    Logger.metadata(tool: tool_slug, execution_id: execution_id)

    Logger.debug("Starting OSINT tool execution with params: #{inspect(params)}")

    case do_execute(tool_slug, params) do
      {:ok, result} ->
        Logger.info("Tool execution completed successfully",
          result_count: map_size(result)
        )
        {:ok, result}

      {:error, :rate_limited} ->
        Logger.warning("Tool execution rate limited, will retry",
          tool: tool_slug,
          retry_after: 60
        )
        {:error, :rate_limited}

      {:error, reason} ->
        Logger.error("Tool execution failed",
          error: inspect(reason),
          tool: tool_slug
        )
        {:error, reason}
    end
  end

  defp do_execute(tool_slug, params) do
    # Actual execution logic delegated to registered tool module
    {:ok, %{status: :completed}}
  end
end

# Runtime log level adjustment for incident investigation
# Logger.put_module_level(PrismaticOsintCore.ToolExecutor, :debug)
```

## Best Practices

Use `:debug` for detailed execution traces useful only during development. Use `:info` for significant business events (tool execution completed, entity loaded). Use `:warning` for recoverable anomalies (rate limiting, retries, deprecation). Use `:error` for failures requiring investigation. Never use `:info` or `:debug` for conditions that occur on every request -- these become noise. Include structured metadata in all log calls for machine parseability. Set compile-time purge level to `:info` in production to eliminate debug call overhead entirely. Use `Logger.metadata/1` at process initialization to attach correlation IDs that propagate through all subsequent log calls.

## Related Terms

- [Logging](@/glossary/logging.md) -- the broader practice of recording system events
- **Profiling** -- performance analysis complementing log-based debugging
- [KPI](@/glossary/kpi.md) -- metrics derived from log analysis

## See Also

- [Architecture](/architecture/) -- observability architecture
- [Capabilities](/capabilities/) -- monitoring and logging capabilities

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
