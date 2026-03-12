+++
title = "Request ID"
weight = 50

[extra]
description = "A unique identifier assigned to each incoming HTTP request, enabling end-to-end tracing, log correlation, and debugging across distributed system components."
category = "api"
related_terms = ["trace", "structured-log", "request-rate", "status-code", "session"]
tags = ["request-id", "tracing", "correlation", "http", "debugging", "observability", "logging"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "intermediate"
quality_score = 83
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Request IDs enable end-to-end tracing across the Prismatic Platform's distributed components, correlating logs from Phoenix endpoints through GenServer calls to database queries."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Request ID", "tracing", "correlation", "HTTP", "observability", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "Request ID - Prismatic Platform"
word_count = 850
see_also = ["architecture", "capabilities"]
+++

## Definition

A **request ID** is a unique identifier assigned to every incoming request at the system boundary, propagated through all downstream operations, and included in every log entry and response. It serves as the correlation key that links together all activities triggered by a single user action across multiple processes, services, and storage systems.

Phoenix generates request IDs automatically through the `Plug.RequestId` plug, which either reads an existing `x-request-id` header from the incoming request or generates a new UUID. This ID is stored in the Logger metadata and included in all log entries within that request's scope, enabling developers to filter logs for a specific request across the entire processing pipeline.

## Technical Deep Dive

Request ID propagation follows a consistent pattern across the platform. The Phoenix endpoint assigns the ID at the HTTP boundary. The ID flows into Logger metadata via `Logger.metadata(request_id: id)`. All GenServer calls, Task executions, and PubSub broadcasts initiated by the request include the ID in their metadata or message payload. Database operations log the request ID through Ecto's telemetry events.

In distributed BEAM systems, request IDs must be explicitly propagated across node boundaries because Logger metadata is process-local. When a request triggers work on a remote node (via `:rpc.call/4` or distributed GenServer calls), the request ID must be passed as an explicit parameter and re-attached to the remote process's Logger metadata.

The request ID format is typically a UUID v4 (128-bit random identifier), providing collision resistance sufficient for high-throughput systems. Some systems use structured IDs that encode timestamp and origin information, enabling chronological sorting and origin identification without additional metadata.

## Usage in Prismatic Platform

Every API request to the Prismatic API gateway (port 4004) receives a request ID that propagates through the dispatch controller, into the target module's function execution, and back in the response headers. OSINT tool executions include the originating request ID in their PubSub messages, enabling correlation between the LiveView that initiated the execution and the async Task that performs it.

The structured logging system includes request IDs in every log entry, allowing developers to reconstruct the complete processing chain for any request using a simple log filter.

## Code Examples

```elixir
defmodule PrismaticWeb.Plugs.RequestTracing do
  @moduledoc """
  Enhanced request tracing that propagates request ID
  through async operations and cross-process calls.
  """

  import Plug.Conn
  require Logger

  @behaviour Plug

  @impl true
  def init(opts), do: opts

  @impl true
  def call(conn, _opts) do
    request_id = get_req_header(conn, "x-request-id") |> List.first() || Ecto.UUID.generate()

    Logger.metadata(request_id: request_id)

    conn
    |> put_resp_header("x-request-id", request_id)
    |> assign(:request_id, request_id)
  end
end

defmodule PrismaticOsintCore.TracedExecution do
  @moduledoc """
  Executes OSINT tools with request ID propagation for tracing.
  """

  require Logger

  @spec execute_with_trace(String.t(), map(), String.t()) :: {:ok, term()} | {:error, term()}
  def execute_with_trace(tool_slug, params, request_id) do
    Logger.metadata(request_id: request_id)
    Logger.info("Starting tool execution", tool: tool_slug)

    start_time = System.monotonic_time(:millisecond)
    result = PrismaticOsintCore.ToolRegistry.execute(tool_slug, params)
    duration = System.monotonic_time(:millisecond) - start_time

    Logger.info("Tool execution complete", tool: tool_slug, duration_ms: duration)
    result
  end
end
```

## Best Practices

1. **Assign request IDs at the system boundary** -- never generate IDs deep in the call stack; the entry point owns ID creation.
2. **Propagate across async boundaries** -- explicitly pass request IDs to Tasks, GenServer calls, and PubSub messages.
3. **Include in all log entries** -- use Logger metadata to automatically attach the ID to every log line within the request scope.
4. **Return in response headers** -- clients can report issues with their request ID, enabling instant log correlation.
5. **Use UUIDs, not sequential IDs** -- sequential IDs leak information about request volume and can be predicted.

## Related Terms

- **Trace** -- the complete processing record identified by a request ID
- **Structured Log** -- log format that includes request ID as a field
- **Status Code** -- the response code accompanying the request ID in the response

## See Also

- [API Gateway](/architecture/) -- where request IDs originate
- [Observability](/capabilities/) -- the monitoring infrastructure that consumes request IDs

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
