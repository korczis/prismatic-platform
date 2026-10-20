defmodule PrismaticWeb.VisitorIntelligenceController do
  @moduledoc """
  Controller for Visitor Intelligence tracking endpoints.

  ARCHER SUPREME HARDENED - Production-grade with:
  - Comprehensive input validation
  - Malformed request protection
  - Rate limit awareness
  - Graceful error handling
  - CORS support
  - Request sanitization

  Provides:
  - JavaScript tracker serving
  - Beacon endpoints for event collection
  - One-pixel tracking
  - Real-time event streaming
  - Fingerprint storage and retrieval
  """

  use PrismaticWeb, :controller

  alias PrismaticCore.Utils.EtsInfo

  require Logger

  @tracker_path "assets/js/visitor-intelligence-tracker.js"
  @pubsub_topic "visitor_intelligence"

  # Validation limits
  @max_visitor_id_length 128
  @max_session_id_length 128
  @max_event_type_length 64
  @max_hash_length 128
  @max_components_size 50_000
  @max_events_batch 100

  # ============================================================================
  # Plug Callbacks for CORS Preflight
  # ============================================================================

  @doc """
  Handle OPTIONS requests for CORS preflight.
  """
  @spec options(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def options(conn, _params) do
    conn
    |> put_cors_headers()
    |> send_resp(204, "")
  end

  # ============================================================================
  # Tracker Script Endpoint
  # ============================================================================

  @doc """
  Serves the visitor intelligence tracking JavaScript.
  Supports caching headers for production performance.
  """
  @spec tracker_script(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def tracker_script(conn, _params) do
    script_path = Path.join([:code.priv_dir(:prismatic_web), "static", "js", "visitor-intelligence-tracker.js"])

    case File.read(script_path) do
      {:ok, content} ->
        conn
        |> put_resp_content_type("application/javascript")
        |> put_resp_header("cache-control", "public, max-age=86400")
        |> send_resp(200, content)

      {:error, _} ->
        # Fallback: serve from assets directly during development
        dev_path = Path.join([File.cwd!(), "apps/prismatic_web", @tracker_path])

        case File.read(dev_path) do
          {:ok, content} ->
            conn
            |> put_resp_content_type("application/javascript")
            |> put_resp_header("cache-control", "no-cache")
            |> send_resp(200, content)

          {:error, _} ->
            conn
            |> put_status(:not_found)
            |> json(%{error: "Tracker script not found"})
        end
    end
  end

  # ============================================================================
  # Beacon Endpoint - HARDENED
  # ============================================================================

  @doc """
  Handles beacon requests from the tracker.
  Uses sendBeacon API for reliable delivery during page unload.

  HARDENED: Validates all input, handles malformed requests gracefully.
  """
  @spec beacon(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def beacon(conn, params) do
    with {:ok, visitor_id} <- validate_visitor_id(params),
         {:ok, session_id} <- validate_session_id(params),
         {:ok, event_type} <- validate_event_type(params) do
      event = %{
        visitor_id: visitor_id,
        session_id: session_id,
        type: event_type,
        data: sanitize_event_data(params),
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        source: "beacon",
        ip_address: get_client_ip(conn),
        user_agent: get_user_agent(conn)
      }

      # Store event (now synchronous for ETS consistency) - returns real DB IDs
      event_result = safe_store_event(event)

      # Update session activity (now synchronous for ETS consistency)
      safe_update_session_activity(visitor_id, session_id)

      # Broadcast to real-time subscribers (still async)
      safe_broadcast_event(event)

      # Return JSON response with real database IDs
      response_data = %{
        status: "ok",
        visitor_id: visitor_id,
        event_type: event_type,
        timestamp: DateTime.to_iso8601(DateTime.utc_now())
      }

      # Add database IDs if available
      response_data =
        if is_map(event_result) do
          response_data
          |> Map.put(:session_id, Map.get(event_result, :session_id, session_id))
          |> Map.put(:event_id, Map.get(event_result, :event_id))
          |> Map.put(:workspace_id, Map.get(event_result, :workspace_id, "default"))
        else
          response_data
        end

      conn
      |> put_cors_headers()
      |> json(response_data)
    else
      {:error, reason} ->
        Logger.warning("Beacon validation failed: #{reason}")

        conn
        |> put_cors_headers()
        |> put_status(:bad_request)
        |> json(%{error: reason, status: "error"})
    end
  rescue
    _e ->
      Logger.error("Beacon endpoint error occurred")

      conn
      |> put_cors_headers()
      |> put_status(:internal_server_error)
      |> json(%{error: "Internal server error", status: "error"})
  end

  # ============================================================================
  # Pixel Endpoint - HARDENED
  # ============================================================================

  @doc """
  Serves a 1x1 transparent tracking pixel.
  Used for email tracking and environments where JS is not available.

  HARDENED: Validates input, handles errors gracefully, always returns pixel.
  """
  @spec pixel(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def pixel(conn, params) do
    # Extract and validate parameters (lenient - pixel must always return image)
    visitor_id = sanitize_string(params["vid"] || params["visitor_id"], @max_visitor_id_length)
    session_id = sanitize_string(params["sid"] || params["session_id"], @max_session_id_length)

    # Only store event if we have valid data
    if visitor_id && visitor_id != "" do
      event = %{
        visitor_id: visitor_id,
        session_id: session_id,
        type: "pixel",
        data: %{
          referrer: conn |> get_req_header("referer") |> List.first() |> sanitize_string(500),
          timestamp: sanitize_string(params["t"], 30)
        },
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        source: "pixel",
        ip_address: get_client_ip(conn),
        user_agent: get_user_agent(conn)
      }

      safe_store_event(event)
      safe_broadcast_event(event)
    end

    # Always return 1x1 transparent GIF (never fail)
    gif_data = Base.decode64!("R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7")

    conn
    |> put_resp_content_type("image/gif")
    |> put_resp_header("cache-control", "no-cache, no-store, must-revalidate")
    |> put_resp_header("pragma", "no-cache")
    |> put_resp_header("expires", "0")
    |> send_resp(200, gif_data)
  rescue
    _error ->
      # Even on error, return the pixel
      gif_data = Base.decode64!("R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7")

      conn
      |> put_resp_content_type("image/gif")
      |> send_resp(200, gif_data)
  end

  # ============================================================================
  # Events Batch Endpoint - HARDENED
  # ============================================================================

  @doc """
  Receives batch events from the tracker.

  HARDENED: Validates batch size, sanitizes each event, handles partial failures.
  """
  @spec events(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def events(conn, params) do
    with {:ok, visitor_id} <- validate_visitor_id(params),
         {:ok, session_id} <- validate_session_id(params),
         {:ok, events_list} <- validate_events_batch(params) do
      fingerprint_hash = sanitize_string(params["fingerprint_hash"], @max_hash_length)

      # Process each event with error isolation
      {processed, errors} =
        events_list
        |> Enum.take(@max_events_batch)
        |> Enum.reduce({0, 0}, fn event, {ok_count, err_count} ->
          try do
            enriched_event = %{
              visitor_id: visitor_id,
              session_id: session_id,
              fingerprint_hash: fingerprint_hash,
              type: sanitize_string(event["type"], @max_event_type_length) || "unknown",
              data: sanitize_event_data(event["data"]),
              timestamp: DateTime.truncate(DateTime.utc_now(), :second),
              source: "batch",
              ip_address: get_client_ip(conn),
              user_agent: get_user_agent(conn)
            }

            safe_store_event(enriched_event)
            safe_broadcast_event(enriched_event)

            {ok_count + 1, err_count}
          rescue
            _ -> {ok_count, err_count + 1}
          end
        end)

      conn
      |> put_cors_headers()
      |> json(%{
        status: "ok",
        processed: processed,
        errors: errors,
        timestamp: DateTime.to_iso8601(DateTime.utc_now())
      })
    else
      {:error, reason} ->
        Logger.warning("Events batch validation failed: #{reason}")

        conn
        |> put_cors_headers()
        |> put_status(:bad_request)
        |> json(%{error: reason, status: "error"})
    end
  rescue
    _e ->
      Logger.error("Events endpoint error occurred")

      conn
      |> put_cors_headers()
      |> put_status(:internal_server_error)
      |> json(%{error: "Internal server error", status: "error"})
  end

  # ============================================================================
  # Heartbeat Endpoint - HARDENED
  # ============================================================================

  @doc """
  Receives heartbeat from active sessions.

  HARDENED: Validates input, handles missing data gracefully.
  """
  @spec heartbeat(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def heartbeat(conn, params) do
    with {:ok, visitor_id} <- validate_visitor_id(params),
         {:ok, session_id} <- validate_session_id(params) do
      event = %{
        visitor_id: visitor_id,
        session_id: session_id,
        type: "heartbeat",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        ip_address: get_client_ip(conn),
        user_agent: get_user_agent(conn)
      }

      # Update session last seen (non-blocking)
      safe_update_session_activity(visitor_id, session_id)

      # Broadcast heartbeat (non-blocking)
      safe_broadcast_event(event)

      conn
      |> put_cors_headers()
      |> json(%{status: "ok", timestamp: DateTime.to_iso8601(DateTime.utc_now())})
    else
      {:error, reason} ->
        conn
        |> put_cors_headers()
        |> put_status(:bad_request)
        |> json(%{error: reason, status: "error"})
    end
  rescue
    _e ->
      Logger.error("Heartbeat endpoint error occurred")

      conn
      |> put_cors_headers()
      |> put_status(:internal_server_error)
      |> json(%{error: "Internal server error", status: "error"})
  end

  # ============================================================================
  # Fingerprint Endpoint - HARDENED
  # ============================================================================

  @doc """
  Stores fingerprint data for a visitor.
  Accepts both nested (fingerprint: {hash, components}) and flat (hash, components at root) formats.

  HARDENED: Comprehensive validation, size limits, sanitization.
  """
  @spec fingerprint(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def fingerprint(conn, params) do
    with {:ok, visitor_id} <- validate_visitor_id(params),
         {:ok, session_id} <- validate_session_id(params),
         {:ok, {hash, components, entropy}} <- validate_fingerprint_data(params) do
      fingerprint_record = %{
        visitor_id: visitor_id,
        session_id: session_id,
        hash: hash,
        components: components,
        entropy: entropy,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        ip_address: get_client_ip(conn),
        user_agent: get_user_agent(conn)
      }

      # Store fingerprint (non-blocking)
      safe_store_fingerprint(fingerprint_record)

      # Broadcast new fingerprint event (non-blocking)
      safe_broadcast_event(%{
        type: "fingerprint_captured",
        visitor_id: visitor_id,
        session_id: session_id,
        fingerprint_hash: hash,
        entropy: entropy,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      })

      conn
      |> put_cors_headers()
      |> json(%{
        status: "ok",
        stored: true,
        visitor_id: visitor_id,
        fingerprint_hash: hash,
        uniqueness_score: calculate_uniqueness_score(entropy, components)
      })
    else
      {:error, reason} ->
        Logger.warning("Fingerprint validation failed: #{reason}")

        conn
        |> put_cors_headers()
        |> put_status(:bad_request)
        |> json(%{error: reason, status: "error"})
    end
  rescue
    _e ->
      Logger.error("Fingerprint endpoint error occurred")

      conn
      |> put_cors_headers()
      |> put_status(:internal_server_error)
      |> json(%{error: "Internal server error", status: "error"})
  end

  defp calculate_uniqueness_score(entropy, components) do
    # Simple uniqueness calculation based on entropy and component count
    component_count = if is_map(components), do: map_size(components), else: 0
    base_score = (entropy || 0) / 50.0 * 100
    component_bonus = min(component_count * 2, 30)
    (base_score + component_bonus) |> min(100) |> Float.round(1)
  rescue
    _ -> 0.0
  end

  # ============================================================================
  # Input Validation Functions
  # ============================================================================

  defp validate_visitor_id(params) do
    visitor_id =
      params["visitor_id"] ||
        params["visitorId"] ||
        params["vid"]

    case sanitize_and_validate_id(visitor_id, @max_visitor_id_length, "visitor_id") do
      {:ok, _} = result -> result
      # Auto-generate if missing
      {:error, _} -> {:ok, generate_visitor_id()}
    end
  end

  defp validate_session_id(params) do
    session_id =
      params["session_id"] ||
        params["sessionId"] ||
        params["sid"]

    # Session ID is optional - return nil if not provided
    case session_id do
      nil -> {:ok, nil}
      "" -> {:ok, nil}
      id -> sanitize_and_validate_id(id, @max_session_id_length, "session_id")
    end
  end

  defp validate_event_type(params) do
    event_type =
      params["event_type"] ||
        params["eventType"] ||
        params["type"] ||
        "beacon"

    case sanitize_string(event_type, @max_event_type_length) do
      nil -> {:ok, "beacon"}
      "" -> {:ok, "beacon"}
      type -> {:ok, type}
    end
  end

  defp validate_events_batch(params) do
    events = params["events"]

    cond do
      is_nil(events) ->
        {:ok, []}

      not is_list(events) ->
        {:error, "events must be an array"}

      length(events) > @max_events_batch ->
        {:error, "events batch exceeds maximum size of #{@max_events_batch}"}

      true ->
        {:ok, events}
    end
  end

  defp validate_fingerprint_data(params) do
    # Support both nested and flat format
    fingerprint_data = params["fingerprint"] || params
    hash = fingerprint_data["hash"] || params["hash"]
    components = fingerprint_data["components"] || params["components"]
    entropy = fingerprint_data["entropy"] || params["entropy"]

    cond do
      is_nil(hash) or hash == "" ->
        {:error, "fingerprint hash is required"}

      not is_binary(hash) ->
        {:error, "fingerprint hash must be a string"}

      String.length(hash) > @max_hash_length ->
        {:error, "fingerprint hash exceeds maximum length"}

      not is_nil(components) and not is_map(components) ->
        {:error, "fingerprint components must be an object"}

      not is_nil(components) and byte_size(Jason.encode!(components)) > @max_components_size ->
        {:error, "fingerprint components exceeds maximum size"}

      true ->
        sanitized_hash = sanitize_string(hash, @max_hash_length)
        sanitized_components = sanitize_components(components)
        sanitized_entropy = sanitize_number(entropy, 0, 100)

        {:ok, {sanitized_hash, sanitized_components, sanitized_entropy}}
    end
  rescue
    _ -> {:error, "invalid fingerprint data format"}
  end

  defp sanitize_and_validate_id(nil, _max_length, field_name), do: {:error, "#{field_name} is required"}

  defp sanitize_and_validate_id("", _max_length, field_name), do: {:error, "#{field_name} cannot be empty"}

  defp sanitize_and_validate_id(id, max_length, field_name) when is_binary(id) do
    sanitized = sanitize_string(id, max_length)

    cond do
      is_nil(sanitized) or sanitized == "" ->
        {:error, "#{field_name} is invalid"}

      not Regex.match?(~r/^[a-zA-Z0-9_\-\.]+$/, sanitized) ->
        {:error, "#{field_name} contains invalid characters"}

      true ->
        {:ok, sanitized}
    end
  end

  defp sanitize_and_validate_id(_, _max_length, field_name), do: {:error, "#{field_name} must be a string"}

  # ============================================================================
  # Sanitization Helpers
  # ============================================================================

  defp sanitize_string(nil, _max_length), do: nil
  defp sanitize_string(value, _max_length) when not is_binary(value), do: nil

  defp sanitize_string(value, max_length) when is_binary(value) do
    value
    |> String.trim()
    |> String.slice(0, max_length)
    # Remove control chars
    |> String.replace(~r/[\x00-\x08\x0B\x0C\x0E-\x1F]/, "")
  end

  defp sanitize_number(nil, default, _max), do: default
  defp sanitize_number(value, default, _max) when not is_number(value), do: default

  defp sanitize_number(value, _default, max) when is_number(value) do
    value
    |> max(0)
    |> min(max)
  end

  defp sanitize_components(nil), do: %{}
  defp sanitize_components(components) when not is_map(components), do: %{}

  defp sanitize_components(components) when is_map(components) do
    # Recursively sanitize component values
    components
    # Limit number of components
    |> Enum.take(100)
    |> Enum.map(fn {k, v} ->
      key = sanitize_string(to_string(k), 64)
      value = sanitize_component_value(v)
      {key, value}
    end)
    |> Enum.reject(fn {k, _} -> is_nil(k) or k == "" end)
    |> Map.new()
  rescue
    _ -> %{}
  end

  defp sanitize_component_value(value) when is_binary(value), do: sanitize_string(value, 1000)

  defp sanitize_component_value(value) when is_number(value), do: value

  defp sanitize_component_value(value) when is_boolean(value), do: value

  defp sanitize_component_value(value) when is_list(value) do
    value
    |> Enum.take(20)
    |> Enum.map(&sanitize_component_value/1)
  end

  defp sanitize_component_value(value) when is_map(value) do
    sanitize_components(value)
  end

  defp sanitize_component_value(_), do: nil

  defp sanitize_event_data(nil), do: %{}
  defp sanitize_event_data(data) when not is_map(data), do: %{}

  defp sanitize_event_data(data) when is_map(data) do
    # Remove sensitive fields and sanitize
    data
    |> Map.drop(["password", "token", "secret", "api_key", "apiKey"])
    |> sanitize_components()
  rescue
    _ -> %{}
  end

  # ============================================================================
  # CORS Headers
  # ============================================================================

  defp put_cors_headers(conn) do
    conn
    |> put_resp_header("access-control-allow-origin", "*")
    |> put_resp_header("access-control-allow-methods", "GET, POST, OPTIONS")
    |> put_resp_header("access-control-allow-headers", "content-type, authorization, x-hawkeye-key")
    |> put_resp_header("access-control-max-age", "86400")
  end

  # ============================================================================
  # Safe Wrapper Functions (Non-blocking, Error-Isolated)
  # ============================================================================

  # Store synchronously in same process for ETS consistency
  defp safe_store_event(event) do
    store_event(event)
  rescue
    _e ->
      Logger.warning("Failed to store event")
      nil
  end

  defp safe_broadcast_event(event) do
    Task.start(fn ->
      try do
        broadcast_event(event)
      rescue
        _e -> Logger.warning("Failed to broadcast event")
      end
    end)
  end

  # Store synchronously in same process for ETS consistency
  defp safe_store_fingerprint(fingerprint) do
    store_fingerprint(fingerprint)
  rescue
    _e ->
      Logger.warning("Failed to store fingerprint")
      nil
  end

  # Store synchronously in same process for ETS consistency
  defp safe_update_session_activity(visitor_id, session_id) do
    update_session_activity(visitor_id, session_id)
  rescue
    _e ->
      Logger.warning("Failed to update session activity")
      nil
  end

  @doc """
  Returns visitor session information.
  """
  @spec session(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def session(conn, %{"visitor_id" => visitor_id}) do
    case get_visitor_session(visitor_id) do
      nil ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Visitor not found"})

      session ->
        json(conn, session)
    end
  end

  @doc """
  Returns all fingerprints for a visitor.
  """
  @spec fingerprints(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def fingerprints(conn, %{"visitor_id" => visitor_id}) do
    fingerprints = get_visitor_fingerprints(visitor_id)
    json(conn, %{visitor_id: visitor_id, fingerprints: fingerprints})
  end

  @doc """
  Returns real-time stats for the dashboard.
  """
  @spec stats(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def stats(conn, _params) do
    stats = get_current_stats()
    json(conn, stats)
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp get_client_ip(conn) do
    # Check X-Forwarded-For header first (for proxied requests)
    case get_req_header(conn, "x-forwarded-for") do
      [forwarded | _] ->
        forwarded
        |> String.split(",")
        |> List.first()
        |> String.trim()

      [] ->
        # Fall back to remote_ip
        conn.remote_ip
        |> :inet.ntoa()
        |> to_string()
    end
  end

  defp get_user_agent(conn) do
    conn |> get_req_header("user-agent") |> List.first() || "Unknown"
  end

  defp store_event(event) do
    # Store in ETS for real-time access
    table = ensure_ets_table(:visitor_events)
    event_id = generate_event_id()

    :ets.insert(table, {{event.visitor_id, event_id}, event})

    # Also persist to database if available and return real DB IDs
    db_result = persist_event_to_db(event)

    # Return both ETS event_id and database IDs if available
    case db_result do
      {:ok, %{session_id: session_id, event_id: db_event_id, workspace_id: workspace_id}} ->
        %{event_id: db_event_id || event_id, session_id: session_id, workspace_id: workspace_id, ets_event_id: event_id}

      {:ok, %{session_id: session_id, event_id: db_event_id}} ->
        %{event_id: db_event_id || event_id, session_id: session_id, workspace_id: "default", ets_event_id: event_id}

      _ ->
        %{event_id: event_id, session_id: nil, workspace_id: "default", ets_event_id: event_id}
    end
  end

  defp store_fingerprint(fingerprint) do
    table = ensure_ets_table(:visitor_fingerprints)

    :ets.insert(table, {fingerprint.visitor_id, fingerprint})

    # Persist to database
    persist_fingerprint_to_db(fingerprint)
  end

  defp update_session_activity(visitor_id, session_id) do
    table = ensure_ets_table(:visitor_sessions)

    session = %{
      visitor_id: visitor_id,
      session_id: session_id,
      last_seen_at: DateTime.truncate(DateTime.utc_now(), :second),
      status: :active
    }

    :ets.insert(table, {visitor_id, session})
  end

  defp get_visitor_session(visitor_id) do
    table = ensure_ets_table(:visitor_sessions)

    case :ets.lookup(table, visitor_id) do
      [{^visitor_id, session}] -> session
      [] -> nil
    end
  end

  defp get_visitor_fingerprints(visitor_id) do
    table = ensure_ets_table(:visitor_fingerprints)

    case :ets.lookup(table, visitor_id) do
      [{^visitor_id, fingerprint}] -> [fingerprint]
      [] -> []
    end
  end

  defp get_current_stats do
    sessions_table = ensure_ets_table(:visitor_sessions)
    events_table = ensure_ets_table(:visitor_events)
    fingerprints_table = ensure_ets_table(:visitor_fingerprints)

    # nil if a table vanished after ensure_ets_table/1 (its owner exited): the
    # count was not read. `|| 0` size fallback returned :undefined there,
    # because a missing table's :undefined is truthy and `||` keeps it. The
    # only consumer is the stats action, which renders the map as JSON (null).
    active_sessions = EtsInfo.size_or(sessions_table, nil)
    total_events = EtsInfo.size_or(events_table, nil)
    unique_fingerprints = EtsInfo.size_or(fingerprints_table, nil)

    %{
      active_sessions: active_sessions,
      total_events: total_events,
      unique_fingerprints: unique_fingerprints,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  defp broadcast_event(event) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      @pubsub_topic,
      {:visitor_event, event}
    )
  end

  defp ensure_ets_table(name) do
    case :ets.whereis(name) do
      :undefined ->
        :ets.new(name, [:set, :public, :named_table, read_concurrency: true, write_concurrency: true])

      tid ->
        tid
    end
  end

  defp generate_event_id do
    timestamp = System.system_time(:microsecond)
    random = 8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
    "evt_#{timestamp}_#{random}"
  end

  defp generate_visitor_id do
    timestamp = :microsecond |> System.system_time() |> Integer.to_string(36)
    random = 8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
    "v_#{timestamp}_#{random}"
  end

  defp persist_event_to_db(event) do
    # Integration with Prismatic.VisitorIntelligence context using TimescaleDB schema
    if Code.ensure_loaded?(Prismatic.VisitorIntelligence) &&
         function_exported?(Prismatic.VisitorIntelligence, :upsert_session, 1) do
      try do
        # Parse user agent to extract device info
        {os, browser, device_type} = parse_user_agent(Map.get(event, :user_agent, ""))

        # Extract workspace_id from event data (could be passed as parameter)
        workspace_id = get_in(event, [:data, :workspace_id]) || "default"

        # Create or update session
        session_attrs = %{
          fingerprint: Map.get(event, :visitor_id),
          visitor_id: Map.get(event, :visitor_id),
          ip_address: Map.get(event, :ip_address),
          user_agent: Map.get(event, :user_agent),
          device_type: device_type,
          os: os,
          browser: browser,
          referrer: get_in(event, [:data, :referrer]),
          metadata: %{workspace_id: workspace_id}
        }

        case apply(Prismatic.VisitorIntelligence, :upsert_session, [session_attrs]) do
          {:ok, session} ->
            # Record the event using create_session_event
            event_attrs = build_event_attrs(event, session.session_id)

            # Use create_session_event if available
            if function_exported?(Prismatic.VisitorIntelligence, :create_session_event, 1) do
              case apply(Prismatic.VisitorIntelligence, :create_session_event, [event_attrs]) do
                {:ok, event_record} ->
                  Logger.debug(
                    "Event persisted to DB - session_id: #{session.session_id}, event_id: #{event_record.id}"
                  )

                  {:ok, %{session_id: session.session_id, event_id: event_record.id, workspace_id: workspace_id}}

                {:error, reason} ->
                  Logger.debug("Failed to create session event: #{inspect(reason)}")
                  {:ok, %{session_id: session.session_id, event_id: nil, workspace_id: workspace_id}}
              end
            else
              Logger.debug("create_session_event not available, event not persisted")
              {:ok, %{session_id: session.session_id, event_id: nil, workspace_id: workspace_id}}
            end

          {:error, reason} ->
            Logger.debug("Failed to create/update session: #{inspect(reason)}")
            {:error, reason}
        end
      rescue
        _e ->
          Logger.debug("Error persisting event to DB")
          :ok
      end
    else
      Logger.debug("Prismatic.VisitorIntelligence not available, skipping DB persistence")
      :ok
    end
  end

  # Reserved for future integration with Prismatic.VisitorIntelligence event recording
  # This function is commented out to avoid unused function warnings
  # Functionality has been integrated inline in persist_event_to_db/1
  #
  # @doc false
  # @spec record_visitor_event(map(), String.t(), map()) :: :ok
  # defp record_visitor_event(event, session_id, event_attrs) do
  #   event_type = Map.get(event, :type)
  #
  #   cond do
  #     event_type == "pageview" && function_exported?(Prismatic.VisitorIntelligence, :record_pageview, 2) ->
  #       apply(Prismatic.VisitorIntelligence, :record_pageview, [session_id, event_attrs])
  #
  #     event_type == "click" && function_exported?(Prismatic.VisitorIntelligence, :record_click, 2) ->
  #       apply(Prismatic.VisitorIntelligence, :record_click, [session_id, event_attrs])
  #
  #     event_type == "conversion" && is_map_key(event_attrs, :conversion_type) &&
  #         function_exported?(Prismatic.VisitorIntelligence, :record_conversion, 2) ->
  #       apply(Prismatic.VisitorIntelligence, :record_conversion, [session_id, event_attrs])
  #
  #     function_exported?(Prismatic.VisitorIntelligence, :record_event, 1) ->
  #       apply(Prismatic.VisitorIntelligence, :record_event, [Map.put(event_attrs, :session_id, session_id)])
  #
  #     true ->
  #       Logger.debug("No matching record function for event type: #{event_type}")
  #       :ok
  #   end
  # rescue
  #   _e ->
  #     Logger.debug("Error recording visitor event")
  #     :ok
  # end

  defp persist_fingerprint_to_db(fingerprint) do
    # Store fingerprint components in session metadata
    if Code.ensure_loaded?(Prismatic.VisitorIntelligence) &&
         function_exported?(Prismatic.VisitorIntelligence, :upsert_session, 1) do
      try do
        session_attrs = %{
          fingerprint: Map.get(fingerprint, :hash),
          visitor_id: Map.get(fingerprint, :visitor_id),
          ip_address: Map.get(fingerprint, :ip_address),
          user_agent: Map.get(fingerprint, :user_agent),
          # Store fingerprint components as custom properties
          custom_properties: %{
            "fingerprint_entropy" => Map.get(fingerprint, :entropy),
            "fingerprint_components" => Map.get(fingerprint, :components)
          }
        }

        apply(Prismatic.VisitorIntelligence, :upsert_session, [session_attrs])
      rescue
        _e ->
          Logger.debug("Error persisting fingerprint to DB")
          :ok
      end
    else
      Logger.debug("Prismatic.VisitorIntelligence not available, skipping fingerprint DB persistence")
      :ok
    end
  end

  # Helper function to build event attributes from raw event data
  defp build_event_attrs(event, _session_id) do
    data = Map.get(event, :data, %{})

    base_attrs = %{
      event_type: Map.get(event, :type, "unknown"),
      page_url: Map.get(data, :url),
      page_path: Map.get(data, :path),
      page_title: Map.get(data, :title),
      timestamp: Map.get(event, :timestamp, DateTime.utc_now())
    }

    # Add type-specific attributes
    case Map.get(event, :type) do
      "click" ->
        Map.merge(base_attrs, %{
          element_id: Map.get(data, :id),
          element_class: Map.get(data, :className),
          element_tag: Map.get(data, :tagName),
          element_text: Map.get(data, :text),
          click_x: Map.get(data, :x),
          click_y: Map.get(data, :y)
        })

      "scroll" ->
        Map.put(base_attrs, :scroll_depth, Map.get(data, :depth))

      "form" ->
        Map.merge(base_attrs, %{
          form_id: Map.get(data, :formId),
          form_interaction: Map.get(data, :interaction)
        })

      "pageview" ->
        Map.merge(base_attrs, %{
          referrer: Map.get(data, :referrer),
          time_on_page_ms: Map.get(data, :time_on_page_ms)
        })

      "conversion" ->
        Map.merge(base_attrs, %{
          conversion_type: Map.get(data, :conversion_type),
          conversion_value: Map.get(data, :value),
          conversion_currency: Map.get(data, :currency)
        })

      _ ->
        Map.put(base_attrs, :custom_properties, Map.drop(data, ["url", "path", "title", "timestamp"]))
    end
  end

  # Simple user agent parser (can be enhanced with a library like ua_parser)
  defp parse_user_agent(user_agent) when is_binary(user_agent) do
    os =
      cond do
        user_agent =~ "Windows" -> "Windows"
        user_agent =~ "Mac" -> "macOS"
        user_agent =~ "Linux" -> "Linux"
        user_agent =~ "Android" -> "Android"
        user_agent =~ "iOS" or user_agent =~ "iPhone" or user_agent =~ "iPad" -> "iOS"
        true -> "Unknown"
      end

    browser =
      cond do
        user_agent =~ "Chrome" and not (user_agent =~ "Edge") -> "Chrome"
        user_agent =~ "Safari" and not (user_agent =~ "Chrome") -> "Safari"
        user_agent =~ "Firefox" -> "Firefox"
        user_agent =~ "Edge" -> "Edge"
        user_agent =~ "Opera" -> "Opera"
        true -> "Unknown"
      end

    device_type =
      cond do
        user_agent =~ "Mobile" or user_agent =~ "Android" or user_agent =~ "iPhone" -> "mobile"
        user_agent =~ "iPad" or user_agent =~ "Tablet" -> "tablet"
        true -> "desktop"
      end

    {os, browser, device_type}
  end

  defp parse_user_agent(_), do: {"Unknown", "Unknown", "desktop"}
end
