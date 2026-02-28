defmodule PrismaticAgents.Coordination.LoadBalancer do
  @moduledoc """
  Load balancer for distributing tasks across multiple agents.

  Implements intelligent agent selection based on:
  - Current agent load
  - Agent performance history
  - Task affinity
  - Geographic/resource proximity

  ## Selection Strategies

  - `:round_robin` - Rotate through available agents
  - `:least_loaded` - Select agent with lowest current load
  - `:performance_based` - Select based on historical performance
  - `:random` - Random selection (useful for testing)

  ## Usage

      # Select best agent from pool
      agent = LoadBalancer.select_agent(available_agents)

      # Select with specific strategy
      agent = LoadBalancer.select_agent(available_agents, strategy: :least_loaded)

      # Get load statistics
      {:ok, stats} = LoadBalancer.get_load_stats()
  """

  use GenServer
  require Logger

  @type selection_strategy :: :round_robin | :least_loaded | :performance_based | :random
  @type agent_stats :: %{
          agent_id: String.t(),
          current_load: non_neg_integer(),
          success_rate: float(),
          avg_response_time_ms: non_neg_integer()
        }

  defstruct [
    :balancer_id,
    :agent_stats,
    :selection_index,
    :strategy
  ]

  # Client API

  @doc """
  Start the LoadBalancer GenServer.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Select best agent from available agents pool.

  ## Parameters

    * `agents` - List of agent maps from Registry
    * `opts` - Optional keyword list with:
      * `:strategy` - Selection strategy (default: `:least_loaded`)
      * `:task_type` - Task type for affinity-based selection

  ## Examples

      iex> agents = [
      ...>   %{id: "agent-1", type: :qa_review, status: :active},
      ...>   %{id: "agent-2", type: :qa_review, status: :active}
      ...> ]
      iex> LoadBalancer.select_agent(agents)
      %{id: "agent-1", type: :qa_review, status: :active}
  """
  @spec select_agent([map()], keyword()) :: map() | nil
  def select_agent(agents, opts \\ [])

  def select_agent([], _opts), do: nil
  def select_agent([single_agent], _opts), do: single_agent

  @spec select_agent(term(), term()) :: term()
  def select_agent(agents, opts) do
    strategy = Map.get(opts, :strategy, :least_loaded)
    GenServer.call(__MODULE__, {:select_agent, agents, strategy}, 30_000)
  end

  @doc """
  Record agent task completion for performance tracking.
  """
  @spec record_completion(String.t(), boolean(), non_neg_integer()) :: :ok
  def record_completion(agent_id, success, duration_ms) do
    GenServer.cast(__MODULE__, {:record_completion, agent_id, success, duration_ms})
  end

  @doc """
  Get current load statistics for all agents.
  """
  @spec get_load_stats() :: {:ok, [agent_stats()]}
  def get_load_stats do
    GenServer.call(__MODULE__, :get_load_stats, 30_000)
  end

  @doc """
  Update agent load (increment or decrement).
  """
  @spec update_load(String.t(), :increment | :decrement) :: :ok
  def update_load(agent_id, operation) do
    GenServer.cast(__MODULE__, {:update_load, agent_id, operation})
  end

  # GenServer Callbacks

  @impl true
  def init(opts) do
    balancer_id = Keyword.get(opts, :balancer_id, "balancer-#{:rand.uniform(1000)}")
    strategy = Keyword.get(opts, :strategy, :least_loaded)

    state = %__MODULE__{
      balancer_id: balancer_id,
      agent_stats: %{},
      selection_index: 0,
      strategy: strategy
    }

    Logger.info("LoadBalancer started: #{balancer_id} with strategy #{strategy}")

    {:ok, state}
  end

  @impl true
  def handle_call({:select_agent, agents, strategy}, _from, state) do
    agent = do_select_agent(agents, strategy, state)
    {:reply, agent, state}
  end

  @impl true
  def handle_call(:get_load_stats, _from, state) do
    stats = Map.values(state.agent_stats)
    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_cast({:record_completion, agent_id, success, duration_ms}, state) do
    stats = Map.get(state.agent_stats, agent_id, default_agent_stats(agent_id))

    # Update statistics
    total_tasks = (Map.get(stats, :total_tasks, 0)) + 1
    successful_tasks = Map.get(stats, :successful_tasks, 0)
    successful_tasks = if success, do: successful_tasks + 1, else: successful_tasks

    updated_stats = %{
      stats
      | total_tasks: total_tasks,
        successful_tasks: successful_tasks,
        success_rate: successful_tasks / total_tasks,
        avg_response_time_ms: calculate_avg_response(stats, duration_ms)
    }

    updated_agent_stats = Map.put(state.agent_stats, agent_id, updated_stats)
    state = %{state | agent_stats: updated_agent_stats}

    {:noreply, state}
  end

  @impl true
  def handle_cast({:update_load, agent_id, operation}, state) do
    stats = Map.get(state.agent_stats, agent_id, default_agent_stats(agent_id))

    current_load = Map.get(stats, :current_load, 0)

    updated_load =
      case operation do
        :increment -> current_load + 1
        :decrement -> max(0, current_load - 1)
      end

    updated_stats = Map.put(stats, :current_load, updated_load)
    updated_agent_stats = Map.put(state.agent_stats, agent_id, updated_stats)
    state = %{state | agent_stats: updated_agent_stats}

    {:noreply, state}
  end

  # Private Functions

  defp do_select_agent(agents, :round_robin, state) do
    index = rem(state.selection_index, length(agents))
    Enum.at(agents, index)
  end

  defp do_select_agent(agents, :least_loaded, state) do
    Enum.min_by(agents, fn agent ->
      stats = Map.get(state.agent_stats, agent.id, default_agent_stats(agent.id))
      Map.get(stats, :current_load, 0)
    end)
  end

  defp do_select_agent(agents, :performance_based, state) do
    Enum.max_by(agents, fn agent ->
      stats = Map.get(state.agent_stats, agent.id, default_agent_stats(agent.id))
      Map.get(stats, :success_rate, 0.5)
    end)
  end

  defp do_select_agent(agents, :random, _state) do
    Enum.random(agents)
  end

  defp default_agent_stats(agent_id) do
    %{
      agent_id: agent_id,
      current_load: 0,
      total_tasks: 0,
      successful_tasks: 0,
      success_rate: 1.0,
      avg_response_time_ms: 0,
      last_used: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp calculate_avg_response(stats, new_duration) do
    current_avg = Map.get(stats, :avg_response_time_ms, 0)
    total_tasks = Map.get(stats, :total_tasks, 0)

    # Moving average
    if total_tasks == 0 do
      new_duration
    else
      ((current_avg * total_tasks) + new_duration) / (total_tasks + 1)
      |> round()
    end
  end
end
