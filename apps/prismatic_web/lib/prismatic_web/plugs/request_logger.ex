defmodule PrismaticWeb.Plugs.RequestLogger do
  @moduledoc """
  Comprehensive request logging middleware for monitoring and security.

  Provides detailed logging of HTTP requests including:
  - Request timing and performance metrics
  - Security-relevant information (IP, User-Agent, etc.)
  - Request/response size tracking
  - Error tracking and alerting
  - User activity monitoring
  - API usage analytics
  """

  @behaviour Plug

  import Plug.Conn

  require Logger

  # Sensitive headers we should never log
  @sensitive_headers [
    "authorization",
    "x-api-key",
    "x-csrf-token",
    "cookie",
    "set-cookie"
  ]

  # Request paths that should use debug level logging to reduce noise
  @health_paths [
    "/health",
    "/health/ready",
    "/health/deep",
    "/metrics"
  ]

  @impl true
  def init(opts) do
    %{
      log_level: Keyword.get(opts, :log_level, :info),
      log_headers: Keyword.get(opts, :log_headers, false),
      log_body: Keyword.get(opts, :log_body, false),
      max_body_size: Keyword.get(opts, :max_body_size, 1024),
      include_query_params: Keyword.get(opts, :include_query_params, true),
      track_user_activity: Keyword.get(opts, :track_user_activity, true)
    }
  end

  @spec call(term(), term()) :: term()
  @impl true
  def call(conn, opts) do
    start_time = System.monotonic_time()

    conn
    |> log_request_start(start_time, opts)
    |> register_before_send(fn conn ->
      log_request_complete(conn, start_time, opts)
    end)
  end

  defp log_request_start(conn, start_time, opts) do
    log_level = determine_log_level(conn, opts.log_level)

    metadata = build_request_metadata(conn, start_time, opts)

    Logger.log(log_level, "Request started", metadata)

    conn
  end

  defp log_request_complete(conn, start_time, opts) do
    duration = System.monotonic_time() - start_time
    duration_ms = System.convert_time_unit(duration, :native, :millisecond)
    duration_us = System.convert_time_unit(duration, :native, :microsecond)

    log_level = determine_completion_log_level(conn, opts.log_level)

    metadata = build_completion_metadata(conn, duration_ms, duration_us, opts)

    message = build_log_message(conn, duration_ms)

    Logger.log(log_level, message, metadata)

    # Track metrics for monitoring
    track_request_metrics(conn, duration_ms)

    # Track user activity if enabled and user is present
    current_user = Map.get(conn.assigns, :current_user)

    if opts.track_user_activity and current_user do
      track_user_activity(conn, current_user, duration_ms)
    end

    conn
  end

  defp determine_log_level(conn, default_level) do
    cond do
      conn.request_path in @health_paths -> :debug
      conn.status in [500, 501, 502, 503, 504] -> :error
      conn.status in [400, 401, 403, 404, 429] -> :warning
      true -> default_level
    end
  end

  defp determine_completion_log_level(conn, default_level) do
    cond do
      conn.request_path in @health_paths -> :debug
      conn.status >= 500 -> :error
      conn.status in [400, 401, 403, 404, 429] -> :warning
      true -> default_level
    end
  end

  defp build_request_metadata(conn, start_time, opts) do
    base_metadata = [
      method: conn.method,
      path: conn.request_path,
      remote_ip: get_client_ip(conn),
      user_agent: get_user_agent(conn),
      request_id: get_request_id(conn),
      start_time: start_time,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    ]

    metadata =
      base_metadata
      |> maybe_add_query_params(conn, opts.include_query_params)
      |> maybe_add_user_info(conn)
      |> maybe_add_headers(conn, opts.log_headers)
      |> maybe_add_body_info(conn, opts)

    metadata
  end

  defp build_completion_metadata(conn, duration_ms, duration_us, _opts) do
    base_metadata = [
      method: conn.method,
      path: conn.request_path,
      status: conn.status,
      duration_ms: duration_ms,
      duration_us: duration_us,
      response_size: get_content_length(conn),
      remote_ip: get_client_ip(conn),
      request_id: get_request_id(conn),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    ]

    metadata =
      base_metadata
      |> maybe_add_user_info(conn)
      |> maybe_add_error_info(conn)
      |> maybe_add_performance_info(duration_ms)

    metadata
  end

  defp build_log_message(conn, duration_ms) do
    "#{conn.method} #{conn.request_path} - #{conn.status} in #{duration_ms}ms"
  end

  defp maybe_add_query_params(metadata, _conn, false), do: metadata
  defp maybe_add_query_params(metadata, %{query_params: params}, true) when params == %{}, do: metadata

  defp maybe_add_query_params(metadata, conn, true) do
    # Sanitize query params for logging
    sanitized_params = sanitize_params_for_logging(conn.query_params)
    Keyword.put(metadata, :query_params, sanitized_params)
  end

  defp maybe_add_user_info(metadata, conn) do
    case Map.get(conn.assigns, :current_user) do
      nil ->
        metadata

      user ->
        Keyword.merge(metadata,
          user_id: user.id,
          user_email: user.email
        )
    end
  end

  defp maybe_add_headers(metadata, _conn, false), do: metadata

  defp maybe_add_headers(metadata, conn, true) do
    headers =
      conn.req_headers
      |> Enum.reject(fn {name, _value} -> String.downcase(name) in @sensitive_headers end)
      |> Map.new()

    Keyword.put(metadata, :headers, headers)
  end

  defp maybe_add_body_info(metadata, _conn, %{log_body: false}), do: metadata

  defp maybe_add_body_info(metadata, conn, opts) do
    case conn.body_params do
      %Plug.Conn.Unfetched{} ->
        metadata

      params when params == %{} ->
        metadata

      params ->
        sanitized_body = sanitize_params_for_logging(params)
        body_string = inspect(sanitized_body, limit: opts.max_body_size)
        Keyword.put(metadata, :body_params, body_string)
    end
  end

  defp maybe_add_error_info(metadata, %{status: status} = conn) when status >= 400 do
    error_info = [
      error_status: status,
      error_reason: get_error_reason(conn)
    ]

    Keyword.merge(metadata, error_info)
  end

  defp maybe_add_error_info(metadata, _conn), do: metadata

  defp maybe_add_performance_info(metadata, duration_ms) do
    performance_info = [
      performance_category: categorize_performance(duration_ms),
      slow_request: duration_ms > 1000
    ]

    Keyword.merge(metadata, performance_info)
  end

  defp get_client_ip(conn) do
    # Check various headers for the real client IP
    headers_to_check = [
      "x-forwarded-for",
      "x-real-ip",
      "cf-connecting-ip",
      "x-client-ip"
    ]

    Enum.find_value(headers_to_check, fn header ->
      case get_req_header(conn, header) do
        [ip | _] when ip != "" ->
          # Take first IP if comma-separated list
          ip |> String.split(",") |> List.first() |> String.trim()

        _ ->
          nil
      end
    end) || to_string(:inet.ntoa(conn.remote_ip))
  end

  defp get_user_agent(conn) do
    case get_req_header(conn, "user-agent") do
      [ua | _] -> ua
      [] -> "unknown"
    end
  end

  defp get_request_id(conn) do
    case get_req_header(conn, "x-request-id") do
      [id | _] ->
        id

      [] ->
        # Generate a simple request ID if none exists
        8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
    end
  end

  defp get_content_length(conn) do
    case get_resp_header(conn, "content-length") do
      [length | _] ->
        case Integer.parse(length) do
          {num, _} -> num
          _ -> nil
        end

      [] ->
        nil
    end
  end

  defp get_error_reason(%{status: 400}), do: "bad_request"
  defp get_error_reason(%{status: 401}), do: "unauthorized"
  defp get_error_reason(%{status: 403}), do: "forbidden"
  defp get_error_reason(%{status: 404}), do: "not_found"
  defp get_error_reason(%{status: 429}), do: "rate_limited"
  defp get_error_reason(%{status: 500}), do: "internal_server_error"
  defp get_error_reason(%{status: status}) when status >= 500, do: "server_error"
  defp get_error_reason(_conn), do: "unknown"

  defp categorize_performance(duration_ms) do
    cond do
      duration_ms < 100 -> "fast"
      duration_ms < 500 -> "normal"
      duration_ms < 1000 -> "slow"
      duration_ms < 5000 -> "very_slow"
      true -> "critical"
    end
  end

  defp sanitize_params_for_logging(params) when is_map(params) do
    sensitive_keys = ["password", "token", "secret", "key", "credential"]

    Enum.reduce(params, %{}, fn {key, value}, acc ->
      if key |> to_string() |> String.downcase() |> contains_sensitive_keyword?(sensitive_keys) do
        Map.put(acc, key, "[REDACTED]")
      else
        Map.put(acc, key, sanitize_value_for_logging(value))
      end
    end)
  end

  defp sanitize_params_for_logging(params), do: params

  defp sanitize_value_for_logging(value) when is_binary(value) and byte_size(value) > 200 do
    String.slice(value, 0, 200) <> "..."
  end

  defp sanitize_value_for_logging(value), do: value

  defp contains_sensitive_keyword?(key, sensitive_keys) do
    Enum.any?(sensitive_keys, &String.contains?(key, &1))
  end

  defp track_request_metrics(conn, duration_ms) do
    # Store performance metric in ETS table
    metric = %{
      method: conn.method,
      path: conn.request_path,
      status: conn.status,
      duration_ms: duration_ms,
      timestamp: System.system_time(:second),
      remote_ip: get_client_ip(conn)
    }

    # Store in ETS table for real-time dashboard (use unique ID as key)
    # Check if table exists first (it might not exist in certain modes like HAWKEYE)
    case :ets.whereis(:performance_metrics) do
      :undefined ->
        # Table doesn't exist - skip metrics storage
        :ok

      _table ->
        :ets.insert(:performance_metrics, {System.unique_integer([:positive]), metric})
    end

    # Update route statistics
    update_route_stats(conn.request_path, conn.status, duration_ms)

    # Clean old metrics periodically (keep last 1000 entries)
    cleanup_old_metrics()

    # Also log for structured collection
    Logger.info("Request metrics",
      metric_type: "request_duration",
      method: conn.method,
      path: conn.request_path,
      status: conn.status,
      duration_ms: duration_ms,
      timestamp: System.system_time(:millisecond)
    )
  end

  defp update_route_stats(path, status, duration_ms) do
    # Check if table exists first (might not exist in HAWKEYE mode)
    case :ets.whereis(:route_statistics) do
      :undefined ->
        # Table doesn't exist - skip route statistics
        :ok

      _table ->
        success = if status in 200..299, do: 1, else: 0
        error = if status >= 400, do: 1, else: 0

        key = {:route_stats, path}

        case :ets.lookup(:route_statistics, key) do
          [] ->
            stats = %{
              total_requests: 1,
              total_duration: duration_ms,
              success_count: success,
              error_count: error,
              last_updated: System.system_time(:second),
              avg_response_time: duration_ms,
              success_rate: success * 100.0
            }

            :ets.insert(:route_statistics, {key, stats})

          [{^key, current_stats}] ->
            new_total = current_stats.total_requests + 1
            new_success = current_stats.success_count + success

            updated_stats = %{
              total_requests: new_total,
              total_duration: current_stats.total_duration + duration_ms,
              success_count: new_success,
              error_count: current_stats.error_count + error,
              last_updated: System.system_time(:second),
              avg_response_time: (current_stats.total_duration + duration_ms) / new_total,
              success_rate: new_success / new_total * 100.0
            }

            :ets.insert(:route_statistics, {key, updated_stats})
        end
    end
  end

  defp cleanup_old_metrics do
    # Check if table exists first (might not exist in HAWKEYE mode)
    case :ets.whereis(:performance_metrics) do
      :undefined ->
        # Table doesn't exist - skip cleanup
        :ok

      _table ->
        # Only cleanup occasionally to avoid performance impact
        if :rand.uniform(100) == 1 do
          current_time = System.system_time(:second)
          # Keep last hour
          cutoff_time = current_time - 3600

          # Delete old metrics
          :ets.select_delete(:performance_metrics, [
            {{:"$1", %{timestamp: :"$2"}}, [{:<, :"$2", cutoff_time}], [true]}
          ])

          # Keep only the most recent 1000 metrics as fallback
          all_metrics = :ets.tab2list(:performance_metrics)

          if length(all_metrics) > 1000 do
            sorted_metrics = Enum.sort_by(all_metrics, fn {_id, metric} -> metric.timestamp end, :desc)
            to_keep = Enum.take(sorted_metrics, 1000)
            :ets.delete_all_objects(:performance_metrics)
            Enum.each(to_keep, &:ets.insert(:performance_metrics, &1))
          end
        end
    end
  end

  defp track_user_activity(conn, user, duration_ms) do
    Logger.info("User activity",
      metric_type: "user_activity",
      user_id: user.id,
      user_email: user.email,
      method: conn.method,
      path: conn.request_path,
      status: conn.status,
      duration_ms: duration_ms,
      timestamp: System.system_time(:millisecond)
    )
  end
end
