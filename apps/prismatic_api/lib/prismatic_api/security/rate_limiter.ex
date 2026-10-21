defmodule PrismaticApi.Security.RateLimiter do
  @moduledoc """
  Production-grade rate limiting system with multiple strategies.

  Supports various rate limiting algorithms and storage backends:
  - Token bucket (burst-friendly)
  - Fixed window (simple, memory efficient)
  - Sliding window log (accurate, memory intensive)
  - Sliding window counter (balanced approach)

  ## Rate Limiting Strategies

  ### 1. Token Bucket
  - Allows bursts up to bucket capacity
  - Tokens refill at constant rate
  - Good for APIs with bursty traffic

  ### 2. Fixed Window
  - Simple counter per time window
  - Memory efficient
  - Can allow bursts at window boundaries

  ### 3. Sliding Window Log
  - Tracks timestamp of each request
  - Most accurate rate limiting
  - Higher memory usage

  ### 4. Sliding Window Counter
  - Hybrid approach using multiple fixed windows
  - Good balance of accuracy and efficiency
  - Recommended for production

  ## Storage Backends

  - **ETS**: In-memory, single-node, fast
  - **Redis**: Distributed, persistent, atomic operations
  - **PostgreSQL**: Persistent, transactional, audit trail

  ## Usage

      # Configure in router pipeline
      plug PrismaticApi.Security.RateLimiter,
        strategy: :sliding_window_counter,
        backend: :redis,
        limit: 100,
        window_size: 60_000,  # 1 minute in milliseconds
        identifier: &RateLimiter.get_api_key/1

  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  invariant(:rate_limit_non_negative,
    level: :L1,
    description: "Rate limit counters are always non-negative",
    verification: :test
  )

  invariant(:token_replenishment_bounded,
    level: :L1,
    description: "Token replenishment does not exceed maximum capacity",
    verification: :test
  )

  import Plug.Conn

  alias PrismaticApi.Security.{ApiKeyManager, RateLimitBackend}

  require Logger

  @type strategy :: :token_bucket | :fixed_window | :sliding_window_log | :sliding_window_counter
  @type backend :: :ets | :redis | :postgres
  @type client_id :: String.t()
  @type limit_result :: :allowed | {:blocked, map()}

  @type rate_limit_config :: %{
          strategy: strategy(),
          backend: backend(),
          limit: pos_integer(),
          window_size: pos_integer(),
          burst_limit: pos_integer() | nil,
          identifier_fn: (Plug.Conn.t() -> String.t())
        }

  # Default configurations for different tiers
  @tier_configs %{
    free: %{
      requests_per_minute: 60,
      requests_per_hour: 1_000,
      burst_limit: 10
    },
    pro: %{
      requests_per_minute: 600,
      requests_per_hour: 10_000,
      burst_limit: 50
    },
    enterprise: %{
      requests_per_minute: 6_000,
      requests_per_hour: 100_000,
      burst_limit: 500
    }
  }

  # Plug Interface

  @doc """
  Plug for rate limiting API requests.

  ## Options

  - `:strategy` - Rate limiting algorithm (default: :sliding_window_counter)
  - `:backend` - Storage backend (default: :ets)
  - `:limit` - Base rate limit (requests per window)
  - `:window_size` - Time window in milliseconds
  - `:identifier` - Function to extract identifier from conn
  - `:tier_aware` - Use API key tier limits (default: true)
  """
  def init(opts) when is_list(opts) do
    %{
      strategy: Keyword.get(opts, :strategy, :sliding_window_counter),
      backend: Keyword.get(opts, :backend, :ets),
      limit: Keyword.get(opts, :limit, 100),
      window_size: Keyword.get(opts, :window_size, 60_000),
      burst_limit: Keyword.get(opts, :burst_limit),
      identifier_fn: Keyword.get(opts, :identifier, &get_client_identifier/1),
      tier_aware: Keyword.get(opts, :tier_aware, true)
    }
  end

  @impl true
  def init({:server, opts}) do
    backend = Keyword.get(opts, :backend, :ets)

    # Initialize the storage backend
    RateLimitBackend.init(backend, opts)

    # Schedule cleanup of expired entries
    schedule_cleanup()

    {:ok, %{backend: backend, cleanup_interval: Keyword.get(opts, :cleanup_interval, 60_000)}}
  end

  def call(conn, config) do
    identifier = config.identifier_fn.(conn)

    # Get rate limit configuration based on API key tier
    limit_config =
      if config.tier_aware do
        get_tier_based_limits(conn, config)
      else
        config
      end

    case check_rate_limit(identifier, limit_config) do
      :allowed ->
        conn
        |> put_resp_header("x-ratelimit-limit", to_string(limit_config.limit))
        |> put_resp_header(
          "x-ratelimit-remaining",
          to_string(get_remaining(identifier, limit_config))
        )
        |> put_resp_header(
          "x-ratelimit-reset",
          to_string(get_reset_time(identifier, limit_config))
        )

      {:blocked, info} ->
        conn
        |> put_status(429)
        |> put_resp_header("x-ratelimit-limit", to_string(limit_config.limit))
        |> put_resp_header("x-ratelimit-remaining", "0")
        |> put_resp_header("x-ratelimit-reset", to_string(info.reset_time))
        |> put_resp_header("retry-after", to_string(info.retry_after))
        |> Phoenix.Controller.json(%{
          ok: false,
          error: "Rate limit exceeded",
          code: "RATE_LIMIT_EXCEEDED",
          details: %{
            limit: limit_config.limit,
            window_size_seconds: div(limit_config.window_size, 1000),
            retry_after_seconds: info.retry_after
          }
        })
        |> halt()
    end
  end

  # GenServer for managing rate limit state

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, {:server, opts}, name: __MODULE__)
  end

  @impl true
  def handle_info(:cleanup, state) do
    RateLimitBackend.cleanup_expired(state.backend)
    schedule_cleanup()
    {:noreply, state}
  end

  # Catch-all: without it any message other than :cleanup raises
  # FunctionClauseError and restarts the limiter, which loses the ETS counters
  # it owns and so resets every client's window. The guardrail event is for
  # telemetry handlers to count.
  @impl true
  def handle_info(message, state) do
    summary = inspect(message, limit: 10, printable_limit: 200)
    Logger.warning("[API RateLimiter] Unexpected message ignored: #{summary}")

    :telemetry.execute(
      [:prismatic, :guardrail, :unexpected_message],
      %{count: 1},
      %{module: __MODULE__}
    )

    {:noreply, state}
  end

  # Core Rate Limiting Logic

  @doc """
  Checks if a request should be allowed based on current rate limits.
  """
  @spec check_rate_limit(client_id(), rate_limit_config()) :: limit_result()
  def check_rate_limit(identifier, config) do
    case config.strategy do
      :token_bucket ->
        check_token_bucket(identifier, config)

      :fixed_window ->
        check_fixed_window(identifier, config)

      :sliding_window_log ->
        check_sliding_window_log(identifier, config)

      :sliding_window_counter ->
        check_sliding_window_counter(identifier, config)
    end
  end

  # Token Bucket Implementation
  defp check_token_bucket(identifier, config) do
    bucket_key = "bucket:#{identifier}"
    now = System.monotonic_time(:millisecond)

    case RateLimitBackend.get(config.backend, bucket_key) do
      nil ->
        # Initialize bucket
        bucket = %{
          # Consume one token for this request
          tokens: config.limit - 1,
          last_refill: now
        }

        RateLimitBackend.set(config.backend, bucket_key, bucket)
        :allowed

      bucket ->
        # Calculate tokens to add based on time passed
        time_passed = now - bucket.last_refill
        tokens_to_add = div(time_passed * config.limit, config.window_size)

        # Update bucket
        new_tokens = min(config.limit, bucket.tokens + tokens_to_add)

        if new_tokens > 0 do
          updated_bucket = %{
            tokens: new_tokens - 1,
            last_refill: now
          }

          RateLimitBackend.set(config.backend, bucket_key, updated_bucket)
          :allowed
        else
          retry_after = div(config.window_size - time_passed, 1000)
          {:blocked, %{reset_time: now + config.window_size, retry_after: retry_after}}
        end
    end
  end

  # Fixed Window Implementation
  defp check_fixed_window(identifier, config) do
    window_start =
      div(System.monotonic_time(:millisecond), config.window_size) * config.window_size

    window_key = "window:#{identifier}:#{window_start}"

    case RateLimitBackend.increment(config.backend, window_key) do
      count when count <= config.limit ->
        # Set expiration for the window
        RateLimitBackend.expire(config.backend, window_key, config.window_size)
        :allowed

      _count ->
        retry_after =
          div(
            config.window_size - rem(System.monotonic_time(:millisecond), config.window_size),
            1000
          )

        {:blocked, %{reset_time: window_start + config.window_size, retry_after: retry_after}}
    end
  end

  # Sliding Window Log Implementation
  defp check_sliding_window_log(identifier, config) do
    log_key = "log:#{identifier}"
    now = System.monotonic_time(:millisecond)
    window_start = now - config.window_size

    # Get existing log and remove old entries
    log = RateLimitBackend.get(config.backend, log_key) || []
    recent_requests = Enum.filter(log, &(&1 > window_start))

    if length(recent_requests) < config.limit do
      # Add current request to log
      updated_log = [now | recent_requests]
      RateLimitBackend.set(config.backend, log_key, updated_log)
      RateLimitBackend.expire(config.backend, log_key, config.window_size)
      :allowed
    else
      # Calculate retry after based on oldest request in window
      oldest_request = Enum.min(recent_requests)
      retry_after = div(oldest_request + config.window_size - now, 1000)
      {:blocked, %{reset_time: oldest_request + config.window_size, retry_after: retry_after}}
    end
  end

  # Sliding Window Counter Implementation
  defp check_sliding_window_counter(identifier, config) do
    now = System.monotonic_time(:millisecond)
    window_size = config.window_size
    # 10 sub-windows
    sub_window_size = div(window_size, 10)

    current_window = div(now, sub_window_size)
    previous_window = current_window - 1

    current_key = "swc:#{identifier}:#{current_window}"
    previous_key = "swc:#{identifier}:#{previous_window}"

    # Get counts from current and previous windows
    current_count = RateLimitBackend.get(config.backend, current_key) || 0
    previous_count = RateLimitBackend.get(config.backend, previous_key) || 0

    # Calculate overlap weight for previous window
    overlap_weight = rem(now, sub_window_size) / sub_window_size
    estimated_count = current_count + previous_count * (1 - overlap_weight)

    if estimated_count < config.limit do
      # Increment current window counter
      RateLimitBackend.increment(config.backend, current_key)
      RateLimitBackend.expire(config.backend, current_key, window_size)
      :allowed
    else
      retry_after = div(sub_window_size - rem(now, sub_window_size), 1000)
      reset_time = (current_window + 1) * sub_window_size
      {:blocked, %{reset_time: reset_time, retry_after: retry_after}}
    end
  end

  # Helper Functions

  defp get_tier_based_limits(conn, base_config) do
    case get_api_key_from_conn(conn) do
      nil ->
        # No API key, use IP-based limits
        base_config

      api_key ->
        case ApiKeyManager.validate_key(api_key, ip: get_client_ip(conn)) do
          {:ok, key_info} ->
            tier_config = Map.get(@tier_configs, key_info.tier, @tier_configs.free)

            %{
              base_config
              | limit: tier_config.requests_per_minute,
                burst_limit: tier_config.burst_limit
            }

          {:error, _reason} ->
            base_config
        end
    end
  end

  defp get_client_identifier(conn) do
    # Prefer API key over IP for identification
    case get_api_key_from_conn(conn) do
      nil -> "ip:#{get_client_ip(conn)}"
      api_key -> "key:#{api_key}"
    end
  end

  defp get_api_key_from_conn(conn) do
    case get_req_header(conn, "authorization") do
      ["Bearer " <> token] ->
        token

      _ ->
        case conn.query_params do
          %{"api_key" => key} -> key
          _ -> nil
        end
    end
  end

  defp get_client_ip(conn) do
    case get_req_header(conn, "x-forwarded-for") do
      [ip | _] -> ip |> String.split(",") |> List.first() |> String.trim()
      [] -> conn.remote_ip |> :inet.ntoa() |> to_string()
    end
  rescue
    _e in [ArgumentError, RuntimeError] -> "unknown"
  end

  defp get_remaining(_identifier, config) do
    # This would calculate remaining requests based on current usage
    # Implementation depends on the storage backend and strategy
    config.limit
  end

  defp get_reset_time(_identifier, config) do
    # Calculate when the rate limit window resets
    now = System.monotonic_time(:millisecond)
    window_start = div(now, config.window_size) * config.window_size
    div(window_start + config.window_size, 1000)
  end

  defp schedule_cleanup do
    # Cleanup every minute
    Process.send_after(self(), :cleanup, 60_000)
  end

  @doc """
  Returns the current rate limit status for an identifier.
  """
  @spec get_status(client_id(), rate_limit_config()) :: map()
  def get_status(identifier, config) do
    %{
      identifier: identifier,
      limit: config.limit,
      window_size: config.window_size,
      remaining: get_remaining(identifier, config),
      reset_time: get_reset_time(identifier, config),
      strategy: config.strategy,
      tier: get_tier_from_identifier(identifier)
    }
  end

  defp get_tier_from_identifier("key:" <> api_key) do
    case ApiKeyManager.validate_key(api_key) do
      {:ok, key_info} -> key_info.tier
      _ -> :unknown
    end
  end

  defp get_tier_from_identifier("ip:" <> _ip), do: :free
  defp get_tier_from_identifier(_), do: :unknown
end
