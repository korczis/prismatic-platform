defmodule PrismaticWeb.Plugs.VisitorIntelligenceRateLimit do
  @moduledoc """
  Rate limiting plug for visitor intelligence beacon endpoints.

  This plug provides fast, ETS-based rate limiting with fail-open semantics for visitor
  intelligence data ingestion endpoints. It supports both per-IP and per-workspace limits
  with configurable exemptions.

  ## Configuration

  Application configuration (config/config.exs):

      config :prismatic_web, PrismaticWeb.Plugs.VisitorIntelligenceRateLimit,
        # Rate limits
        per_ip_limit: 100,              # requests per minute per IP
        per_workspace_limit: 10_000,    # requests per minute per workspace
        window_size_ms: 60_000,         # 1 minute window

        # Exemptions
        exempt_workspaces: ["internal", "pilot", "debug"],
        exempt_ips: ["127.0.0.1", "::1"],

        # Operational
        cleanup_probability: 0.01,      # 1% chance of cleanup per request
        ets_table: :vi_rate_limits

  ## Feature Flag Gating

  Rate limiting is only enforced when both conditions are met:
  1. `FeatureControl.enabled?(workspace_id)` returns true
  2. `FeatureControl.rate_limiting_enabled?(workspace_id)` returns true

  If either feature flag check fails, the plug operates in fail-open mode (allows request).

  ## Exemptions

  Requests are exempt from rate limiting if:
  - Workspace ID is in the exempt_workspaces list
  - Source IP is in the exempt_ips list (optional)

  ## Rate Limiting Algorithm

  Uses fixed-window rate limiting with ETS storage:
  - Keys: `{:ip, ip_string, window_start}` and `{:ws, workspace_id, window_start}`
  - Window start is calculated as: `div(current_time_ms, window_size_ms) * window_size_ms`
  - Counters are incremented atomically using `:ets.update_counter/3`

  ## Batch Endpoint Support

  For batch endpoints, the plug supports weighted cost calculation:
  - Single events: cost = 1
  - Batch events: cost = number of events in batch (extracted from request body)

  ## Error Handling

  The plug follows fail-open semantics:
  - If ETS table is missing → allow request
  - If workspace extraction fails → apply strict per-IP limit
  - If feature flag checks fail → allow request
  - If any internal error occurs → allow request and log warning

  ## Usage

  Add to your router pipeline or controller:

      # In router
      pipeline :visitor_intelligence_api do
        plug PrismaticWeb.Plugs.VisitorIntelligenceRateLimit
      end

      # Or in controller
      defmodule MyController do
        plug PrismaticWeb.Plugs.VisitorIntelligenceRateLimit
      end

  ## Testing

  For testing environments, you can disable rate limiting:

      config :prismatic_web, PrismaticWeb.Plugs.VisitorIntelligenceRateLimit,
        enabled: false

  """

  import Plug.Conn
  require Logger

  alias Prismatic.VisitorIntelligence.FeatureControl
  alias Prismatic.VisitorIntelligence.Telemetry

  @behaviour Plug

  @default_config %{
    per_ip_limit: 100,
    per_workspace_limit: 10_000,
    window_size_ms: 60_000,
    exempt_workspaces: ["internal", "pilot", "debug"],
    exempt_ips: ["127.0.0.1", "::1"],
    cleanup_probability: 0.01,
    ets_table: :vi_rate_limits,
    enabled: true
  }

  @impl Plug
  def init(opts) do
    config = get_config()
    merged_opts = Keyword.merge(Enum.to_list(config), opts)

    # Ensure ETS table exists (use merged table name in case opts overrides it)
    table_name = Keyword.get(merged_opts, :ets_table, config.ets_table)
    ensure_ets_table(table_name)

    merged_opts
  end

  @impl Plug
  def call(conn, opts) do
    config = Map.new(opts)

    # Skip if disabled (useful for testing)
    if not config[:enabled] do
      conn
    else
      apply_rate_limiting(conn, config)
    end
  end

  # Private implementation

  defp apply_rate_limiting(conn, config) do
    try do
      # Extract workspace and IP
      workspace_id = extract_workspace_id(conn)
      client_ip = extract_client_ip(conn)

      # Check exemptions first (fastest path)
      if is_exempt?(workspace_id, client_ip, config) do
        conn
      else
        # Check feature flags (fail-open if checks fail)
        if should_apply_rate_limiting?(workspace_id) do
          check_rate_limits(conn, workspace_id, client_ip, config)
        else
          conn
        end
      end
    rescue
      error ->
        Logger.warning("Rate limiter error, failing open", error: inspect(error))
        conn
    end
  end

  defp extract_workspace_id(conn) do
    # Extract workspace_id the same way controllers do
    # Check assigned params first (used in tests), then conn.params, then headers
    cond do
      # Check assigns.params (test usage)
      is_map(conn.assigns) and is_map(conn.assigns[:params]) ->
        case conn.assigns.params do
          %{"workspace_id" => ws_id} when is_binary(ws_id) -> ws_id
          _ -> extract_from_other_sources(conn)
        end

      # Check regular conn.params
      is_map(conn.params) ->
        case conn.params do
          %{"workspace_id" => ws_id} when is_binary(ws_id) -> ws_id
          _ -> extract_from_other_sources(conn)
        end

      true ->
        extract_from_other_sources(conn)
    end
  end

  defp extract_from_other_sources(conn) do
    # Try to extract from headers or other sources
    case get_req_header(conn, "x-workspace-id") do
      [ws_id] when is_binary(ws_id) -> ws_id
      _ -> "unknown"
    end
  end

  defp extract_client_ip(conn) do
    # Get real IP, considering X-Forwarded-For and other proxy headers
    case get_req_header(conn, "x-forwarded-for") do
      [forwarded] ->
        # Take first IP from X-Forwarded-For (client IP)
        forwarded
        |> String.split(",")
        |> List.first()
        |> String.trim()
      _ ->
        # Fall back to remote IP
        case conn.remote_ip do
          {a, b, c, d} -> "#{a}.#{b}.#{c}.#{d}"
          {a, b, c, d, e, f, g, h} ->
            # IPv6 - convert to string
            :inet.ntoa({a, b, c, d, e, f, g, h}) |> to_string()
          ip -> inspect(ip)
        end
    end
  end

  defp is_exempt?(workspace_id, client_ip, config) do
    workspace_exempt = workspace_id in config[:exempt_workspaces]
    ip_exempt = client_ip in config[:exempt_ips]

    workspace_exempt or ip_exempt
  end

  defp should_apply_rate_limiting?(workspace_id) do
    try do
      # Both conditions must be true for rate limiting to apply
      FeatureControl.enabled?(workspace_id) and
      FeatureControl.rate_limiting_enabled?(workspace_id)
    rescue
      _error ->
        # If feature flag check fails, fail open (don't rate limit)
        false
    end
  end

  defp check_rate_limits(conn, workspace_id, client_ip, config) do
    current_time = System.system_time(:millisecond)
    window_start = calculate_window_start(current_time, config[:window_size_ms])

    # Calculate cost for this request (batch endpoints may have higher cost)
    cost = calculate_request_cost(conn)

    # Check both IP and workspace limits
    ip_key = {:ip, client_ip, window_start}
    workspace_key = {:ws, workspace_id, window_start}

    table = config[:ets_table]

    # Atomic increment and check
    ip_count = safe_increment_counter(table, ip_key, cost)
    workspace_count = if workspace_id != "unknown" do
      safe_increment_counter(table, workspace_key, cost)
    else
      0  # Don't track workspace for unknown workspaces
    end

    # Check limits
    ip_limit_exceeded = ip_count > config[:per_ip_limit]
    workspace_limit_exceeded = workspace_id != "unknown" and
                               workspace_count > config[:per_workspace_limit]

    if ip_limit_exceeded or workspace_limit_exceeded do
      # Rate limited - return 429
      retry_after = calculate_retry_after(current_time, window_start, config[:window_size_ms])

      # Emit telemetry for blocked request
      limit_type = if ip_limit_exceeded, do: :ip, else: :workspace
      Telemetry.emit_rate_limit_blocked(client_ip, workspace_id, conn.request_path, limit_type, retry_after)

      conn
      |> put_resp_header("retry-after", Integer.to_string(retry_after))
      |> send_rate_limit_response()
    else
      # Rate limit allowed - emit telemetry
      Telemetry.emit_rate_limit_allowed(client_ip, workspace_id, conn.request_path)

      # Optional cleanup (probabilistic)
      maybe_cleanup_old_entries(table, current_time, config)
      conn
    end
  end

  defp calculate_window_start(current_time_ms, window_size_ms) do
    div(current_time_ms, window_size_ms) * window_size_ms
  end

  defp calculate_request_cost(conn) do
    # For batch endpoints, try to extract event count from body
    case conn.method do
      "POST" ->
        # Check if this looks like a batch endpoint
        if String.contains?(conn.request_path, "batch") do
          extract_batch_cost(conn)
        else
          1
        end
      _ ->
        1
    end
  end

  defp extract_batch_cost(conn) do
    # Try to extract event count from request body
    # This is best-effort - if we can't parse it, default to 1
    try do
      # Check assigned body_params first (test usage)
      body_params = cond do
        is_map(conn.assigns) and is_map(conn.assigns[:body_params]) ->
          conn.assigns.body_params
        is_map(conn.body_params) and conn.body_params != %Plug.Conn.Unfetched{} ->
          conn.body_params
        true ->
          %{}
      end

      case body_params do
        %{"events" => events} when is_list(events) -> length(events)
        %{"data" => data} when is_list(data) -> length(data)
        _ -> 1
      end
    rescue
      _ -> 1
    end
  end

  defp safe_increment_counter(table, key, increment) do
    try do
      :ets.update_counter(table, key, {2, increment}, {key, 0})
    rescue
      ArgumentError ->
        # ETS table doesn't exist or other error - fail open
        0
    end
  end

  defp calculate_retry_after(current_time, window_start, window_size_ms) do
    # Calculate seconds until next window
    next_window = window_start + window_size_ms
    div(next_window - current_time, 1000) + 1
  end

  defp send_rate_limit_response(conn) do
    # Determine appropriate response format based on endpoint
    cond do
      # Pixel endpoint - return 1x1 transparent GIF
      String.contains?(conn.request_path, "pixel") ->
        # 1x1 transparent GIF
        gif_data = <<71, 73, 70, 56, 57, 97, 1, 0, 1, 0, 0, 0, 0, 33, 249, 4,
                     1, 0, 0, 0, 0, 44, 0, 0, 0, 0, 1, 0, 1, 0, 0, 2, 2, 4, 1, 0, 59>>

        conn
        |> put_resp_header("content-type", "image/gif")
        |> send_resp(429, gif_data)
        |> halt()

      # JSON endpoints - return JSON error
      String.contains?(conn.request_path, "api") ->
        body = Jason.encode!(%{
          error: "Rate limit exceeded",
          code: "RATE_LIMITED",
          message: "Too many requests. Please wait before retrying."
        })

        conn
        |> put_resp_content_type("application/json")
        |> send_resp(429, body)
        |> halt()

      # Default - minimal text response
      true ->
        conn
        |> put_resp_content_type("text/plain")
        |> send_resp(429, "Rate limit exceeded")
        |> halt()
    end
  end

  defp maybe_cleanup_old_entries(table, current_time, config) do
    # Probabilistic cleanup to avoid performance impact
    if :rand.uniform() < config[:cleanup_probability] do
      cleanup_old_entries(table, current_time, config[:window_size_ms])
    end
  end

  defp cleanup_old_entries(_table, _current_time, _window_size_ms) do
    # Remove entries older than 2 windows
    # _cutoff_time = _current_time - (2 * _window_size_ms)

    try do
      # This is a best-effort cleanup - we don't want to scan the entire table
      # Instead, we'll let entries age out naturally or implement a more sophisticated
      # cleanup strategy later if needed
      :ok
    rescue
      _error ->
        # If cleanup fails, continue anyway
        :ok
    end
  end

  # ETS table management

  defp ensure_ets_table(table_name) do
    case :ets.info(table_name) do
      :undefined ->
        # Table doesn't exist, create it
        create_ets_table(table_name)
      _info ->
        # Table exists
        :ok
    end
  end

  defp create_ets_table(table_name) do
    try do
      :ets.new(table_name, [
        :set,
        :public,
        :named_table,
        read_concurrency: true,
        write_concurrency: true
      ])
      Logger.info("Created ETS table for rate limiting", table: table_name)
      :ok
    rescue
      ArgumentError ->
        # Table might already exist (race condition)
        :ok
    end
  end

  defp get_config do
    Application.get_env(:prismatic_web, __MODULE__, %{})
    |> Map.new()
    |> Map.merge(@default_config, fn _k, v1, _v2 -> v1 end)
  end
end