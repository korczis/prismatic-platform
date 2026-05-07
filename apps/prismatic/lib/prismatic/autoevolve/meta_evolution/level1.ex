defmodule Prismatic.AutoEvolve.MetaEvolution.Level1 do
  @moduledoc """
  Level 1 GenServer: Component Evolution

  Level 1 focuses on direct evolution of system components:
  - **Agents**: Evolving capabilities, coordination patterns, specialization
  - **Commands**: Improving routing efficiency, parameter optimization, execution patterns
  - **Workflows**: Optimizing coordination, reducing latency, enhancing reliability
  - **Patterns**: Spreading successful patterns, adapting to new contexts, eliminating obsolete patterns

  ## Evolution Process

  1. **Evaluate**: Measure current fitness across all components
  2. **Analyze**: Identify improvement opportunities using genetic algorithms
  3. **Select**: Choose improvements to apply (multi-objective selection)
  4. **Apply**: Apply improvements in sandbox with validation
  5. **Validate**: Validate improvements (no regression, fitness improvement, stability)
  6. **Commit**: Commit validated improvements
  7. **Propagate**: Propagate to dependent components via mycelial network

  ## Configuration

      %{
        max_iterations: 100,
        convergence_threshold: 0.95,
        cooldown_ms: 60_000,
        batch_size: 10,
        max_parallel: 5,
        genetic_parameters: %{
          mutation_rate: 0.1,
          crossover_rate: 0.7,
          selection_pressure: 0.8,
          population_size: 50,
          elitism_rate: 0.2
        },
        component_weights: %{
          agents: 0.4,
          commands: 0.3,
          workflows: 0.2,
          patterns: 0.1
        },
        fitness_criteria: %{
          performance: 0.3,
          reliability: 0.2,
          adaptability: 0.2,
          efficiency: 0.15,
          innovation: 0.15
        }
      }

  ## Metrics Tracked

  - component_fitness_distribution: Distribution of fitness scores across components
  - improvement_rate_per_iteration: Rate of improvement per evolution iteration
  - convergence_progress: Progress towards convergence threshold
  - active_evolution_count: Number of components currently evolving
  - genetic_diversity: Diversity of the genetic population
  - mycelial_propagation_rate: Rate of pattern propagation through mycelial network
  """

  use GenServer
  require Logger

  alias Prismatic.AutoEvolve.MetaEvolution.{Genetics, Mycelial}
  alias Prismatic.Agents
  alias Prismatic.Commands
  alias Prismatic.Workflows
  alias Prismatic.Patterns

  @default_config %{
    max_iterations: 100,
    convergence_threshold: 0.95,
    cooldown_ms: 60_000,
    batch_size: 10,
    max_parallel: 5,
    genetic_parameters: %{
      mutation_rate: 0.1,
      crossover_rate: 0.7,
      selection_pressure: 0.8,
      population_size: 50,
      elitism_rate: 0.2
    },
    component_weights: %{
      agents: 0.4,
      commands: 0.3,
      workflows: 0.2,
      patterns: 0.1
    },
    fitness_criteria: %{
      performance: 0.3,
      reliability: 0.2,
      adaptability: 0.2,
      efficiency: 0.15,
      innovation: 0.15
    }
  }

  # Client API

  @doc """
  Starts the Level 1 Component Evolution GenServer.
  """
  @spec start_link(map()) :: GenServer.on_start()
  def start_link(config) do
    GenServer.start_link(__MODULE__, config, name: __MODULE__)
  end

  @doc """
  Runs a single evolution cycle for Level 1 components.

  ## Options

    * `:components` - List of component types to evolve (default: [:agents, :commands, :workflows, :patterns])
    * `:batch_size` - Number of components per batch (default: from config)
    * `:max_parallel` - Maximum parallel evolutions (default: from config)
    * `:target_fitness` - Target fitness to achieve (optional)
  """
  @spec evolve(GenServer.server(), map()) :: {:ok, map()} | {:error, term()}
  def evolve(server \\ __MODULE__, opts \\ %{}) do
    GenServer.call(server, {:evolve, opts}, 600_000)
  end

  @doc """
  Gets the current status of Level 1 evolution.
  """
  @spec status(GenServer.server()) :: map()
  def status(server \\ __MODULE__) do
    GenServer.call(server, :status, 5_000)
  end

  @doc """
  Gets the fitness evaluation for specific components.
  """
  @spec evaluate_components(GenServer.server(), list()) :: {:ok, map()} | {:error, term()}
  def evaluate_components(server \\ __MODULE__, component_types) do
    GenServer.call(server, {:evaluate_components, component_types}, 5_000)
  end

  @doc """
  Forces convergence check for Level 1.
  """
  @spec check_convergence(GenServer.server()) :: {:converged | :not_converged, map()}
  def check_convergence(server \\ __MODULE__) do
    GenServer.call(server, :check_convergence, 5_000)
  end

  # GenServer Callbacks

  @impl true
  def init(config) do
    Logger.info("Initializing Level 1 Component Evolution...")

    merged_config = Map.merge(@default_config, config)

    initial_state = %{
      config: merged_config,
      iteration_count: 0,
      fitness_history: [],
      convergence_status: %{converged: false, iterations_since: 0},
      active_evolutions: %{},
      genetic_population: initialize_genetic_population(merged_config),
      metrics: %{
        component_fitness_distribution: %{},
        improvement_rate_per_iteration: 0.0,
        convergence_progress: 0.0,
        active_evolution_count: 0,
        genetic_diversity: 1.0,
        mycelial_propagation_rate: 0.0
      },
      last_evolution: nil,
      started_at: DateTime.utc_now()
    }

    Logger.info("Level 1 Component Evolution initialized successfully")
    {:ok, initial_state}
  end

  @impl true
  def handle_call({:evolve, opts}, _from, state) do
    try do
      # Check cooldown
      if cooldown_active?(state) do
        {:reply, {:error, :cooldown_active}, state}
      else
        # Run evolution cycle
        case run_evolution_cycle(state, opts) do
          {:ok, new_state} ->
            updated_state = %{new_state | last_evolution: DateTime.utc_now()}
            {:reply, {:ok, evolution_summary(updated_state)}, updated_state}

          {:error, reason} ->
            Logger.warning("Level 1 evolution failed: #{inspect(reason)}")
            {:reply, {:error, reason}, state}
        end
      end
    rescue
      error ->
        Logger.error("Level 1 evolution crashed: #{inspect(error)}")
        {:reply, {:error, {:crashed, error}}, state}
    end
  end

  @impl true
  def handle_call(:status, _from, state) do
    status = %{
      level: 1,
      iteration_count: state.iteration_count,
      convergence_status: state.convergence_status,
      metrics: state.metrics,
      active_evolutions: map_size(state.active_evolutions),
      genetic_population_size: map_size(state.genetic_population),
      fitness_trend: calculate_fitness_trend(state.fitness_history),
      config: state.config,
      uptime: DateTime.diff(DateTime.utc_now(), state.started_at, :second)
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call({:evaluate_components, component_types}, _from, state) do
    try do
      evaluations =
        Enum.reduce(component_types, %{}, fn component_type, acc ->
          case evaluate_component_type(component_type, state.config) do
            {:ok, evaluation} -> Map.put(acc, component_type, evaluation)
            {:error, reason} -> Map.put(acc, component_type, {:error, reason})
          end
        end)

      {:reply, {:ok, evaluations}, state}
    rescue
      error ->
        Logger.error("Component evaluation failed: #{inspect(error)}")
        {:reply, {:error, {:evaluation_failed, error}}, state}
    end
  end

  @impl true
  def handle_call(:check_convergence, _from, state) do
    convergence_result = check_convergence_status(state)
    updated_state = %{state | convergence_status: convergence_result}

    case convergence_result.converged do
      true -> {:reply, {:converged, convergence_result}, updated_state}
      false -> {:reply, {:not_converged, convergence_result}, updated_state}
    end
  end

  # Private Functions

  defp run_evolution_cycle(state, opts) do
    Logger.info("Running Level 1 evolution cycle #{state.iteration_count + 1}")

    # Step 1: Evaluate current fitness
    component_types = Map.get(opts, :components, [:agents, :commands, :workflows, :patterns])
    batch_size = Map.get(opts, :batch_size, state.config.batch_size)
    max_parallel = Map.get(opts, :max_parallel, state.config.max_parallel)

    with {:ok, fitness_snapshot} <- evaluate_all_components(component_types, state.config),
         # Step 2: Analyze improvement opportunities
         {:ok, improvement_candidates} <- analyze_improvements(fitness_snapshot, state),
         # Step 3: Select improvements to apply
         {:ok, selected_improvements} <-
           select_improvements(improvement_candidates, batch_size, state.config),
         # Step 4: Apply improvements in parallel batches
         {:ok, applied_improvements} <-
           apply_improvements_parallel(selected_improvements, max_parallel, state),
         # Step 5: Validate improvements
         {:ok, validated_improvements} <-
           validate_improvements(applied_improvements, fitness_snapshot, state.config),
         # Step 6: Commit validated improvements
         {:ok, committed_improvements} <- commit_improvements(validated_improvements),
         # Step 7: Propagate via mycelial network
         {:ok, propagation_results} <-
           propagate_improvements(committed_improvements, state.config) do
      # Update state with cycle results
      updated_state =
        update_state_after_cycle(state, %{
          fitness_snapshot: fitness_snapshot,
          improvements: committed_improvements,
          propagation_results: propagation_results
        })

      Logger.info(
        "Level 1 evolution cycle #{updated_state.iteration_count} completed successfully"
      )

      {:ok, updated_state}
    else
      {:error, reason} ->
        Logger.error("Level 1 evolution cycle failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp evaluate_all_components(component_types, config) do
    evaluations =
      Enum.reduce(component_types, %{}, fn component_type, acc ->
        case evaluate_component_type(component_type, config) do
          {:ok, evaluation} ->
            Map.put(acc, component_type, evaluation)

          {:error, reason} ->
            Logger.warning("Failed to evaluate #{component_type}: #{inspect(reason)}")
            Map.put(acc, component_type, %{fitness: 0.0, error: reason})
        end
      end)

    overall_fitness = calculate_overall_fitness(evaluations, config.component_weights)

    fitness_snapshot = %{
      timestamp: DateTime.utc_now(),
      overall_fitness: overall_fitness,
      component_evaluations: evaluations,
      weights: config.component_weights
    }

    {:ok, fitness_snapshot}
  end

  defp evaluate_component_type(:agents, config) do
    # Evaluate agent fitness based on performance, reliability, adaptability
    agents = Agents.list_all() || []

    agent_fitness =
      Enum.map(agents, fn agent ->
        fitness = calculate_agent_fitness(agent, config.fitness_criteria)
        %{id: agent.id, type: :agent, fitness: fitness, metadata: extract_agent_metadata(agent)}
      end)

    overall_fitness =
      case agent_fitness do
        [] -> 0.0
        [_ | _] -> Enum.sum(Enum.map(agent_fitness, & &1.fitness)) / Enum.count(agent_fitness)
      end

    {:ok, %{overall_fitness: overall_fitness, components: agent_fitness}}
  end

  defp evaluate_component_type(:commands, config) do
    # Evaluate command fitness based on execution efficiency, success rate
    commands = Commands.list_all() || []

    command_fitness =
      Enum.map(commands, fn command ->
        fitness = calculate_command_fitness(command, config.fitness_criteria)

        %{
          id: command.id,
          type: :command,
          fitness: fitness,
          metadata: extract_command_metadata(command)
        }
      end)

    overall_fitness =
      case command_fitness do
        [] -> 0.0
        [_ | _] -> Enum.sum(Enum.map(command_fitness, & &1.fitness)) / Enum.count(command_fitness)
      end

    {:ok, %{overall_fitness: overall_fitness, components: command_fitness}}
  end

  defp evaluate_component_type(:workflows, config) do
    # Evaluate workflow fitness based on coordination efficiency, error rates
    workflows = Workflows.list_all() || []

    workflow_fitness =
      Enum.map(workflows, fn workflow ->
        fitness = calculate_workflow_fitness(workflow, config.fitness_criteria)

        %{
          id: workflow.id,
          type: :workflow,
          fitness: fitness,
          metadata: extract_workflow_metadata(workflow)
        }
      end)

    overall_fitness =
      case workflow_fitness do
        [] ->
          0.0

        [_ | _] ->
          Enum.sum(Enum.map(workflow_fitness, & &1.fitness)) / Enum.count(workflow_fitness)
      end

    {:ok, %{overall_fitness: overall_fitness, components: workflow_fitness}}
  end

  defp evaluate_component_type(:patterns, config) do
    # Evaluate pattern fitness based on adoption rate, effectiveness
    patterns = Patterns.list_all() || []

    pattern_fitness =
      Enum.map(patterns, fn pattern ->
        fitness = calculate_pattern_fitness(pattern, config.fitness_criteria)

        %{
          id: pattern.id,
          type: :pattern,
          fitness: fitness,
          metadata: extract_pattern_metadata(pattern)
        }
      end)

    overall_fitness =
      case pattern_fitness do
        [] -> 0.0
        [_ | _] -> Enum.sum(Enum.map(pattern_fitness, & &1.fitness)) / Enum.count(pattern_fitness)
      end

    {:ok, %{overall_fitness: overall_fitness, components: pattern_fitness}}
  end

  defp evaluate_component_type(unknown_type, _config) do
    Logger.warning("Unknown component type: #{inspect(unknown_type)}")
    {:error, {:unknown_component_type, unknown_type}}
  end

  defp calculate_agent_fitness(_agent, _criteria) do
    # Placeholder: In production, this would evaluate agent performance metrics
    # For now, return a random fitness between 0.5 and 1.0
    0.5 + :rand.uniform() * 0.5
  end

  defp calculate_command_fitness(_command, _criteria) do
    # Placeholder: In production, this would evaluate command execution metrics
    0.5 + :rand.uniform() * 0.5
  end

  defp calculate_workflow_fitness(_workflow, _criteria) do
    # Placeholder: In production, this would evaluate workflow coordination metrics
    0.5 + :rand.uniform() * 0.5
  end

  defp calculate_pattern_fitness(_pattern, _criteria) do
    # Placeholder: In production, this would evaluate pattern adoption and effectiveness
    0.5 + :rand.uniform() * 0.5
  end

  defp extract_agent_metadata(_agent), do: %{}
  defp extract_command_metadata(_command), do: %{}
  defp extract_workflow_metadata(_workflow), do: %{}
  defp extract_pattern_metadata(_pattern), do: %{}

  defp calculate_overall_fitness(evaluations, weights) do
    total_weighted_fitness =
      Enum.reduce(evaluations, 0.0, fn {component_type, evaluation}, acc ->
        weight = Map.get(weights, component_type, 0.0)
        fitness = evaluation.overall_fitness || 0.0
        acc + fitness * weight
      end)

    # Normalize by total weights (should sum to 1.0)
    total_weight = Enum.sum(Map.values(weights))
    if total_weight > 0, do: total_weighted_fitness / total_weight, else: 0.0
  end

  defp analyze_improvements(fitness_snapshot, state) do
    # Use genetic algorithms to identify improvement opportunities
    improvements =
      Genetics.analyze_improvement_opportunities(
        fitness_snapshot,
        state.genetic_population,
        state.config.genetic_parameters
      )

    {:ok, improvements}
  end

  defp select_improvements(candidates, batch_size, config) do
    # Multi-objective selection of improvements to apply
    selected = Genetics.select_improvements(candidates, batch_size, config.genetic_parameters)
    {:ok, selected}
  end

  defp apply_improvements_parallel(improvements, _max_parallel, _state) do
    # Apply improvements in parallel batches with validation
    # For now, simulate application with validation
    applied =
      Enum.map(improvements, fn improvement ->
        # Simulate improvement application
        # 80% success rate
        result = :rand.uniform() > 0.2

        %{
          improvement: improvement,
          applied: result,
          fitness_change: if(result, do: :rand.uniform() * 0.1, else: 0.0),
          timestamp: DateTime.utc_now()
        }
      end)

    {:ok, applied}
  end

  defp validate_improvements(applied_improvements, _baseline_fitness, _config) do
    # Validate that improvements don't cause regressions
    validated =
      Enum.filter(applied_improvements, fn applied ->
        applied.applied && applied.fitness_change > 0
      end)

    Logger.info(
      "Validated #{Enum.count(validated)} out of #{Enum.count(applied_improvements)} improvements"
    )

    {:ok, validated}
  end

  defp commit_improvements(validated_improvements) do
    # Commit validated improvements to the system
    # For now, just log the commitments
    Enum.each(validated_improvements, fn improvement ->
      Logger.info(
        "Committing improvement: #{inspect(improvement.improvement.id)} with fitness gain: #{improvement.fitness_change}"
      )
    end)

    {:ok, validated_improvements}
  end

  defp propagate_improvements(committed_improvements, config) do
    # Propagate improvements through mycelial network
    propagation_results = Mycelial.propagate_improvements(committed_improvements, config)
    {:ok, propagation_results}
  end

  defp update_state_after_cycle(state, cycle_results) do
    new_iteration_count = state.iteration_count + 1
    # Keep last 100
    new_fitness_history =
      [cycle_results.fitness_snapshot | state.fitness_history] |> Enum.take(100)

    # Update metrics
    new_metrics = calculate_updated_metrics(state.metrics, cycle_results, new_iteration_count)

    # Update convergence status
    new_convergence_status =
      update_convergence_status(state.convergence_status, new_fitness_history, state.config)

    %{
      state
      | iteration_count: new_iteration_count,
        fitness_history: new_fitness_history,
        metrics: new_metrics,
        convergence_status: new_convergence_status
    }
  end

  defp calculate_updated_metrics(current_metrics, cycle_results, _iteration_count) do
    %{
      current_metrics
      | component_fitness_distribution:
          calculate_fitness_distribution(cycle_results.fitness_snapshot),
        improvement_rate_per_iteration: calculate_improvement_rate(cycle_results),
        convergence_progress: calculate_convergence_progress(cycle_results.fitness_snapshot),
        active_evolution_count: Enum.count(cycle_results.improvements),
        mycelial_propagation_rate: calculate_propagation_rate(cycle_results.propagation_results)
    }
  end

  defp calculate_fitness_distribution(fitness_snapshot) do
    fitness_snapshot.component_evaluations
    |> Enum.map(fn {type, evaluation} -> {type, evaluation.overall_fitness} end)
    |> Enum.into(%{})
  end

  defp calculate_improvement_rate(cycle_results) do
    case cycle_results.improvements do
      [] ->
        0.0

      [_ | _] ->
        total_improvement = Enum.sum(Enum.map(cycle_results.improvements, & &1.fitness_change))
        total_improvement / Enum.count(cycle_results.improvements)
    end
  end

  defp calculate_convergence_progress(fitness_snapshot) do
    # Simple convergence progress based on overall fitness
    min(fitness_snapshot.overall_fitness, 1.0)
  end

  defp calculate_propagation_rate(propagation_results) do
    # Placeholder: calculate actual propagation rate
    if is_map(propagation_results) && Map.has_key?(propagation_results, :rate) do
      propagation_results.rate
    else
      0.0
    end
  end

  defp update_convergence_status(current_status, fitness_history, config) do
    if Enum.count(fitness_history) < 3 do
      # Need more history to determine convergence
      %{current_status | iterations_since: current_status.iterations_since + 1}
    else
      recent_fitness = Enum.take(fitness_history, 3) |> Enum.map(& &1.overall_fitness)
      improvement = List.first(recent_fitness) - List.last(recent_fitness)

      if improvement < (1 - config.convergence_threshold) * 0.01 do
        # Converged (improvement rate too low)
        %{converged: true, iterations_since: 0, improvement_rate: improvement}
      else
        # Still improving
        %{
          converged: false,
          iterations_since: current_status.iterations_since + 1,
          improvement_rate: improvement
        }
      end
    end
  end

  defp check_convergence_status(state) do
    if state.convergence_status.converged do
      state.convergence_status
    else
      # Check if we've reached convergence threshold
      if match?([_ | _], state.fitness_history) do
        current_fitness = hd(state.fitness_history).overall_fitness
        converged = current_fitness >= state.config.convergence_threshold

        if converged do
          %{converged: true, iterations_since: 0, fitness: current_fitness}
        else
          %{
            state.convergence_status
            | iterations_since: state.convergence_status.iterations_since + 1
          }
        end
      else
        state.convergence_status
      end
    end
  end

  defp calculate_fitness_trend(fitness_history) do
    if Enum.count(fitness_history) < 2 do
      :insufficient_data
    else
      do_calculate_fitness_trend(fitness_history)
    end
  end

  defp do_calculate_fitness_trend(fitness_history) do
    recent_fitness = Enum.take(fitness_history, 5) |> Enum.map(& &1.overall_fitness)
    first = List.last(recent_fitness)
    last = List.first(recent_fitness)

    cond do
      last > first * 1.05 -> :improving
      last < first * 0.95 -> :degrading
      true -> :stable
    end
  end

  defp cooldown_active?(state) do
    if state.last_evolution do
      elapsed_ms = DateTime.diff(DateTime.utc_now(), state.last_evolution, :millisecond)
      elapsed_ms < state.config.cooldown_ms
    else
      false
    end
  end

  defp evolution_summary(state) do
    %{
      iteration: state.iteration_count,
      fitness:
        if(state.fitness_history == [],
          do: 0.0,
          else: hd(state.fitness_history).overall_fitness
        ),
      convergence: state.convergence_status,
      metrics: state.metrics,
      timestamp: DateTime.utc_now()
    }
  end

  defp initialize_genetic_population(_config) do
    # Initialize genetic population for components
    # For now, return empty population - would be populated with actual genetic material
    %{}
  end
end
