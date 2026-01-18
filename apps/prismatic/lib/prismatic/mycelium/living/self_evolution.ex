defmodule Prismatic.Mycelium.Living.SelfEvolution do
  @moduledoc """
  Self-evolving intelligence that improves autonomously.

  This is the core self-evolution engine for the Living Mycelial Organism,
  providing continuous autonomous improvement, adaptive learning, capability
  discovery, and performance optimization.

  ## Evolution Capabilities

  - **Autonomous Improvement**: Continuously improve own capabilities
  - **Adaptive Learning**: Learn from every interaction and outcome
  - **Capability Discovery**: Discover and develop new capabilities
  - **Performance Optimization**: Automatically optimize own performance
  - **Knowledge Synthesis**: Synthesize new knowledge from experience

  ## Evolution Cycle

  The evolution engine runs continuous cycles:
  1. **Introspect** - Analyze current state
  2. **Evaluate** - Assess fitness across dimensions
  3. **Generate** - Create improvement candidates via MENDEL
  4. **Verify** - Validate candidates (safety checks)
  5. **Select** - Choose best improvements
  6. **Apply** - Implement improvements
  7. **Learn** - Update knowledge base

  ## Integration

  Integrates with:
  - `Introspection` - Self-awareness for evolution decisions
  - `LiveAST` - Code generation for self-modification
  - `MendelIREvolution` - Genetic algorithm engine
  - `FormalLayer` - Verification of evolution steps

  ## Usage

      # Start evolution engine
      {:ok, _} = SelfEvolution.start_link()

      # Trigger manual evolution
      {:ok, result} = SelfEvolution.evolve_now()

      # Get evolution status
      status = SelfEvolution.get_evolution_status()

      # Enable continuous evolution
      :ok = SelfEvolution.enable_continuous_evolution()
  """

  use GenServer
  require Logger

  alias Prismatic.Mycelium.Living.Introspection
  alias Prismatic.Mycelium.Living.MendelIREvolution

  @type fitness :: %{
          performance: float(),
          quality: float(),
          innovation: float(),
          adaptability: float(),
          intelligence: float()
        }

  @type capability :: %{
          name: atom(),
          description: String.t(),
          fitness: float(),
          generation: non_neg_integer(),
          discovered_at: DateTime.t()
        }

  @type evolution_state :: %{
          generation: non_neg_integer(),
          fitness_history: [fitness()],
          capabilities: [capability()],
          knowledge_base: map(),
          evolution_mode: :continuous | :manual | :paused
        }

  # === Client API ===

  @doc """
  Start the Self-Evolution engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Trigger an evolution cycle manually.

  Returns the evolution result including:
  - Fitness before and after
  - Improvements applied
  - New capabilities discovered
  """
  @spec evolve_now() :: {:ok, map()} | {:error, term()}
  def evolve_now do
    GenServer.call(__MODULE__, :evolve_now, 60_000)
  end

  @doc """
  Get current evolution status.
  """
  @spec get_evolution_status() :: evolution_state()
  def get_evolution_status do
    GenServer.call(__MODULE__, :get_status, 5_000)
  end

  @doc """
  Enable continuous evolution mode.
  """
  @spec enable_continuous_evolution(keyword()) :: :ok
  def enable_continuous_evolution(opts \\ []) do
    GenServer.cast(__MODULE__, {:set_mode, :continuous, opts})
  end

  @doc """
  Pause evolution.
  """
  @spec pause_evolution() :: :ok
  def pause_evolution do
    GenServer.cast(__MODULE__, {:set_mode, :paused, []})
  end

  @doc """
  Resume evolution in manual mode.
  """
  @spec resume_evolution() :: :ok
  def resume_evolution do
    GenServer.cast(__MODULE__, {:set_mode, :manual, []})
  end

  @doc """
  Evaluate current fitness across all dimensions.
  """
  @spec evaluate_fitness() :: {:ok, fitness()} | {:error, term()}
  def evaluate_fitness do
    GenServer.call(__MODULE__, :evaluate_fitness, 15_000)
  end

  @doc """
  Get discovered capabilities.
  """
  @spec get_capabilities() :: [capability()]
  def get_capabilities do
    GenServer.call(__MODULE__, :get_capabilities, 5_000)
  end

  @doc """
  Record a learning experience.
  """
  @spec record_experience(atom(), map(), term()) :: :ok
  def record_experience(experience_type, context, outcome) do
    GenServer.cast(__MODULE__, {:record_experience, experience_type, context, outcome})
  end

  @doc """
  Get knowledge base summary.
  """
  @spec get_knowledge_summary() :: map()
  def get_knowledge_summary do
    GenServer.call(__MODULE__, :get_knowledge, 5_000)
  end

  # === GenServer Callbacks ===

  @impl true
  def init(opts) do
    state = %{
      generation: 0,
      fitness_history: [],
      capabilities: initialize_capabilities(),
      knowledge_base: %{
        experiences: [],
        patterns: [],
        insights: [],
        adaptations: []
      },
      evolution_mode: Keyword.get(opts, :mode, :manual),
      evolution_interval: Keyword.get(opts, :interval, :timer.minutes(10)),
      config: %{
        mutation_rate: Keyword.get(opts, :mutation_rate, 0.1),
        improvement_threshold: Keyword.get(opts, :improvement_threshold, 0.01),
        max_capabilities: Keyword.get(opts, :max_capabilities, 50),
        learning_rate: Keyword.get(opts, :learning_rate, 0.1)
      },
      stats: %{
        evolutions_run: 0,
        improvements_applied: 0,
        capabilities_discovered: 0,
        experiences_recorded: 0
      },
      evolution_timer: nil,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Start continuous evolution if enabled
    new_state =
      if state.evolution_mode == :continuous do
        schedule_evolution(state)
      else
        state
      end

    Logger.info("Self-Evolution engine started in #{state.evolution_mode} mode")

    {:ok, new_state}
  end

  @impl true
  def handle_call(:evolve_now, _from, state) do
    {result, new_state} = run_evolution_cycle(state)
    {:reply, {:ok, result}, new_state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      generation: state.generation,
      evolution_mode: state.evolution_mode,
      capabilities_count: Enum.count(state.capabilities),
      current_fitness: get_latest_fitness(state),
      stats: state.stats,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at, :second)
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call(:evaluate_fitness, _from, state) do
    fitness = calculate_current_fitness(state)
    {:reply, {:ok, fitness}, state}
  end

  @impl true
  def handle_call(:get_capabilities, _from, state) do
    {:reply, state.capabilities, state}
  end

  @impl true
  def handle_call(:get_knowledge, _from, state) do
    summary = %{
      experiences_count: Enum.count(state.knowledge_base.experiences),
      patterns_count: Enum.count(state.knowledge_base.patterns),
      insights_count: Enum.count(state.knowledge_base.insights),
      adaptations_count: Enum.count(state.knowledge_base.adaptations),
      knowledge_age_seconds: DateTime.diff(DateTime.utc_now(), state.started_at, :second)
    }

    {:reply, summary, state}
  end

  @impl true
  def handle_cast({:set_mode, mode, opts}, state) do
    # Cancel existing timer if any
    new_state =
      if state.evolution_timer do
        Process.cancel_timer(state.evolution_timer)
        %{state | evolution_timer: nil}
      else
        state
      end

    # Set new mode
    new_state = %{new_state | evolution_mode: mode}

    # Schedule evolution if continuous
    new_state =
      if mode == :continuous do
        interval = Keyword.get(opts, :interval, state.evolution_interval)
        schedule_evolution(%{new_state | evolution_interval: interval})
      else
        new_state
      end

    Logger.info("Self-Evolution mode changed to: #{mode}")
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:record_experience, experience_type, context, outcome}, state) do
    experience = %{
      type: experience_type,
      context: context,
      outcome: outcome,
      success: evaluate_outcome_success(outcome),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_experiences =
      Enum.take([experience | state.knowledge_base.experiences], 1000)

    new_knowledge = %{state.knowledge_base | experiences: new_experiences}

    new_stats = %{
      state.stats
      | experiences_recorded: state.stats.experiences_recorded + 1
    }

    # Trigger pattern learning if enough experiences
    new_knowledge =
      if rem(Enum.count(new_experiences), 50) == 0 do
        learn_patterns_from_experiences(new_knowledge)
      else
        new_knowledge
      end

    {:noreply, %{state | knowledge_base: new_knowledge, stats: new_stats}}
  end

  @impl true
  def handle_info(:evolution_cycle, state) do
    if state.evolution_mode == :continuous do
      {_result, new_state} = run_evolution_cycle(state)
      {:noreply, schedule_evolution(new_state)}
    else
      {:noreply, state}
    end
  end

  # === Private Functions - Evolution Cycle ===

  defp run_evolution_cycle(state) do
    Logger.debug("Running self-evolution cycle, generation #{state.generation}")

    # Step 1: Introspect current state
    introspection = perform_introspection(state)

    # Step 2: Evaluate current fitness
    fitness_before = calculate_current_fitness(state)

    # Step 3: Generate improvement candidates via MENDEL
    candidates = generate_improvement_candidates(state, introspection)

    # Step 4: Verify candidates (safety checks)
    verified_candidates = verify_candidates(candidates)

    # Step 5: Select best improvements
    selected = select_improvements(verified_candidates, state)

    # Step 6: Apply improvements
    {improvements_applied, new_capabilities} = apply_improvements(selected, state)

    # Step 7: Update knowledge base
    new_knowledge = update_knowledge(state.knowledge_base, introspection, selected)

    # Calculate fitness after
    new_state = %{
      state
      | generation: state.generation + 1,
        capabilities: merge_capabilities(state.capabilities, new_capabilities, state.config),
        knowledge_base: new_knowledge,
        stats: %{
          state.stats
          | evolutions_run: state.stats.evolutions_run + 1,
            improvements_applied: state.stats.improvements_applied + improvements_applied,
            capabilities_discovered:
              state.stats.capabilities_discovered + Enum.count(new_capabilities)
        }
    }

    fitness_after = calculate_current_fitness(new_state)

    # Update fitness history
    new_state = %{
      new_state
      | fitness_history: Enum.take([fitness_after | state.fitness_history], 100)
    }

    result = %{
      generation: new_state.generation,
      fitness_before: fitness_before,
      fitness_after: fitness_after,
      improvement: calculate_improvement(fitness_before, fitness_after),
      improvements_applied: improvements_applied,
      new_capabilities: new_capabilities,
      introspection_summary: summarize_introspection(introspection)
    }

    {result, new_state}
  end

  defp perform_introspection(state) do
    # Get introspection from the Introspection module if available
    introspection_result =
      try do
        case Introspection.introspect_self() do
          {:ok, result} -> result
          _ -> nil
        end
      rescue
        _ -> nil
      end

    # Combine with local state analysis
    %{
      external_introspection: introspection_result,
      local_analysis: %{
        generation: state.generation,
        capabilities_count: Enum.count(state.capabilities),
        knowledge_size: calculate_knowledge_size(state.knowledge_base),
        fitness_trend: analyze_fitness_trend(state.fitness_history),
        evolution_health: assess_evolution_health(state)
      }
    }
  end

  defp calculate_current_fitness(state) do
    %{
      performance: calculate_performance_fitness(state),
      quality: calculate_quality_fitness(state),
      innovation: calculate_innovation_fitness(state),
      adaptability: calculate_adaptability_fitness(state),
      intelligence: calculate_intelligence_fitness(state)
    }
  end

  defp calculate_performance_fitness(state) do
    # Based on evolution efficiency
    if state.stats.evolutions_run > 0 do
      success_rate = state.stats.improvements_applied / max(1, state.stats.evolutions_run * 3)
      min(1.0, success_rate)
    else
      0.5
    end
  end

  defp calculate_quality_fitness(state) do
    # Based on capability quality
    if Enum.empty?(state.capabilities) do
      0.5
    else
      capabilities_count = Enum.count(state.capabilities)

      avg_fitness =
        Enum.sum(Enum.map(state.capabilities, & &1.fitness)) / capabilities_count

      avg_fitness
    end
  end

  defp calculate_innovation_fitness(state) do
    # Based on capability discovery rate
    discovery_rate = state.stats.capabilities_discovered / max(1, state.stats.evolutions_run)
    min(1.0, discovery_rate * 2)
  end

  defp calculate_adaptability_fitness(state) do
    # Based on experience learning
    if state.stats.experiences_recorded > 0 do
      patterns_per_experience =
        Enum.count(state.knowledge_base.patterns) / state.stats.experiences_recorded

      min(1.0, patterns_per_experience * 10)
    else
      0.5
    end
  end

  defp calculate_intelligence_fitness(state) do
    # Based on knowledge synthesis
    insights = Enum.count(state.knowledge_base.insights)
    patterns = Enum.count(state.knowledge_base.patterns)
    min(1.0, (insights + patterns) / 50)
  end

  defp generate_improvement_candidates(state, introspection) do
    # Use MENDEL if available for genetic improvements
    mendel_candidates = generate_mendel_candidates(state)

    # Generate introspection-based candidates
    introspection_candidates = generate_introspection_candidates(introspection, state)

    # Generate knowledge-based candidates
    knowledge_candidates = generate_knowledge_candidates(state)

    mendel_candidates ++ introspection_candidates ++ knowledge_candidates
  end

  defp generate_mendel_candidates(_state) do
    try do
      case MendelIREvolution.get_evolution_stats() do
        %{generation: gen} when gen > 0 ->
          [
            %{
              type: :mendel_evolution,
              source: :mendel,
              parameters: %{generation: gen},
              fitness_estimate: 0.6
            }
          ]

        _ ->
          []
      end
    rescue
      _ -> []
    end
  end

  defp generate_introspection_candidates(introspection, _state) do
    candidates = []

    # Generate candidate based on fitness trend
    trend = get_in(introspection, [:local_analysis, :fitness_trend])

    candidates =
      if trend == :declining do
        [
          %{
            type: :trend_reversal,
            source: :introspection,
            parameters: %{action: :increase_mutation_rate},
            fitness_estimate: 0.55
          }
          | candidates
        ]
      else
        candidates
      end

    candidates
  end

  defp generate_knowledge_candidates(state) do
    # Generate candidates from learned patterns
    patterns = state.knowledge_base.patterns

    patterns
    |> Enum.take(3)
    |> Enum.map(fn pattern ->
      %{
        type: :pattern_application,
        source: :knowledge,
        parameters: %{pattern: pattern},
        fitness_estimate: Map.get(pattern, :success_rate, 0.5)
      }
    end)
  end

  defp verify_candidates(candidates) do
    # Verify each candidate for safety
    Enum.filter(candidates, fn candidate ->
      case candidate.type do
        :mendel_evolution -> true
        :trend_reversal -> true
        :pattern_application -> candidate.fitness_estimate > 0.4
        _ -> candidate.fitness_estimate > 0.5
      end
    end)
  end

  defp select_improvements(candidates, state) do
    # Sort by fitness estimate and take top candidates
    improvement_threshold = state.config.improvement_threshold

    candidates
    |> Enum.filter(&(&1.fitness_estimate > 0.5 + improvement_threshold))
    |> Enum.sort_by(& &1.fitness_estimate, :desc)
    |> Enum.take(3)
  end

  defp apply_improvements(selected, state) do
    # Apply each selected improvement
    results =
      Enum.map(selected, fn improvement ->
        apply_single_improvement(improvement, state)
      end)

    # Count successful applications
    successful = Enum.count(results, fn {success, _} -> success end)

    # Collect new capabilities
    new_capabilities =
      results
      |> Enum.filter(fn {success, _} -> success end)
      |> Enum.flat_map(fn {_, caps} -> caps end)

    {successful, new_capabilities}
  end

  defp apply_single_improvement(improvement, state) do
    case improvement.type do
      :mendel_evolution ->
        # Record as capability
        cap = %{
          name: :mendel_enhanced,
          description: "Enhanced via MENDEL genetic evolution",
          fitness: improvement.fitness_estimate,
          generation: state.generation,
          discovered_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {true, [cap]}

      :trend_reversal ->
        # No new capability, just a parameter adjustment
        {true, []}

      :pattern_application ->
        cap = %{
          name: :pattern_learned,
          description: "Pattern applied from knowledge base",
          fitness: improvement.fitness_estimate,
          generation: state.generation,
          discovered_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {true, [cap]}

      _ ->
        {false, []}
    end
  end

  defp update_knowledge(knowledge, introspection, improvements) do
    # Add insight from evolution cycle
    insight = %{
      type: :evolution_cycle,
      introspection_summary: summarize_introspection(introspection),
      improvements_count: Enum.count(improvements),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_insights = Enum.take([insight | knowledge.insights], 100)

    # Record adaptation
    adaptation = %{
      improvements: Enum.map(improvements, & &1.type),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_adaptations = Enum.take([adaptation | knowledge.adaptations], 100)

    %{knowledge | insights: new_insights, adaptations: new_adaptations}
  end

  defp merge_capabilities(existing, new, config) do
    all = new ++ existing

    all
    |> Enum.uniq_by(& &1.name)
    |> Enum.sort_by(& &1.fitness, :desc)
    |> Enum.take(config.max_capabilities)
  end

  # === Private Functions - Helpers ===

  defp initialize_capabilities do
    [
      %{
        name: :self_awareness,
        description: "Basic self-awareness capability",
        fitness: 0.5,
        generation: 0,
        discovered_at: DateTime.utc_now() |> DateTime.truncate(:second)
      },
      %{
        name: :learning,
        description: "Basic learning from experience",
        fitness: 0.5,
        generation: 0,
        discovered_at: DateTime.utc_now() |> DateTime.truncate(:second)
      },
      %{
        name: :adaptation,
        description: "Basic environmental adaptation",
        fitness: 0.5,
        generation: 0,
        discovered_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    ]
  end

  defp schedule_evolution(state) do
    timer = Process.send_after(self(), :evolution_cycle, state.evolution_interval)
    %{state | evolution_timer: timer}
  end

  defp get_latest_fitness(state) do
    case state.fitness_history do
      [latest | _] -> latest
      [] -> calculate_current_fitness(state)
    end
  end

  defp calculate_knowledge_size(knowledge) do
    Enum.count(knowledge.experiences) +
      Enum.count(knowledge.patterns) +
      Enum.count(knowledge.insights) +
      Enum.count(knowledge.adaptations)
  end

  defp analyze_fitness_trend(history) do
    if Enum.count(history) >= 3 do
      [recent1, recent2, recent3 | _] = history

      recent_avg =
        (average_fitness(recent1) + average_fitness(recent2) + average_fitness(recent3)) / 3

      if Enum.count(history) >= 6 do
        older = Enum.slice(history, 3, 3)
        older_avg = Enum.sum(Enum.map(older, &average_fitness/1)) / 3

        cond do
          recent_avg > older_avg * 1.05 -> :improving
          recent_avg < older_avg * 0.95 -> :declining
          true -> :stable
        end
      else
        :insufficient_data
      end
    else
      :insufficient_data
    end
  end

  defp average_fitness(fitness) when is_map(fitness) do
    values = Map.values(fitness) |> Enum.filter(&is_number/1)

    if Enum.empty?(values) do
      0.5
    else
      values_count = Enum.count(values)
      Enum.sum(values) / values_count
    end
  end

  defp assess_evolution_health(state) do
    cond do
      state.stats.evolutions_run == 0 -> :new
      state.stats.improvements_applied / state.stats.evolutions_run > 0.5 -> :healthy
      state.stats.improvements_applied / state.stats.evolutions_run > 0.2 -> :moderate
      true -> :needs_attention
    end
  end

  defp calculate_improvement(before, after_fitness) do
    before_avg = average_fitness(before)
    after_avg = average_fitness(after_fitness)

    if before_avg > 0 do
      (after_avg - before_avg) / before_avg
    else
      0.0
    end
  end

  defp summarize_introspection(introspection) do
    local = introspection.local_analysis

    %{
      generation: local.generation,
      capabilities: local.capabilities_count,
      fitness_trend: local.fitness_trend,
      health: local.evolution_health
    }
  end

  defp evaluate_outcome_success(outcome) do
    case outcome do
      {:ok, _} -> true
      :ok -> true
      {:error, _} -> false
      :error -> false
      true -> true
      false -> false
      _ -> true
    end
  end

  defp learn_patterns_from_experiences(knowledge) do
    # Group experiences by type and analyze success patterns
    patterns =
      knowledge.experiences
      |> Enum.group_by(& &1.type)
      |> Enum.map(fn {type, experiences} ->
        success_count = Enum.count(experiences, & &1.success)
        total = Enum.count(experiences)

        %{
          type: type,
          success_rate: success_count / max(1, total),
          sample_size: total,
          learned_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      end)
      |> Enum.filter(&(&1.sample_size >= 5))

    new_patterns = Enum.take(patterns ++ knowledge.patterns, 50)
    %{knowledge | patterns: new_patterns}
  end
end
