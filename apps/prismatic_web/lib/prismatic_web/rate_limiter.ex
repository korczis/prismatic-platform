defmodule PrismaticWeb.RateLimiter do
  @moduledoc """
  In-memory rate limiting for API requests.

  Provides simple rate limiting using ETS for development
  and testing. For production, use Redis-backed rate limiting.

  ## Features

  - Token-based rate limiting
  - Configurable limits per token
  - Automatic cleanup of expired entries
  - Thread-safe with ETS concurrency

  ## Usage

      # Check if request is within rate limit
      case RateLimiter.check_limit(token_hash, 1000) do
        :ok -> proceed_with_request()
        {:error, :rate_limit_exceeded} -> return_429()
      end
  """

  use GenServer

  require Logger

  @table_name :rate_limiter_table
  @cleanup_interval to_timeout(minute: 5)
  @default_window_ms to_timeout(hour: 1)

  # Client API

  @doc """
  Starts the rate limiter GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Checks if a token is within its rate limit.

  ## Parameters

  - `token_hash` - Hashed token identifier
  - `limit` - Maximum requests allowed per window

  ## Returns

  - `:ok` - Request is within limit (also the fail-open result if the ETS table
    is unavailable — see the `rescue` clause)
  - `{:error, :rate_limit_exceeded}` - Limit exceeded

  Callers must match exactly these two results. The function never raises on a
  rate-limiter fault — it fails open to `:ok`. Used both as a request Plug and
  directly from LiveView (e.g. `PrismaticWeb.Live.Public.LandingLive` keys the
  early-access form on a hashed client identifier).
  """
  @spec check_limit(String.t(), pos_integer()) :: :ok | {:error, :rate_limit_exceeded}
  def check_limit(token_hash, limit) when is_binary(token_hash) and is_integer(limit) and limit > 0 do
    ensure_table_exists()

    current_time = System.system_time(:millisecond)
    window_start = current_time - @default_window_ms

    case :ets.lookup(@table_name, token_hash) do
      [] ->
        # First request for this token
        :ets.insert(@table_name, {token_hash, 1, current_time})
        :ok

      [{^token_hash, count, first_request_time}] ->
        if first_request_time < window_start do
          # Window expired, reset counter
          :ets.insert(@table_name, {token_hash, 1, current_time})
          :ok
        else
          if count >= limit do
            {:error, :rate_limit_exceeded}
          else
            :ets.update_counter(@table_name, token_hash, {2, 1})
            :ok
          end
        end
    end
  rescue
    e in [ArgumentError] ->
      Logger.warning("[RateLimiter] Error checking limit: #{inspect(e)}")
      # Fail open - allow request if the ETS table is unavailable
      :ok
  end

  @doc """
  Gets the current request count for a token.
  """
  @spec get_count(String.t()) :: non_neg_integer()
  def get_count(token_hash) when is_binary(token_hash) do
    ensure_table_exists()

    case :ets.lookup(@table_name, token_hash) do
      [{^token_hash, count, _}] -> count
      [] -> 0
    end
  rescue
    _e in [ArgumentError] -> 0
  end

  @doc """
  Resets the rate limit counter for a token.
  """
  @spec reset(String.t()) :: :ok
  def reset(token_hash) when is_binary(token_hash) do
    ensure_table_exists()
    :ets.delete(@table_name, token_hash)
    :ok
  rescue
    _e in [ArgumentError] -> :ok
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS table if not exists
    create_table()

    # Schedule periodic cleanup
    schedule_cleanup()

    {:ok, %{started_at: DateTime.utc_now()}}
  end

  @impl true
  def handle_info(:cleanup, state) do
    cleanup_expired_entries()
    schedule_cleanup()
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # Private Functions

  defp create_table do
    case :ets.whereis(@table_name) do
      :undefined ->
        :ets.new(@table_name, [
          :set,
          :public,
          :named_table,
          {:read_concurrency, true},
          {:write_concurrency, true}
        ])

      _ref ->
        :ok
    end
  end

  defp ensure_table_exists do
    case :ets.whereis(@table_name) do
      :undefined -> create_table()
      _ref -> :ok
    end
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end

  defp cleanup_expired_entries do
    current_time = System.system_time(:millisecond)
    window_start = current_time - @default_window_ms

    # Find and delete expired entries
    expired =
      :ets.foldl(
        fn {token_hash, _count, first_request_time}, acc ->
          if first_request_time < window_start do
            [token_hash | acc]
          else
            acc
          end
        end,
        [],
        @table_name
      )

    Enum.each(expired, &:ets.delete(@table_name, &1))

    if expired != [] do
      Logger.debug("[RateLimiter] Cleaned up #{length(expired)} expired entries")
    end
  rescue
    e in [ArgumentError] ->
      Logger.warning("[RateLimiter] Cleanup error: #{inspect(e)}")
  end
end
