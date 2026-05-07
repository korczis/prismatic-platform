defmodule Sparkline.Auth.RateLimiter do
  @moduledoc """
  Rate limiting for API keys using ETS-based token bucket algorithm.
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

  require Logger

  @table_name :sparkline_rate_limiter
  @cleanup_interval :timer.minutes(5)

  # Client API

  @doc """
  Starts the rate limiter.
  """
  def start_link(_opts) do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  @doc """
  Checks if an API key has exceeded its rate limit.
  """
  def check(api_key_id, limits \\ nil) do
    GenServer.call(__MODULE__, {:check, api_key_id, limits}, 5_000)
  end

  @doc """
  Gets the current rate limit status for an API key.
  """
  def get_status(api_key_id) do
    GenServer.call(__MODULE__, {:get_status, api_key_id}, 5_000)
  end

  @doc """
  Resets the rate limit for an API key.
  """
  def reset(api_key_id) do
    GenServer.cast(__MODULE__, {:reset, api_key_id})
  end

  @doc """
  Returns the default per-minute rate limit.
  """
  def limit do
    60
  end

  # Server callbacks

  @impl true
  def init(_) do
    # Create ETS table for rate limiting
    :ets.new(@table_name, [:set, :public, :named_table, {:read_concurrency, true}])

    # Schedule periodic cleanup
    Process.send_after(self(), :cleanup, @cleanup_interval)

    {:ok, %{}}
  end

  @impl true
  def handle_call({:check, api_key_id, limits}, _from, state) do
    limits = limits || get_default_limits(api_key_id)
    now = System.system_time(:second)

    # Check both minute and hour limits
    minute_key = {api_key_id, :minute}
    hour_key = {api_key_id, :hour}

    minute_ok = check_limit(minute_key, now, 60, limits.per_minute)
    hour_ok = check_limit(hour_key, now, 3600, limits.per_hour)

    result =
      if minute_ok and hour_ok do
        # Increment counters
        increment_counter(minute_key, now, 60)
        increment_counter(hour_key, now, 3600)
        {:ok, :allowed}
      else
        # Calculate retry after (in seconds)
        retry_after = if not minute_ok, do: 60, else: 3600
        {:error, :rate_limited, retry_after}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_status, api_key_id}, _from, state) do
    now = System.system_time(:second)
    limits = get_default_limits(api_key_id)

    minute_key = {api_key_id, :minute}
    hour_key = {api_key_id, :hour}

    minute_count = get_current_count(minute_key, now, 60)
    hour_count = get_current_count(hour_key, now, 3600)

    status = %{
      minute: %{
        used: minute_count,
        limit: limits.per_minute,
        remaining: max(0, limits.per_minute - minute_count),
        resets_at: now + 60
      },
      hour: %{
        used: hour_count,
        limit: limits.per_hour,
        remaining: max(0, limits.per_hour - hour_count),
        resets_at: now + 3600
      }
    }

    {:reply, status, state}
  end

  @impl true
  def handle_cast({:reset, api_key_id}, state) do
    :ets.delete(@table_name, {api_key_id, :minute})
    :ets.delete(@table_name, {api_key_id, :hour})
    {:noreply, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    # Clean up old entries
    now = System.system_time(:second)
    # Keep last hour of data
    cutoff_time = now - 3600

    :ets.select_delete(@table_name, [
      {
        {:"$1", :"$2"},
        [{:<, :"$2", cutoff_time}],
        [true]
      }
    ])

    # Schedule next cleanup
    Process.send_after(self(), :cleanup, @cleanup_interval)

    {:noreply, state}
  end

  # Private functions

  defp check_limit(key, now, window_seconds, limit) do
    count = get_current_count(key, now, window_seconds)
    count < limit
  end

  defp get_current_count(key, now, window_seconds) do
    window_start = now - window_seconds

    case :ets.lookup(@table_name, key) do
      [] ->
        0

      [{^key, entries}] ->
        # Count entries within the window
        entries
        |> Enum.filter(fn timestamp -> timestamp > window_start end)
        |> Enum.count()
    end
  end

  defp increment_counter(key, now, window_seconds) do
    window_start = now - window_seconds

    case :ets.lookup(@table_name, key) do
      [] ->
        :ets.insert(@table_name, {key, [now]})

      [{^key, entries}] ->
        # Filter old entries and add new one
        new_entries =
          entries
          |> Enum.filter(fn timestamp -> timestamp > window_start end)
          |> then(&[now | &1])

        :ets.insert(@table_name, {key, new_entries})
    end
  end

  defp get_default_limits(_api_key_id) do
    # In production, fetch from database
    # For now, return default limits
    %{
      per_minute: 60,
      per_hour: 1000
    }
  end
end
