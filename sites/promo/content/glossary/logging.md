+++
title = "Logging"
weight = 50
[extra]
description = "Logging is the systematic practice of recording events, state changes, and diagnostic information from a running system into persistent, searchable records that support debugging, auditing, monitoring, and incident response"
category = "platform"
related_terms = ["log-level", "audit-logging", "profiling", "telemetry", "kpi"]
tags = ["glossary", "logging", "observability", "debugging", "audit-trail", "structured-logging", "monitoring"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "11 min"
difficulty = "beginner"
quality_score = 86
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Structured logging with metadata-rich entries enables the Prismatic Platform to maintain full operational visibility across 115 umbrella apps while enforcing clean production output"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["logging", "structured logging", "application logs", "log management", "observability", "diagnostic logging", "event recording", "log aggregation"]
image = "/images/sections/glossary.png"
image_alt = "Logging - Prismatic Platform"
word_count = 930
see_also = ["capabilities", "architecture", "audit-logging"]
+++

## Definition

Logging is the practice of recording timestamped, categorized events from a running software system into durable storage for later analysis. Unlike metrics (which aggregate numerical measurements) and traces (which follow individual requests through services), logs capture discrete events with arbitrary detail: error messages, state transitions, business events, security incidents, and diagnostic information. Together, logs, metrics, and traces form the three pillars of observability.

Effective logging balances completeness (recording enough information to diagnose any issue) with noise reduction (not overwhelming operators with irrelevant detail). This balance is achieved through log levels (severity-based filtering), structured metadata (machine-parseable context), and selective verbosity (detailed logging in critical paths, minimal logging in hot paths).

## Technical Deep Dive

Modern logging has evolved from unstructured text (`"Error processing request"`) to structured events (`{timestamp: "...", level: "error", module: "RequestHandler", request_id: "abc-123", error: "timeout", duration_ms: 5001}`). Structured logs enable automated analysis: log aggregation systems can index, search, filter, and alert on any metadata field without regex parsing.

In the BEAM ecosystem, Elixir's Logger is built on Erlang's `:logger` (OTP 21+), which provides: asynchronous message passing to avoid blocking application processes, configurable handlers with independent formatting and filtering, per-process metadata propagation, and compile-time message purging for zero-overhead suppression of low-severity levels. The asynchronous design is critical -- a logging call that blocks the caller can create cascading latency during high-load conditions, turning an observability tool into a performance liability.

Log rotation, retention, and aggregation are operational concerns. In containerized deployments (Docker, Fly.io), applications log to stdout/stderr, and the container runtime routes logs to centralized aggregation (ELK stack, Loki, CloudWatch). This separation of concerns -- application produces, infrastructure routes -- simplifies application code and enables infrastructure-level log management policies.

## Usage in Prismatic Platform

The Prismatic Platform uses Elixir Logger across all 115 umbrella apps with consistent configuration. Production logging is set to `:warning` level, ensuring clean output that surfaces only actionable conditions. The platform's Clean Run policy explicitly prohibits info/debug log noise in production -- violations are caught by the quality gates and blocked by pre-commit hooks.

Every OSINT tool execution, DD pipeline run, and agent coordination event generates structured log entries with correlation metadata: execution IDs, tool slugs, entity IDs, and session contexts. The PubSub system broadcasts events on topic-specific channels (`"dd:pipeline"`, `"osint:execution"`), and log entries include the PubSub topic for cross-reference. Audit logging for security-sensitive operations (authentication, authorization, data access) uses a separate, immutable log stream with tamper-evident checksums.

## Code Examples

```elixir
defmodule PrismaticDd.Pipeline.Logger do
  @moduledoc "Structured logging for DD pipeline operations."

  require Logger

  @spec log_fetch_start(String.t(), String.t()) :: :ok
  def log_fetch_start(source_slug, run_id) do
    Logger.metadata(pipeline: :dd, source: source_slug, run_id: run_id)

    Logger.info("DD fetch phase starting",
      phase: :fetch,
      source: source_slug,
      run_id: run_id
    )
  end

  @spec log_fetch_complete(String.t(), non_neg_integer(), non_neg_integer()) :: :ok
  def log_fetch_complete(run_id, record_count, duration_ms) do
    Logger.info("DD fetch phase completed",
      run_id: run_id,
      records_fetched: record_count,
      duration_ms: duration_ms
    )
  end

  @spec log_load_error(String.t(), term()) :: :ok
  def log_load_error(run_id, reason) do
    Logger.error("DD load phase failed",
      run_id: run_id,
      error: inspect(reason),
      phase: :load
    )
  end
end

# Custom Logger backend for JSON-formatted output
defmodule PrismaticWeb.Logger.JSONFormatter do
  @moduledoc "Formats log entries as JSON for aggregation systems."

  @spec format(Logger.level(), Logger.message(), Logger.Formatter.time(), keyword()) :: IO.chardata()
  def format(level, message, timestamp, metadata) do
    entry = %{
      timestamp: format_timestamp(timestamp),
      level: level,
      message: IO.chardata_to_string(message),
      metadata: Map.new(metadata)
    }

    [Jason.encode_to_iodata!(entry), "\n"]
  rescue
    _ -> "#{inspect({level, message, metadata})}\n"
  end

  defp format_timestamp({date, {h, m, s, ms}}) do
    NaiveDateTime.from_erl!({date, {h, m, s}})
    |> NaiveDateTime.add(ms, :millisecond)
    |> NaiveDateTime.to_iso8601()
  end
end
```

## Best Practices

Always use structured logging with metadata rather than string interpolation for machine-parseable output. Attach correlation IDs (request ID, execution ID) at the process level via `Logger.metadata/1` so all downstream log calls include context automatically. Never log sensitive data (passwords, API keys, PII) -- use redaction filters in Logger backends. Set compile-time purge levels appropriately per environment to eliminate overhead from suppressed log calls. Use separate log streams for audit logging (immutable, retained long-term) and diagnostic logging (rotated, short retention). Test that critical error paths actually produce log entries as part of integration tests.

## Related Terms

- [Log Level](@/glossary/log-level.md) -- severity classification for log filtering
- **Profiling** -- complementary performance analysis technique
- [KPI](@/glossary/kpi.md) -- metrics that may be derived from log analysis

## See Also

- [Architecture](/architecture/) -- observability architecture
- [Capabilities](/capabilities/) -- monitoring and logging capabilities

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
