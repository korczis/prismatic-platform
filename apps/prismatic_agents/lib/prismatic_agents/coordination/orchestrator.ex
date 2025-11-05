defmodule PrismaticAgents.Coordination.Orchestrator do
  @moduledoc """
  Central orchestration engine for multi-agent coordination.

  Coordinates complex operations across multiple agents, handles task distribution,
  monitors execution, and ensures quality standards.

  ## Features

  - Multi-agent task coordination
  - Dynamic agent discovery and selection
  - Task priority management
  - Execution monitoring and timeout handling
  - Result aggregation and validation
  - MCP protocol integration

  ## Usage

      # Coordinate multiple agents for a task
      {:ok, results} = Orchestrator.coordinate(
        [:qa_review, :elixir_core, :security_audit],
        %{
          task: :code_review,
          target: "lib/my_module.ex",
          priority: :high
        }
      )

      # Execute with specific coordination strategy
      {:ok, result} = Orchestrator.execute(
        agents: [:agent1, :agent2],
        strategy: :parallel,
        timeout: :timer.minutes(5)
      )
  """

  use GenServer
  require Logger

  @type coordination_strategy :: :parallel | :sequential | :competitive | :consensus
  @type coordination_params :: %{
          task: atom(),
          agents: [atom()],
          strategy: coordination_strategy(),
          timeout: pos_integer() | :infinity,
          priority: :critical | :high | :normal | :low
        }

  defstruct [
    :orchestrator_id,
    :active_coordinations,
    :coordination_history,
    :performance_metrics
  ]

  # Client API

  @doc """
  Start the Orchestrator GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Coordinate execution across multiple agents.

  ## Parameters

    * `agent_types` - List of agent type atoms to coordinate
    * `params` - Coordination parameters including task and strategy

  ## Examples

      iex> Orchestrator.coordinate([:qa_review, :elixir_core], %{
      ...>   task: :code_review,
      ...>   target: "lib/module.ex",
      ...>   strategy: :parallel,
      ...>   priority: :high
      ...> })
      {:ok, [
        %{agent: :qa_review, result: {:ok, %{quality_score: 95}}},
        %{agent: :elixir_core, result: {:ok, %{pattern_issues: []}}}
      ]}
  """
  @spec coordinate([atom()], map()) :: {:ok, [map()]} | {:error, term()}
  def coordinate(agent_types, params) do
    GenServer.call(__MODULE__, {:coordinate, agent_types, params}, :timer.minutes(10))
  end

  @doc """
  Execute task with specified coordination strategy.
  """
  @spec execute(coordination_params()) :: {:ok, term()} | {:error, term()}
  def execute(params) do
    GenServer.call(__MODULE__, {:execute, params}, params[:timeout] || :timer.minutes(5))
  end

  @doc """
  Get status of active coordination.
  """
  @spec get_coordination_status(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_coordination_status(coordination_id) do
    GenServer.call(__MODULE__, {:get_status, coordination_id})
  end

  # GenServer Callbacks

  @impl true
  def init(opts) do
    orchestrator_id = Keyword.get(opts, :orchestrator_id, "orchestrator-#{:rand.uniform(1000)}")

    state = %__MODULE__{
      orchestrator_id: orchestrator_id,
      active_coordinations: %{},
      coordination_history: [],
      performance_metrics: %{
        total_coordinations: 0,
        successful: 0,
        failed: 0,
        avg_duration_ms: 0
      }
    }

    Logger.info("Orchestrator started: #{orchestrator_id}")

    {:ok, state}
  end

  @impl true
  def handle_call({:coordinate, agent_types, params}, _from, state) do
    Logger.info("Coordinating agents: #{inspect(agent_types)} - #{params[:task]}")

    # Generate coordination ID
    coordination_id = "coord-#{:rand.uniform(100000)}"

    # Emit mycelial step_enqueued event (optional)
    # Using apply/3 to avoid compile-time dependency warnings
    if Code.ensure_loaded?(Prismatic.Runtime.Adapter) do
      apply(Prismatic.Runtime.Adapter, :step_enqueued, [
        coordination_id,
        coordination_id,
        %{
          agent_types: agent_types,
          task: params[:task],
          strategy: params[:strategy] || :parallel,
          agent_count: length(agent_types)
        },
        :coordination_orchestrator,
        "coordination-#{coordination_id}"
      ])
    end

    # Discover and validate agents
    agents = discover_agents(agent_types)

    # Emit mycelial step_started event (optional)
    # Using apply/3 to avoid compile-time dependency warnings
    if Code.ensure_loaded?(Prismatic.Runtime.Adapter) do
      apply(Prismatic.Runtime.Adapter, :step_started, [
        coordination_id,
        coordination_id,
        %{
          discovered_agents: length(agents),
          strategy: params[:strategy] || :parallel
        },
        :coordination_orchestrator,
        "coordination-#{coordination_id}"
      ])
    end

    start_time = System.monotonic_time(:millisecond)

    # Execute coordination strategy
    strategy = params[:strategy] || :parallel
    result = execute_strategy(strategy, agents, params)

    duration_ms = System.monotonic_time(:millisecond) - start_time

    # Emit mycelial completion events (optional)
    # Using apply/3 to avoid compile-time dependency warnings
    if Code.ensure_loaded?(Prismatic.Runtime.Adapter) do
      case result do
        {:ok, results} ->
          apply(Prismatic.Runtime.Adapter, :step_finished, [
            coordination_id,
            coordination_id,
            "ok",
            %{
              strategy: strategy,
              results_count: length(results),
              successful_agents: count_successful(results)
            },
            duration_ms,
            :coordination_orchestrator,
            "coordination-#{coordination_id}"
          ])

        {:error, reason} ->
          apply(Prismatic.Runtime.Adapter, :step_failed, [
            coordination_id,
            coordination_id,
            inspect(reason),
            %{
              strategy: strategy,
              agent_types: agent_types,
              duration_ms: duration_ms
            },
            :coordination_orchestrator,
            "coordination-#{coordination_id}"
          ])
      end
    end

    # Update metrics
    state = update_metrics(state, result)

    {:reply, result, state}
  end

  @impl true
  def handle_call({:execute, params}, _from, state) do
    Logger.info("Executing coordination with strategy: #{params[:strategy]}")

    agents = discover_agents(params[:agents] || [])
    result = execute_strategy(params[:strategy] || :parallel, agents, params)

    state = update_metrics(state, result)

    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_status, coordination_id}, _from, state) do
    case Map.get(state.active_coordinations, coordination_id) do
      nil -> {:reply, {:error, :not_found}, state}
      coordination -> {:reply, {:ok, coordination}, state}
    end
  end

  # Private Functions

  defp discover_agents(agent_types) when is_list(agent_types) do
    alias PrismaticAgents.Registry

    Logger.info("Discovering agents for types: #{inspect(agent_types)}")

    # Convert agent types to strings if atoms
    type_strings = Enum.map(agent_types, fn
      type when is_atom(type) -> Atom.to_string(type)
      type when is_binary(type) -> type
    end)

    # Get all registered agents
    {:ok, all_agents} = Registry.list_all_agents()

    # Filter agents by matching capabilities
    matching_agents =
      Enum.filter(all_agents, fn agent ->
        agent_caps = Enum.map(agent.capabilities, &to_string/1)

        # Match if agent has any of the requested capabilities
        Enum.any?(type_strings, fn type ->
          Enum.any?(agent_caps, fn cap ->
            String.contains?(cap, type) || String.contains?(type, cap)
          end)
        end)
      end)

    # Convert to simplified agent format for execution
    discovered =
      Enum.map(matching_agents, fn agent ->
        %{
          id: agent.id,
          type: agent.type,
          capabilities: agent.capabilities,
          status: agent.status,
          pid: agent.pid
        }
      end)

    Logger.info("Discovered #{length(discovered)} agents for #{length(type_strings)} requested types")

    discovered
  end

  defp execute_strategy(:parallel, agents, params) do
    Logger.info("Executing parallel strategy with #{length(agents)} agents")

    # Handle empty agents list
    if Enum.empty?(agents) do
      Logger.warning("No agents available for parallel strategy")
      {:ok, []}
    else
      task_definition = create_task_definition(params)

      results =
        agents
        |> Task.async_stream(
          fn agent ->
            execute_agent_task(agent, task_definition, params)
          end,
          max_concurrency: length(agents),
          timeout: params[:timeout] || :timer.minutes(5)
        )
        |> Enum.map(fn
          {:ok, result} -> result
          {:exit, reason} -> {:error, {:agent_crashed, reason}}
        end)

      {:ok, results}
    end
  end

  defp execute_strategy(:sequential, agents, params) do
    Logger.info("Executing sequential strategy with #{length(agents)} agents")

    task_definition = create_task_definition(params)

    results =
      Enum.reduce_while(agents, {:ok, []}, fn agent, {:ok, acc} ->
        {:ok, result} = execute_agent_task(agent, task_definition, params)
        {:cont, {:ok, [result | acc]}}
      end)

    case results do
      {:ok, result_list} -> {:ok, Enum.reverse(result_list)}
      error -> error
    end
  end

  defp execute_strategy(:competitive, agents, params) do
    Logger.info("Executing competitive strategy with #{length(agents)} agents")

    task_definition = create_task_definition(params)

    # Execute all agents, return first successful result
    task =
      Task.async(fn ->
        agents
        |> Task.async_stream(
          fn agent ->
            execute_agent_task(agent, task_definition, params)
          end,
          max_concurrency: length(agents),
          timeout: params[:timeout] || :timer.minutes(5)
        )
        |> Enum.find(fn
          {:ok, {:ok, _}} -> true
          _ -> false
        end)
      end)

    case Task.await(task, params[:timeout] || :timer.minutes(5)) do
      {:ok, {:ok, result}} -> {:ok, result}
      _ -> {:error, :no_successful_result}
    end
  end

  defp execute_strategy(:consensus, agents, params) do
    Logger.info("Executing consensus strategy with #{length(agents)} agents")

    task_definition = create_task_definition(params)

    # Execute all agents and find consensus
    results =
      agents
      |> Task.async_stream(
        fn agent ->
          execute_agent_task(agent, task_definition, params)
        end,
        max_concurrency: length(agents),
        timeout: params[:timeout] || :timer.minutes(5)
      )
      |> Enum.map(fn
        {:ok, {:ok, result}} -> result
        _ -> nil
      end)
      |> Enum.reject(&is_nil/1)

    # Simple consensus: majority agreement
    consensus_result = find_consensus(results)

    case consensus_result do
      nil -> {:error, :no_consensus}
      result -> {:ok, result}
    end
  end

  defp create_task_definition(params) do
    %{
      type: params[:task] || :generic,
      params: params,
      priority: params[:priority] || :normal,
      timeout: params[:timeout] || :timer.minutes(5)
    }
  end

  defp execute_agent_task(agent, task, params) do
    Logger.debug("Executing task on agent: #{agent.id} (#{agent.type})")

    start_time = System.monotonic_time(:millisecond)

    try do
      # Execute task via GenServer call to agent process
      timeout = params[:timeout] || task.timeout || :timer.minutes(5)

      result =
        case agent.pid do
          pid when is_pid(pid) ->
            # Agent is a GenServer - call it directly
            GenServer.call(pid, {:execute_task, task}, timeout)

          nil ->
            # Agent metadata exists but no PID - agent not started
            {:error, :agent_not_started}
        end

      duration_ms = System.monotonic_time(:millisecond) - start_time

      case result do
        {:ok, task_result} ->
          {:ok,
           %{
             agent_id: agent.id,
             agent_type: agent.type,
             result: task_result,
             duration_ms: duration_ms,
             status: :success
           }}

        {:error, reason} ->
          Logger.warning("Agent #{agent.id} task failed: #{inspect(reason)}")

          {:error,
           %{
             agent_id: agent.id,
             agent_type: agent.type,
             error: reason,
             duration_ms: duration_ms,
             status: :failed
           }}

        unexpected ->
          Logger.warning("Agent #{agent.id} returned unexpected result: #{inspect(unexpected)}")

          {:ok,
           %{
             agent_id: agent.id,
             agent_type: agent.type,
             result: unexpected,
             duration_ms: duration_ms,
             status: :success
           }}
      end
    rescue
      error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        Logger.error(
          "Agent #{agent.id} task execution raised error: #{inspect(error)}\n#{Exception.format_stacktrace()}"
        )

        {:error,
         %{
           agent_id: agent.id,
           agent_type: agent.type,
           error: {:execution_exception, error},
           duration_ms: duration_ms,
           status: :exception
         }}
    catch
      :exit, reason ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        Logger.error("Agent #{agent.id} task execution exited: #{inspect(reason)}")

        {:error,
         %{
           agent_id: agent.id,
           agent_type: agent.type,
           error: {:execution_exit, reason},
           duration_ms: duration_ms,
           status: :exit
         }}
    end
  end

  defp find_consensus([]), do: nil

  defp find_consensus(results) do
    # Simple consensus: return most common result
    # In production, implement sophisticated consensus algorithm
    results
    |> Enum.frequencies()
    |> Enum.max_by(fn {_result, count} -> count end, fn -> nil end)
    |> case do
      {result, _count} -> result
      nil -> nil
    end
  end

  defp update_metrics(state, {:ok, _results}) do
    metrics = state.performance_metrics

    updated_metrics = %{
      metrics
      | total_coordinations: metrics.total_coordinations + 1,
        successful: metrics.successful + 1
    }

    %{state | performance_metrics: updated_metrics}
  end

  defp update_metrics(state, {:error, _reason}) do
    metrics = state.performance_metrics

    updated_metrics = %{
      metrics
      | total_coordinations: metrics.total_coordinations + 1,
        failed: metrics.failed + 1
    }

    %{state | performance_metrics: updated_metrics}
  end

  defp count_successful(results) when is_list(results) do
    Enum.count(results, fn
      %{status: :success} -> true
      {:ok, _} -> true
      _ -> false
    end)
  end

  defp count_successful(_), do: 0
end
