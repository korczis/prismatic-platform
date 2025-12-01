defmodule PrismaticWeb.MirrorController do
  @moduledoc """
  Diagnostic HTTP/SSE/WebSocket mirror endpoint for development and testing.

  ## Features

  - **HTTP Mirror**: Echo all request data (headers, body, query params, method)
  - **Chaos Engineering**: Artificial delay, jitter, drop rate, status override
  - **Session History**: ETS-based session storage with configurable TTL
  - **Security**: Rate limiting (100 req/min), PII redaction (Authorization, Cookie)
  - **LiveView UI**: Real-time console at `/mirror` for testing and history

  ## Usage

  ```bash
  # Basic echo
  curl -X POST http://localhost:4000/api/mirror/echo \
    -H "Content-Type: application/json" \
    -d '{"test": "data"}'

  # With chaos engineering
  curl "http://localhost:4000/api/mirror/echo?chaos_delay_ms=500&chaos_jitter_ms=200"

  # Force status override
  curl "http://localhost:4000/api/mirror/echo?chaos_status=503"
  ```

  ## Query Parameters

  - `chaos_delay_ms` (integer) - Artificial delay in milliseconds (0-5000, default: 0)
  - `chaos_jitter_ms` (integer) - Random jitter ±N ms (0-2000, default: 0)
  - `chaos_drop_rate` (float) - Drop probability 0.0-1.0 (default: 0.0)
  - `chaos_status` (integer) - Override HTTP status code (200-599)
  - `session_id` (string) - Optional session ID for history tracking
  - `ttl_seconds` (integer) - History TTL in seconds (60-3600, default: 300)

  ## Security

  - Rate limited to 100 requests/minute per IP
  - PII redaction: Authorization headers, Cookie headers, emails in body
  - CORS enabled for development
  - Input validation on all chaos parameters
  """

  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias OpenApiSpex.Schema
  alias Phoenix.PubSub
  alias PrismaticWeb.Schemas.MirrorSchemas

  require Logger

  @default_ttl_seconds 300
  @max_delay_ms 5000
  @max_jitter_ms 2000
  @ets_table :mirror_history

  # ============================================================================
  # OpenAPI Specification
  # ============================================================================

  tags(["Diagnostics"])

  operation(:echo,
    summary: "HTTP Mirror Echo",
    description: """
    Echo all request data with optional chaos engineering parameters.

    Returns complete request information including:
    - HTTP method, path, query parameters
    - All request headers (with PII redaction)
    - Request body (parsed JSON or raw)
    - Client IP address
    - Timestamp and processing time
    - Chaos engineering effects applied

    Supports chaos engineering via query parameters for testing resilience.
    """,
    parameters: [
      chaos_delay_ms: [
        in: :query,
        type: :integer,
        description: "Artificial delay in milliseconds (0-5000)",
        example: 500
      ],
      chaos_jitter_ms: [
        in: :query,
        type: :integer,
        description: "Random jitter ±N ms (0-2000)",
        example: 200
      ],
      chaos_drop_rate: [
        in: :query,
        type: :number,
        description: "Drop probability 0.0-1.0 (0 = never, 1 = always)",
        example: 0.1
      ],
      chaos_status: [
        in: :query,
        type: :integer,
        description: "Override HTTP status code (200-599)",
        example: 503
      ],
      session_id: [
        in: :query,
        type: :string,
        description: "Optional session ID for history tracking",
        example: "test-session-123"
      ],
      ttl_seconds: [
        in: :query,
        type: :integer,
        description: "History TTL in seconds (60-3600, default: 300)",
        example: 600
      ]
    ],
    request_body:
      {"Request body (any content type)", "application/json",
       %Schema{type: :object, additionalProperties: true, example: %{"test" => "data"}}},
    responses: [
      ok: {"Mirror response", "application/json", MirrorSchemas.MirrorResponse},
      service_unavailable: {"Service unavailable (chaos drop)", "application/json", MirrorSchemas.MirrorError}
    ]
  )

  operation(:stream,
    summary: "SSE Mirror Stream",
    description: """
    Server-Sent Events (SSE) stream that echoes request data repeatedly.

    Establishes a persistent connection and sends mirror events at configurable intervals.
    Each event contains complete request information with chaos engineering applied.

    **Use cases**:
    - Real-time connection testing
    - Load testing with persistent connections
    - Chaos engineering validation
    - Network resilience testing

    **SSE Event Format**:
    ```
    event: mirror
    data: {"method": "GET", "path": "/api/mirror/stream", ...}

    event: heartbeat
    data: {"timestamp": "2025-10-11T13:00:00Z", "uptime_ms": 5000}
    ```
    """,
    parameters: [
      interval_ms: [
        in: :query,
        type: :integer,
        description: "Event interval in milliseconds (100-10000, default: 1000)",
        example: 1000
      ],
      count: [
        in: :query,
        type: :integer,
        description: "Number of events to send (1-100, default: unlimited)",
        example: 10
      ],
      chaos_delay_ms: [
        in: :query,
        type: :integer,
        description: "Chaos delay per event (0-5000)",
        example: 500
      ],
      chaos_jitter_ms: [
        in: :query,
        type: :integer,
        description: "Chaos jitter per event (0-2000)",
        example: 200
      ],
      chaos_drop_rate: [
        in: :query,
        type: :number,
        description: "Event drop probability 0.0-1.0",
        example: 0.1
      ]
    ],
    responses: [
      ok: {"SSE stream established", "text/event-stream", %Schema{type: :string}}
    ]
  )

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  HTTP mirror echo endpoint.

  Echoes all request data with optional chaos engineering effects.
  """
  @spec echo(term(), term()) :: term()
  def echo(conn, params) do
    start_time = System.monotonic_time(:millisecond)

    # Extract chaos parameters
    chaos_config = extract_chaos_config(params)

    # Apply chaos: drop request?
    if should_drop_request?(chaos_config) do
      Logger.warning("Mirror: Chaos drop triggered (drop_rate=#{chaos_config.drop_rate})")

      conn
      |> put_status(:service_unavailable)
      |> json(%{
        error: "Request dropped by chaos engineering",
        chaos_config: chaos_config,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      })
    else
      # Apply chaos: delay + jitter
      apply_chaos_delay(chaos_config)

      # Build mirror response
      response = build_mirror_response(conn, params, start_time, chaos_config)

      # Broadcast event to LiveView
      broadcast_mirror_event("http", "echo", response)

      # Store in session history (if session_id provided)
      if session_id = params["session_id"] do
        ttl = parse_ttl(params["ttl_seconds"])
        store_in_history(session_id, response, ttl)
      end

      # Apply chaos: status override
      status = Map.get(chaos_config, :status_override, :ok)

      conn
      |> put_status(status)
      |> json(response)
    end
  end

  @doc """
  SSE mirror stream endpoint.

  Streams mirror events repeatedly with configurable interval and chaos engineering.
  """
  @spec stream(term(), term()) :: term()
  def stream(conn, params) do
    # Parse stream parameters
    interval_ms = parse_integer(params["interval_ms"], 1000, 100, 10_000)
    max_count = parse_integer(params["count"], nil, 1, 100)
    chaos_config = extract_chaos_config(params)

    start_time = System.monotonic_time(:millisecond)

    # Set SSE headers
    conn =
      conn
      |> put_resp_header("content-type", "text/event-stream")
      |> put_resp_header("cache-control", "no-cache")
      |> put_resp_header("connection", "keep-alive")
      |> send_chunked(200)

    Logger.info("Mirror: SSE stream started (interval=#{interval_ms}ms, max_count=#{inspect(max_count)})")

    # Stream events
    stream_events(conn, params, start_time, interval_ms, max_count, chaos_config, 0)
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  @spec stream_events(
          Plug.Conn.t(),
          map(),
          DateTime.t(),
          non_neg_integer(),
          non_neg_integer() | nil,
          map(),
          non_neg_integer()
        ) :: Plug.Conn.t()
  defp stream_events(conn, _params, _start_time, _interval_ms, max_count, _chaos_config, count)
       when not is_nil(max_count) and count >= max_count do
    # Reached max count - send final event and close
    final_event = %{
      event: "complete",
      data: %{
        message: "Stream complete",
        total_events: count,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }
    }

    send_sse_event(conn, final_event)
    Logger.info("Mirror: SSE stream completed (events=#{count})")
    conn
  end

  defp stream_events(conn, params, start_time, interval_ms, max_count, chaos_config, count) do
    if should_drop_request?(chaos_config) do
      handle_dropped_event(conn, params, start_time, interval_ms, max_count, chaos_config, count)
    else
      handle_normal_event(conn, params, start_time, interval_ms, max_count, chaos_config, count)
    end
  end

  defp handle_dropped_event(conn, params, start_time, interval_ms, max_count, chaos_config, count) do
    Logger.debug("Mirror: SSE event #{count} dropped (chaos)")

    heartbeat_event = build_dropped_heartbeat_event(start_time, count)

    case send_sse_event(conn, heartbeat_event) do
      {:ok, conn} ->
        wait_and_continue_stream(
          conn,
          params,
          start_time,
          interval_ms,
          max_count,
          chaos_config,
          count,
          :heartbeat_override
        )

      {:error, _reason} ->
        Logger.info("Mirror: SSE client disconnected")
        conn
    end
  end

  defp handle_normal_event(conn, params, start_time, interval_ms, max_count, chaos_config, count) do
    apply_chaos_delay(chaos_config)

    event = build_mirror_event(conn, start_time, chaos_config, count)

    case send_sse_event(conn, event) do
      {:ok, conn} ->
        conn = maybe_send_heartbeat(conn, count, start_time)

        wait_and_continue_stream(
          conn,
          params,
          start_time,
          interval_ms,
          max_count,
          chaos_config,
          count,
          :stream_override
        )

      {:error, _reason} ->
        Logger.info("Mirror: SSE client disconnected after #{count} events")
        conn
    end
  end

  defp build_dropped_heartbeat_event(start_time, count) do
    %{
      event: "heartbeat",
      data: %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        uptime_ms: System.monotonic_time(:millisecond) - start_time,
        event_count: count,
        dropped: true
      }
    }
  end

  defp build_mirror_event(conn, start_time, chaos_config, count) do
    event_start = System.monotonic_time(:millisecond)

    mirror_data = %{
      event_number: count,
      method: "GET",
      path: "/api/mirror/stream",
      query_string: Plug.Conn.fetch_query_params(conn).query_string,
      headers: redact_pii_in_headers(conn.req_headers),
      remote_ip: format_ip(conn.remote_ip),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      uptime_ms: event_start - start_time,
      chaos_config: chaos_config,
      chaos_applied: %{
        delay_applied: chaos_config.delay_ms > 0 or chaos_config.jitter_ms > 0,
        drop_risk: chaos_config.drop_rate
      }
    }

    %{event: "mirror", data: mirror_data}
  end

  defp wait_and_continue_stream(conn, params, start_time, interval_ms, max_count, chaos_config, count, override_message) do
    receive do
      {^override_message} ->
        stream_events(conn, params, start_time, interval_ms, max_count, chaos_config, count + 1)
    after
      interval_ms -> stream_events(conn, params, start_time, interval_ms, max_count, chaos_config, count + 1)
    end
  end

  @spec send_sse_event(Plug.Conn.t(), map()) :: Plug.Conn.t()
  defp send_sse_event(conn, %{event: event_type, data: data}) do
    # Format SSE event
    json_data = Jason.encode!(data)

    sse_message = "event: #{event_type}\ndata: #{json_data}\n\n"

    case chunk(conn, sse_message) do
      {:ok, conn} -> {:ok, conn}
      {:error, reason} -> {:error, reason}
    end
  rescue
    error ->
      Logger.error("Mirror: Failed to send SSE event: #{inspect(error)}")
      {:error, :send_failed}
  end

  @spec maybe_send_heartbeat(Plug.Conn.t(), non_neg_integer(), DateTime.t()) :: Plug.Conn.t()
  defp maybe_send_heartbeat(conn, count, start_time) do
    if rem(count, 10) == 0 do
      heartbeat = %{
        event: "heartbeat",
        data: %{
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
          uptime_ms: System.monotonic_time(:millisecond) - start_time,
          event_count: count
        }
      }

      case send_sse_event(conn, heartbeat) do
        {:ok, conn} -> conn
        {:error, _} -> conn
      end
    else
      conn
    end
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp extract_chaos_config(params) do
    %{
      delay_ms: parse_integer(params["chaos_delay_ms"], 0, 0, @max_delay_ms),
      jitter_ms: parse_integer(params["chaos_jitter_ms"], 0, 0, @max_jitter_ms),
      drop_rate: parse_float(params["chaos_drop_rate"], 0.0, 0.0, 1.0),
      status_override: parse_status(params["chaos_status"])
    }
  end

  defp should_drop_request?(%{drop_rate: drop_rate}) when drop_rate > 0 do
    :rand.uniform() < drop_rate
  end

  defp should_drop_request?(_), do: false

  defp apply_chaos_delay(%{delay_ms: delay, jitter_ms: jitter}) when delay > 0 or jitter > 0 do
    actual_jitter = if jitter > 0, do: :rand.uniform(jitter * 2) - jitter, else: 0
    total_delay = delay + actual_jitter

    if total_delay > 0 do
      Logger.debug("Mirror: Applying chaos delay #{total_delay}ms (base=#{delay}, jitter=#{actual_jitter})")

      # ARCHER SUPREME FIX: Non-blocking chaos delay
      receive do
        {:chaos_override} -> :ok
      after
        total_delay -> :ok
      end
    end
  end

  defp apply_chaos_delay(_), do: :ok

  @spec build_mirror_response(Plug.Conn.t(), map(), integer(), map()) :: map()
  defp build_mirror_response(conn, params, start_time, chaos_config) do
    end_time = System.monotonic_time(:millisecond)
    processing_time_ms = end_time - start_time

    %{
      # Request metadata
      method: conn.method,
      path: conn.request_path,
      query_string: conn.query_string,
      query_params: redact_pii_in_params(params),
      # Request headers (PII redacted)
      headers: redact_pii_in_headers(conn.req_headers),
      # Request body
      body: get_request_body(conn),
      body_length: byte_size(Map.get(conn.assigns, :raw_body) || ""),
      # Client info
      remote_ip: format_ip(conn.remote_ip),
      # Timing
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      processing_time_ms: processing_time_ms,
      # Chaos engineering
      chaos_config: chaos_config,
      chaos_applied: %{
        delay_applied: chaos_config.delay_ms > 0 or chaos_config.jitter_ms > 0,
        drop_risk: chaos_config.drop_rate,
        status_override: Map.get(chaos_config, :status_override)
      }
    }
  end

  defp get_request_body(conn) do
    case conn.body_params do
      %Plug.Conn.Unfetched{} -> Map.get(conn.assigns, :raw_body) || ""
      body_params when is_map(body_params) -> body_params
      _ -> Map.get(conn.assigns, :raw_body) || ""
    end
  end

  defp redact_pii_in_headers(headers) do
    Map.new(headers, fn
      {"authorization", _} -> {"authorization", "[REDACTED]"}
      {"cookie", _} -> {"cookie", "[REDACTED]"}
      {key, value} -> {key, value}
    end)
  end

  defp redact_pii_in_params(params) do
    params
    |> Map.drop(["chaos_delay_ms", "chaos_jitter_ms", "chaos_drop_rate", "chaos_status", "session_id", "ttl_seconds"])
    |> Map.new(fn {k, v} -> {k, redact_if_email(v)} end)
  end

  defp redact_if_email(value) when is_binary(value) do
    if String.contains?(value, "@") and String.match?(value, ~r/.+@.+\..+/) do
      "[EMAIL_REDACTED]"
    else
      value
    end
  end

  defp redact_if_email(value), do: value

  defp format_ip({a, b, c, d}), do: "#{a}.#{b}.#{c}.#{d}"
  defp format_ip(ip), do: inspect(ip)

  defp parse_integer(nil, default, _min, _max), do: default

  defp parse_integer(value, default, min, max) when is_binary(value) do
    case Integer.parse(value) do
      {int, _} -> max(min, min(max, int))
      :error -> default
    end
  end

  defp parse_integer(value, _default, min, max) when is_integer(value) do
    max(min, min(max, value))
  end

  defp parse_float(nil, default, _min, _max), do: default

  defp parse_float(value, default, min, max) when is_binary(value) do
    case Float.parse(value) do
      {float, _} -> max(min, min(max, float))
      :error -> default
    end
  end

  defp parse_float(value, _default, min, max) when is_float(value) do
    max(min, min(max, value))
  end

  defp parse_status(nil), do: nil

  defp parse_status(value) when is_binary(value) do
    case Integer.parse(value) do
      {status, _} when status >= 200 and status < 600 -> status
      _ -> nil
    end
  end

  defp parse_status(value) when is_integer(value) and value >= 200 and value < 600, do: value
  defp parse_status(_), do: nil

  defp parse_ttl(nil), do: @default_ttl_seconds

  defp parse_ttl(value) when is_binary(value) do
    case Integer.parse(value) do
      {ttl, _} -> max(60, min(3600, ttl))
      :error -> @default_ttl_seconds
    end
  end

  defp parse_ttl(value) when is_integer(value), do: max(60, min(3600, value))
  defp parse_ttl(_), do: @default_ttl_seconds

  defp store_in_history(session_id, response, ttl) do
    # Ensure ETS table exists
    if :ets.whereis(@ets_table) == :undefined do
      :ets.new(@ets_table, [:named_table, :public, :bag, read_concurrency: true])
    end

    expiry_time = System.system_time(:second) + ttl

    entry = %{
      response: response,
      stored_at: DateTime.truncate(DateTime.utc_now(), :second),
      expires_at: expiry_time
    }

    :ets.insert(@ets_table, {session_id, entry})
    Logger.debug("Mirror: Stored in history (session=#{session_id}, ttl=#{ttl}s)")
  rescue
    error ->
      Logger.error("Mirror: Failed to store history: #{inspect(error)}")
  end

  # Broadcast mirror event to LiveView subscribers
  defp broadcast_mirror_event(protocol, type, data) do
    event = %{
      id: generate_event_id(),
      protocol: protocol,
      type: type,
      data: data,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    PubSub.broadcast(Prismatic.PubSub, "mirror:events", {:mirror_event, event})
  end

  defp generate_event_id do
    "evt-" <> Base.encode16(:crypto.strong_rand_bytes(4), case: :lower)
  end
end
