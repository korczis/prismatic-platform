defmodule Prismatic.Evolution.Mechanisms.Darwinian do
  @moduledoc """
  Darwinian Evolution Mechanism - Natural selection and adaptation.

  Implements evolution through natural selection principles:
  - **Variation**: Individuals vary in traits
  - **Selection**: Environmental pressure favors certain traits
  - **Inheritance**: Successful traits pass to offspring
  - **Time**: Evolution occurs over generations

  ## Core Principles

  1. **Fitness Landscape**: Environment defines success criteria
  2. **Competition**: Limited resources drive selection
  3. **Adaptation**: Populations adapt to environmental pressures
  4. **Speciation**: Populations can diverge into distinct species

  ## Evolution Strategy

  1. **Environmental Pressure**: Define selection criteria
  2. **Survival Selection**: Filter population by fitness
  3. **Reproductive Success**: Fitter individuals produce more offspring
  4. **Adaptive Radiation**: Explore multiple niches

  ## Usage

      {:ok, state} = Darwinian.init(
        environment: :production,
        selection_pressure: 0.5,
        niche_count: 3
      )
      {:ok, evolved, new_state} = Darwinian.evolve(population, state)

  ## Configuration

  - `:selection_pressure` - Intensity of natural selection (default: 0.5)
  - `:survival_rate` - Proportion that survives each generation (default: 0.5)
  - `:niche_count` - Number of ecological niches (default: 3)
  - `:environment` - Environment type affecting selection (default: :production)
  - `:adaptation_rate` - Rate of adaptive change (default: 0.1)
  """

  use Prismatic.Evolution.Behaviour

  @selection_pressure 0.5
  @survival_rate 0.5
  @niche_count 3
  @adaptation_rate 0.1

  @type niche :: :performance | :reliability | :efficiency | :innovation | :hybrid
  @type environment :: :production | :development | :testing | :research

  @type individual :: %{
          id: String.t(),
          traits: map(),
          fitness: float(),
          niche: niche(),
          generation: non_neg_integer(),
          lineage: [String.t()]
        }

  # ============================================================================
  # Behaviour Implementation
  # ============================================================================

  @impl true
  def init(opts) do
    environment = Keyword.get(opts, :environment, :production)

    config = %{
      selection_pressure: Keyword.get(opts, :selection_pressure, @selection_pressure),
      survival_rate: Keyword.get(opts, :survival_rate, @survival_rate),
      niche_count: Keyword.get(opts, :niche_count, @niche_count),
      adaptation_rate: Keyword.get(opts, :adaptation_rate, @adaptation_rate),
      environment: environment,
      population_size: Keyword.get(opts, :population_size, 50),
      environmental_factors: environmental_factors(environment),
      telemetry_enabled: Keyword.get(opts, :telemetry_enabled, true)
    }

    state = %{
      config: config,
      generation: 0,
      best_fitness: 0.0,
      niche_populations: %{},
      extinction_events: [],
      speciation_events: [],
      fitness_history: [],
      convergence_threshold: Keyword.get(opts, :convergence_threshold, 0.001)
    }

    Logger.info(
      "[Darwinian] Initialized for environment: #{environment} with #{config.niche_count} niches"
    )

    {:ok, state}
  end

  @impl true
  def mechanism_name, do: :darwinian

  @impl true
  def default_config do
    %{
      population_size: 50,
      mutation_rate: 0.05,
      crossover_rate: 0.3,
      elitism_count: 2,
      max_generations: 100,
      convergence_threshold: 0.001,
      fitness_function: nil,
      telemetry_enabled: true
    }
  end

  @impl true
  def evolve(population, state) do
    Logger.debug(
      "[Darwinian] Evolving population of #{Enum.count(population)} under #{state.config.environment} pressure"
    )

    start_time = System.monotonic_time(:millisecond)

    # Step 1: Apply environmental pressure
    pressured_population = apply_environmental_pressure(population, state)

    # Step 2: Natural selection (survival of the fittest)
    {:ok, survivors} = natural_selection(pressured_population, state)

    # Step 3: Niche partitioning
    niched_population = partition_into_niches(survivors, state)

    # Step 4: Reproduction within niches
    offspring = reproduce_within_niches(niched_population, state)

    # Step 5: Adaptive radiation (explore new niches)
    radiated = adaptive_radiation(offspring, state)

    # Step 6: Check for speciation/extinction
    {evolved_population, events} = check_population_dynamics(radiated, state)

    duration = System.monotonic_time(:millisecond) - start_time

    new_state = %{
      state
      | generation: state.generation + 1,
        niche_populations: count_niches(evolved_population),
        extinction_events: events.extinctions ++ state.extinction_events,
        speciation_events: events.speciations ++ state.speciation_events,
        fitness_history: [
          calculate_population_fitness(evolved_population) | Enum.take(state.fitness_history, 99)
        ]
    }

    emit_telemetry(
      :evolved,
      %{
        duration_ms: duration,
        survivors: Enum.count(survivors),
        offspring: Enum.count(offspring)
      },
      %{
        environment: state.config.environment,
        niches_active: map_size(new_state.niche_populations)
      }
    )

    {:ok, evolved_population, new_state}
  end

  @impl true
  def evaluate(population, state) do
    env_factors = state.config.environmental_factors

    evaluated =
      Enum.map(population, fn individual ->
        fitness = calculate_environmental_fitness(individual, env_factors)
        {individual, fitness}
      end)

    {:ok, evaluated}
  end

  @impl true
  def select(evaluated_population, state) do
    survival_rate = state.config.survival_rate
    selection_pressure = state.config.selection_pressure

    sorted = Enum.sort_by(evaluated_population, fn {_, fitness} -> fitness end, :desc)
    sorted_count = Enum.count(sorted)
    survivor_count = max(2, round(sorted_count * survival_rate))

    # Apply selection pressure - higher pressure means stricter selection
    survivors =
      sorted
      |> Enum.with_index()
      |> Enum.filter(fn {{_, fitness}, index} ->
        # Probability of survival decreases with rank
        survival_prob = fitness * (1 - index / sorted_count * selection_pressure)
        :rand.uniform() < survival_prob or index < survivor_count
      end)
      |> Enum.take(survivor_count)
      |> Enum.map(fn {{individual, _}, _} -> individual end)

    {:ok, survivors}
  end

  @impl true
  def propagate(population, state) do
    # Darwinian propagation: successful adaptations spread
    {:ok, evaluated} = evaluate(population, state)

    well_adapted =
      evaluated
      |> Enum.filter(fn {_, fitness} -> fitness >= 0.75 end)
      |> Enum.map(fn {ind, _} -> ind end)

    well_adapted_count = Enum.count(well_adapted)
    population_count = Enum.count(population)

    {:ok,
     %{
       patterns_propagated: well_adapted_count,
       success_rate: if(population_count > 0, do: well_adapted_count / population_count, else: 0),
       target_domains: get_active_niches(state),
       duration_ms: 0
     }}
  end

  @impl true
  def finalize(population, state) do
    {:ok, evaluated} = evaluate(population, state)

    {_best, best_fitness} = get_best_individual(evaluated)
    avg_fitness = calculate_average_fitness(evaluated)

    metrics = %{
      generation: state.generation,
      best_fitness: best_fitness,
      average_fitness: avg_fitness,
      diversity_index: calculate_diversity(population),
      convergence_status: determine_convergence(best_fitness, state),
      duration_ms: 0,
      active_niches: map_size(state.niche_populations),
      extinctions: Enum.count(state.extinction_events),
      speciations: Enum.count(state.speciation_events)
    }

    final_state = %{state | best_fitness: best_fitness}

    {:ok, metrics, final_state}
  end

  @impl true
  def mutate(individual, state) do
    traits = Map.get(individual, :traits, %{})

    mutated_traits =
      Enum.map(traits, fn {key, value} ->
        if :rand.uniform() < state.config.adaptation_rate do
          {key, adapt_trait(key, value, state)}
        else
          {key, value}
        end
      end)
      |> Map.new()

    mutated =
      individual
      |> Map.put(:traits, mutated_traits)
      |> Map.put(:id, generate_id())

    {:ok, mutated}
  end

  @impl true
  def crossover(parent1, parent2, state) do
    traits1 = Map.get(parent1, :traits, %{})
    traits2 = Map.get(parent2, :traits, %{})

    # Blend traits based on fitness
    {:ok, [{_, fitness1}]} = evaluate([parent1], state)
    {:ok, [{_, fitness2}]} = evaluate([parent2], state)

    total_fitness = fitness1 + fitness2

    blend_ratio =
      if total_fitness > 0 do
        fitness1 / total_fitness
      else
        0.5
      end

    child_traits =
      Map.merge(traits1, traits2, fn _key, v1, v2 ->
        blend_trait_values(v1, v2, blend_ratio)
      end)

    child = %{
      id: generate_id(),
      traits: child_traits,
      fitness: 0.0,
      niche: determine_niche(child_traits),
      generation: state.generation + 1,
      lineage: [Map.get(parent1, :id), Map.get(parent2, :id)]
    }

    {:ok, child}
  end

  @impl true
  def converged?(metrics, state) do
    history = state.fitness_history

    cond do
      # Population collapsed
      Map.get(metrics, :active_niches) == 0 -> true
      # Fitness plateau
      !Enum.empty?(history) and fitness_plateau?(history) -> true
      # High fitness achieved
      metrics.best_fitness > 0.98 -> true
      true -> false
    end
  end

  # ============================================================================
  # Environmental Pressure
  # ============================================================================

  defp environmental_factors(:production) do
    %{
      performance_weight: 0.4,
      reliability_weight: 0.3,
      efficiency_weight: 0.2,
      innovation_weight: 0.1,
      harsh_threshold: 0.6
    }
  end

  defp environmental_factors(:development) do
    %{
      performance_weight: 0.2,
      reliability_weight: 0.2,
      efficiency_weight: 0.2,
      innovation_weight: 0.4,
      harsh_threshold: 0.4
    }
  end

  defp environmental_factors(:testing) do
    %{
      performance_weight: 0.3,
      reliability_weight: 0.4,
      efficiency_weight: 0.2,
      innovation_weight: 0.1,
      harsh_threshold: 0.5
    }
  end

  defp environmental_factors(:research) do
    %{
      performance_weight: 0.1,
      reliability_weight: 0.1,
      efficiency_weight: 0.2,
      innovation_weight: 0.6,
      harsh_threshold: 0.3
    }
  end

  defp environmental_factors(_) do
    environmental_factors(:production)
  end

  defp apply_environmental_pressure(population, state) do
    env_factors = state.config.environmental_factors
    harsh_threshold = env_factors.harsh_threshold

    Enum.map(population, fn individual ->
      fitness = calculate_environmental_fitness(individual, env_factors)

      if fitness < harsh_threshold do
        # Apply stress to struggling individuals
        apply_environmental_stress(individual, state)
      else
        individual
      end
    end)
  end

  defp calculate_environmental_fitness(individual, env_factors) do
    traits = Map.get(individual, :traits, %{})

    performance = Map.get(traits, :performance, 0.5) * env_factors.performance_weight
    reliability = Map.get(traits, :reliability, 0.5) * env_factors.reliability_weight
    efficiency = Map.get(traits, :efficiency, 0.5) * env_factors.efficiency_weight
    innovation = Map.get(traits, :innovation, 0.5) * env_factors.innovation_weight

    performance + reliability + efficiency + innovation
  end

  defp apply_environmental_stress(individual, _state) do
    traits = Map.get(individual, :traits, %{})

    # Reduce non-essential traits under stress
    stressed_traits =
      Map.update(traits, :innovation, 0.0, fn v -> v * 0.8 end)
      |> Map.update(:efficiency, 0.5, fn v -> v * 0.9 end)

    individual
    |> Map.put(:traits, stressed_traits)
    |> Map.put(:stressed, true)
  end

  # ============================================================================
  # Natural Selection
  # ============================================================================

  defp natural_selection(population, state) do
    {:ok, evaluated} = evaluate(population, state)

    # Fitness-proportional selection
    total_fitness = Enum.sum(Enum.map(evaluated, fn {_, f} -> f end))
    evaluated_count = Enum.count(evaluated)

    survivors =
      if total_fitness > 0 do
        evaluated
        |> Enum.filter(fn {_, fitness} ->
          survival_probability =
            fitness / total_fitness * evaluated_count * state.config.survival_rate

          :rand.uniform() < survival_probability
        end)
        |> Enum.map(fn {ind, _} -> ind end)
      else
        Enum.take(population, round(Enum.count(population) * state.config.survival_rate))
      end

    {:ok, survivors}
  end

  # ============================================================================
  # Niche Dynamics
  # ============================================================================

  defp partition_into_niches(population, state) do
    niches = [:performance, :reliability, :efficiency, :innovation, :hybrid]
    niche_count = min(state.config.niche_count, Enum.count(niches))
    active_niches = Enum.take(niches, niche_count)

    Enum.map(population, fn individual ->
      niche = Map.get(individual, :niche) || determine_niche(individual.traits)

      if niche in active_niches do
        individual
      else
        Map.put(individual, :niche, Enum.random(active_niches))
      end
    end)
  end

  defp determine_niche(traits) do
    scores = %{
      performance: Map.get(traits, :performance, 0.0),
      reliability: Map.get(traits, :reliability, 0.0),
      efficiency: Map.get(traits, :efficiency, 0.0),
      innovation: Map.get(traits, :innovation, 0.0)
    }

    {best_niche, _} = Enum.max_by(scores, fn {_, v} -> v end)
    best_niche
  end

  defp reproduce_within_niches(population, state) do
    population
    |> Enum.group_by(&Map.get(&1, :niche, :hybrid))
    |> Enum.flat_map(fn {_niche, niche_pop} ->
      reproduce_niche(niche_pop, state)
    end)
  end

  defp reproduce_niche(niche_population, state) when is_list(niche_population) do
    if Enum.count(niche_population) < 2 do
      niche_population
    else
      offspring_count = div(Enum.count(niche_population), 2)

      offspring =
        Enum.map(1..offspring_count, fn _ ->
          [parent1, parent2] = Enum.take_random(niche_population, 2)
          {:ok, child} = crossover(parent1, parent2, state)
          {:ok, mutated} = mutate(child, state)
          mutated
        end)

      niche_population ++ offspring
    end
  end

  defp adaptive_radiation(population, _state) do
    # Some individuals explore new niches
    radiation_rate = 0.1

    Enum.map(population, fn individual ->
      if :rand.uniform() < radiation_rate do
        new_niche = Enum.random([:performance, :reliability, :efficiency, :innovation, :hybrid])

        individual
        |> Map.put(:niche, new_niche)
        |> Map.put(:radiated, true)
      else
        individual
      end
    end)
  end

  # ============================================================================
  # Population Dynamics
  # ============================================================================

  defp check_population_dynamics(population, state) do
    niche_counts = count_niches(population)

    extinctions =
      [:performance, :reliability, :efficiency, :innovation, :hybrid]
      |> Enum.filter(fn niche ->
        current = Map.get(niche_counts, niche, 0)
        previous = Map.get(state.niche_populations, niche, 0)
        previous > 0 and current == 0
      end)
      |> Enum.map(fn niche ->
        %{niche: niche, generation: state.generation}
      end)

    speciations =
      niche_counts
      |> Enum.filter(fn {niche, count} ->
        previous = Map.get(state.niche_populations, niche, 0)
        previous == 0 and count > 0
      end)
      |> Enum.map(fn {niche, _} ->
        %{niche: niche, generation: state.generation}
      end)

    events = %{extinctions: extinctions, speciations: speciations}

    {population, events}
  end

  defp count_niches(population) do
    population
    |> Enum.group_by(&Map.get(&1, :niche, :hybrid))
    |> Enum.map(fn {niche, pop} -> {niche, Enum.count(pop)} end)
    |> Map.new()
  end

  defp get_active_niches(state) do
    state.niche_populations
    |> Enum.filter(fn {_, count} -> count > 0 end)
    |> Enum.map(fn {niche, _} -> niche end)
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp adapt_trait(trait_key, value, _state) when is_number(value) do
    # Adaptive mutation based on trait type
    mutation_range =
      case trait_key do
        :performance -> 0.1
        :reliability -> 0.05
        :efficiency -> 0.08
        :innovation -> 0.15
        _ -> 0.1
      end

    new_value = value + (:rand.uniform() - 0.5) * mutation_range * 2
    max(0.0, min(1.0, new_value))
  end

  defp adapt_trait(_trait_key, value, _state), do: value

  defp blend_trait_values(v1, v2, ratio) when is_number(v1) and is_number(v2) do
    v1 * ratio + v2 * (1 - ratio)
  end

  defp blend_trait_values(v1, _v2, _ratio), do: v1

  defp calculate_population_fitness(population) do
    if Enum.empty?(population) do
      0.0
    else
      population
      |> Enum.map(fn ind -> Map.get(ind, :fitness, 0.5) end)
      |> Enum.sum()
      |> Kernel./(Enum.count(population))
    end
  end

  defp fitness_plateau?(history) do
    recent = Enum.take(history, 10)

    if !Enum.empty?(recent) do
      max_fitness = Enum.max(recent)
      min_fitness = Enum.min(recent)
      max_fitness - min_fitness < 0.01
    else
      false
    end
  end

  defp determine_convergence(current_fitness, state) do
    previous = state.best_fitness
    threshold = state.convergence_threshold

    improvement = abs(current_fitness - previous)

    cond do
      current_fitness > 0.95 and improvement < threshold -> :converged
      improvement < threshold * 0.1 -> :stalled
      true -> :progressing
    end
  end

  defp generate_id do
    "darwin-#{System.unique_integer([:positive])}-#{:rand.uniform(10_000)}"
  end
end
