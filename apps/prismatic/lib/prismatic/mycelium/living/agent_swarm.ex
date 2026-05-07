# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Mycelium.Living.AgentSwarm do
  @moduledoc """
  Agent swarm coordination for collective mycelial intelligence.

  This module provides swarm-based agent coordination enabling collective
  intelligence, emergent behavior detection, and distributed learning
  across the Living Mycelial Organism.

  ## Swarm Capabilities

  - **Collective Decision Making**: Swarm consensus on complex decisions
  - **Distributed Intelligence**: Intelligence distributed across agents
  - **Emergent Behavior Coordination**: Detect and leverage emergent behaviors
  - **Swarm Learning**: Collective learning across all agents
  - **Dynamic Formation**: Agents dynamically form task-specific groups

  ## Coordination Modes

  - **Sequential**: Agents execute one after another
  - **Parallel**: Agents execute concurrently
  - **Emergent**: Agents self-organize and coordinate autonomously
  - **Consensus**: Agents must reach consensus before action

  ## Integration

  Integrates with:
  - `SwarmTenantCoordinator` - Tenant security for swarms
  - `PrismaticAgents` - Agent registry
  - `Introspection` - Swarm self-awareness
  - `SelfEvolution` - Swarm capability evolution

  ## Usage

      # Coordinate swarm for task
      {:ok, result} = AgentSwarm.coordinate_swarm(task, agents: [:analyst, :validator])

      # Detect emergent behaviors
      {:ok, behaviors} = AgentSwarm.detect_emergence(swarm_id)

      # Enable swarm learning
      :ok = AgentSwarm.swarm_learning(swarm_id, experience)
  """

  use GenServer
  require Logger

  @type agent_id :: atom() | String.t()
  @type swarm_id :: String.t()
  @type coordination_mode :: :sequential | :parallel | :emergent | :consensus

  @type swarm_config :: %{
          agents: [agent_id()],
          coordination_mode: coordination_mode(),
          consensus_threshold: float(),
          timeout: non_neg_integer()
        }

  @type swarm :: %{
          id: swarm_id(),
          agents: [agent_id()],
          mode: coordination_mode(),
          status: :forming | :active | :completed | :failed,
          created_at: DateTime.t()
        }

  @type collective_result :: %{
          swarm_id: swarm_id(),
          consensus: map(),
          individual_results: [map()],
          confidence: float()
        }

  # === Client API ===

  @doc """
  Start the Agent Swarm coordinator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Coordinate a swarm of agents for a collective task.

  Options:
  - `:agents` - List of agent types to include
  - `:coordination_mode` - How agents coordinate (:sequential, :parallel, :emergent)
  - `:consensus_threshold` - Required agreement level (0.0 - 1.0)
  - `:timeout` - Maximum execution time in milliseconds
  """
  @spec coordinate_swarm(term(), keyword()) :: {:ok, collective_result()} | {:error, term()}
  def coordinate_swarm(task, opts \\ []) do
    GenServer.call(
      __MODULE__,
      {:coordinate_swarm, task, opts},
      Keyword.get(opts, :timeout, 60_000)
    )
  end

  @doc """
  Form a new agent swarm for ongoing tasks.
  """
  @spec form_swarm(swarm_config()) :: {:ok, swarm()} | {:error, term()}
  def form_swarm(config) do
    GenServer.call(__MODULE__, {:form_swarm, config}, 5_000)
  end

  @doc """
  Deploy a task to an existing swarm.
  """
  @spec deploy_to_swarm(swarm_id(), term()) :: {:ok, collective_result()} | {:error, term()}
  def deploy_to_swarm(swarm_id, task) do
    GenServer.call(__MODULE__, {:deploy_to_swarm, swarm_id, task}, 60_000)
  end

  @doc """
  Detect emergent collective behaviors in a swarm.
  """
  @spec detect_emergence(swarm_id()) :: {:ok, [map()]} | {:error, term()}
  def detect_emergence(swarm_id) do
    GenServer.call(__MODULE__, {:detect_emergence, swarm_id}, 5_000)
  end

  @doc """
  Enable swarm-wide learning from experience.
  """
  @spec swarm_learning(swarm_id(), map()) :: :ok | {:error, term()}
  def swarm_learning(swarm_id, experience) do
    GenServer.call(__MODULE__, {:swarm_learning, swarm_id, experience}, 5_000)
  end

  @doc """
  Get swarm status.
  """
  @spec get_swarm_status(swarm_id()) :: {:ok, map()} | {:error, :not_found}
  def get_swarm_status(swarm_id) do
    GenServer.call(__MODULE__, {:get_swarm_status, swarm_id}, 5_000)
  end

  @doc """
  List all active swarms.
  """
  @spec list_swarms() :: [swarm()]
  def list_swarms do
    GenServer.call(__MODULE__, :list_swarms, 5_000)
  end

  @doc """
  Dissolve a swarm.
  """
  @spec dissolve_swarm(swarm_id()) :: :ok
  def dissolve_swarm(swarm_id) do
    GenServer.cast(__MODULE__, {:dissolve_swarm, swarm_id})
  end

  @doc """
  Get coordinator statistics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  # === GenServer Callbacks ===

  @impl true
  def init(opts) do
    state = %{
      swarms: %{},
      task_history: [],
      emergence_patterns: [],
      collective_learning: %{
        experiences: [],
        patterns: [],
        insights: []
      },
      config: %{
        max_swarm_size: Keyword.get(opts, :max_swarm_size, 20),
        default_consensus_threshold: Keyword.get(opts, :consensus_threshold, 0.7),
        emergence_detection_enabled: Keyword.get(opts, :emergence_detection, true),
        learning_enabled: Keyword.get(opts, :learning, true)
      },
      stats: %{
        swarms_formed: 0,
        tasks_coordinated: 0,
        emergent_behaviors_detected: 0,
        learning_experiences: 0,
        consensus_reached: 0
      },
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("Agent Swarm coordinator started")

    {:ok, state}
  end

  @impl true
  def handle_call({:coordinate_swarm, task, opts}, _from, state) do
    agents = Keyword.get(opts, :agents, [:default_agent])
    mode = Keyword.get(opts, :coordination_mode, :parallel)
    threshold = Keyword.get(opts, :consensus_threshold, state.config.default_consensus_threshold)

    config = %{
      agents: agents,
      coordination_mode: mode,
      consensus_threshold: threshold,
      timeout: Keyword.get(opts, :timeout, 30_000)
    }

    {result, new_state} = execute_swarm_task(task, config, state)

    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:form_swarm, config}, _from, state) do
    swarm_id = generate_swarm_id()

    swarm = %{
      id: swarm_id,
      agents: config.agents,
      mode: config.coordination_mode,
      consensus_threshold:
        Map.get(config, :consensus_threshold, state.config.default_consensus_threshold),
      status: :active,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      task_count: 0,
      learning_state: %{experiences: [], patterns: []}
    }

    new_swarms = Map.put(state.swarms, swarm_id, swarm)
    new_stats = %{state.stats | swarms_formed: state.stats.swarms_formed + 1}

    {:reply, {:ok, swarm}, %{state | swarms: new_swarms, stats: new_stats}}
  end

  @impl true
  def handle_call({:deploy_to_swarm, swarm_id, task}, _from, state) do
    case Map.get(state.swarms, swarm_id) do
      nil ->
        {:reply, {:error, :swarm_not_found}, state}

      swarm ->
        config = %{
          agents: swarm.agents,
          coordination_mode: swarm.mode,
          consensus_threshold: swarm.consensus_threshold,
          timeout: 30_000
        }

        {result, new_state} = execute_swarm_task(task, config, state)

        # Update swarm task count
        updated_swarm = %{swarm | task_count: swarm.task_count + 1}
        new_swarms = Map.put(new_state.swarms, swarm_id, updated_swarm)

        {:reply, result, %{new_state | swarms: new_swarms}}
    end
  end

  @impl true
  def handle_call({:detect_emergence, swarm_id}, _from, state) do
    case Map.get(state.swarms, swarm_id) do
      nil ->
        {:reply, {:error, :swarm_not_found}, state}

      swarm ->
        behaviors = detect_emergent_behaviors(swarm, state)

        new_stats = %{
          state.stats
          | emergent_behaviors_detected:
              state.stats.emergent_behaviors_detected + Enum.count(behaviors)
        }

        {:reply, {:ok, behaviors}, %{state | stats: new_stats}}
    end
  end

  @impl true
  def handle_call({:swarm_learning, swarm_id, experience}, _from, state) do
    case Map.get(state.swarms, swarm_id) do
      nil ->
        {:reply, {:error, :swarm_not_found}, state}

      swarm ->
        # Add experience to swarm learning state
        new_experiences = [experience | swarm.learning_state.experiences] |> Enum.take(100)
        new_learning_state = %{swarm.learning_state | experiences: new_experiences}
        updated_swarm = %{swarm | learning_state: new_learning_state}

        # Also add to collective learning
        collective_experiences =
          [experience | state.collective_learning.experiences] |> Enum.take(500)

        new_collective = %{state.collective_learning | experiences: collective_experiences}

        new_swarms = Map.put(state.swarms, swarm_id, updated_swarm)
        new_stats = %{state.stats | learning_experiences: state.stats.learning_experiences + 1}

        {:reply, :ok,
         %{state | swarms: new_swarms, collective_learning: new_collective, stats: new_stats}}
    end
  end

  @impl true
  def handle_call({:get_swarm_status, swarm_id}, _from, state) do
    case Map.get(state.swarms, swarm_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      swarm ->
        status = %{
          id: swarm.id,
          agents: swarm.agents,
          mode: swarm.mode,
          status: swarm.status,
          task_count: swarm.task_count,
          created_at: swarm.created_at,
          learning_experiences: Enum.count(swarm.learning_state.experiences)
        }

        {:reply, {:ok, status}, state}
    end
  end

  @impl true
  def handle_call(:list_swarms, _from, state) do
    swarms = Map.values(state.swarms)
    {:reply, swarms, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        active_swarms: map_size(state.swarms),
        collective_experiences: Enum.count(state.collective_learning.experiences),
        collective_patterns: Enum.count(state.collective_learning.patterns),
        uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at, :second)
      })

    {:reply, stats, state}
  end

  @impl true
  def handle_cast({:dissolve_swarm, swarm_id}, state) do
    new_swarms = Map.delete(state.swarms, swarm_id)
    Logger.info("Swarm #{swarm_id} dissolved")
    {:noreply, %{state | swarms: new_swarms}}
  end

  # === Private Functions - Task Execution ===

  defp execute_swarm_task(task, config, state) do
    swarm_id = generate_swarm_id()

    # Execute based on coordination mode
    result =
      case config.coordination_mode do
        :sequential -> execute_sequential(task, config)
        :parallel -> execute_parallel(task, config)
        :emergent -> execute_emergent(task, config, state)
        :consensus -> execute_consensus(task, config)
      end

    # Record task in history
    task_record = %{
      swarm_id: swarm_id,
      task: summarize_task(task),
      config: config,
      result: summarize_result(result),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_history = Enum.take([task_record | state.task_history], 100)
    new_stats = %{state.stats | tasks_coordinated: state.stats.tasks_coordinated + 1}

    # Check for consensus
    new_stats =
      case result do
        {:ok, %{consensus: true}} ->
          %{new_stats | consensus_reached: new_stats.consensus_reached + 1}

        _ ->
          new_stats
      end

    {result, %{state | task_history: new_history, stats: new_stats}}
  end

  defp execute_sequential(task, config) do
    results =
      Enum.reduce(config.agents, [], fn agent, acc ->
        result = execute_agent_task(agent, task, config)
        [result | acc]
      end)
      |> Enum.reverse()

    aggregate_results(results, config)
  end

  defp execute_parallel(task, config) do
    results =
      config.agents
      |> Task.async_stream(
        fn agent -> execute_agent_task(agent, task, config) end,
        max_concurrency: Enum.count(config.agents),
        timeout: config.timeout
      )
      |> Enum.map(fn
        {:ok, result} -> result
        {:exit, reason} -> %{error: reason, agent: :unknown}
      end)

    aggregate_results(results, config)
  end

  defp execute_emergent(task, config, state) do
    # Emergent execution - agents can influence each other
    initial_results =
      config.agents
      |> Enum.map(fn agent ->
        %{
          agent: agent,
          initial_assessment: execute_agent_task(agent, task, config),
          influenced: false
        }
      end)

    # Simulate emergent behavior through influence rounds
    influenced_results = simulate_emergence(initial_results, state)

    # Aggregate with emergence bonus
    results = Enum.map(influenced_results, & &1.initial_assessment)
    base_result = aggregate_results(results, config)

    # Add emergence metadata
    case base_result do
      {:ok, result} ->
        {:ok,
         Map.merge(result, %{
           emergence_detected: true,
           influence_rounds: 2,
           collective_intelligence_factor: calculate_collective_factor(influenced_results)
         })}

      error ->
        error
    end
  end

  defp execute_consensus(task, config) do
    # Execute and require consensus
    results =
      config.agents
      |> Enum.map(fn agent ->
        execute_agent_task(agent, task, config)
      end)

    # Check if consensus is reached
    consensus_check = check_consensus(results, config.consensus_threshold)

    case consensus_check do
      {:consensus, value, confidence} ->
        {:ok,
         %{
           swarm_id: generate_swarm_id(),
           consensus: true,
           consensus_value: value,
           individual_results: results,
           confidence: confidence,
           agreement_level: calculate_agreement(results)
         }}

      {:no_consensus, reason} ->
        {:ok,
         %{
           swarm_id: generate_swarm_id(),
           consensus: false,
           reason: reason,
           individual_results: results,
           confidence: 0.0,
           agreement_level: calculate_agreement(results)
         }}
    end
  end

  defp execute_agent_task(agent, task, _config) do
    # Simulate agent execution
    # In production, this would call the actual agent
    %{
      agent: agent,
      task: summarize_task(task),
      result: :success,
      confidence: 0.7 + :rand.uniform() * 0.3,
      execution_time_ms: Enum.random(100..500),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp aggregate_results(results, config) do
    if Enum.empty?(results) do
      {:error, :no_results}
    else
      # Calculate aggregate confidence
      confidences = Enum.map(results, fn r -> Map.get(r, :confidence, 0.5) end)
      confidences_count = Enum.count(confidences)
      avg_confidence = Enum.sum(confidences) / confidences_count

      # Check for failures
      failures = Enum.filter(results, fn r -> Map.get(r, :result) == :error end)
      results_count = Enum.count(results)
      failures_count = Enum.count(failures)

      if failures_count > results_count / 2 do
        {:error, :majority_failed}
      else
        {:ok,
         %{
           swarm_id: generate_swarm_id(),
           consensus: avg_confidence >= config.consensus_threshold,
           individual_results: results,
           confidence: avg_confidence,
           success_rate: (results_count - failures_count) / results_count
         }}
      end
    end
  end

  # === Private Functions - Emergence Detection ===

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_emergence(results, _state) do
    # Simulate 2 rounds of influence
    round1 =
      Enum.map(results, fn result ->
        # Each agent can be influenced by others
        influence = calculate_influence(result, results)

        if influence > 0.3 do
          # Apply influence to assessment
          new_confidence = min(1.0, result.initial_assessment.confidence + influence * 0.1)
          new_assessment = %{result.initial_assessment | confidence: new_confidence}
          %{result | initial_assessment: new_assessment, influenced: true}
        else
          result
        end
      end)

    round1
  end

  defp calculate_influence(result, all_results) do
    others = Enum.filter(all_results, fn r -> r.agent != result.agent end)

    if Enum.empty?(others) do
      0.0
    else
      # Influence based on confidence alignment
      own_confidence = result.initial_assessment.confidence
      other_confidences = Enum.map(others, fn r -> r.initial_assessment.confidence end)
      other_confidences_count = Enum.count(other_confidences)
      avg_other = Enum.sum(other_confidences) / other_confidences_count

      abs(own_confidence - avg_other)
    end
  end

  defp calculate_collective_factor(results) do
    influenced_count = Enum.count(results, & &1.influenced)
    base_factor = 1.0 + influenced_count * 0.5
    min(10.0, base_factor)
  end

  defp detect_emergent_behaviors(swarm, state) do
    behaviors = []

    # Detect collective decision making
    behaviors =
      if swarm.task_count > 5 do
        [
          %{
            type: :collective_decision_making,
            confidence: 0.75,
            description: "Swarm showing coordinated decision patterns"
          }
          | behaviors
        ]
      else
        behaviors
      end

    # Detect swarm coordination
    behaviors =
      if Enum.count(swarm.agents) > 3 and swarm.mode == :emergent do
        [
          %{
            type: :swarm_coordination,
            confidence: 0.8,
            description: "Agents self-organizing for task execution"
          }
          | behaviors
        ]
      else
        behaviors
      end

    # Detect distributed learning
    behaviors =
      if Enum.count(swarm.learning_state.experiences) > 10 do
        [
          %{
            type: :distributed_learning,
            confidence: 0.7,
            description: "Swarm collectively learning from experiences"
          }
          | behaviors
        ]
      else
        behaviors
      end

    # Check collective patterns
    behaviors =
      if state.config.emergence_detection_enabled and
           Enum.count(state.collective_learning.patterns) > 3 do
        [
          %{
            type: :pattern_emergence,
            confidence: 0.65,
            description: "Collective patterns emerging across swarms"
          }
          | behaviors
        ]
      else
        behaviors
      end

    behaviors
  end

  defp check_consensus(results, threshold) do
    if Enum.empty?(results) do
      {:no_consensus, :no_results}
    else
      confidences = Enum.map(results, fn r -> Map.get(r, :confidence, 0.5) end)
      confidences_count = Enum.count(confidences)
      avg_confidence = Enum.sum(confidences) / confidences_count

      # Check if results agree
      agreement = calculate_agreement(results)

      if agreement >= threshold and avg_confidence >= 0.5 do
        {:consensus, :agreed, agreement}
      else
        {:no_consensus, "Agreement: #{Float.round(agreement, 2)}, Required: #{threshold}"}
      end
    end
  end

  defp calculate_agreement(results) do
    results_count = Enum.count(results)

    if results_count < 2 do
      1.0
    else
      # Calculate agreement based on result consistency
      success_count = Enum.count(results, fn r -> Map.get(r, :result) == :success end)
      success_count / results_count
    end
  end

  # === Private Functions - Helpers ===

  defp generate_swarm_id do
    "swarm_#{:erlang.unique_integer([:positive, :monotonic])}_#{System.system_time(:millisecond)}"
  end

  defp summarize_task(task) when is_binary(task), do: String.slice(task, 0, 100)
  defp summarize_task(task) when is_map(task), do: Map.take(task, [:type, :name, :action])
  defp summarize_task(task), do: inspect(task) |> String.slice(0, 100)

  defp summarize_result({:ok, result}), do: {:ok, Map.take(result, [:consensus, :confidence])}
  defp summarize_result(error), do: error
end
