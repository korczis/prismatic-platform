defmodule PrismaticApi.Enterprise.RateLimitTiers do
  @moduledoc """
  Tiered rate limiting system for the Prismatic API.

  Provides differentiated rate limits based on subscription tiers:
  - Free tier: Basic limits
  - Pro tier: Higher limits with burst capacity
  - Enterprise tier: Custom limits with dedicated quotas

  ## Tier Configuration

  | Tier | Requests/min | Burst | Daily Quota |
  |------|-------------|-------|-------------|
  | Free | 60 | 10 | 10,000 |
  | Pro | 600 | 100 | 100,000 |
  | Enterprise | 6,000 | 1,000 | Unlimited |

  ## Usage

      # Check rate limit
      case RateLimitTiers.check_rate_limit(client_id, tier) do
        :ok -> proceed_with_request()
        {:error, :rate_limited, retry_after} -> send_429_response(retry_after)
      end

      # Get tier info
      tier_info = RateLimitTiers.get_tier(:pro)
  """

  use GenServer

  require Logger

  @type tier :: :free | :pro | :enterprise | :unlimited
  @type client_id :: String.t()

  @type tier_config :: %{
          name: tier(),
          requests_per_minute: pos_integer() | :unlimited,
          burst_capacity: pos_integer(),
          daily_quota: pos_integer() | :unlimited,
          concurrent_requests: pos_integer(),
          features: [atom()]
        }

  @type rate_limit_result ::
          :ok | {:error, :rate_limited, pos_integer()} | {:error, :quota_exceeded}

  # ETS tables
  @rate_limit_table :prismatic_api_rate_limits
  @daily_quota_table :prismatic_api_daily_quotas

  # Tier definitions
  @tiers %{
    free: %{
      name: :free,
      requests_per_minute: 60,
      burst_capacity: 10,
      daily_quota: 10_000,
      concurrent_requests: 5,
      features: [:rest_api, :openapi_spec]
    },
    pro: %{
      name: :pro,
      requests_per_minute: 600,
      burst_capacity: 100,
      daily_quota: 100_000,
      concurrent_requests: 50,
      features: [:rest_api, :openapi_spec, :graphql, :webhooks, :priority_support]
    },
    enterprise: %{
      name: :enterprise,
      requests_per_minute: 6_000,
      burst_capacity: 1_000,
      daily_quota: :unlimited,
      concurrent_requests: 500,
      features: [
        :rest_api,
        :openapi_spec,
        :graphql,
        :webhooks,
        :realtime,
        :sla,
        :dedicated_support,
        :custom_limits
      ]
    },
    unlimited: %{
      name: :unlimited,
      requests_per_minute: :unlimited,
      burst_capacity: :unlimited,
      daily_quota: :unlimited,
      concurrent_requests: :unlimited,
      features: [:all]
    }
  }

  # Window size in seconds
  @window_size 60
  @quota_reset_hour 0

  # Client API

  @doc """
  Starts the RateLimitTiers GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Checks if a request is allowed under the rate limit.

  ## Parameters

  - `client_id` - Unique client identifier (user ID, API key, etc.)
  - `tier` - The tier to apply (default: :free)
  - `cost` - Request cost/weight (default: 1)

  ## Returns

  - `:ok` - Request allowed
  - `{:error, :rate_limited, retry_after}` - Rate limited, retry after N seconds
  - `{:error, :quota_exceeded}` - Daily quota exceeded
  """
  @spec check_rate_limit(client_id(), tier(), pos_integer()) :: rate_limit_result()
  def check_rate_limit(client_id, tier \\ :free, cost \\ 1) do
    GenServer.call(__MODULE__, {:check_rate_limit, client_id, tier, cost}, 15_000)
  end

  @doc """
  Records a completed request (decrements concurrent count).
  """
  @spec record_completion(client_id()) :: :ok
  def record_completion(client_id) do
    GenServer.cast(__MODULE__, {:record_completion, client_id})
  end

  @doc """
  Gets the tier configuration.
  """
  @spec get_tier(tier()) :: tier_config()
  def get_tier(tier) do
    Map.get(@tiers, tier, @tiers.free)
  end

  @doc """
  Returns all tier configurations.
  """
  @spec all_tiers() :: %{tier() => tier_config()}
  def all_tiers, do: @tiers

  @doc """
  Gets rate limit status for a client.
  """
  @spec get_status(client_id(), tier()) :: map()
  def get_status(client_id, tier \\ :free) do
    GenServer.call(__MODULE__, {:get_status, client_id, tier}, 15_000)
  end

  @doc """
  Resets rate limit for a client (admin function).
  """
  @spec reset_limit(client_id()) :: :ok
  def reset_limit(client_id) do
    GenServer.cast(__MODULE__, {:reset_limit, client_id})
  end

  @doc """
  Sets a custom rate limit for a client.
  """
  @spec set_custom_limit(client_id(), pos_integer()) :: :ok
  def set_custom_limit(client_id, limit) do
    GenServer.cast(__MODULE__, {:set_custom_limit, client_id, limit})
  end

  @doc """
  Gets rate limiting statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 15_000)
  end

  # Server callbacks

  @impl true
  def init(_opts) do
    # Create ETS tables
    :ets.new(@rate_limit_table, [:set, :named_table, :public])
    :ets.new(@daily_quota_table, [:set, :named_table, :public])

    state = %{
      total_requests: 0,
      total_limited: 0,
      total_quota_exceeded: 0,
      custom_limits: %{}
    }

    # Schedule daily quota reset
    schedule_quota_reset()

    # Schedule window cleanup
    schedule_window_cleanup()

    {:ok, state}
  end

  @impl true
  def handle_call({:check_rate_limit, client_id, tier, cost}, _from, state) do
    tier_config = get_effective_tier(client_id, tier, state)
    now = System.os_time(:second)
    window_start = div(now, @window_size) * @window_size

    state = %{state | total_requests: state.total_requests + 1}

    # Check daily quota first
    case check_daily_quota(client_id, tier_config, cost) do
      {:error, :quota_exceeded} ->
        state = %{state | total_quota_exceeded: state.total_quota_exceeded + 1}
        emit_rate_limit_telemetry(client_id, tier, :quota_exceeded)
        {:reply, {:error, :quota_exceeded}, state}

      :ok ->
        # Check rate limit
        case check_window_limit(client_id, tier_config, window_start, cost) do
          :ok ->
            # Check concurrent requests
            case check_concurrent_limit(client_id, tier_config) do
              :ok ->
                record_request(client_id, window_start, cost)
                {:reply, :ok, state}

              {:error, :concurrent_limit} ->
                state = %{state | total_limited: state.total_limited + 1}
                emit_rate_limit_telemetry(client_id, tier, :concurrent_limit)
                {:reply, {:error, :rate_limited, 1}, state}
            end

          {:error, :rate_limited, retry_after} ->
            state = %{state | total_limited: state.total_limited + 1}
            emit_rate_limit_telemetry(client_id, tier, :rate_limited)
            {:reply, {:error, :rate_limited, retry_after}, state}
        end
    end
  end

  @impl true
  def handle_call({:get_status, client_id, tier}, _from, state) do
    tier_config = get_effective_tier(client_id, tier, state)
    now = System.os_time(:second)
    window_start = div(now, @window_size) * @window_size

    # Get current window count
    window_count =
      case :ets.lookup(@rate_limit_table, {client_id, window_start}) do
        [{_, count, _}] -> count
        [] -> 0
      end

    # Get daily quota usage
    today = Date.utc_today() |> Date.to_string()

    quota_used =
      case :ets.lookup(@daily_quota_table, {client_id, today}) do
        [{_, count}] -> count
        [] -> 0
      end

    status = %{
      tier: tier_config.name,
      rate_limit: %{
        current: window_count,
        limit: tier_config.requests_per_minute,
        remaining: max(0, tier_config.requests_per_minute - window_count),
        reset_at: window_start + @window_size
      },
      daily_quota: %{
        used: quota_used,
        limit: tier_config.daily_quota,
        remaining:
          if tier_config.daily_quota == :unlimited do
            :unlimited
          else
            max(0, tier_config.daily_quota - quota_used)
          end
      }
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    rate_limit_entries = :ets.info(@rate_limit_table, :size)
    quota_entries = :ets.info(@daily_quota_table, :size)

    stats = %{
      total_requests: state.total_requests,
      total_limited: state.total_limited,
      total_quota_exceeded: state.total_quota_exceeded,
      rate_limit_entries: rate_limit_entries,
      quota_entries: quota_entries,
      custom_limits_count: map_size(state.custom_limits)
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_cast({:record_completion, client_id}, state) do
    key = {:concurrent, client_id}

    case :ets.lookup(@rate_limit_table, key) do
      [{^key, count}] when count > 0 ->
        :ets.insert(@rate_limit_table, {key, count - 1})

      _ ->
        :ok
    end

    {:noreply, state}
  end

  @impl true
  def handle_cast({:reset_limit, client_id}, state) do
    now = System.os_time(:second)
    window_start = div(now, @window_size) * @window_size

    :ets.delete(@rate_limit_table, {client_id, window_start})
    :ets.delete(@rate_limit_table, {:concurrent, client_id})

    Logger.info("Rate limit reset for client: #{client_id}")
    {:noreply, state}
  end

  @impl true
  def handle_cast({:set_custom_limit, client_id, limit}, state) do
    state = put_in(state.custom_limits[client_id], limit)
    Logger.info("Custom rate limit set for #{client_id}: #{limit}")
    {:noreply, state}
  end

  @impl true
  def handle_info(:reset_daily_quotas, state) do
    :ets.delete_all_objects(@daily_quota_table)
    Logger.info("Daily quotas reset")
    schedule_quota_reset()
    {:noreply, state}
  end

  @impl true
  def handle_info(:cleanup_windows, state) do
    now = System.os_time(:second)
    cutoff = now - @window_size * 2

    # Delete old window entries
    :ets.tab2list(@rate_limit_table)
    |> Enum.each(fn
      {{client, window}, _, _} when window < cutoff ->
        :ets.delete(@rate_limit_table, {client, window})

      _ ->
        :ok
    end)

    schedule_window_cleanup()
    {:noreply, state}
  end

  # Private functions

  defp get_effective_tier(client_id, tier, state) do
    tier_config = Map.get(@tiers, tier, @tiers.free)

    # Apply custom limit if set
    case Map.get(state.custom_limits, client_id) do
      nil ->
        tier_config

      custom_limit ->
        %{tier_config | requests_per_minute: custom_limit}
    end
  end

  defp check_daily_quota(_client_id, %{daily_quota: :unlimited}, _cost), do: :ok

  defp check_daily_quota(client_id, %{daily_quota: quota}, cost) do
    today = Date.utc_today() |> Date.to_string()
    key = {client_id, today}

    current =
      case :ets.lookup(@daily_quota_table, key) do
        [{^key, count}] -> count
        [] -> 0
      end

    if current + cost <= quota do
      :ets.insert(@daily_quota_table, {key, current + cost})
      :ok
    else
      {:error, :quota_exceeded}
    end
  end

  defp check_window_limit(_client_id, %{requests_per_minute: :unlimited}, _window_start, _cost),
    do: :ok

  defp check_window_limit(client_id, tier_config, window_start, cost) do
    key = {client_id, window_start}
    limit = tier_config.requests_per_minute
    burst = tier_config.burst_capacity

    case :ets.lookup(@rate_limit_table, key) do
      [{^key, current, _}] ->
        if current + cost <= limit + burst do
          :ok
        else
          # Calculate retry after
          now = System.os_time(:second)
          retry_after = window_start + @window_size - now
          {:error, :rate_limited, max(1, retry_after)}
        end

      [] ->
        :ok
    end
  end

  defp check_concurrent_limit(_client_id, %{concurrent_requests: :unlimited}), do: :ok

  defp check_concurrent_limit(client_id, tier_config) do
    key = {:concurrent, client_id}

    current =
      case :ets.lookup(@rate_limit_table, key) do
        [{^key, count}] -> count
        [] -> 0
      end

    if current < tier_config.concurrent_requests do
      :ets.insert(@rate_limit_table, {key, current + 1})
      :ok
    else
      {:error, :concurrent_limit}
    end
  end

  defp record_request(client_id, window_start, cost) do
    key = {client_id, window_start}
    now = System.os_time(:second)

    case :ets.lookup(@rate_limit_table, key) do
      [{^key, count, _}] ->
        :ets.insert(@rate_limit_table, {key, count + cost, now})

      [] ->
        :ets.insert(@rate_limit_table, {key, cost, now})
    end
  end

  defp schedule_quota_reset do
    # Calculate time until next reset hour
    now = DateTime.utc_now()
    tomorrow = Date.add(Date.utc_today(), 1)
    reset_time = DateTime.new!(tomorrow, Time.new!(@quota_reset_hour, 0, 0))
    delay = DateTime.diff(reset_time, now, :millisecond)
    Process.send_after(self(), :reset_daily_quotas, delay)
  end

  defp schedule_window_cleanup do
    Process.send_after(self(), :cleanup_windows, @window_size * 1000)
  end

  defp emit_rate_limit_telemetry(client_id, tier, reason) do
    :telemetry.execute(
      [:prismatic_api, :rate_limit, reason],
      %{count: 1},
      %{client_id: client_id, tier: tier}
    )
  end
end
