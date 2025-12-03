defmodule PrismaticAgents.Capability.Router do
  @moduledoc """
  Intelligent task routing based on agent capabilities.

  Routes tasks to the most suitable agent based on:
  - Required capabilities match
  - Agent load and availability
  - Historical performance (success rate, avg duration)

  ## Routing Strategies

  - `:capability_match` - Simple capability matching
  - `:load_balanced` - Distribute load across capable agents
  - `:performance_optimized` - Route to best-performing agents
  """

  use GenServer

  require Logger

  alias PrismaticAgents.Capability.Registry

  @doc """
  Starts the Capability Router.
  """
  @spec start_link(term()) :: GenServer.on_start()
  def start_link(init_arg) do
    GenServer.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @doc """
  Routes a task to the best available agent.

  ## Options

  - `:strategy` - Routing strategy (default: `:performance_optimized`)
  - `:requirements` - Required capabilities (default: [])
  """
  @spec route(map(), keyword()) :: {:ok, String.t()} | {:error, :no_capable_agents}
  def route(task, opts \\ []) do
    GenServer.call(__MODULE__, {:route, task, opts})
  end

  @doc """
  Gets routing statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats)
  end

  # Server callbacks

  @impl true
  def init(_init_arg) do
    Logger.info("[Capability.Router] Started successfully")

    state = %{
      total_routed: 0,
      successful_routes: 0,
      failed_routes: 0
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:route, task, opts}, _from, state) do
    strategy = Keyword.get(opts, :strategy, :performance_optimized)
    requirements = Keyword.get(opts, :requirements, Map.get(task, :requirements, []))

    # Find capable agents
    capable_agents = Registry.find_by_capabilities(requirements)

    result =
      case capable_agents do
        [] ->
          {:error, :no_capable_agents}

        agents ->
          # Select best agent based on strategy
          selected = select_agent(agents, strategy)

          :telemetry.execute(
            [:prismatic_agents, :capability_router, :route],
            %{count: 1},
            %{agent_id: selected.agent_id, strategy: strategy}
          )

          {:ok, selected.agent_id}
      end

    new_state =
      case result do
        {:ok, _} ->
          %{state | total_routed: state.total_routed + 1, successful_routes: state.successful_routes + 1}

        {:error, _} ->
          %{state | total_routed: state.total_routed + 1, failed_routes: state.failed_routes + 1}
      end

    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    {:reply, state, state}
  end

  defp select_agent(agents, :capability_match) do
    # Simple: just pick the first capable agent
    hd(agents)
  end

  defp select_agent(agents, :load_balanced) do
    # Select agent with lowest execution count (least loaded)
    Enum.min_by(agents, fn agent ->
      agent.stats.execution_count
    end)
  end

  defp select_agent(agents, :performance_optimized) do
    # Score agents by performance metrics
    agents
    |> Enum.map(fn agent ->
      score = calculate_performance_score(agent)
      {agent, score}
    end)
    |> Enum.max_by(fn {_agent, score} -> score end)
    |> elem(0)
  end

  defp calculate_performance_score(agent) do
    stats = agent.stats

    # Higher success rate = better
    success_weight = stats.success_rate * 100

    # Lower avg duration = better (normalized)
    duration_weight =
      if stats.avg_duration > 0 do
        # Inverse: faster is better, cap at 1000ms baseline
        min(1000 / stats.avg_duration, 1.0) * 50
      else
        50
      end

    # More experience = better (diminishing returns)
    experience_weight = :math.log(stats.execution_count + 1) * 10

    # Combined score
    success_weight + duration_weight + experience_weight
  end
end
