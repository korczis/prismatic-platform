defmodule Prismatic.EvoStats.AIADEvolution do
  @moduledoc """
  AIAD-guided evolution with intelligent agent coordination for evolutionary optimization.

  Leverages AI-Assisted Development agents to provide intelligent guidance throughout
  the evolutionary process:

  - **Population Review Agent**: Analyzes population health and diversity
  - **Crossover Suggestion Agent**: Recommends optimal crossover strategies
  - **Stagnation Diagnosis Agent**: Identifies causes of evolutionary stagnation
  - **Parameter Recommendation Agent**: Suggests parameter adjustments
  - **Strategy Selection Agent**: Chooses between different evolutionary strategies

  ## Architecture

  Integrates with the Prismatic Agent ecosystem to provide:
  - Real-time evolutionary strategy adaptation
  - Intelligent parameter tuning
  - Dynamic operator selection
  - Performance bottleneck identification
  - Quality-driven evolution guidance

  ## Usage

      # Initialize AIAD-guided evolution
      guide = AIADEvolution.new(agents: [:population_reviewer, :parameter_tuner])

      # Run guided evolution cycle
      {:ok, result} = AIADEvolution.guided_evolution(guide, population, fitness_fn, opts)

      # Get recommendations for next generation
      recommendations = AIADEvolution.get_recommendations(guide, evolution_state)
  """

  require Logger

  alias Prismatic.EvoStats.Convergence

  @type agent_type ::
          :population_reviewer
          | :crossover_suggester
          | :stagnation_diagnostician
          | :parameter_recommender
          | :strategy_selector
          | :performance_analyzer

  @type agent_config :: %{
          type: agent_type(),
          weight: float(),
          activation_threshold: float(),
          max_invocations: non_neg_integer()
        }

  @type evolution_state :: %{
          generation: non_neg_integer(),
          population: any(),
          fitness_history: [float()],
          diversity_history: [float()],
          operator_performance: %{atom() => float()},
          convergence_state: Convergence.convergence_state(),
          recommendations_history: [agent_recommendation()]
        }

  @type agent_recommendation :: %{
          agent: agent_type(),
          generation: non_neg_integer(),
          recommendation_type: atom(),
          parameters: map(),
          confidence: float(),
          reasoning: String.t()
        }

  @type aiad_guide :: %{
          agents: [agent_config()],
          invocation_history: [agent_invocation()],
          performance_metrics: %{
            agent_type() => %{success_rate: float(), avg_improvement: float()}
          },
          config: aiad_config()
        }

  @type agent_invocation :: %{
          agent: agent_type(),
          generation: non_neg_integer(),
          input_state: map(),
          recommendation: agent_recommendation(),
          outcome: :success | :failure | :neutral,
          improvement_delta: float()
        }

  @type aiad_config :: %{
          max_agents_per_generation: non_neg_integer(),
          recommendation_threshold: float(),
          learning_rate: float(),
          exploration_rate: float()
        }

  @default_config %{
    max_agents_per_generation: 3,
    recommendation_threshold: 0.7,
    learning_rate: 0.1,
    exploration_rate: 0.1
  }

  # =============================================================================
  # Public API
  # =============================================================================

  @doc """
  Creates a new AIAD evolution guide.
  """
  @spec new(keyword()) :: aiad_guide()
  def new(opts \\ []) do
    agents = Keyword.get(opts, :agents, [:population_reviewer, :parameter_recommender])
    config = Map.merge(@default_config, Map.new(Keyword.get(opts, :config, %{})))

    agent_configs =
      Enum.map(agents, fn agent_type ->
        %{
          type: agent_type,
          weight: get_default_weight(agent_type),
          activation_threshold: get_default_threshold(agent_type),
          max_invocations: 5
        }
      end)

    %{
      agents: agent_configs,
      invocation_history: [],
      performance_metrics: initialize_performance_metrics(agents),
      config: config
    }
  end

  @doc """
  Runs a guided evolution cycle with AIAD agent coordination.
  """
  @spec guided_evolution(aiad_guide(), any(), function(), keyword()) ::
          {:ok, {evolution_state(), aiad_guide()}} | {:error, term()}
  def guided_evolution(guide, population, fitness_fn, opts \\ []) do
    generations = Keyword.get(opts, :generations, 20)
    initial_state = initialize_evolution_state(population)

    try do
      {final_state, updated_guide} =
        Enum.reduce(1..generations, {initial_state, guide}, fn gen, {state, guide_acc} ->
          # Update state with current generation
          state = %{state | generation: gen}

          # Get agent recommendations for this generation
          {recommendations, guide_with_invocations} =
            get_generation_recommendations(guide_acc, state)

          # Apply recommendations to evolution parameters
          adjusted_params = apply_recommendations(state, recommendations, opts)

          # Run evolution step with adjusted parameters
          new_population = evolve_generation(state.population, fitness_fn, adjusted_params)

          # Update evolution state
          updated_state = update_evolution_state(state, new_population, fitness_fn)

          # Update guide with outcomes
          guide_with_feedback =
            update_guide_with_outcomes(
              guide_with_invocations,
              state,
              updated_state,
              recommendations
            )

          {updated_state, guide_with_feedback}
        end)

      {:ok, {final_state, updated_guide}}
    rescue
      exception ->
        Logger.error("[AIADEvolution] Evolution failed: #{inspect(exception)}")
        {:error, exception}
    end
  end

  @doc """
  Gets recommendations from active agents for the current evolution state.
  """
  @spec get_recommendations(aiad_guide(), evolution_state()) ::
          {[agent_recommendation()], aiad_guide()}
  def get_recommendations(guide, state) do
    active_agents = select_active_agents(guide, state)

    {recommendations, invocations} =
      Enum.map(active_agents, fn agent_config ->
        invoke_agent(agent_config, state, guide)
      end)
      |> Enum.unzip()

    updated_guide = %{guide | invocation_history: invocations ++ guide.invocation_history}

    {Enum.filter(recommendations, & &1), updated_guide}
  end

  @doc """
  Updates agent performance metrics based on evolution outcomes.
  """
  @spec update_performance(aiad_guide(), [agent_recommendation()], float()) :: aiad_guide()
  def update_performance(guide, recommendations, improvement_delta) do
    updated_metrics =
      Enum.reduce(recommendations, guide.performance_metrics, fn rec, metrics ->
        agent_type = rec.agent
        current = Map.get(metrics, agent_type, %{success_rate: 0.5, avg_improvement: 0.0})

        success = improvement_delta > 0
        learning_rate = guide.config.learning_rate

        updated = %{
          success_rate:
            current.success_rate * (1 - learning_rate) + if(success, do: learning_rate, else: 0),
          avg_improvement:
            current.avg_improvement * (1 - learning_rate) + improvement_delta * learning_rate
        }

        Map.put(metrics, agent_type, updated)
      end)

    %{guide | performance_metrics: updated_metrics}
  end

  # =============================================================================
  # Agent Implementations
  # =============================================================================

  defp invoke_agent(%{type: :population_reviewer} = _config, state, _guide) do
    analysis = analyze_population_health(state)

    recommendation =
      if analysis.diversity < 0.2 do
        %{
          agent: :population_reviewer,
          generation: state.generation,
          recommendation_type: :increase_diversity,
          parameters: %{
            mutation_rate: min(0.5, analysis.current_mutation_rate * 1.5),
            diversity_injection: true,
            immigration_rate: 0.1
          },
          confidence: 0.8,
          reasoning:
            "Low population diversity (#{Float.round(analysis.diversity, 3)}) requires increased variation"
        }
      else
        nil
      end

    invocation = %{
      agent: :population_reviewer,
      generation: state.generation,
      input_state: analysis,
      recommendation: recommendation,
      outcome: if(recommendation, do: :success, else: :neutral),
      # Will be updated later
      improvement_delta: 0.0
    }

    {recommendation, invocation}
  end

  defp invoke_agent(%{type: :parameter_recommender} = _config, state, _guide) do
    convergence_analysis = analyze_convergence_state(state)

    recommendation =
      cond do
        convergence_analysis.stagnation_count > 10 ->
          %{
            agent: :parameter_recommender,
            generation: state.generation,
            recommendation_type: :break_stagnation,
            parameters: %{
              mutation_rate: 0.3,
              population_size: trunc(length(state.population.individuals || []) * 1.2),
              mc_iterations: 2000
            },
            confidence: 0.9,
            reasoning:
              "Breaking #{convergence_analysis.stagnation_count}-generation stagnation with increased exploration"
          }

        convergence_analysis.improvement_rate > 0.1 ->
          %{
            agent: :parameter_recommender,
            generation: state.generation,
            recommendation_type: :exploit_progress,
            parameters: %{
              mutation_rate: 0.05,
              crossover_rate: 0.9,
              elitism: max(5, trunc(length(state.population.individuals || []) * 0.1))
            },
            confidence: 0.7,
            reasoning:
              "High improvement rate (#{Float.round(convergence_analysis.improvement_rate, 3)}) - focusing on exploitation"
          }

        true ->
          nil
      end

    invocation = %{
      agent: :parameter_recommender,
      generation: state.generation,
      input_state: convergence_analysis,
      recommendation: recommendation,
      outcome: if(recommendation, do: :success, else: :neutral),
      improvement_delta: 0.0
    }

    {recommendation, invocation}
  end

  defp invoke_agent(%{type: :crossover_suggester} = _config, state, _guide) do
    population_analysis = analyze_population_structure(state)

    recommendation =
      cond do
        population_analysis.genetic_diversity > 0.8 ->
          %{
            agent: :crossover_suggester,
            generation: state.generation,
            recommendation_type: :uniform_crossover,
            parameters: %{
              crossover_method: :uniform,
              crossover_rate: 0.8,
              selection_pressure: 0.3
            },
            confidence: 0.8,
            reasoning: "High genetic diversity - uniform crossover maintains variation"
          }

        population_analysis.fitness_variance < 0.1 ->
          %{
            agent: :crossover_suggester,
            generation: state.generation,
            recommendation_type: :disruptive_crossover,
            parameters: %{
              crossover_method: :multi_point,
              crossover_points: 3,
              crossover_rate: 0.9
            },
            confidence: 0.75,
            reasoning: "Low fitness variance - disruptive crossover creates new combinations"
          }

        true ->
          nil
      end

    invocation = %{
      agent: :crossover_suggester,
      generation: state.generation,
      input_state: population_analysis,
      recommendation: recommendation,
      outcome: if(recommendation, do: :success, else: :neutral),
      improvement_delta: 0.0
    }

    {recommendation, invocation}
  end

  defp invoke_agent(%{type: :stagnation_diagnostician} = _config, state, _guide) do
    stagnation_analysis = diagnose_stagnation(state)

    recommendation =
      if stagnation_analysis.is_stagnant do
        case stagnation_analysis.primary_cause do
          :premature_convergence ->
            %{
              agent: :stagnation_diagnostician,
              generation: state.generation,
              recommendation_type: :restart_with_diversity,
              parameters: %{
                population_restart_fraction: 0.3,
                mutation_rate: 0.4,
                diversity_boost: true
              },
              confidence: 0.85,
              reasoning: "Premature convergence detected - injecting genetic diversity"
            }

          :local_optima ->
            %{
              agent: :stagnation_diagnostician,
              generation: state.generation,
              recommendation_type: :escape_local_optima,
              parameters: %{
                large_mutation_probability: 0.2,
                exploration_bonus: 0.1,
                fitness_sharing: true
              },
              confidence: 0.8,
              reasoning: "Local optima trap - using large mutations and fitness sharing"
            }

          :insufficient_selection_pressure ->
            %{
              agent: :stagnation_diagnostician,
              generation: state.generation,
              recommendation_type: :increase_selection,
              parameters: %{
                tournament_size: 5,
                elitism: 3,
                selection_intensity: 0.8
              },
              confidence: 0.75,
              reasoning: "Weak selection pressure - increasing competition"
            }

          _ ->
            nil
        end
      else
        nil
      end

    invocation = %{
      agent: :stagnation_diagnostician,
      generation: state.generation,
      input_state: stagnation_analysis,
      recommendation: recommendation,
      outcome: if(recommendation, do: :success, else: :neutral),
      improvement_delta: 0.0
    }

    {recommendation, invocation}
  end

  defp invoke_agent(%{type: :strategy_selector} = _config, state, guide) do
    strategy_analysis = analyze_strategy_effectiveness(state, guide)

    recommendation =
      if strategy_analysis.should_switch do
        %{
          agent: :strategy_selector,
          generation: state.generation,
          recommendation_type: :switch_strategy,
          parameters: %{
            evolutionary_strategy: strategy_analysis.recommended_strategy,
            adaptation_period: 5,
            rollback_threshold: 0.05
          },
          confidence: strategy_analysis.confidence,
          reasoning:
            "Current strategy effectiveness: #{Float.round(strategy_analysis.current_effectiveness, 3)} - switching to #{strategy_analysis.recommended_strategy}"
        }
      else
        nil
      end

    invocation = %{
      agent: :strategy_selector,
      generation: state.generation,
      input_state: strategy_analysis,
      recommendation: recommendation,
      outcome: if(recommendation, do: :success, else: :neutral),
      improvement_delta: 0.0
    }

    {recommendation, invocation}
  end

  defp invoke_agent(%{type: :performance_analyzer} = _config, state, _guide) do
    performance_analysis = analyze_performance_bottlenecks(state)

    recommendation =
      if performance_analysis.bottleneck_detected do
        case performance_analysis.primary_bottleneck do
          :fitness_evaluation ->
            %{
              agent: :performance_analyzer,
              generation: state.generation,
              recommendation_type: :optimize_fitness_eval,
              parameters: %{
                batch_size: 100,
                parallel_evaluation: true,
                caching_enabled: true
              },
              confidence: 0.9,
              reasoning: "Fitness evaluation bottleneck - enabling parallelization and caching"
            }

          :population_size ->
            %{
              agent: :performance_analyzer,
              generation: state.generation,
              recommendation_type: :adjust_population,
              parameters: %{
                target_population_size: performance_analysis.optimal_population_size,
                scaling_strategy: :gradual
              },
              confidence: 0.8,
              reasoning:
                "Population size #{performance_analysis.current_population_size} suboptimal - targeting #{performance_analysis.optimal_population_size}"
            }

          _ ->
            nil
        end
      else
        nil
      end

    invocation = %{
      agent: :performance_analyzer,
      generation: state.generation,
      input_state: performance_analysis,
      recommendation: recommendation,
      outcome: if(recommendation, do: :success, else: :neutral),
      improvement_delta: 0.0
    }

    {recommendation, invocation}
  end

  defp invoke_agent(config, state, _guide) do
    Logger.warning("[AIADEvolution] Unknown agent type: #{config.type}")

    {nil,
     %{
       agent: config.type,
       generation: state.generation,
       outcome: :failure,
       improvement_delta: 0.0
     }}
  end

  # =============================================================================
  # Analysis Functions
  # =============================================================================

  defp analyze_population_health(state) do
    population = state.population
    fitness_history = state.fitness_history

    diversity = calculate_population_diversity(population)
    fitness_trend = calculate_fitness_trend(fitness_history)

    %{
      diversity: diversity,
      fitness_trend: fitness_trend,
      population_size: length(population.individuals || []),
      avg_fitness: if(fitness_history == [], do: 0.0, else: List.first(fitness_history)),
      # Would be extracted from actual state
      current_mutation_rate: 0.1
    }
  end

  defp analyze_convergence_state(state) do
    convergence = state.convergence_state || Convergence.new()

    %{
      stagnation_count: convergence.stagnation_count || 0,
      improvement_rate: calculate_improvement_rate(state.fitness_history),
      generations_analyzed: length(state.fitness_history),
      last_improvement: convergence.last_improvement || 0
    }
  end

  defp analyze_population_structure(state) do
    population = state.population
    individuals = population.individuals || []

    genetic_diversity = calculate_genetic_diversity(individuals)
    fitness_variance = calculate_fitness_variance(individuals)

    %{
      genetic_diversity: genetic_diversity,
      fitness_variance: fitness_variance,
      population_size: length(individuals)
    }
  end

  defp diagnose_stagnation(state) do
    fitness_history = state.fitness_history
    _stagnation_threshold = 15

    recent_improvements = Enum.take(fitness_history, 10) |> calculate_improvements()
    is_stagnant = length(Enum.filter(recent_improvements, fn imp -> imp > 0.001 end)) < 2

    primary_cause =
      cond do
        calculate_population_diversity(state.population) < 0.1 ->
          :premature_convergence

        length(Enum.filter(recent_improvements, fn imp -> imp < 0 end)) > 5 ->
          :local_optima

        Enum.sum(recent_improvements) / length(recent_improvements) < 0.0001 ->
          :insufficient_selection_pressure

        true ->
          :unknown
      end

    %{
      is_stagnant: is_stagnant,
      primary_cause: primary_cause,
      stagnation_duration: count_stagnant_generations(fitness_history),
      recent_improvements: recent_improvements
    }
  end

  defp analyze_strategy_effectiveness(_state, guide) do
    # Analyze performance of recent strategies based on invocation history
    recent_invocations = Enum.take(guide.invocation_history, 20)

    current_effectiveness =
      case recent_invocations do
        [] ->
          0.5

        [_ | _] ->
          success_rate =
            Enum.count(recent_invocations, fn inv -> inv.outcome == :success end) /
              length(recent_invocations)

          avg_improvement =
            Enum.sum(Enum.map(recent_invocations, & &1.improvement_delta)) /
              length(recent_invocations)

          (success_rate + max(0, avg_improvement) * 10) / 2
      end

    should_switch = current_effectiveness < 0.3 and length(recent_invocations) > 5

    %{
      current_effectiveness: current_effectiveness,
      should_switch: should_switch,
      recommended_strategy:
        if(should_switch, do: :bayesian_optimization, else: :genetic_algorithm),
      confidence: if(should_switch, do: 0.8, else: 0.3)
    }
  end

  defp analyze_performance_bottlenecks(state) do
    # Mock performance analysis - would integrate with real telemetry
    # 50-150ms
    fitness_eval_time = :rand.uniform(100) + 50
    population_size = length(state.population.individuals || [])

    bottleneck_detected = fitness_eval_time > 100 or population_size > 200

    primary_bottleneck =
      cond do
        fitness_eval_time > 100 -> :fitness_evaluation
        population_size > 200 -> :population_size
        true -> :none
      end

    %{
      bottleneck_detected: bottleneck_detected,
      primary_bottleneck: primary_bottleneck,
      current_population_size: population_size,
      optimal_population_size: min(100, max(20, trunc(population_size * 0.8))),
      fitness_eval_time_ms: fitness_eval_time
    }
  end

  # =============================================================================
  # Helper Functions
  # =============================================================================

  defp get_default_weight(:population_reviewer), do: 0.8
  defp get_default_weight(:parameter_recommender), do: 0.9
  defp get_default_weight(:crossover_suggester), do: 0.6
  defp get_default_weight(:stagnation_diagnostician), do: 0.85
  defp get_default_weight(:strategy_selector), do: 0.7
  defp get_default_weight(:performance_analyzer), do: 0.75
  defp get_default_weight(_), do: 0.5

  defp get_default_threshold(:population_reviewer), do: 0.6
  defp get_default_threshold(:parameter_recommender), do: 0.7
  defp get_default_threshold(:stagnation_diagnostician), do: 0.8
  defp get_default_threshold(_), do: 0.65

  defp initialize_performance_metrics(agents) do
    Map.new(agents, fn agent ->
      {agent, %{success_rate: 0.5, avg_improvement: 0.0}}
    end)
  end

  defp initialize_evolution_state(population) do
    %{
      generation: 0,
      population: population,
      fitness_history: [],
      diversity_history: [],
      operator_performance: %{},
      convergence_state: Convergence.new(),
      recommendations_history: []
    }
  end

  defp select_active_agents(guide, _state) do
    # Select agents based on weights, thresholds, and current state
    max_agents = guide.config.max_agents_per_generation

    guide.agents
    |> Enum.filter(fn agent_config ->
      performance = Map.get(guide.performance_metrics, agent_config.type, %{success_rate: 0.5})

      performance.success_rate >= agent_config.activation_threshold or
        :rand.uniform() < guide.config.exploration_rate
    end)
    |> Enum.sort_by(fn agent_config ->
      performance = Map.get(guide.performance_metrics, agent_config.type, %{success_rate: 0.5})
      -(agent_config.weight * performance.success_rate)
    end)
    |> Enum.take(max_agents)
  end

  defp apply_recommendations(_state, recommendations, base_opts) do
    # Merge recommendations into evolution parameters
    Enum.reduce(recommendations, base_opts, fn rec, opts ->
      Keyword.merge(opts, Map.to_list(rec.parameters))
    end)
  end

  defp evolve_generation(population, _fitness_fn, params) do
    # Simplified evolution step - would integrate with actual genetics system
    mutation_rate = Keyword.get(params, :mutation_rate, 0.1)
    crossover_rate = Keyword.get(params, :crossover_rate, 0.7)

    # Mock evolution result
    individuals = population.individuals || []

    new_individuals =
      Enum.map(individuals, fn individual ->
        fitness_delta = (mutation_rate - 0.1) * 0.1 + (crossover_rate - 0.5) * 0.05
        %{individual | fitness: individual.fitness + fitness_delta + :rand.normal() * 0.01}
      end)

    %{population | individuals: new_individuals}
  end

  defp update_evolution_state(state, new_population, _fitness_fn) do
    # Extract fitness values
    fitnesses = Enum.map(new_population.individuals || [], & &1.fitness)
    best_fitness = if fitnesses == [], do: 0.0, else: Enum.max(fitnesses)
    diversity = calculate_population_diversity(new_population)

    %{
      state
      | population: new_population,
        fitness_history: [best_fitness | state.fitness_history],
        diversity_history: [diversity | state.diversity_history],
        convergence_state:
          Convergence.add_generation(state.convergence_state, %{
            generation: state.generation,
            best_fitness: best_fitness,
            avg_fitness:
              if(fitnesses == [], do: 0.0, else: Enum.sum(fitnesses) / length(fitnesses)),
            diversity: diversity,
            evaluation_count: length(fitnesses),
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
          })
    }
  end

  defp update_guide_with_outcomes(guide, old_state, new_state, recommendations) do
    # Calculate improvement delta
    old_fitness = List.first(old_state.fitness_history, 0.0)
    new_fitness = List.first(new_state.fitness_history, 0.0)
    improvement_delta = new_fitness - old_fitness

    # Update invocations with outcomes
    updated_invocations =
      Enum.map(guide.invocation_history, fn invocation ->
        if invocation.generation == new_state.generation do
          %{
            invocation
            | outcome: if(improvement_delta > 0, do: :success, else: :neutral),
              improvement_delta: improvement_delta
          }
        else
          invocation
        end
      end)

    # Update performance metrics
    updated_metrics =
      Enum.reduce(recommendations, guide.performance_metrics, fn rec, metrics ->
        agent_type = rec.agent
        current = Map.get(metrics, agent_type, %{success_rate: 0.5, avg_improvement: 0.0})
        learning_rate = guide.config.learning_rate

        success = improvement_delta > 0.001

        updated = %{
          success_rate:
            current.success_rate * (1 - learning_rate) + if(success, do: learning_rate, else: 0),
          avg_improvement:
            current.avg_improvement * (1 - learning_rate) + improvement_delta * learning_rate
        }

        Map.put(metrics, agent_type, updated)
      end)

    %{guide | invocation_history: updated_invocations, performance_metrics: updated_metrics}
  end

  # Calculation helpers
  defp calculate_population_diversity(population) do
    individuals = population.individuals || []
    # Mock
    if length(individuals) < 2, do: 1.0, else: 0.5 + :rand.uniform() * 0.5
  end

  defp calculate_fitness_trend(fitness_history) do
    if length(fitness_history) < 5 do
      0.0
    else
      recent = Enum.take(fitness_history, 5) |> Enum.reverse()
      deltas = Enum.zip(tl(recent), recent) |> Enum.map(fn {a, b} -> a - b end)
      if deltas == [], do: 0.0, else: Enum.sum(deltas) / length(deltas)
    end
  end

  defp calculate_improvement_rate(fitness_history) do
    if length(fitness_history) < 10 do
      0.0
    else
      recent = Enum.take(fitness_history, 10)
      older = Enum.take(fitness_history, -10) |> Enum.drop(10)

      case older do
        [] ->
          0.0

        [_ | _] ->
          recent_avg = Enum.sum(recent) / length(recent)
          older_avg = Enum.sum(older) / length(older)
          recent_avg - older_avg
      end
    end
  end

  defp calculate_genetic_diversity(individuals) do
    # Mock
    if length(individuals) < 2, do: 1.0, else: :rand.uniform()
  end

  defp calculate_fitness_variance(individuals) do
    fitnesses = Enum.map(individuals, & &1.fitness)

    if length(fitnesses) < 2 do
      0.0
    else
      mean = Enum.sum(fitnesses) / length(fitnesses)

      variance =
        Enum.sum(Enum.map(fitnesses, fn f -> (f - mean) * (f - mean) end)) / length(fitnesses)

      variance
    end
  end

  defp calculate_improvements(fitness_list) do
    if length(fitness_list) < 2 do
      [0.0]
    else
      Enum.zip(tl(fitness_list), fitness_list)
      |> Enum.map(fn {current, previous} -> current - previous end)
    end
  end

  defp count_stagnant_generations(fitness_history) do
    improvements = calculate_improvements(fitness_history)
    Enum.take_while(improvements, fn imp -> imp <= 0.001 end) |> length()
  end

  defp get_generation_recommendations(guide, state) do
    # This would integrate with the actual agent invocation system
    {recommendations, guide} = get_recommendations(guide, state)
    {recommendations, guide}
  end
end
