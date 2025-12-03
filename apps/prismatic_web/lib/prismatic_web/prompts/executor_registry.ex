defmodule PrismaticWeb.Prompts.ExecutorRegistry do
  @moduledoc """
  Central registry for all available prompt execution adapters.

  This module provides dynamic executor discovery, capability matching,
  health checking, and load balancing across different execution adapters.

  ## Features

  - **Dynamic Discovery**: Automatically discovers available executors
  - **Capability Matching**: Matches execution requests to suitable adapters
  - **Health Monitoring**: Tracks adapter health and availability
  - **Load Balancing**: Distributes load across available adapters
  - **Failover Logic**: Automatic failover to backup adapters

  ## Registered Adapters

  - **Provider Adapter**: LLM provider execution (OpenAI, Anthropic, etc.)
  - **Agent Adapter**: Individual agent execution
  - **Society Adapter**: Multi-agent society coordination

  ## Usage

      # Get all available executors
      executors = ExecutorRegistry.list_executors()

      # Find executor by capability
      {:ok, executor} = ExecutorRegistry.find_executor(:provider, [:sync_execution])

      # Execute with automatic adapter selection
      {:ok, result} = ExecutorRegistry.execute(prompt, opts)

  """

  use GenServer

  alias PrismaticWeb.Prompts.Adapters.AgentAdapter
  alias PrismaticWeb.Prompts.Adapters.ProviderAdapter
  alias PrismaticWeb.Prompts.Adapters.SocietyAdapter

  require Logger

  @registry_name __MODULE__
  @health_check_interval 30_000
  @load_balance_strategies [:round_robin, :least_loaded, :random, :health_based]

  defstruct [
    :executors,
    :health_status,
    :load_counters,
    :last_health_check,
    :load_balance_strategy
  ]

  ## Public API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: @registry_name)
  end

  @doc """
  Lists all registered executors with their current status.

  Returns a map of executor modules to their current information.
  """
  @spec list_executors() :: list()
  def list_executors do
    GenServer.call(@registry_name, :list_executors)
  end

  @doc """
  Finds an executor by type and required capabilities.

  ## Examples

      # Find a provider executor with streaming capability
      {:ok, executor} = ExecutorRegistry.find_executor(:provider, [:stream_execution])

      # Find any executor with sync execution
      {:ok, executor} = ExecutorRegistry.find_executor(:any, [:sync_execution])

  """
  @spec find_executor(term(), term()) :: term() | nil
  def find_executor(type, required_capabilities \\ []) do
    GenServer.call(@registry_name, {:find_executor, type, required_capabilities})
  end

  @doc """
  Executes a prompt with automatic adapter selection.

  This function automatically selects the best available adapter based on
  the execution options and current system load.
  """
  @spec execute(term(), term()) :: term()
  def execute(rendered_text, opts) do
    with {:ok, executor} <- select_executor(opts),
         {:ok, result} <- executor.execute(rendered_text, opts) do
      # Update load counters
      GenServer.cast(@registry_name, {:update_load, executor})
      {:ok, result}
    end
  end

  @doc """
  Gets health status for all registered executors.
  """
  @spec get_health_status() :: {:ok, term()} | {:error, term()}
  def get_health_status do
    GenServer.call(@registry_name, :get_health_status)
  end

  @doc """
  Forces a health check for all executors.
  """
  @spec refresh_health_status() :: term()
  def refresh_health_status do
    GenServer.cast(@registry_name, :refresh_health_status)
  end

  @doc """
  Gets load balancing statistics.
  """
  @spec get_load_stats() :: {:ok, term()} | {:error, term()}
  def get_load_stats do
    GenServer.call(@registry_name, :get_load_stats)
  end

  @doc """
  Updates the load balancing strategy.
  """
  @spec set_load_balance_strategy(term()) :: term()
  def set_load_balance_strategy(strategy) when strategy in @load_balance_strategies do
    GenServer.cast(@registry_name, {:set_load_balance_strategy, strategy})
  end

  ## GenServer Callbacks

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(opts) do
    # Register default executors
    executors = %{
      ProviderAdapter => %{
        type: :provider,
        status: :unknown,
        info: %{},
        load_count: 0
      },
      AgentAdapter => %{
        type: :agent,
        status: :unknown,
        info: %{},
        load_count: 0
      },
      SocietyAdapter => %{
        type: :society,
        status: :unknown,
        info: %{},
        load_count: 0
      }
    }

    state = %__MODULE__{
      executors: executors,
      health_status: %{},
      load_counters: %{},
      last_health_check: nil,
      load_balance_strategy: Keyword.get(opts, :load_balance_strategy, :health_based)
    }

    # Schedule initial health check
    Process.send_after(self(), :health_check, 1000)

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call(:list_executors, _from, state) do
    {:reply, state.executors, state}
  end

  @impl true
  def handle_call({:find_executor, type, required_capabilities}, _from, state) do
    result = find_matching_executor(state, type, required_capabilities)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:get_health_status, _from, state) do
    {:reply, state.health_status, state}
  end

  @impl true
  def handle_call(:get_load_stats, _from, state) do
    stats = %{
      load_counters: state.load_counters,
      load_balance_strategy: state.load_balance_strategy,
      total_executions: Enum.sum(Map.values(state.load_counters))
    }

    {:reply, stats, state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_cast({:update_load, executor}, state) do
    new_load_counters = Map.update(state.load_counters, executor, 1, &(&1 + 1))
    new_state = %{state | load_counters: new_load_counters}
    {:noreply, new_state}
  end

  @impl true
  def handle_cast(:refresh_health_status, state) do
    new_state = perform_health_check(state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:set_load_balance_strategy, strategy}, state) do
    new_state = %{state | load_balance_strategy: strategy}
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:register_executor, executor_module, opts}, state) do
    type = Keyword.get(opts, :type, :custom)

    new_executor_info = %{
      type: type,
      status: :unknown,
      info: %{},
      load_count: 0
    }

    new_executors = Map.put(state.executors, executor_module, new_executor_info)
    new_state = %{state | executors: new_executors}

    Logger.info("Registered new executor: #{inspect(executor_module)}")

    {:noreply, new_state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(:health_check, state) do
    new_state = perform_health_check(state)

    # Schedule next health check
    Process.send_after(self(), :health_check, @health_check_interval)

    {:noreply, new_state}
  end

  ## Private Functions

  defp select_executor(opts) do
    type = determine_executor_type(opts)
    required_capabilities = determine_required_capabilities(opts)

    case find_executor(type, required_capabilities) do
      {:ok, executor} -> {:ok, executor}
      {:error, reason} -> {:error, "No suitable executor found: #{reason}"}
    end
  end

  defp determine_executor_type(opts) do
    cond do
      Map.has_key?(opts, :provider) -> :provider
      Map.has_key?(opts, :agent_id) -> :agent
      Map.has_key?(opts, :society_id) -> :society
      true -> :any
    end
  end

  defp determine_required_capabilities(opts) do
    capabilities = []

    capabilities =
      if opts.mode == :stream do
        [:stream_execution | capabilities]
      else
        [:sync_execution | capabilities]
      end

    # Add other capability requirements based on options
    capabilities
  end

  defp find_matching_executor(state, type, required_capabilities) do
    matching_executors =
      state.executors
      |> Enum.filter(fn {_executor, info} ->
        type_matches = type == :any or info.type == type
        status_ok = Map.get(info, :status) == :available
        capabilities_match = capabilities_satisfied?(info, required_capabilities)

        type_matches and status_ok and capabilities_match
      end)
      |> Enum.map(fn {executor, _info} -> executor end)

    case matching_executors do
      [] -> {:error, "No matching executors found"}
      executors -> {:ok, select_best_executor(executors, state)}
    end
  end

  defp capabilities_satisfied?(executor_info, required_capabilities) do
    executor_capabilities = get_in(executor_info, [:info, :capabilities]) || []
    Enum.all?(required_capabilities, fn cap -> cap in executor_capabilities end)
  end

  defp select_best_executor(executors, state) do
    case state.load_balance_strategy do
      :round_robin -> select_round_robin(executors, state)
      :least_loaded -> select_least_loaded(executors, state)
      :random -> Enum.random(executors)
      :health_based -> select_health_based(executors, state)
    end
  end

  defp select_round_robin(executors, _state) do
    # Simple round-robin based on current time
    index = rem(System.system_time(:millisecond), length(executors))
    Enum.at(executors, index)
  end

  defp select_least_loaded(executors, state) do
    Enum.min_by(executors, fn executor ->
      Map.get(state.load_counters, executor, 0)
    end)
  end

  defp select_health_based(executors, state) do
    # Select based on health score and load
    Enum.max_by(executors, fn executor ->
      health_score = get_health_score(executor, state)
      load_penalty = Map.get(state.load_counters, executor, 0) * 0.1
      health_score - load_penalty
    end)
  end

  defp get_health_score(executor, state) do
    case Map.get(state.health_status, executor) do
      %{response_time_ms: rt, error_rate: er} ->
        # Higher score is better
        base_score = 100
        # Penalize slow response times
        time_penalty = min(rt / 100, 50)
        # Penalize high error rates
        error_penalty = er * 100
        base_score - time_penalty - error_penalty

      # Default score for unknown health
      _ ->
        50
    end
  end

  defp perform_health_check(state) do
    Logger.debug("Performing health check for all executors")

    new_executors =
      Map.new(state.executors, fn {executor, info} ->
        try do
          executor_info = executor.get_info()

          new_info =
            Map.merge(info, %{
              status: executor_info.status,
              info: executor_info
            })

          {executor, new_info}
        rescue
          error ->
            Logger.warning("Health check failed for #{inspect(executor)}: #{Exception.message(error)}")
            new_info = Map.put(info, :status, :unavailable)
            {executor, new_info}
        end
      end)

    new_health_status =
      Map.new(new_executors, fn {executor, info} ->
        health = get_in(info, [:info, :health]) || %{}
        {executor, health}
      end)

    %{
      state
      | executors: new_executors,
        health_status: new_health_status,
        last_health_check: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  # INTEGRATION_SEAM: External systems can register additional executors
  # by calling register_executor/2 with custom adapter modules.
  @spec register_executor(term(), term()) :: term()
  def register_executor(executor_module, opts \\ []) do
    GenServer.cast(@registry_name, {:register_executor, executor_module, opts})
  end
end
