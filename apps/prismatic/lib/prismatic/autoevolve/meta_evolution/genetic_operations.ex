defmodule Prismatic.AutoEvolve.MetaEvolution.GeneticOperations do
  @moduledoc """
  Genetic Operations for 3NL Component Breeding and Evolution

  Implements genetic algorithms for evolving components (agents, commands, workflows, patterns)
  within the 3NL meta-evolution framework. Provides crossover, mutation, selection, and
  fitness evaluation operations for continuous improvement of system components.

  ## Core Operations

  - **Selection**: Choose high-fitness components for breeding
  - **Crossover**: Combine traits from multiple parent components
  - **Mutation**: Apply random modifications to improve diversity
  - **Fitness Evaluation**: Assess component effectiveness and performance
  - **Population Management**: Maintain genetic diversity and prevent stagnation

  ## Component Types

  ### Agents
  - Combine successful behavior patterns
  - Optimize decision-making algorithms
  - Evolve coordination strategies

  ### Commands
  - Merge parameter optimization strategies
  - Evolve argument parsing efficiency
  - Optimize execution performance

  ### Workflows
  - Combine successful orchestration patterns
  - Optimize step sequencing
  - Evolve error handling strategies

  ### Patterns
  - Cross-pollinate architectural solutions
  - Evolve reusable design templates
  - Optimize code generation patterns

  ## Genetic Encoding

  Components are encoded as genetic representations containing:

  ```elixir
  %GeneticComponent{
    id: "component_uuid",
    type: :agent | :command | :workflow | :pattern,
    genome: %{
      traits: %{behavior: [], parameters: [], patterns: []},
      fitness_score: 0.0..1.0,
      generation: integer(),
      lineage: [parent_ids],
      mutations: [mutation_history],
      crossover_points: [successful_combinations]
    },
    phenotype: %{
      performance_metrics: %{},
      success_rate: 0.0..1.0,
      efficiency_rating: 0.0..1.0,
      adaptability_score: 0.0..1.0
    }
  }
  ```

  ## Usage Examples

      # Initialize genetic population
      {:ok, population} = GeneticOperations.initialize_population(component_type: :agent, size: 50)

      # Run evolution cycle
      {:ok, evolved_population} = GeneticOperations.evolve_population(population,
        generations: 10,
        mutation_rate: 0.1,
        crossover_rate: 0.7,
        selection_pressure: 0.8
      )

      # Breed specific components
      {:ok, offspring} = GeneticOperations.breed_components(parent1, parent2,
        crossover_points: [:behavior_patterns, :parameter_optimization],
        mutation_strategy: :adaptive
      )

      # Evaluate fitness
      {:ok, fitness} = GeneticOperations.evaluate_fitness(component,
        criteria: [:performance, :reliability, :adaptability],
        weights: [0.4, 0.3, 0.3]
      )
  """

  use GenServer
  require Logger

  alias Prismatic.AutoEvolve.MetaEvolution.Metrics

  @type component_type :: :agent | :command | :workflow | :pattern
  # 0.0 to 1.0
  @type fitness_score :: float()
  @type generation :: non_neg_integer()

  @type genetic_trait :: %{
          name: atom(),
          value: any(),
          weight: float(),
          mutable: boolean(),
          heritable: boolean()
        }

  @type genetic_component :: %{
          id: String.t(),
          type: component_type(),
          genome: %{
            traits: map(),
            fitness_score: fitness_score(),
            generation: generation(),
            lineage: list(String.t()),
            mutations: list(map()),
            crossover_history: list(map())
          },
          phenotype: %{
            performance_metrics: map(),
            success_rate: float(),
            efficiency_rating: float(),
            adaptability_score: float()
          },
          metadata: map()
        }

  @type population :: list(genetic_component())

  @type genetic_config :: %{
          mutation_rate: float(),
          crossover_rate: float(),
          selection_pressure: float(),
          elitism_rate: float(),
          diversity_threshold: float(),
          max_generations: pos_integer(),
          population_size: pos_integer(),
          fitness_threshold: float()
        }

  @default_config %{
    mutation_rate: 0.05,
    crossover_rate: 0.7,
    selection_pressure: 0.8,
    elitism_rate: 0.2,
    diversity_threshold: 0.3,
    max_generations: 50,
    population_size: 50,
    fitness_threshold: 0.95
  }

  defstruct [
    :config,
    :populations,
    :generation_history,
    :fitness_history,
    :best_individuals,
    :mutation_strategies,
    :crossover_strategies,
    :started_at
  ]

  # Client API

  @spec start_link(map()) :: GenServer.on_start()
  def start_link(config \\ %{}) do
    GenServer.start_link(__MODULE__, config, name: __MODULE__)
  end

  @spec initialize_population(keyword()) :: {:ok, population()} | {:error, term()}
  def initialize_population(opts) do
    component_type = Keyword.fetch!(opts, :component_type)
    size = Keyword.get(opts, :size, 50)

    GenServer.call(__MODULE__, {:initialize_population, component_type, size}, 5_000)
  end

  @spec evolve_population(GenServer.server(), population(), keyword()) ::
          {:ok, population()} | {:error, term()}
  def evolve_population(server \\ __MODULE__, population, opts \\ []) do
    generations = Keyword.get(opts, :generations, 10)
    config_overrides = Keyword.take(opts, [:mutation_rate, :crossover_rate, :selection_pressure])

    GenServer.call(
      server,
      {:evolve_population, population, generations, config_overrides},
      600_000
    )
  end

  @spec breed_components(genetic_component(), genetic_component(), keyword()) ::
          {:ok, genetic_component()} | {:error, term()}
  def breed_components(parent1, parent2, opts \\ []) do
    crossover_points = Keyword.get(opts, :crossover_points, [:traits, :patterns])
    mutation_strategy = Keyword.get(opts, :mutation_strategy, :standard)

    GenServer.call(
      __MODULE__,
      {:breed_components, parent1, parent2, crossover_points, mutation_strategy},
      5_000
    )
  end

  @spec evaluate_fitness(genetic_component(), keyword()) ::
          {:ok, fitness_score()} | {:error, term()}
  def evaluate_fitness(component, opts \\ []) do
    criteria = Keyword.get(opts, :criteria, [:performance, :reliability, :adaptability])
    weights = Keyword.get(opts, :weights, [0.4, 0.3, 0.3])

    GenServer.call(__MODULE__, {:evaluate_fitness, component, criteria, weights}, 5_000)
  end

  @spec select_parents(population(), keyword()) ::
          {:ok, list(genetic_component())} | {:error, term()}
  def select_parents(population, opts \\ []) do
    selection_method = Keyword.get(opts, :method, :tournament)
    selection_pressure = Keyword.get(opts, :pressure, 0.8)
    count = Keyword.get(opts, :count, 2)

    GenServer.call(
      __MODULE__,
      {:select_parents, population, selection_method, selection_pressure, count},
      5_000
    )
  end

  @spec mutate_component(genetic_component(), keyword()) ::
          {:ok, genetic_component()} | {:error, term()}
  def mutate_component(component, opts \\ []) do
    mutation_rate = Keyword.get(opts, :rate, 0.05)
    strategy = Keyword.get(opts, :strategy, :standard)

    GenServer.call(__MODULE__, {:mutate_component, component, mutation_rate, strategy}, 5_000)
  end

  @spec get_population_stats(population()) :: map()
  def get_population_stats(population) do
    GenServer.call(__MODULE__, {:get_population_stats, population}, 5_000)
  end

  @spec get_evolution_history(GenServer.server()) :: map()
  def get_evolution_history(server \\ __MODULE__) do
    GenServer.call(server, :get_evolution_history, 5_000)
  end

  # GenServer Callbacks

  @impl true
  def init(config) do
    merged_config = Map.merge(@default_config, config)

    initial_state = %__MODULE__{
      config: merged_config,
      populations: %{},
      generation_history: [],
      fitness_history: %{},
      best_individuals: %{},
      mutation_strategies: initialize_mutation_strategies(),
      crossover_strategies: initialize_crossover_strategies(),
      started_at: DateTime.utc_now()
    }

    Logger.info("Genetic Operations system initialized successfully")
    {:ok, initial_state}
  end

  @impl true
  def handle_call({:initialize_population, component_type, size}, _from, state) do
    case create_initial_population(component_type, size, state.config) do
      {:ok, population} ->
        updated_populations = Map.put(state.populations, component_type, population)
        updated_state = %{state | populations: updated_populations}

        # Record metrics
        Metrics.record(:population_initialized, size, %{component_type: component_type})

        {:reply, {:ok, population}, updated_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:evolve_population, population, generations, config_overrides}, _from, state) do
    evolution_config = Map.merge(state.config, Map.new(config_overrides))

    try do
      {:ok, evolved_population, evolution_stats} =
        run_evolution_cycle(population, generations, evolution_config, state)

      # Update history
      updated_history = [evolution_stats | state.generation_history]
      updated_state = %{state | generation_history: updated_history}

      # Record metrics
      Metrics.record(:evolution_cycle_completed, generations, %{
        population_size: Enum.count(population),
        final_fitness: evolution_stats.final_avg_fitness
      })

      {:reply, {:ok, evolved_population}, updated_state}
    rescue
      error -> {:reply, {:error, {:evolution_crashed, error}}, state}
    end
  end

  @impl true
  def handle_call(
        {:breed_components, parent1, parent2, crossover_points, mutation_strategy},
        _from,
        state
      ) do
    case perform_crossover(parent1, parent2, crossover_points, state.crossover_strategies) do
      {:ok, offspring} ->
        case apply_mutation(
               offspring,
               mutation_strategy,
               state.config.mutation_rate,
               state.mutation_strategies
             ) do
          {:ok, mutated_offspring} ->
            # Record breeding metrics
            Metrics.record(:component_breeding_completed, 1, %{
              parent1_fitness: parent1.genome.fitness_score,
              parent2_fitness: parent2.genome.fitness_score,
              offspring_generation: mutated_offspring.genome.generation
            })

            {:reply, {:ok, mutated_offspring}, state}

          {:error, reason} ->
            {:reply, {:error, {:mutation_failed, reason}}, state}
        end

      {:error, reason} ->
        {:reply, {:error, {:crossover_failed, reason}}, state}
    end
  end

  @impl true
  def handle_call({:evaluate_fitness, component, criteria, weights}, _from, state) do
    case calculate_component_fitness(component, criteria, weights) do
      {:ok, fitness_score} ->
        # Record fitness evaluation
        Metrics.record(:fitness_evaluation_completed, fitness_score, %{
          component_type: component.type,
          component_id: component.id
        })

        {:reply, {:ok, fitness_score}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(
        {:select_parents, population, selection_method, selection_pressure, count},
        _from,
        state
      ) do
    try do
      {:ok, selected_parents} =
        perform_selection(population, selection_method, selection_pressure, count)

      {:reply, {:ok, selected_parents}, state}
    rescue
      error -> {:reply, {:error, {:selection_crashed, error}}, state}
    end
  end

  @impl true
  def handle_call({:mutate_component, component, mutation_rate, strategy}, _from, state) do
    case apply_mutation(component, strategy, mutation_rate, state.mutation_strategies) do
      {:ok, mutated_component} ->
        {:reply, {:ok, mutated_component}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get_population_stats, population}, _from, state) do
    stats = calculate_population_statistics(population)
    {:reply, stats, state}
  end

  @impl true
  def handle_call(:get_evolution_history, _from, state) do
    history = %{
      generations: state.generation_history,
      fitness_history: state.fitness_history,
      best_individuals: state.best_individuals,
      total_generations: Enum.count(state.generation_history),
      uptime: DateTime.diff(DateTime.utc_now(), state.started_at, :second)
    }

    {:reply, history, state}
  end

  # Implementation Functions

  defp create_initial_population(component_type, size, _config) do
    Logger.info("Creating initial population: type=#{component_type}, size=#{size}")

    try do
      population =
        1..size
        |> Enum.map(fn _i -> create_random_component(component_type, 0) end)
        |> Enum.map(&evaluate_initial_fitness/1)

      {:ok, population}
    rescue
      error ->
        Logger.error("Failed to create initial population: #{inspect(error)}")
        {:error, {:population_creation_failed, error}}
    end
  end

  defp create_random_component(component_type, generation) do
    id = generate_component_id(component_type)

    %{
      id: id,
      type: component_type,
      genome: %{
        traits: generate_random_traits(component_type),
        fitness_score: 0.0,
        generation: generation,
        lineage: [],
        mutations: [],
        crossover_history: []
      },
      phenotype: %{
        performance_metrics: %{},
        success_rate: :rand.uniform(),
        efficiency_rating: :rand.uniform(),
        adaptability_score: :rand.uniform()
      },
      metadata: %{
        created_at: DateTime.utc_now(),
        component_type: component_type
      }
    }
  end

  defp generate_random_traits(:agent) do
    %{
      behavior_patterns: [:cooperative, :competitive, :adaptive] |> Enum.take_random(2),
      decision_algorithms: [:neural, :bayesian, :genetic] |> Enum.take_random(1),
      coordination_style: Enum.random([:hierarchical, :peer_to_peer, :hybrid]),
      learning_rate: 0.01 + :rand.uniform() * 0.1,
      memory_capacity: 100 + :rand.uniform(400),
      response_threshold: 0.1 + :rand.uniform() * 0.8
    }
  end

  defp generate_random_traits(:command) do
    %{
      parameter_optimization: [:adaptive, :static, :learned] |> Enum.take_random(1),
      argument_parsing: Enum.random([:strict, :flexible, :intelligent]),
      execution_strategy: Enum.random([:sequential, :parallel, :adaptive]),
      error_handling: [:strict, :tolerant, :smart_retry] |> Enum.take_random(2),
      performance_profile: Enum.random([:speed, :memory, :balanced]),
      validation_level: :rand.uniform()
    }
  end

  defp generate_random_traits(:workflow) do
    %{
      orchestration_patterns: [:linear, :parallel, :conditional, :loop] |> Enum.take_random(3),
      step_sequencing: Enum.random([:static, :dynamic, :adaptive]),
      error_recovery: [:retry, :fallback, :skip, :abort] |> Enum.take_random(2),
      resource_management: Enum.random([:conservative, :aggressive, :adaptive]),
      monitoring_level: :rand.uniform(),
      optimization_focus: Enum.random([:speed, :reliability, :resource_efficiency])
    }
  end

  defp generate_random_traits(:pattern) do
    %{
      architectural_style:
        [:layered, :microservices, :event_driven, :pipeline] |> Enum.take_random(2),
      reusability_score: :rand.uniform(),
      complexity_level: Enum.random([:simple, :moderate, :complex]),
      applicability_domains: [:web, :data, :ml, :infrastructure] |> Enum.take_random(2),
      code_generation_efficiency: :rand.uniform(),
      maintainability_score: :rand.uniform()
    }
  end

  defp evaluate_initial_fitness(component) do
    # Simple initial fitness based on phenotype characteristics
    base_fitness =
      (component.phenotype.success_rate +
         component.phenotype.efficiency_rating +
         component.phenotype.adaptability_score) / 3

    # Add some randomness to prevent identical initial fitness
    initial_fitness = base_fitness * (0.8 + :rand.uniform() * 0.4)

    updated_genome = Map.put(component.genome, :fitness_score, initial_fitness)
    Map.put(component, :genome, updated_genome)
  end

  defp run_evolution_cycle(population, generations, config, _state) do
    Logger.info(
      "Starting evolution cycle: #{generations} generations, population size #{Enum.count(population)}"
    )

    {final_population, evolution_stats} =
      1..generations
      |> Enum.reduce({population, %{generation_stats: []}}, fn generation, {current_pop, stats} ->
        Logger.debug("Running generation #{generation}")

        # Selection
        {:ok, parents} =
          perform_selection(
            current_pop,
            :tournament,
            config.selection_pressure,
            Enum.count(current_pop)
          )

        # Crossover and Mutation
        offspring = create_offspring(parents, config)

        # Evaluate fitness for new offspring
        evaluated_offspring = Enum.map(offspring, &evaluate_component_fitness/1)

        # Combine with elite from previous generation
        elite_size = trunc(Enum.count(current_pop) * config.elitism_rate)

        elite =
          current_pop |> Enum.sort_by(& &1.genome.fitness_score, :desc) |> Enum.take(elite_size)

        # New population
        new_population =
          (elite ++ evaluated_offspring)
          |> Enum.take(Enum.count(current_pop))

        # Calculate generation stats
        gen_stats = calculate_generation_stats(new_population, generation)
        updated_stats = Map.update!(stats, :generation_stats, &[gen_stats | &1])

        {new_population, updated_stats}
      end)

    final_stats = %{
      total_generations: generations,
      initial_avg_fitness: calculate_average_fitness(population),
      final_avg_fitness: calculate_average_fitness(final_population),
      best_fitness: final_population |> Enum.map(& &1.genome.fitness_score) |> Enum.max(),
      generation_stats: evolution_stats.generation_stats |> Enum.reverse()
    }

    {:ok, final_population, final_stats}
  end

  defp perform_selection(population, :tournament, selection_pressure, count) do
    tournament_size = max(2, trunc(Enum.count(population) * selection_pressure))

    selected =
      1..count
      |> Enum.map(fn _i ->
        population
        |> Enum.take_random(tournament_size)
        |> Enum.max_by(& &1.genome.fitness_score)
      end)

    {:ok, selected}
  end

  defp perform_selection(population, :roulette, _selection_pressure, count) do
    total_fitness = population |> Enum.map(& &1.genome.fitness_score) |> Enum.sum()

    selected =
      1..count
      |> Enum.map(fn _i ->
        target = :rand.uniform() * total_fitness
        select_by_roulette(population, target, 0)
      end)

    {:ok, selected}
  end

  defp select_by_roulette([component | _rest], target, acc)
       when acc + component.genome.fitness_score >= target do
    component
  end

  defp select_by_roulette([component | rest], target, acc) do
    select_by_roulette(rest, target, acc + component.genome.fitness_score)
  end

  defp select_by_roulette([], _target, _acc) do
    # Fallback: return a random component if roulette fails
    Logger.warning("Roulette selection fallback activated")
    %{genome: %{fitness_score: 0.1}}
  end

  defp create_offspring(parents, config) do
    pair_count = div(Enum.count(parents), 2)

    parents
    |> Enum.shuffle()
    |> Enum.chunk_every(2)
    |> Enum.take(pair_count)
    |> Enum.flat_map(fn
      [parent1, parent2] ->
        if :rand.uniform() < config.crossover_rate do
          case perform_crossover(parent1, parent2, [:traits], %{}) do
            {:ok, offspring1} ->
              case perform_crossover(parent2, parent1, [:traits], %{}) do
                {:ok, offspring2} -> [offspring1, offspring2]
                {:error, _} -> [offspring1]
              end

            {:error, _} ->
              [parent1, parent2]
          end
        else
          [parent1, parent2]
        end

      [single_parent] ->
        [single_parent]
    end)
    |> Enum.map(fn offspring ->
      if :rand.uniform() < config.mutation_rate do
        case apply_mutation(offspring, :standard, config.mutation_rate, %{}) do
          {:ok, mutated} -> mutated
          {:error, _} -> offspring
        end
      else
        offspring
      end
    end)
  end

  defp perform_crossover(parent1, parent2, crossover_points, _strategies) do
    try do
      # Generate offspring ID
      offspring_id = generate_component_id(parent1.type)

      # Crossover traits
      offspring_traits =
        crossover_traits(
          parent1.genome.traits,
          parent2.genome.traits,
          crossover_points
        )

      # Combine phenotype characteristics
      offspring_phenotype = %{
        performance_metrics: merge_performance_metrics(parent1.phenotype, parent2.phenotype),
        success_rate: (parent1.phenotype.success_rate + parent2.phenotype.success_rate) / 2,
        efficiency_rating:
          (parent1.phenotype.efficiency_rating + parent2.phenotype.efficiency_rating) / 2,
        adaptability_score:
          (parent1.phenotype.adaptability_score + parent2.phenotype.adaptability_score) / 2
      }

      # Create offspring genome
      offspring_genome = %{
        traits: offspring_traits,
        # Will be evaluated later
        fitness_score: 0.0,
        generation: max(parent1.genome.generation, parent2.genome.generation) + 1,
        lineage: [parent1.id, parent2.id],
        mutations: [],
        crossover_history: [
          %{
            parent1_id: parent1.id,
            parent2_id: parent2.id,
            crossover_points: crossover_points,
            timestamp: DateTime.utc_now()
          }
        ]
      }

      offspring = %{
        id: offspring_id,
        type: parent1.type,
        genome: offspring_genome,
        phenotype: offspring_phenotype,
        metadata: %{
          created_at: DateTime.utc_now(),
          component_type: parent1.type,
          breeding_method: :crossover
        }
      }

      {:ok, offspring}
    rescue
      error ->
        Logger.error("Crossover failed: #{inspect(error)}")
        {:error, error}
    end
  end

  defp crossover_traits(traits1, traits2, [:traits]) do
    # Simple uniform crossover: randomly choose traits from each parent
    all_trait_keys = (Map.keys(traits1) ++ Map.keys(traits2)) |> Enum.uniq()

    Enum.reduce(all_trait_keys, %{}, fn key, acc ->
      value =
        if :rand.uniform() < 0.5 do
          Map.get(traits1, key, Map.get(traits2, key))
        else
          Map.get(traits2, key, Map.get(traits1, key))
        end

      Map.put(acc, key, value)
    end)
  end

  defp crossover_traits(traits1, traits2, crossover_points) do
    # More sophisticated crossover based on specific points
    Enum.reduce(crossover_points, %{}, fn point, acc ->
      case point do
        :behavior_patterns ->
          Map.merge(acc, crossover_behavior_patterns(traits1, traits2))

        :parameter_optimization ->
          Map.merge(acc, crossover_parameters(traits1, traits2))

        _ ->
          Map.merge(acc, crossover_traits(traits1, traits2, [:traits]))
      end
    end)
  end

  defp crossover_behavior_patterns(traits1, traits2) do
    patterns1 = Map.get(traits1, :behavior_patterns, [])
    patterns2 = Map.get(traits2, :behavior_patterns, [])

    combined_patterns = (patterns1 ++ patterns2) |> Enum.uniq() |> Enum.take_random(3)

    %{behavior_patterns: combined_patterns}
  end

  defp crossover_parameters(traits1, traits2) do
    # Average numeric parameters, combine categorical ones
    Enum.reduce([:learning_rate, :memory_capacity, :response_threshold], %{}, fn param, acc ->
      val1 = Map.get(traits1, param, 0)
      val2 = Map.get(traits2, param, 0)
      Map.put(acc, param, (val1 + val2) / 2)
    end)
  end

  defp merge_performance_metrics(phenotype1, phenotype2) do
    metrics1 = Map.get(phenotype1, :performance_metrics, %{})
    metrics2 = Map.get(phenotype2, :performance_metrics, %{})

    # Simple merge - could be more sophisticated
    Map.merge(metrics1, metrics2, fn _key, v1, v2 ->
      if is_number(v1) and is_number(v2), do: (v1 + v2) / 2, else: v2
    end)
  end

  defp apply_mutation(component, :standard, mutation_rate, _strategies) do
    try do
      mutated_traits = mutate_traits(component.genome.traits, component.type, mutation_rate)

      mutation_record = %{
        type: :standard,
        rate: mutation_rate,
        timestamp: DateTime.utc_now(),
        affected_traits: Map.keys(mutated_traits)
      }

      updated_mutations = [mutation_record | component.genome.mutations]
      updated_genome = %{component.genome | traits: mutated_traits, mutations: updated_mutations}

      mutated_component = %{component | genome: updated_genome}

      {:ok, mutated_component}
    rescue
      error ->
        Logger.error("Mutation failed: #{inspect(error)}")
        {:error, error}
    end
  end

  defp apply_mutation(component, :adaptive, mutation_rate, _strategies) do
    # Adaptive mutation based on component fitness
    adaptive_rate =
      if component.genome.fitness_score < 0.5 do
        # Higher mutation for low-fitness components
        mutation_rate * 2
      else
        # Lower mutation for high-fitness components
        mutation_rate * 0.5
      end

    apply_mutation(component, :standard, adaptive_rate, %{})
  end

  defp mutate_traits(traits, component_type, mutation_rate) do
    Enum.reduce(traits, %{}, fn {key, value}, acc ->
      if :rand.uniform() < mutation_rate do
        mutated_value = mutate_trait_value(key, value, component_type)
        Map.put(acc, key, mutated_value)
      else
        Map.put(acc, key, value)
      end
    end)
  end

  defp mutate_trait_value(_key, value, _type) when is_number(value) do
    # Add small random variation
    # ±10% variation
    variation = 0.9 + :rand.uniform() * 0.2
    max(0, value * variation)
  end

  defp mutate_trait_value(_key, value, _type) when is_list(value) do
    # Randomly add/remove elements or change one element
    case :rand.uniform(3) do
      # Add element
      1 ->
        Enum.take_random(value ++ [:new_element], Enum.count(value))

      # Remove element
      2 ->
        case value do
          [_ | _] -> List.delete_at(value, :rand.uniform(Enum.count(value)) - 1)
          [] -> value
        end

      # No change
      3 ->
        value
    end
  end

  defp mutate_trait_value(key, _value, component_type) when is_atom(key) do
    # Generate new random value for this trait type
    random_traits = generate_random_traits(component_type)
    Map.get(random_traits, key, :default)
  end

  defp mutate_trait_value(_key, value, _type), do: value

  defp evaluate_component_fitness(component) do
    # Calculate comprehensive fitness based on multiple criteria
    fitness_score =
      calculate_component_fitness(component, [:performance, :reliability, :adaptability], [
        0.4,
        0.3,
        0.3
      ])

    case fitness_score do
      {:ok, score} ->
        updated_genome = Map.put(component.genome, :fitness_score, score)
        Map.put(component, :genome, updated_genome)

      {:error, _reason} ->
        # Fallback to phenotype-based fitness
        fallback_fitness = calculate_phenotype_fitness(component.phenotype)
        updated_genome = Map.put(component.genome, :fitness_score, fallback_fitness)
        Map.put(component, :genome, updated_genome)
    end
  end

  defp calculate_component_fitness(component, criteria, weights) do
    try do
      fitness_components =
        Enum.zip(criteria, weights)
        |> Enum.map(fn {criterion, weight} ->
          criterion_score = calculate_criterion_score(component, criterion)
          criterion_score * weight
        end)

      total_fitness = Enum.sum(fitness_components)
      {:ok, total_fitness}
    rescue
      error ->
        Logger.error("Fitness calculation failed: #{inspect(error)}")
        {:error, error}
    end
  end

  defp calculate_criterion_score(component, :performance) do
    # Performance score based on efficiency and success rate
    component.phenotype.efficiency_rating * 0.6 +
      component.phenotype.success_rate * 0.4
  end

  defp calculate_criterion_score(component, :reliability) do
    # Reliability based on success rate and historical performance
    base_reliability = component.phenotype.success_rate

    # Bonus for consistent performance (simulated)
    consistency_bonus = if component.genome.generation > 5, do: 0.1, else: 0.0

    min(1.0, base_reliability + consistency_bonus)
  end

  defp calculate_criterion_score(component, :adaptability) do
    # Adaptability score with bonus for diverse traits
    base_adaptability = component.phenotype.adaptability_score

    # Diversity bonus based on number of different traits
    # Normalize
    trait_diversity = map_size(component.genome.traits) / 10
    diversity_bonus = min(0.2, trait_diversity)

    min(1.0, base_adaptability + diversity_bonus)
  end

  defp calculate_phenotype_fitness(phenotype) do
    # Simple fallback fitness calculation
    (phenotype.success_rate + phenotype.efficiency_rating + phenotype.adaptability_score) / 3
  end

  defp calculate_population_statistics(population) do
    fitness_scores = Enum.map(population, & &1.genome.fitness_score)

    %{
      size: Enum.count(population),
      avg_fitness: calculate_average_fitness(population),
      max_fitness: Enum.max(fitness_scores),
      min_fitness: Enum.min(fitness_scores),
      fitness_variance: calculate_variance(fitness_scores),
      diversity_score: calculate_diversity_score(population),
      generation_distribution: calculate_generation_distribution(population)
    }
  end

  defp calculate_average_fitness(population) do
    if match?([_ | _], population) do
      population
      |> Enum.map(& &1.genome.fitness_score)
      |> Enum.sum()
      |> Kernel./(Enum.count(population))
    else
      0.0
    end
  end

  defp calculate_variance(values) do
    count = Enum.count(values)
    if count <= 1, do: 0.0

    mean = Enum.sum(values) / count

    variance =
      Enum.reduce(values, 0, fn x, acc -> acc + :math.pow(x - mean, 2) end) / count

    variance
  end

  defp calculate_diversity_score(population) do
    # Simple diversity measure based on unique trait combinations
    unique_trait_sets =
      population
      |> Enum.map(& &1.genome.traits)
      |> Enum.uniq()
      |> Enum.count()

    unique_trait_sets / max(1, Enum.count(population))
  end

  defp calculate_generation_distribution(population) do
    population
    |> Enum.group_by(& &1.genome.generation)
    |> Enum.map(fn {generation, components} -> {generation, Enum.count(components)} end)
    |> Enum.into(%{})
  end

  defp calculate_generation_stats(population, generation) do
    %{
      generation: generation,
      avg_fitness: calculate_average_fitness(population),
      best_fitness: population |> Enum.map(& &1.genome.fitness_score) |> Enum.max(),
      diversity: calculate_diversity_score(population),
      timestamp: DateTime.utc_now()
    }
  end

  defp generate_component_id(component_type) do
    "#{component_type}_#{:crypto.strong_rand_bytes(8) |> Base.encode16() |> String.downcase()}"
  end

  defp initialize_mutation_strategies() do
    %{
      standard: %{
        numeric_variation: 0.1,
        list_modification_rate: 0.2,
        categorical_change_rate: 0.1
      },
      adaptive: %{
        low_fitness_multiplier: 2.0,
        high_fitness_multiplier: 0.5,
        fitness_threshold: 0.5
      }
    }
  end

  defp initialize_crossover_strategies() do
    %{
      uniform: %{
        trait_selection_probability: 0.5
      },
      single_point: %{
        crossover_probability: 0.7
      },
      multi_point: %{
        num_points: 2
      }
    }
  end
end
