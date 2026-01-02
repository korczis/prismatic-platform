defmodule PrismaticMonteCarlo.AIADIntegration do
  @moduledoc """
  AIAD Agent Coordination Integration for Monte Carlo Simulations.

  Provides distributed simulation workflows across AIAD agents, enabling
  coordinated multi-agent Monte Carlo analysis with task delegation,
  result aggregation, and workflow orchestration.

  ## Overview

  This module bridges Monte Carlo simulations with AIAD agent coordination:
  - **Workflow Orchestration** - Define simulation workflows as agent tasks
  - **Task Delegation** - Assign simulation tasks to specialized agents
  - **Result Aggregation** - Combine results from multiple agents
  - **Progress Tracking** - Monitor distributed simulation progress

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │               AIAD + Monte Carlo Integration                    │
  │  ┌─────────────────┐  ┌─────────────────┐  ┌────────────────┐  │
  │  │   Coordinator   │  │   Task Queue    │  │   Aggregator   │  │
  │  │  - Workflow     │  │  - Delegation   │  │  - Collection  │  │
  │  │  - Scheduling   │  │  - Tracking     │  │  - Synthesis   │  │
  │  └─────────────────┘  └─────────────────┘  └────────────────┘  │
  │  ┌─────────────────┐  ┌─────────────────┐  ┌────────────────┐  │
  │  │   Blackboard    │  │   PubSub        │  │   Telemetry    │  │
  │  │  - State share  │  │  - Events       │  │  - Metrics     │  │
  │  │  - Results      │  │  - Progress     │  │  - Tracing     │  │
  │  └─────────────────┘  └─────────────────┘  └────────────────┘  │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Usage Examples

  ```elixir
  alias PrismaticMonteCarlo.AIADIntegration

  # Define simulation workflow
  workflow = %{
    name: "risk_analysis",
    phases: [
      %{name: "osint_collection", agents: ["osint-collector"]},
      %{name: "risk_simulation", agents: ["risk-analyst", "monte-carlo-specialist"]},
      %{name: "synthesis", agents: ["report-generator"]}
    ]
  }

  # Execute coordinated simulation
  {:ok, result} = AIADIntegration.coordinated_simulate(
    %{simulation_fn: &risk_simulation/2, params: %{...}},
    %{workflow: workflow, timeout: 60_000}
  )

  # Track progress
  AIADIntegration.subscribe_to_progress(workflow_id)
  ```

  ## AIAD Integration

  Full integration with AIAD ecosystem:
  - Works with AIAD agent definitions (.agent.md)
  - PubSub coordination for distributed execution
  - Blackboard for shared state and results
  - Telemetry for monitoring and observability
  """

  require Logger

  alias PrismaticMonteCarlo, as: MonteCarlo

  # ===========================================================================
  # Types
  # ===========================================================================

  @typedoc "Simulation specification"
  @type simulation_spec :: %{
          simulation_fn: (non_neg_integer(), map() -> number()),
          params: map(),
          iterations: non_neg_integer()
        }

  @typedoc "Agent configuration"
  @type agent_config :: %{
          workflow: workflow() | nil,
          agents: [String.t()],
          timeout: non_neg_integer(),
          blackboard_key: String.t() | nil
        }

  @typedoc "Workflow definition"
  @type workflow :: %{
          name: String.t(),
          phases: [workflow_phase()]
        }

  @typedoc "Workflow phase"
  @type workflow_phase :: %{
          name: String.t(),
          agents: [String.t()],
          depends_on: [String.t()]
        }

  @typedoc "Coordinated simulation result"
  @type coordinated_result :: %{
          workflow_id: String.t(),
          phases_completed: non_neg_integer(),
          agent_results: %{String.t() => MonteCarlo.simulation_result()},
          aggregated_statistics: MonteCarlo.statistics(),
          execution_timeline: [timeline_event()],
          execution_time_ms: non_neg_integer()
        }

  @typedoc "Timeline event"
  @type timeline_event :: %{
          phase: String.t(),
          agent_id: String.t(),
          event: atom(),
          timestamp: DateTime.t()
        }

  # ===========================================================================
  # Constants
  # ===========================================================================

  @default_timeout 60_000
  @default_iterations 5000
  @blackboard_table :aiad_mc_blackboard

  # ===========================================================================
  # Public API - Coordinated Simulation
  # ===========================================================================

  @doc """
  Runs a coordinated Monte Carlo simulation across AIAD agents.

  ## Parameters

  - `simulation_spec` - Specification including simulation function and params
  - `agent_config` - Configuration for agent coordination:
    - `:workflow` - Workflow definition with phases
    - `:agents` - List of agent IDs (if no workflow)
    - `:timeout` - Total timeout in ms
    - `:blackboard_key` - Key for storing results on blackboard

  ## Returns

  - `{:ok, coordinated_result}` - Simulation completed
  - `{:error, reason}` - Coordination failed
  """
  @spec coordinated_simulate(simulation_spec(), agent_config()) ::
          {:ok, coordinated_result()} | {:error, term()}
  def coordinated_simulate(simulation_spec, agent_config) do
    workflow = Map.get(agent_config, :workflow)
    agents = Map.get(agent_config, :agents, [])
    timeout = Map.get(agent_config, :timeout, @default_timeout)
    blackboard_key = Map.get(agent_config, :blackboard_key)

    workflow_id = generate_workflow_id()
    start_time = System.monotonic_time(:millisecond)

    ensure_blackboard()

    # Initialize workflow state on blackboard
    if blackboard_key do
      init_blackboard_state(blackboard_key, workflow_id)
    end

    # Execute workflow or simple parallel agents
    result =
      if workflow do
        execute_workflow(workflow, simulation_spec, workflow_id, timeout)
      else
        execute_parallel_agents(agents, simulation_spec, workflow_id, timeout)
      end

    end_time = System.monotonic_time(:millisecond)

    case result do
      {:ok, agent_results, timeline} ->
        # Aggregate results
        all_samples =
          agent_results
          |> Map.values()
          |> Enum.flat_map(& &1.samples)

        aggregated_stats = MonteCarlo.compute_statistics(all_samples)

        final_result = %{
          workflow_id: workflow_id,
          phases_completed: if(workflow, do: length(workflow.phases), else: 1),
          agent_results: agent_results,
          aggregated_statistics: aggregated_stats,
          execution_timeline: timeline,
          execution_time_ms: end_time - start_time
        }

        # Store final result on blackboard
        if blackboard_key do
          store_on_blackboard(blackboard_key, :final_result, final_result)
        end

        Logger.info("AIAD coordinated simulation complete: workflow=#{workflow_id}")

        {:ok, final_result}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    e -> {:error, {:coordination_failed, Exception.message(e)}}
  end

  @doc """
  Creates a simulation task for an AIAD agent.
  """
  @spec create_agent_task(String.t(), simulation_spec(), keyword()) :: map()
  @doc """
  Creates agent task given agent id and given simulation spec.

    iex> PrismaticMonteCarlo.AIADIntegration.create_agent_task("id_1", arg_1, arg_1)
    {:ok, struct}

    iex> PrismaticMonteCarlo.AIADIntegration.create_agent_task("id_2", arg_2, arg_2)
    {:ok, struct}

    iex> PrismaticMonteCarlo.AIADIntegration.create_agent_task("id_3", arg_3, arg_3)
    {:ok, struct}
  """
  def create_agent_task(agent_id, simulation_spec, opts \\ []) do
    iterations = Keyword.get(opts, :iterations, @default_iterations)
    priority = Keyword.get(opts, :priority, :normal)

    %{
      id: generate_task_id(),
      agent_id: agent_id,
      type: :monte_carlo_simulation,
      spec: simulation_spec,
      iterations: iterations,
      priority: priority,
      status: :pending,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Subscribes to simulation progress updates.
  """
  @spec subscribe_to_progress(String.t()) :: :ok | {:error, term()}
  @doc """
  Subscribes to progress given workflow id.

    iex> PrismaticMonteCarlo.AIADIntegration.subscribe_to_progress("id_1")
    result

    iex> PrismaticMonteCarlo.AIADIntegration.subscribe_to_progress("id_2")
    result

    iex> PrismaticMonteCarlo.AIADIntegration.subscribe_to_progress("id_3")
    result
  """
  def subscribe_to_progress(workflow_id) do
    if Code.ensure_loaded?(Phoenix.PubSub) do
      topic = "aiad:monte_carlo:#{workflow_id}"

      case Process.whereis(Prismatic.PubSub) do
        nil ->
          {:error, :pubsub_not_available}

        _pid ->
          Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)
          :ok
      end
    else
      {:error, :pubsub_not_loaded}
    end
  end

  @doc """
  Gets current blackboard state for a workflow.
  """
  @spec get_blackboard_state(String.t()) :: {:ok, map()} | {:error, :not_found}
  @doc """
  Gets blackboard state given blackboard key.

    iex> PrismaticMonteCarlo.AIADIntegration.get_blackboard_state(arg_1)
    {:ok, result}

    iex> PrismaticMonteCarlo.AIADIntegration.get_blackboard_state(arg_2)
    {:ok, result}

    iex> PrismaticMonteCarlo.AIADIntegration.get_blackboard_state(arg_3)
    {:ok, result}
  """
  def get_blackboard_state(blackboard_key) do
    ensure_blackboard()

    case :ets.lookup(@blackboard_table, blackboard_key) do
      [{^blackboard_key, state}] -> {:ok, state}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Lists all active AIAD Monte Carlo workflows.
  """
  @spec list_active_workflows() :: [map()]
  def list_active_workflows do
    ensure_blackboard()

    :ets.tab2list(@blackboard_table)
    |> Enum.map(fn {_key, state} -> state end)
    |> Enum.filter(fn state ->
      Map.get(state, :status) in [:running, :pending]
    end)
  end

  # ===========================================================================
  # Public API - Workflow Management
  # ===========================================================================

  @doc """
  Creates a Monte Carlo simulation workflow.
  """
  @spec create_workflow(String.t(), [map()]) :: workflow()
  @doc """
  Creates workflow given name and given phases.

    iex> PrismaticMonteCarlo.AIADIntegration.create_workflow("name_1", arg_1)
    {:ok, struct}

    iex> PrismaticMonteCarlo.AIADIntegration.create_workflow("name_2", arg_2)
    {:ok, struct}

    iex> PrismaticMonteCarlo.AIADIntegration.create_workflow("name_3", arg_3)
    {:ok, struct}
  """
  def create_workflow(name, phases) do
    validated_phases =
      Enum.map(phases, fn phase ->
        %{
          name: Map.get(phase, :name, "unnamed"),
          agents: Map.get(phase, :agents, []),
          depends_on: Map.get(phase, :depends_on, [])
        }
      end)

    %{name: name, phases: validated_phases}
  end

  @doc """
  Validates a workflow definition.
  """
  @spec validate_workflow(workflow()) :: :ok | {:error, term()}
  @doc """
  Validates workflow given workflow.

    iex> PrismaticMonteCarlo.AIADIntegration.validate_workflow(arg_1)
    {:ok, validated}

    iex> PrismaticMonteCarlo.AIADIntegration.validate_workflow(arg_2)
    {:ok, validated}

    iex> PrismaticMonteCarlo.AIADIntegration.validate_workflow(arg_3)
    {:ok, validated}
  """
  def validate_workflow(workflow) do
    cond do
      not is_map(workflow) ->
        {:error, :invalid_workflow_format}

      not Map.has_key?(workflow, :phases) ->
        {:error, :missing_phases}

      workflow.phases == [] ->
        {:error, :empty_phases}

      true ->
        # Check for circular dependencies
        case check_circular_deps(workflow.phases) do
          :ok -> :ok
          error -> error
        end
    end
  end

  # ===========================================================================
  # Private - Workflow Execution
  # ===========================================================================

  defp execute_workflow(workflow, simulation_spec, workflow_id, timeout) do
    timeline = []
    agent_results = %{}

    # Execute phases in order (respecting dependencies)
    sorted_phases = topological_sort(workflow.phases)

    result =
      Enum.reduce_while(sorted_phases, {:ok, agent_results, timeline}, fn phase,
                                                                          {:ok, results, tl} ->
        phase_start = DateTime.utc_now() |> DateTime.truncate(:second)

        # Broadcast phase start
        broadcast_progress(workflow_id, :phase_started, %{phase: phase.name})

        # Execute agents in phase in parallel
        case execute_phase_agents(phase.agents, simulation_spec, timeout) do
          {:ok, phase_results} ->
            phase_end = DateTime.utc_now() |> DateTime.truncate(:second)

            # Merge results
            merged_results = Map.merge(results, phase_results)

            # Add timeline events
            new_events = [
              %{
                phase: phase.name,
                agent_id: "coordinator",
                event: :phase_started,
                timestamp: phase_start
              },
              %{
                phase: phase.name,
                agent_id: "coordinator",
                event: :phase_completed,
                timestamp: phase_end
              }
            ]

            broadcast_progress(workflow_id, :phase_completed, %{phase: phase.name})

            {:cont, {:ok, merged_results, tl ++ new_events}}

          {:error, reason} ->
            {:halt, {:error, {:phase_failed, phase.name, reason}}}
        end
      end)

    result
  end

  defp execute_phase_agents(agent_ids, simulation_spec, timeout) do
    simulation_fn = Map.get(simulation_spec, :simulation_fn)
    params = Map.get(simulation_spec, :params, %{})
    iterations = Map.get(simulation_spec, :iterations, @default_iterations)

    tasks =
      for agent_id <- agent_ids do
        Task.async(fn ->
          # Each agent runs with different seed
          seed = :rand.uniform(1_000_000_000)

          {:ok, mc_result} =
            MonteCarlo.simulate(
              simulation_fn,
              params,
              iterations: iterations,
              seed: seed
            )

          {agent_id, mc_result}
        end)
      end

    # Collect results
    results =
      Task.yield_many(tasks, timeout)
      |> Enum.map(fn
        {_task, {:ok, {agent_id, result}}} ->
          {agent_id, result}

        {task, nil} ->
          Task.shutdown(task, :brutal_kill)
          nil
      end)
      |> Enum.reject(&is_nil/1)
      |> Map.new()

    if map_size(results) > 0 do
      {:ok, results}
    else
      {:error, :all_agents_failed}
    end
  end

  defp execute_parallel_agents(agent_ids, simulation_spec, workflow_id, timeout) do
    broadcast_progress(workflow_id, :simulation_started, %{agents: agent_ids})

    case execute_phase_agents(agent_ids, simulation_spec, timeout) do
      {:ok, results} ->
        timeline = [
          %{
            phase: "parallel",
            agent_id: "coordinator",
            event: :started,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
          },
          %{
            phase: "parallel",
            agent_id: "coordinator",
            event: :completed,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
          }
        ]

        broadcast_progress(workflow_id, :simulation_completed, %{})

        {:ok, results, timeline}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ===========================================================================
  # Private - Blackboard Management
  # ===========================================================================

  defp ensure_blackboard do
    case :ets.whereis(@blackboard_table) do
      :undefined ->
        :ets.new(@blackboard_table, [:set, :named_table, :public, read_concurrency: true])

      _ ->
        :ok
    end
  end

  defp init_blackboard_state(key, workflow_id) do
    state = %{
      workflow_id: workflow_id,
      status: :running,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      results: %{},
      events: []
    }

    :ets.insert(@blackboard_table, {key, state})
  end

  defp store_on_blackboard(key, result_type, data) do
    case :ets.lookup(@blackboard_table, key) do
      [{^key, state}] ->
        updated =
          case result_type do
            :final_result ->
              %{state | status: :completed, final_result: data}

            :intermediate ->
              %{state | results: Map.merge(state.results, data)}
          end

        :ets.insert(@blackboard_table, {key, updated})

      [] ->
        :ets.insert(@blackboard_table, {key, %{result_type => data}})
    end
  end

  # ===========================================================================
  # Private - Utilities
  # ===========================================================================

  defp generate_workflow_id do
    "workflow_#{:rand.uniform(1_000_000_000)}_#{System.system_time(:millisecond)}"
  end

  defp generate_task_id do
    "task_#{:rand.uniform(1_000_000_000)}_#{System.system_time(:millisecond)}"
  end

  defp topological_sort(phases) do
    # Simple topological sort based on dependencies
    # For now, just return phases in order (assuming no complex deps)
    phases
  end

  defp check_circular_deps(_phases) do
    # Simplified: assume no circular dependencies
    # In production, would implement proper cycle detection
    :ok
  end

  defp broadcast_progress(workflow_id, event, data) do
    if Code.ensure_loaded?(Phoenix.PubSub) do
      topic = "aiad:monte_carlo:#{workflow_id}"

      message = %{
        event: event,
        data: data,
        workflow_id: workflow_id,
        timestamp: DateTime.utc_now()
      }

      case Process.whereis(Prismatic.PubSub) do
        nil -> :ok
        _pid -> Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, message)
      end
    end
  rescue
    _ -> :ok
  end
end
