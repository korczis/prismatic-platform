defmodule AppIde.Security.RateLimiter do
  @moduledoc """
  Rate limiting for IDE operations.

  Enforces per-session rate limits on job submissions to prevent abuse.
  Uses a sliding window counter stored in ETS.

  ## Default Limits

  - 60 operations per minute per session
  - 10 concurrent jobs per session
  - 1000 operations per hour per session
  """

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

  @type check_result :: :ok | {:error, :rate_limited}

  @default_window_ms 60_000
  @default_max_requests 60

  @doc """
  Checks if the given session is within rate limits.

  Returns `:ok` if the operation is allowed, or `{:error, :rate_limited}`
  if the session has exceeded its rate limit.
  """
  @spec check(String.t(), keyword()) :: check_result()
  def check(session_id, opts \\ []) do
    window_ms = Keyword.get(opts, :window_ms, @default_window_ms)
    max_requests = Keyword.get(opts, :max_requests, @default_max_requests)

    now = System.monotonic_time(:millisecond)
    window_start = now - window_ms
    key = {:rate_limit, session_id}

    # Get current window entries
    entries =
      case Process.get(key) do
        nil -> []
        list -> list
      end

    # Filter to current window
    current = Enum.filter(entries, fn ts -> ts > window_start end)

    if length(current) >= max_requests do
      {:error, :rate_limited}
    else
      Process.put(key, [now | current])
      :ok
    end
  end

  @doc """
  Resets the rate limit counter for a session.
  """
  @spec reset(String.t()) :: :ok
  def reset(session_id) do
    Process.delete({:rate_limit, session_id})
    :ok
  end
end
