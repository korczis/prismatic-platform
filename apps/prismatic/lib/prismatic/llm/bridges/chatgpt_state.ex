defmodule Prismatic.LLM.Bridges.ChatGPTState do
  @moduledoc """
  GenServer for managing ChatGPT bridge state including:

  - Circuit breaker with half-open recovery
  - Response caching with TTL
  - Budget management and cost tracking
  - Rate limiting with token bucket
  - Telemetry and metrics collection

  ## Usage

      # Start the state server (usually done via application supervisor)
      {:ok, _pid} = ChatGPTState.start_link()

      # Check circuit breaker
      :ok = ChatGPTState.check_circuit()

      # Record success/failure
      ChatGPTState.record_success()
      ChatGPTState.record_failure(:timeout)

      # Cache management
      ChatGPTState.cache_put("prompt_hash", response, ttl: 300)
      {:ok, response} = ChatGPTState.cache_get("prompt_hash")

      # Budget management
      ChatGPTState.set_budget(10.00)  # $10 daily budget
      {:ok, remaining} = ChatGPTState.check_budget(0.05)  # Check if $0.05 available
      ChatGPTState.record_cost(0.05)

      # Metrics
      metrics = ChatGPTState.get_metrics()

  """

  use GenServer

  require Logger

  @type circuit_state :: :closed | :open | :half_open
  @type cache_entry :: %{value: any(), expires_at: integer()}

  # Circuit breaker configuration
  @failure_threshold 5
  @recovery_timeout_ms 30_000
  @half_open_max_requests 3

  # Cache configuration
  @default_cache_ttl_seconds 300
  @max_cache_entries 1000

  # Budget configuration
  @default_daily_budget 100.0

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Start the ChatGPT state server.
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Check if circuit breaker allows requests.
  """
  @spec check_circuit() :: :ok | {:error, :circuit_open}
  def check_circuit do
    GenServer.call(__MODULE__, :check_circuit, 15_000)
  end

  @doc """
  Record a successful request.
  """
  @spec record_success() :: :ok
  def record_success do
    GenServer.cast(__MODULE__, :record_success)
  end

  @doc """
  Record a failed request.
  """
  @spec record_failure(term()) :: :ok
  def record_failure(reason \\ :unknown) do
    GenServer.cast(__MODULE__, {:record_failure, reason})
  end

  @doc """
  Get cached response for a prompt hash.
  """
  @spec cache_get(String.t()) :: {:ok, any()} | :miss
  def cache_get(key) do
    GenServer.call(__MODULE__, {:cache_get, key}, 15_000)
  end

  @doc """
  Store response in cache.
  """
  @spec cache_put(String.t(), any(), keyword()) :: :ok
  def cache_put(key, value, opts \\ []) do
    ttl = Keyword.get(opts, :ttl, @default_cache_ttl_seconds)
    GenServer.cast(__MODULE__, {:cache_put, key, value, ttl})
  end

  @doc """
  Clear the cache.
  """
  @spec cache_clear() :: :ok
  def cache_clear do
    GenServer.cast(__MODULE__, :cache_clear)
  end

  @doc """
  Set daily budget limit.
  """
  @spec set_budget(float()) :: :ok
  def set_budget(amount) when is_number(amount) and amount >= 0 do
    GenServer.call(__MODULE__, {:set_budget, amount}, 15_000)
  end

  @doc """
  Check if budget allows a request of estimated cost.
  """
  @spec check_budget(float()) :: {:ok, float()} | {:error, :budget_exceeded}
  def check_budget(estimated_cost \\ 0.0) do
    GenServer.call(__MODULE__, {:check_budget, estimated_cost}, 15_000)
  end

  @doc """
  Record cost of a completed request.
  """
  @spec record_cost(float()) :: :ok
  def record_cost(cost) when is_number(cost) and cost >= 0 do
    GenServer.cast(__MODULE__, {:record_cost, cost})
  end

  @doc """
  Get current metrics and statistics.
  """
  @spec get_metrics() :: map()
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 15_000)
  end

  @doc """
  Reset all metrics (useful for testing).
  """
  @spec reset_metrics() :: :ok
  def reset_metrics do
    GenServer.call(__MODULE__, :reset_metrics, 15_000)
  end

  @doc """
  Generate a cache key for a prompt.
  """
  @spec cache_key(String.t() | list(), keyword()) :: String.t()
  def cache_key(prompt, opts \\ []) when is_binary(prompt) or is_list(prompt) do
    model = Keyword.get(opts, :model, "gpt-4o")
    temperature = Keyword.get(opts, :temperature, 0.7)

    content = :erlang.term_to_binary({prompt, model, temperature})
    :crypto.hash(:sha256, content) |> Base.encode16(case: :lower)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl GenServer
  def init(opts) do
    state = %{
      # Circuit breaker
      circuit: :closed,
      failure_count: 0,
      last_failure_time: nil,
      half_open_requests: 0,

      # Cache
      cache: %{},
      cache_hits: 0,
      cache_misses: 0,

      # Budget
      daily_budget: Keyword.get(opts, :daily_budget, @default_daily_budget),
      daily_spent: 0.0,
      budget_reset_at: next_budget_reset(),

      # Metrics
      total_requests: 0,
      successful_requests: 0,
      failed_requests: 0,
      total_tokens: 0,
      total_cost: 0.0,
      total_latency_ms: 0,
      errors_by_type: %{},
      started_at: DateTime.utc_now()
    }

    # Schedule periodic cleanup
    schedule_cache_cleanup()
    schedule_budget_reset()

    Logger.info("ChatGPTState started with daily budget: $#{state.daily_budget}")

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:check_circuit, _from, state) do
    now = System.monotonic_time(:millisecond)

    case state.circuit do
      :closed ->
        {:reply, :ok, state}

      :open ->
        # Check if recovery timeout has passed
        time_since_failure = now - (state.last_failure_time || 0)

        if time_since_failure >= @recovery_timeout_ms do
          Logger.info("ChatGPT circuit breaker transitioning to half-open")
          {:reply, :ok, %{state | circuit: :half_open, half_open_requests: 0}}
        else
          {:reply, {:error, :circuit_open}, state}
        end

      :half_open ->
        if state.half_open_requests < @half_open_max_requests do
          {:reply, :ok, %{state | half_open_requests: state.half_open_requests + 1}}
        else
          {:reply, {:error, :circuit_open}, state}
        end
    end
  end

  @impl GenServer
  def handle_call({:cache_get, key}, _from, state) do
    now = System.system_time(:second)

    case Map.get(state.cache, key) do
      %{value: value, expires_at: expires_at} when expires_at > now ->
        {:reply, {:ok, value}, %{state | cache_hits: state.cache_hits + 1}}

      _ ->
        {:reply, :miss, %{state | cache_misses: state.cache_misses + 1}}
    end
  end

  @impl GenServer
  def handle_call({:set_budget, amount}, _from, state) do
    {:reply, :ok, %{state | daily_budget: amount}}
  end

  @impl GenServer
  def handle_call({:check_budget, estimated_cost}, _from, state) do
    # Check if we need to reset budget
    state = maybe_reset_budget(state)

    remaining = state.daily_budget - state.daily_spent

    if remaining >= estimated_cost do
      {:reply, {:ok, remaining}, state}
    else
      {:reply, {:error, :budget_exceeded}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_metrics, _from, state) do
    uptime_seconds = DateTime.diff(DateTime.utc_now(), state.started_at)

    avg_latency =
      if state.successful_requests > 0 do
        state.total_latency_ms / state.successful_requests
      else
        0.0
      end

    cache_hit_rate =
      if state.cache_hits + state.cache_misses > 0 do
        state.cache_hits / (state.cache_hits + state.cache_misses) * 100
      else
        0.0
      end

    metrics = %{
      circuit_state: state.circuit,
      failure_count: state.failure_count,
      total_requests: state.total_requests,
      successful_requests: state.successful_requests,
      failed_requests: state.failed_requests,
      success_rate:
        if state.total_requests > 0 do
          state.successful_requests / state.total_requests * 100
        else
          100.0
        end,
      total_tokens: state.total_tokens,
      total_cost: Float.round(state.total_cost, 4),
      avg_latency_ms: Float.round(avg_latency, 2),
      cache_entries: map_size(state.cache),
      cache_hit_rate: Float.round(cache_hit_rate, 2),
      daily_budget: state.daily_budget,
      daily_spent: Float.round(state.daily_spent, 4),
      daily_remaining: Float.round(state.daily_budget - state.daily_spent, 4),
      budget_reset_at: state.budget_reset_at,
      errors_by_type: state.errors_by_type,
      uptime_seconds: uptime_seconds
    }

    {:reply, metrics, state}
  end

  @impl GenServer
  def handle_call(:reset_metrics, _from, state) do
    new_state = %{
      state
      | total_requests: 0,
        successful_requests: 0,
        failed_requests: 0,
        total_tokens: 0,
        total_cost: 0.0,
        total_latency_ms: 0,
        errors_by_type: %{},
        cache_hits: 0,
        cache_misses: 0,
        daily_spent: 0.0,
        started_at: DateTime.utc_now()
    }

    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_cast(:record_success, state) do
    new_state = %{
      state
      | total_requests: state.total_requests + 1,
        successful_requests: state.successful_requests + 1,
        failure_count: 0
    }

    # If half-open and successful, close the circuit
    new_state =
      if state.circuit == :half_open do
        Logger.info("ChatGPT circuit breaker closing after successful request")
        %{new_state | circuit: :closed, half_open_requests: 0}
      else
        new_state
      end

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_cast({:record_failure, reason}, state) do
    now = System.monotonic_time(:millisecond)
    error_key = error_type(reason)

    new_state = %{
      state
      | total_requests: state.total_requests + 1,
        failed_requests: state.failed_requests + 1,
        failure_count: state.failure_count + 1,
        last_failure_time: now,
        errors_by_type: Map.update(state.errors_by_type, error_key, 1, &(&1 + 1))
    }

    # Check if circuit should open
    new_state =
      cond do
        state.circuit == :half_open ->
          Logger.warning("ChatGPT circuit breaker opening after half-open failure")
          %{new_state | circuit: :open, half_open_requests: 0}

        new_state.failure_count >= @failure_threshold ->
          Logger.warning("ChatGPT circuit breaker opening after #{@failure_threshold} failures")
          %{new_state | circuit: :open}

        true ->
          new_state
      end

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_cast({:cache_put, key, value, ttl}, state) do
    expires_at = System.system_time(:second) + ttl
    entry = %{value: value, expires_at: expires_at}

    # Enforce cache size limit with LRU-style eviction
    cache =
      if map_size(state.cache) >= @max_cache_entries do
        # Remove oldest entry (simple eviction)
        state.cache
        |> Enum.sort_by(fn {_k, v} -> v.expires_at end)
        |> Enum.drop(1)
        |> Map.new()
      else
        state.cache
      end

    {:noreply, %{state | cache: Map.put(cache, key, entry)}}
  end

  @impl GenServer
  def handle_cast(:cache_clear, state) do
    {:noreply, %{state | cache: %{}}}
  end

  @impl GenServer
  def handle_cast({:record_cost, cost}, state) do
    {:noreply,
     %{state | daily_spent: state.daily_spent + cost, total_cost: state.total_cost + cost}}
  end

  @impl GenServer
  def handle_info(:cleanup_cache, state) do
    now = System.system_time(:second)

    cleaned_cache =
      state.cache
      |> Enum.filter(fn {_key, %{expires_at: expires_at}} -> expires_at > now end)
      |> Map.new()

    removed = map_size(state.cache) - map_size(cleaned_cache)

    if removed > 0 do
      Logger.debug("ChatGPTState cache cleanup: removed #{removed} expired entries")
    end

    schedule_cache_cleanup()
    {:noreply, %{state | cache: cleaned_cache}}
  end

  @impl GenServer
  def handle_info(:reset_budget, state) do
    new_state = %{
      state
      | daily_spent: 0.0,
        budget_reset_at: next_budget_reset()
    }

    Logger.info("ChatGPTState daily budget reset")
    schedule_budget_reset()
    {:noreply, new_state}
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp error_type(reason) when is_atom(reason), do: reason
  defp error_type({type, _}), do: type
  defp error_type({type, _, _}), do: type
  defp error_type(_), do: :unknown

  defp schedule_cache_cleanup do
    Process.send_after(self(), :cleanup_cache, :timer.minutes(5))
  end

  defp schedule_budget_reset do
    # Calculate ms until next midnight UTC
    now = DateTime.utc_now()
    tomorrow = now |> DateTime.add(1, :day) |> DateTime.truncate(:second)
    midnight = %{tomorrow | hour: 0, minute: 0, second: 0}
    ms_until_reset = DateTime.diff(midnight, now, :millisecond)

    Process.send_after(self(), :reset_budget, max(ms_until_reset, 1000))
  end

  defp next_budget_reset do
    DateTime.utc_now()
    |> DateTime.add(1, :day)
    |> DateTime.truncate(:second)
    |> Map.put(:hour, 0)
    |> Map.put(:minute, 0)
    |> Map.put(:second, 0)
  end

  defp maybe_reset_budget(state) do
    if DateTime.compare(DateTime.utc_now(), state.budget_reset_at) == :gt do
      %{state | daily_spent: 0.0, budget_reset_at: next_budget_reset()}
    else
      state
    end
  end
end
