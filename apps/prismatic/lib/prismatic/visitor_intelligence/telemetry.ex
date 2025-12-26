defmodule Prismatic.VisitorIntelligence.Telemetry do
  @moduledoc """
  Telemetry module for Visitor Intelligence facade.

  Provides telemetry event emission for:
  - Rate limiting events
  - API request tracking
  - Performance metrics
  - Error tracking

  Delegates to PrismaticVisitorIntelligence.Telemetry where applicable.
  """

  require Logger

  @prefix [:prismatic, :visitor_intelligence]

  @doc """
  Emit a rate limit blocked event.

  ## Parameters
    - client_ip: The client IP address
    - workspace_id: The workspace identifier
    - path: The request path
    - limit_type: Type of limit that was hit (e.g., :ip, :workspace)
    - retry_after: Seconds until retry is allowed
  """
  @spec emit_rate_limit_blocked(String.t(), String.t() | nil, String.t(), atom(), non_neg_integer()) :: :ok
  def emit_rate_limit_blocked(client_ip, workspace_id, path, limit_type, retry_after) do
    :telemetry.execute(
      @prefix ++ [:rate_limit, :blocked],
      %{count: 1, retry_after: retry_after},
      %{
        client_ip: client_ip,
        workspace_id: workspace_id,
        path: path,
        limit_type: limit_type,
        timestamp: DateTime.utc_now()
      }
    )

    Logger.debug("Rate limit blocked",
      client_ip: client_ip,
      workspace_id: workspace_id,
      limit_type: limit_type
    )

    :ok
  end

  @doc """
  Emit a rate limit allowed event.

  ## Parameters
    - client_ip: The client IP address
    - workspace_id: The workspace identifier
    - path: The request path
  """
  @spec emit_rate_limit_allowed(String.t(), String.t() | nil, String.t()) :: :ok
  def emit_rate_limit_allowed(client_ip, workspace_id, path) do
    :telemetry.execute(
      @prefix ++ [:rate_limit, :allowed],
      %{count: 1},
      %{
        client_ip: client_ip,
        workspace_id: workspace_id,
        path: path,
        timestamp: DateTime.utc_now()
      }
    )

    :ok
  end

  @doc """
  Emit an API request metric.
  """
  @spec emit_api_request(String.t(), atom(), non_neg_integer()) :: :ok
  def emit_api_request(path, method, status_code) do
    :telemetry.execute(
      @prefix ++ [:api, :request],
      %{count: 1},
      %{
        path: path,
        method: method,
        status_code: status_code,
        timestamp: DateTime.utc_now()
      }
    )

    :ok
  end

  @doc """
  Emit a score metric event (delegates to implementation).
  """
  @spec emit_score(atom(), float()) :: :ok
  def emit_score(type, score) when is_atom(type) and is_number(score) do
    :telemetry.execute(
      @prefix ++ [:score, type],
      %{value: score},
      %{type: type, timestamp: DateTime.utc_now()}
    )
  end

  @doc """
  Measure function execution time and emit telemetry.
  """
  @spec measure(atom(), (-> result)) :: result when result: term()
  def measure(operation, fun) when is_atom(operation) and is_function(fun, 0) do
    start_time = System.monotonic_time(:microsecond)
    result = fun.()
    duration = System.monotonic_time(:microsecond) - start_time

    :telemetry.execute(
      @prefix ++ [:operation, operation],
      %{duration_us: duration},
      %{timestamp: DateTime.utc_now()}
    )

    result
  end
end
