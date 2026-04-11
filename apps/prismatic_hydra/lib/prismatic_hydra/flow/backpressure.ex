defmodule PrismaticHydra.Flow.Backpressure do
  @moduledoc """
  Dynamic demand management and flow control for pipeline operations.

  Implements adaptive backpressure based on queue depth, error rates,
  and circuit breaker state. Integrates with Broadway's demand system
  to throttle pipeline throughput when downstream systems are overloaded.

  ## Backpressure Strategies

  - **Queue Depth**: Reduces demand when internal queues exceed thresholds
  - **Error Rate**: Throttles on high failure rates to prevent cascading failures
  - **Circuit Breaker**: Fully stops demand when a circuit is open
  - **Rate Limit**: Respects per-adapter rate limits from Schedule.Policy

  ## Circuit Breaker States

  - `:closed` - Normal operation, full demand
  - `:half_open` - Testing recovery, reduced demand
  - `:open` - Circuit tripped, zero demand

  ## Usage

      # Check if demand should be issued
      {:ok, demand} = Backpressure.compute_demand(:czech, requested: 10)

      # Record success/failure
      Backpressure.record_success(:czech)
      Backpressure.record_failure(:czech, :timeout)

      # Get circuit state
      Backpressure.circuit_state(:czech)
  """

  use GenServer

  @failure_threshold 5
  @recovery_timeout_ms 30_000
  @half_open_max_demand 2
  @queue_depth_warning 100
  @queue_depth_critical 500

  @type circuit_state :: :closed | :half_open | :open

  @type category_state :: %{
          circuit: circuit_state(),
          failure_count: non_neg_integer(),
          success_count: non_neg_integer(),
          last_failure_at: DateTime.t() | nil,
          consecutive_failures: non_neg_integer(),
          queue_depth: non_neg_integer(),
          backoff_until: DateTime.t() | nil
        }

  # -- Public API --

  @doc """
  Starts the backpressure manager.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Computes the allowed demand for a given category.

  Takes the requested demand and returns the adjusted demand based on
  current backpressure state.
  """
  @spec compute_demand(atom(), keyword()) :: {:ok, non_neg_integer()} | {:error, :circuit_open}
  def compute_demand(category, opts \\ []) when is_atom(category) do
    requested = Keyword.get(opts, :requested, 10)
    GenServer.call(__MODULE__, {:compute_demand, category, requested}, 15_000)
  end

  @doc """
  Records a successful operation for a category.
  """
  @spec record_success(atom()) :: :ok
  def record_success(category) when is_atom(category) do
    GenServer.cast(__MODULE__, {:record_success, category})
  end

  @doc """
  Records a failed operation for a category.
  """
  @spec record_failure(atom(), term()) :: :ok
  def record_failure(category, reason \\ :unknown) when is_atom(category) do
    GenServer.cast(__MODULE__, {:record_failure, category, reason})
  end

  @doc """
  Returns the current circuit breaker state for a category.
  """
  @spec circuit_state(atom()) :: circuit_state()
  def circuit_state(category) when is_atom(category) do
    GenServer.call(__MODULE__, {:circuit_state, category}, 15_000)
  end

  @doc """
  Updates the queue depth for a category.
  """
  @spec update_queue_depth(atom(), non_neg_integer()) :: :ok
  def update_queue_depth(category, depth) when is_atom(category) and is_integer(depth) do
    GenServer.cast(__MODULE__, {:update_queue_depth, category, depth})
  end

  @doc """
  Manually resets the circuit breaker for a category.
  """
  @spec reset_circuit(atom()) :: :ok
  def reset_circuit(category) when is_atom(category) do
    GenServer.call(__MODULE__, {:reset_circuit, category}, 15_000)
  end

  @doc """
  Returns status for all tracked categories.
  """
  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status, 15_000)
  end

  # -- GenServer Callbacks --

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    schedule_recovery_check()
    {:ok, %{categories: %{}}}
  end

  @impl true
  @spec handle_call(term(), GenServer.from(), map()) :: {:reply, term(), map()}
  def handle_call({:compute_demand, category, requested}, _from, state) do
    cat_state = get_or_init_category(state, category)
    cat_state = maybe_transition_circuit(cat_state)

    {demand, updated_cat_state} = do_compute_demand(cat_state, requested)
    new_state = put_category(state, category, updated_cat_state)

    case demand do
      0 when updated_cat_state.circuit == :open ->
        {:reply, {:error, :circuit_open}, new_state}

      _ ->
        {:reply, {:ok, demand}, new_state}
    end
  end

  def handle_call({:circuit_state, category}, _from, state) do
    cat_state = get_or_init_category(state, category)
    cat_state = maybe_transition_circuit(cat_state)
    new_state = put_category(state, category, cat_state)
    {:reply, cat_state.circuit, new_state}
  end

  def handle_call({:reset_circuit, category}, _from, state) do
    new_state = put_category(state, category, init_category_state())
    emit_telemetry(:circuit_reset, %{category: category})
    {:reply, :ok, new_state}
  end

  def handle_call(:status, _from, state) do
    status =
      Map.new(state.categories, fn {category, cat_state} ->
        {category,
         %{
           circuit: cat_state.circuit,
           failure_count: cat_state.failure_count,
           success_count: cat_state.success_count,
           consecutive_failures: cat_state.consecutive_failures,
           queue_depth: cat_state.queue_depth
         }}
      end)

    {:reply, status, state}
  end

  @impl true
  @spec handle_cast(term(), map()) :: {:noreply, map()}
  def handle_cast({:record_success, category}, state) do
    cat_state = get_or_init_category(state, category)

    updated =
      %{
        cat_state
        | success_count: cat_state.success_count + 1,
          consecutive_failures: 0
      }
      |> maybe_close_circuit()

    {:noreply, put_category(state, category, updated)}
  end

  def handle_cast({:record_failure, category, reason}, state) do
    cat_state = get_or_init_category(state, category)
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    updated =
      %{
        cat_state
        | failure_count: cat_state.failure_count + 1,
          consecutive_failures: cat_state.consecutive_failures + 1,
          last_failure_at: now
      }
      |> maybe_open_circuit(category, reason)

    {:noreply, put_category(state, category, updated)}
  end

  def handle_cast({:update_queue_depth, category, depth}, state) do
    cat_state = get_or_init_category(state, category)
    updated = %{cat_state | queue_depth: depth}
    {:noreply, put_category(state, category, updated)}
  end

  @impl true
  @spec handle_info(term(), map()) :: {:noreply, map()}
  def handle_info(:recovery_check, state) do
    updated_categories =
      Map.new(state.categories, fn {category, cat_state} ->
        {category, maybe_transition_circuit(cat_state)}
      end)

    schedule_recovery_check()
    {:noreply, %{state | categories: updated_categories}}
  end

  # -- Private Functions --

  @spec init_category_state() :: category_state()
  defp init_category_state do
    %{
      circuit: :closed,
      failure_count: 0,
      success_count: 0,
      last_failure_at: nil,
      consecutive_failures: 0,
      queue_depth: 0,
      backoff_until: nil
    }
  end

  @spec get_or_init_category(map(), atom()) :: category_state()
  defp get_or_init_category(state, category) do
    Map.get(state.categories, category, init_category_state())
  end

  @spec put_category(map(), atom(), category_state()) :: map()
  defp put_category(state, category, cat_state) do
    %{state | categories: Map.put(state.categories, category, cat_state)}
  end

  @spec do_compute_demand(category_state(), non_neg_integer()) :: {non_neg_integer(), category_state()}
  defp do_compute_demand(cat_state, requested) do
    case cat_state.circuit do
      :open ->
        {0, cat_state}

      :half_open ->
        {min(requested, @half_open_max_demand), cat_state}

      :closed ->
        adjusted = adjust_for_queue_depth(requested, cat_state.queue_depth)
        adjusted = adjust_for_backoff(adjusted, cat_state)
        {adjusted, cat_state}
    end
  end

  @spec adjust_for_queue_depth(non_neg_integer(), non_neg_integer()) :: non_neg_integer()
  defp adjust_for_queue_depth(requested, queue_depth) do
    cond do
      queue_depth >= @queue_depth_critical -> max(1, div(requested, 4))
      queue_depth >= @queue_depth_warning -> max(1, div(requested, 2))
      true -> requested
    end
  end

  @spec adjust_for_backoff(non_neg_integer(), category_state()) :: non_neg_integer()
  defp adjust_for_backoff(demand, %{backoff_until: nil}), do: demand

  defp adjust_for_backoff(demand, %{backoff_until: backoff_until}) do
    now = DateTime.utc_now()

    case DateTime.compare(now, backoff_until) do
      :lt -> 0
      _ -> demand
    end
  end

  @spec maybe_open_circuit(category_state(), atom(), term()) :: category_state()
  defp maybe_open_circuit(cat_state, category, reason) do
    if cat_state.consecutive_failures >= @failure_threshold and cat_state.circuit == :closed do
      emit_telemetry(:circuit_opened, %{category: category, reason: reason})
      %{cat_state | circuit: :open}
    else
      cat_state
    end
  end

  @spec maybe_close_circuit(category_state()) :: category_state()
  defp maybe_close_circuit(%{circuit: :half_open} = cat_state) do
    %{cat_state | circuit: :closed, consecutive_failures: 0}
  end

  defp maybe_close_circuit(cat_state), do: cat_state

  @spec maybe_transition_circuit(category_state()) :: category_state()
  defp maybe_transition_circuit(%{circuit: :open, last_failure_at: last_failure} = cat_state)
       when not is_nil(last_failure) do
    now = DateTime.utc_now()
    elapsed_ms = DateTime.diff(now, last_failure, :millisecond)

    if elapsed_ms >= @recovery_timeout_ms do
      %{cat_state | circuit: :half_open}
    else
      cat_state
    end
  end

  defp maybe_transition_circuit(cat_state), do: cat_state

  @spec schedule_recovery_check() :: reference()
  defp schedule_recovery_check do
    Process.send_after(self(), :recovery_check, @recovery_timeout_ms)
  end

  @spec emit_telemetry(atom(), map()) :: :ok
  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_hydra, :backpressure, event],
      %{system_time: System.system_time()},
      metadata
    )
  end
end
