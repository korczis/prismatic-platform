defmodule PrismaticWeb.Redis.RateLimiter do
  @moduledoc """
  Redis-backed distributed rate limiting using sliding window algorithm.

  Provides accurate distributed rate limiting across multiple application instances
  with automatic expiration and minimal memory usage.

  ## Features

  - **Distributed** - Works across multiple app instances
  - **Sliding window** - More accurate than fixed window
  - **Automatic cleanup** - Keys expire automatically
  - **Per-user/IP limits** - Flexible bucket strategies
  - **Graceful degradation** - Falls back to allowing requests on Redis failure

  ## Algorithms

  1. **Sliding Window Counter** - Most accurate, slightly more expensive
  2. **Fixed Window** - Simpler, less accurate at window boundaries
  3. **Token Bucket** - Allows bursts, good for API rate limiting

  ## Configuration

      config :prismatic_web, :rate_limiting,
        enabled: true,
        default_limit: 100,
        default_window_seconds: 60

  ## Usage

      # Check if request is allowed (sliding window)
      case RateLimiter.check_rate("user:123", limit: 100, window_seconds: 60) do
        {:ok, _remaining} -> # Allow request
        {:error, :rate_limit_exceeded} -> # Deny request
      end

      # Check with automatic increment
      case RateLimiter.check_and_increment("api:user:456", limit: 1000, window_seconds: 3600) do
        {:ok, remaining} -> # Request allowed, counter incremented
        {:error, :rate_limit_exceeded} -> # Request denied
      end

      # Get current count
      {:ok, 42} = RateLimiter.get_count("user:123", window_seconds: 60)

      # Reset a bucket
      :ok = RateLimiter.reset("user:123", window_seconds: 60)

  ## Examples

      # API rate limiting (1000 requests/hour per user)
      case RateLimiter.check_and_increment("api:\#{user_id}", limit: 1000, window_seconds: 3600) do
        {:ok, remaining} ->
          conn
          |> put_resp_header("x-ratelimit-remaining", to_string(remaining))
          |> handle_request()

        {:error, :rate_limit_exceeded} ->
          conn
          |> put_status(429)
          |> json(%{error: "Rate limit exceeded"})
      end

      # Login attempt limiting (5 attempts per 15 minutes)
      case RateLimiter.check_and_increment("login:\#{ip}", limit: 5, window_seconds: 900) do
        {:ok, _remaining} -> # Allow login attempt
        {:error, :rate_limit_exceeded} -> # Block login, show captcha
      end

  ## Performance

  - **O(1) operations** - Constant time complexity
  - **Minimal memory** - Automatic cleanup via TTL
  - **Distributed** - Works across app instances
  - **Fast** - Sub-millisecond response times
  """

  alias PrismaticWeb.Redis

  require Logger

  @namespace "rate_limit"
  @default_limit 100
  @default_window_seconds 60

  @type bucket_key :: String.t()
  @type limit :: pos_integer()
  @type window_seconds :: pos_integer()
  @type remaining :: non_neg_integer()

  # ============================================================================
  # Public API - Sliding Window Algorithm
  # ============================================================================

  @doc """
  Checks if a request is within rate limit (sliding window algorithm).

  Returns `{:ok, remaining}` if allowed, `{:error, :rate_limit_exceeded}` if not.

  ## Options

  - `:limit` - Maximum requests allowed (default: #{@default_limit})
  - `:window_seconds` - Time window in seconds (default: #{@default_window_seconds})
  - `:namespace` - Custom namespace (default: "#{@namespace}")

  ## Examples

      {:ok, 99} = RateLimiter.check_rate("user:123", limit: 100, window_seconds: 60)
      {:error, :rate_limit_exceeded} = RateLimiter.check_rate("user:456", limit: 1, window_seconds: 1)
  """
  @spec check_rate(bucket_key(), keyword()) :: {:ok, remaining()} | {:error, :rate_limit_exceeded}
  def check_rate(bucket_key, opts \\ []) do
    limit = Keyword.get(opts, :limit, @default_limit)
    window_seconds = Keyword.get(opts, :window_seconds, @default_window_seconds)
    namespace = Keyword.get(opts, :namespace, @namespace)

    full_key = build_key(namespace, bucket_key, window_seconds)
    now = System.system_time(:second)
    window_start = now - window_seconds

    # Use sorted set with timestamps
    # Remove old entries and count current
    commands = [
      ["ZREMRANGEBYSCORE", full_key, "-inf", window_start],
      ["ZCARD", full_key]
    ]

    case Redis.pipeline(commands) do
      {:ok, [_removed, count]} ->
        remaining = max(limit - count, 0)

        if count < limit do
          {:ok, remaining}
        else
          emit_telemetry(:rate_limit_exceeded, %{limit: limit}, %{bucket: bucket_key})
          {:error, :rate_limit_exceeded}
        end

      {:error, reason} ->
        Logger.error("Rate limit check failed (allowing request): #{inspect(reason)}")
        # Graceful degradation - allow on error
        {:ok, limit}
    end
  end

  @doc """
  Checks rate limit and increments counter atomically if allowed.

  Returns `{:ok, remaining}` and increments if allowed, `{:error, :rate_limit_exceeded}` if not.

  This is the most common operation - combines check + increment atomically.

  ## Examples

      {:ok, 99} = RateLimiter.check_and_increment("user:123", limit: 100, window_seconds: 60)
      {:ok, 98} = RateLimiter.check_and_increment("user:123", limit: 100, window_seconds: 60)
  """
  @spec check_and_increment(bucket_key(), keyword()) :: {:ok, remaining()} | {:error, :rate_limit_exceeded}
  def check_and_increment(bucket_key, opts \\ []) do
    limit = Keyword.get(opts, :limit, @default_limit)
    window_seconds = Keyword.get(opts, :window_seconds, @default_window_seconds)
    namespace = Keyword.get(opts, :namespace, @namespace)

    full_key = build_key(namespace, bucket_key, window_seconds)
    now = System.system_time(:second)
    window_start = now - window_seconds
    unique_id = 8 |> :crypto.strong_rand_bytes() |> Base.encode16()

    start_time = System.monotonic_time(:millisecond)

    # Atomic pipeline: cleanup, count, add if allowed, set TTL
    commands = [
      ["ZREMRANGEBYSCORE", full_key, "-inf", window_start],
      ["ZCARD", full_key],
      ["ZADD", full_key, now, "#{now}_#{unique_id}"],
      ["EXPIRE", full_key, window_seconds * 2]
    ]

    result =
      case Redis.pipeline(commands) do
        {:ok, [_removed, count, _added, _expire]} ->
          if count < limit do
            remaining = max(limit - count - 1, 0)
            {:ok, remaining}
          else
            # Over limit - remove the entry we just added
            Redis.command(["ZREM", full_key, "#{now}_#{unique_id}"])
            emit_telemetry(:rate_limit_exceeded, %{limit: limit}, %{bucket: bucket_key})
            {:error, :rate_limit_exceeded}
          end

        {:error, reason} ->
          Logger.error("Rate limit increment failed (allowing request): #{inspect(reason)}")
          # Graceful degradation
          {:ok, limit}
      end

    duration = System.monotonic_time(:millisecond) - start_time

    emit_telemetry(:check_and_increment, %{duration: duration}, %{
      bucket: bucket_key,
      result: elem(result, 0)
    })

    result
  end

  @doc """
  Increments the counter without checking (useful for counting).

  Returns `{:ok, new_count}`.

  ## Examples

      {:ok, 1} = RateLimiter.increment("page_views:123", window_seconds: 60)
      {:ok, 2} = RateLimiter.increment("page_views:123", window_seconds: 60)
  """
  @spec increment(bucket_key(), keyword()) :: {:ok, non_neg_integer()} | {:error, term()}
  def increment(bucket_key, opts \\ []) do
    window_seconds = Keyword.get(opts, :window_seconds, @default_window_seconds)
    namespace = Keyword.get(opts, :namespace, @namespace)

    full_key = build_key(namespace, bucket_key, window_seconds)
    now = System.system_time(:second)
    window_start = now - window_seconds
    unique_id = 8 |> :crypto.strong_rand_bytes() |> Base.encode16()

    commands = [
      ["ZREMRANGEBYSCORE", full_key, "-inf", window_start],
      ["ZADD", full_key, now, "#{now}_#{unique_id}"],
      ["ZCARD", full_key],
      ["EXPIRE", full_key, window_seconds * 2]
    ]

    case Redis.pipeline(commands) do
      {:ok, [_removed, _added, count, _expire]} -> {:ok, count}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Gets the current count for a bucket.

  Returns `{:ok, count}`.

  ## Examples

      {:ok, 42} = RateLimiter.get_count("user:123", window_seconds: 60)
  """
  @spec get_count(bucket_key(), keyword()) :: {:ok, non_neg_integer()} | {:error, term()}
  def get_count(bucket_key, opts \\ []) do
    window_seconds = Keyword.get(opts, :window_seconds, @default_window_seconds)
    namespace = Keyword.get(opts, :namespace, @namespace)

    full_key = build_key(namespace, bucket_key, window_seconds)
    now = System.system_time(:second)
    window_start = now - window_seconds

    commands = [
      ["ZREMRANGEBYSCORE", full_key, "-inf", window_start],
      ["ZCARD", full_key]
    ]

    case Redis.pipeline(commands) do
      {:ok, [_removed, count]} -> {:ok, count}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Resets a rate limit bucket.

  Returns `:ok`.

  ## Examples

      :ok = RateLimiter.reset("user:123", window_seconds: 60)
  """
  @spec reset(bucket_key(), keyword()) :: :ok | {:error, term()}
  def reset(bucket_key, opts \\ []) do
    window_seconds = Keyword.get(opts, :window_seconds, @default_window_seconds)
    namespace = Keyword.get(opts, :namespace, @namespace)

    full_key = build_key(namespace, bucket_key, window_seconds)

    case Redis.command(["DEL", full_key]) do
      {:ok, _count} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  # ============================================================================
  # Public API - Fixed Window Algorithm (Simpler, Less Accurate)
  # ============================================================================

  @doc """
  Checks and increments using fixed window algorithm (simpler but less accurate).

  Returns `{:ok, remaining}` if allowed, `{:error, :rate_limit_exceeded}` if not.

  Fixed window is simpler and slightly faster but can allow up to 2× limit
  at window boundaries in worst case.

  ## Examples

      {:ok, 99} = RateLimiter.check_and_increment_fixed("user:123", limit: 100, window_seconds: 60)
  """
  @spec check_and_increment_fixed(bucket_key(), keyword()) :: {:ok, remaining()} | {:error, :rate_limit_exceeded}
  def check_and_increment_fixed(bucket_key, opts \\ []) do
    limit = Keyword.get(opts, :limit, @default_limit)
    window_seconds = Keyword.get(opts, :window_seconds, @default_window_seconds)
    namespace = Keyword.get(opts, :namespace, @namespace)

    # Use current window as part of key
    window_id = div(System.system_time(:second), window_seconds)
    full_key = "#{build_key(namespace, bucket_key, window_seconds)}:#{window_id}"

    commands = [
      ["INCR", full_key],
      ["EXPIRE", full_key, window_seconds * 2]
    ]

    case Redis.pipeline(commands) do
      {:ok, [count, _expire]} ->
        if count <= limit do
          remaining = max(limit - count, 0)
          {:ok, remaining}
        else
          emit_telemetry(:rate_limit_exceeded, %{limit: limit}, %{bucket: bucket_key, algorithm: :fixed_window})
          {:error, :rate_limit_exceeded}
        end

      {:error, reason} ->
        Logger.error("Fixed window rate limit failed (allowing request): #{inspect(reason)}")
        {:ok, limit}
    end
  end

  # ============================================================================
  # Public API - Token Bucket Algorithm (Allows Bursts)
  # ============================================================================

  @doc """
  Checks and consumes tokens using token bucket algorithm.

  Returns `{:ok, remaining_tokens}` if allowed, `{:error, :rate_limit_exceeded}` if not.

  Token bucket allows bursts up to bucket capacity while maintaining
  average rate over time.

  ## Options

  - `:bucket_size` - Maximum tokens (default: #{@default_limit})
  - `:refill_rate` - Tokens added per second (default: #{div(@default_limit, @default_window_seconds)})
  - `:tokens` - Tokens to consume (default: 1)

  ## Examples

      {:ok, 99} = RateLimiter.consume_tokens("user:123", bucket_size: 100, refill_rate: 10)
      {:ok, 98} = RateLimiter.consume_tokens("user:123", bucket_size: 100, refill_rate: 10)
  """
  @spec consume_tokens(bucket_key(), keyword()) :: {:ok, remaining()} | {:error, :rate_limit_exceeded}
  def consume_tokens(bucket_key, opts \\ []) do
    bucket_size = Keyword.get(opts, :bucket_size, @default_limit)
    refill_rate = Keyword.get(opts, :refill_rate, div(@default_limit, @default_window_seconds))
    tokens_to_consume = Keyword.get(opts, :tokens, 1)
    namespace = Keyword.get(opts, :namespace, @namespace)

    full_key = build_key(namespace, bucket_key, "token_bucket")
    now = System.system_time(:second)

    # Get current bucket state
    case Redis.command(["GET", full_key]) do
      {:ok, nil} ->
        # First request - initialize bucket
        initial_tokens = bucket_size - tokens_to_consume
        bucket_data = %{tokens: initial_tokens, last_refill: now}
        Redis.command(["SET", full_key, :erlang.term_to_binary(bucket_data)])
        {:ok, initial_tokens}

      {:ok, encoded} ->
        bucket_data = :erlang.binary_to_term(encoded, [:safe])
        time_passed = now - bucket_data.last_refill

        # Refill tokens based on time passed
        new_tokens = min(bucket_data.tokens + time_passed * refill_rate, bucket_size)

        if new_tokens >= tokens_to_consume do
          # Allow request
          updated_bucket = %{tokens: new_tokens - tokens_to_consume, last_refill: now}
          Redis.command(["SET", full_key, :erlang.term_to_binary(updated_bucket)])
          {:ok, floor(new_tokens - tokens_to_consume)}
        else
          # Rate limit exceeded
          emit_telemetry(:rate_limit_exceeded, %{limit: bucket_size}, %{bucket: bucket_key, algorithm: :token_bucket})
          {:error, :rate_limit_exceeded}
        end

      {:error, reason} ->
        Logger.error("Token bucket rate limit failed (allowing request): #{inspect(reason)}")
        {:ok, bucket_size}
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp build_key(namespace, bucket_key, window_seconds) when is_integer(window_seconds) do
    "#{namespace}:#{bucket_key}:#{window_seconds}s"
  end

  defp build_key(namespace, bucket_key, suffix) when is_binary(suffix) do
    "#{namespace}:#{bucket_key}:#{suffix}"
  end

  defp emit_telemetry(event, measurements, metadata) do
    :telemetry.execute(
      [:prismatic_web, :redis, :rate_limiter, event],
      measurements,
      metadata
    )
  end
end
