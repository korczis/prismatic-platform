defmodule PVM.ProcessPool.ResourceManager.LoadBalancer do
  @moduledoc """
  Load balancer for distributing work across resource pools.

  Implements intelligent load balancing algorithms to optimize
  resource utilization and minimize latency.
  """

  use GenServer

  require Logger

  defmodule State do
    @moduledoc false

    defstruct [
      :pool_name,
      :strategy,
      :resource_weights,
      :connection_counts,
      :response_times,
      :current_index,
      :stats
    ]

    @type balancing_strategy :: :round_robin | :least_connections | :weighted_round_robin | :adaptive

    @type t :: %__MODULE__{
      pool_name: atom(),
      strategy: balancing_strategy(),
      resource_weights: map(),
      connection_counts: map(),
      response_times: map(),
      current_index: non_neg_integer(),
      stats: map()
    }
  end

  @type balancing_strategy :: State.balancing_strategy()

  # Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link given opts.

    iex> State.start_link([])
    result

    iex> State.start_link([])
    result

    iex> State.start_link([])
    result
  """
  def start_link(opts) do
    pool_name = Keyword.fetch!(opts, :pool_name)
    GenServer.start_link(__MODULE__, opts, name: :"#{pool_name}.LoadBalancer")
  end

  @spec select_resource(pid() | atom(), [atom()]) :: atom() | nil
  @doc """
  Executes select resource.

    iex> State.select_resource(arg_1, arg_1)
    result

    iex> State.select_resource(arg_2, arg_2)
    result

    iex> State.select_resource(arg_3, arg_3)
    result
  """
  def select_resource(balancer, available_resources) do
    GenServer.call(balancer, {:select_resource, available_resources})
  end

  @spec record_response_time(pid() | atom(), atom(), non_neg_integer()) :: :ok
  @doc """
  Executes record response time.

    iex> State.record_response_time(arg_1, arg_1, ~T[12:00:01])
    result

    iex> State.record_response_time(arg_2, arg_2, ~T[12:00:02])
    result

    iex> State.record_response_time(arg_3, arg_3, ~T[12:00:03])
    result
  """
  def record_response_time(balancer, resource_type, response_time_us) do
    GenServer.cast(balancer, {:record_response_time, resource_type, response_time_us})
  end

  @spec update_connection_count(pid() | atom(), atom(), integer()) :: :ok
  @doc """
  Updates connection count given balancer and given resource type and given delta.

    iex> State.update_connection_count(arg_1, arg_1, arg_1)
    {:ok, updated}

    iex> State.update_connection_count(arg_2, arg_2, arg_2)
    {:ok, updated}

    iex> State.update_connection_count(arg_3, arg_3, arg_3)
    {:ok, updated}
  """
  def update_connection_count(balancer, resource_type, delta) do
    GenServer.cast(balancer, {:update_connection_count, resource_type, delta})
  end

  @spec set_strategy(pid() | atom(), balancing_strategy()) :: :ok
  @doc """
  Sets strategy given balancer and given strategy.

    iex> State.set_strategy(arg_1, arg_1)
    result

    iex> State.set_strategy(arg_2, arg_2)
    result

    iex> State.set_strategy(arg_3, arg_3)
    result
  """
  def set_strategy(balancer, strategy) do
    GenServer.cast(balancer, {:set_strategy, strategy})
  end

  @spec get_stats(pid() | atom()) :: map()
  @doc """
  Gets stats given balancer.

    iex> State.get_stats(arg_1)
    {:ok, result}

    iex> State.get_stats(arg_2)
    {:ok, result}

    iex> State.get_stats(arg_3)
    {:ok, result}
  """
  def get_stats(balancer) do
    GenServer.call(balancer, :get_stats)
  end

  # GenServer Callbacks

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> State.init([])
    result

    iex> State.init([])
    result

    iex> State.init([])
    result
  """
  def init(opts) do
    pool_name = Keyword.fetch!(opts, :pool_name)
    strategy = Keyword.get(opts, :strategy, :adaptive)

    state = %State{
      pool_name: pool_name,
      strategy: strategy,
      resource_weights: %{},
      connection_counts: %{},
      response_times: %{},
      current_index: 0,
      stats: initial_stats()
    }

    Logger.debug("LoadBalancer started for pool #{pool_name} with strategy #{strategy}")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:select_resource, available_resources}, _from, state) do
    {selected_resource, new_state} = select_resource_by_strategy(state, available_resources)

    # Update stats
    new_stats = Map.update!(state.stats, :total_selections, &(&1 + 1))
    final_state = %{new_state | stats: new_stats}

    {:reply, selected_resource, final_state}
  end

  @impl true
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> State.handle_call(arg_1, arg_1, %{})
    result

    iex> State.handle_call(arg_2, arg_2, %{})
    result

    iex> State.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:get_stats, _from, state) do
    stats = Map.merge(state.stats, %{
      strategy: state.strategy,
      resource_weights: state.resource_weights,
      connection_counts: state.connection_counts,
      avg_response_times: calculate_avg_response_times(state.response_times),
      uptime_seconds: DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.stats.started_at)
    })

    {:reply, stats, state}
  end

  @impl GenServer
  def handle_cast({:record_response_time, resource_type, response_time_us}, state) do
    new_response_times = Map.update(state.response_times, resource_type, [response_time_us], fn times ->
      # Keep only last 100 response times
      [response_time_us | Enum.take(times, 99)]
    end)

    # Update resource weights based on response time (for adaptive strategy)
    new_weights = if state.strategy == :adaptive do
      update_adaptive_weights(state.resource_weights, resource_type, response_time_us)
    else
      state.resource_weights
    end

    new_state = %{state |
      response_times: new_response_times,
      resource_weights: new_weights
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:update_connection_count, resource_type, delta}, state) do
    new_counts = Map.update(state.connection_counts, resource_type, delta, &(&1 + delta))
    new_state = %{state | connection_counts: new_counts}

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:set_strategy, strategy}, state) do
    Logger.info("Load balancing strategy changed from #{state.strategy} to #{strategy}")

    new_state = %{state |
      strategy: strategy,
      current_index: 0  # Reset index for round robin strategies
    }

    {:noreply, new_state}
  end

  @impl GenServer
  @spec handle_info(String.t(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given message and given state.

    iex> State.handle_info(arg_1, %{})
    result

    iex> State.handle_info(arg_2, %{})
    result

    iex> State.handle_info(arg_3, %{})
    result
  """
  def handle_info(message, state) do
    Logger.debug("LoadBalancer received unexpected message: #{inspect(message)}")
    {:noreply, state}
  end

  # Private Implementation

  defp initial_stats do
    %{
      total_selections: 0,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp select_resource_by_strategy(state, available_resources) when available_resources == [] do
    {nil, state}
  end

  defp select_resource_by_strategy(state, available_resources) when length(available_resources) == 1 do
    {hd(available_resources), state}
  end

  defp select_resource_by_strategy(state, available_resources) do
    case state.strategy do
      :round_robin ->
        select_round_robin(state, available_resources)

      :least_connections ->
        select_least_connections(state, available_resources)

      :weighted_round_robin ->
        select_weighted_round_robin(state, available_resources)

      :adaptive ->
        select_adaptive(state, available_resources)

      _ ->
        # Fallback to round robin
        select_round_robin(state, available_resources)
    end
  end

  defp select_round_robin(state, available_resources) do
    resource_count = length(available_resources)
    index = rem(state.current_index, resource_count)
    selected_resource = Enum.at(available_resources, index)

    new_state = %{state | current_index: state.current_index + 1}

    {selected_resource, new_state}
  end

  defp select_least_connections(state, available_resources) do
    # Select resource with least active connections
    selected_resource = available_resources
    |> Enum.min_by(fn resource ->
      Map.get(state.connection_counts, resource, 0)
    end)

    {selected_resource, state}
  end

  defp select_weighted_round_robin(state, available_resources) do
    # Select based on resource weights
    total_weight = available_resources
    |> Enum.map(&Map.get(state.resource_weights, &1, 1))
    |> Enum.sum()

    if total_weight > 0 do
      target_weight = rem(state.current_index, total_weight)
      selected_resource = select_by_weight(available_resources, state.resource_weights, target_weight)

      new_state = %{state | current_index: state.current_index + 1}
      {selected_resource, new_state}
    else
      # Fallback to round robin
      select_round_robin(state, available_resources)
    end
  end

  defp select_adaptive(state, available_resources) do
    # Adaptive selection based on response times and connection counts
    scored_resources = available_resources
    |> Enum.map(fn resource ->
      score = calculate_adaptive_score(state, resource)
      {resource, score}
    end)
    |> Enum.sort_by(fn {_resource, score} -> score end)

    case scored_resources do
      [{best_resource, _score} | _] ->
        {best_resource, state}

      [] ->
        # Fallback to round robin
        select_round_robin(state, available_resources)
    end
  end

  defp select_by_weight(resources, weights, target_weight) do
    select_by_weight_acc(resources, weights, target_weight, 0)
  end

  defp select_by_weight_acc([resource | remaining], weights, target_weight, acc) do
    weight = Map.get(weights, resource, 1)
    new_acc = acc + weight

    if new_acc > target_weight do
      resource
    else
      select_by_weight_acc(remaining, weights, target_weight, new_acc)
    end
  end

  defp select_by_weight_acc([], _weights, _target_weight, _acc) do
    # Should not happen with proper weights, but provide fallback
    nil
  end

  defp calculate_adaptive_score(state, resource) do
    # Lower score is better
    connection_count = Map.get(state.connection_counts, resource, 0)
    avg_response_time = calculate_avg_response_time(state.response_times, resource)

    # Normalize and combine metrics
    connection_factor = connection_count * 0.3
    response_time_factor = (avg_response_time / 1000) * 0.7  # Convert to milliseconds

    connection_factor + response_time_factor
  end

  defp calculate_avg_response_time(response_times, resource) do
    case Map.get(response_times, resource, []) do
      [] -> 1000  # Default 1ms if no data
      times ->
        Enum.sum(times) / length(times)
    end
  end

  defp calculate_avg_response_times(response_times) do
    response_times
    |> Enum.map(fn {resource, times} ->
      avg_time = if times != [] do
        Enum.sum(times) / length(times)
      else
        0
      end
      {resource, avg_time}
    end)
    |> Enum.into(%{})
  end

  defp update_adaptive_weights(weights, resource_type, response_time_us) do
    # Update weights based on performance
    # Better performance (lower response time) increases weight
    base_weight = 1000  # Base weight in microseconds

    # Calculate new weight (inverse relationship with response time)
    new_weight = max(0.1, base_weight / response_time_us)

    Map.put(weights, resource_type, new_weight)
  end
end
