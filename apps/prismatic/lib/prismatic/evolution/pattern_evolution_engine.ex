defmodule Prismatic.Evolution.PatternEvolutionEngine do
  @moduledoc """
  Autonomous Pattern Evolution Engine for O(n) Optimization Discovery

  This engine uses genetic algorithms to evolve and discover optimization patterns
  that can be applied across the Prismatic codebase. It autonomously:

  1. Scans for optimization opportunities (O(n) patterns)
  2. Encodes known patterns as genetic material
  3. Applies crossover and mutation to discover novel patterns
  4. Evaluates fitness based on performance improvement and code quality
  5. Propagates successful patterns via mycelial network

  ## Pattern Categories

  - **Empty Check Patterns**: `list == []` -> `Enum.empty?(list)` or `list == []`
  - **Count Comparison Patterns**: `Enum.count(list) > n` -> `length(list) > n` or guard
  - **Reduce Average Patterns**: `Enum.sum(list) / length(list)` -> single-pass `Enum.reduce`
  - **Map-Chain Patterns**: `Enum.map |> Enum.filter` -> `Enum.flat_map` or comprehension
  - **Guard Clause Patterns**: Runtime checks -> compile-time guards

  ## Usage

      # Start the engine
      {:ok, pid} = PatternEvolutionEngine.start_link([])

      # Trigger evolution cycle
      PatternEvolutionEngine.evolve()

      # Get discovered patterns
      {:ok, patterns} = PatternEvolutionEngine.get_evolved_patterns()

      # Apply patterns to file
      PatternEvolutionEngine.apply_patterns("/path/to/file.ex")
  """

  use GenServer
  require Logger

  alias Prismatic.Evolution.AutonomousPatternApplicator

  @type pattern_type ::
          :empty_check
          | :count_comparison
          | :reduce_average
          | :map_chain
          | :guard_clause
          | :enum_optimization

  @type pattern :: %{
          id: String.t(),
          type: pattern_type(),
          original_regex: String.t(),
          replacement_template: String.t(),
          fitness: float(),
          generation: non_neg_integer(),
          mutations: non_neg_integer(),
          applications: non_neg_integer(),
          success_rate: float()
        }

  @type population :: [pattern()]

  @default_config %{
    population_size: 50,
    mutation_rate: 0.15,
    crossover_rate: 0.70,
    elitism_rate: 0.20,
    tournament_size: 4,
    max_generations: 100,
    fitness_threshold: 0.95,
    evolution_interval_ms: 60_000
  }

  # Credit for a pattern that was actually applied to a file and survived the
  # applicator's post-write verification. Kept modest: fitness is recomputed
  # every cycle from this value, so the boost compounds.
  @application_fitness_boost 1.01

  defstruct [
    :population,
    :generation,
    :best_patterns,
    :fitness_history,
    :config,
    :started_at,
    :status
  ]

  # Seed patterns - known optimizations to initialize genetic material
  @seed_patterns [
    # Empty check patterns
    %{
      type: :empty_check,
      original_regex: ~S"length\(([^)]+)\)\s*==\s*0",
      replacement_template: "Enum.empty?(\\1)",
      fitness: 0.8
    },
    %{
      type: :empty_check,
      original_regex: ~S"length\(([^)]+)\)\s*>\s*0",
      replacement_template: "\\1 != []",
      fitness: 0.85
    },
    %{
      type: :empty_check,
      original_regex: ~S"Enum\.count\(([^)]+)\)\s*==\s*0",
      replacement_template: "Enum.empty?(\\1)",
      fitness: 0.9
    },
    # Count comparison patterns
    %{
      type: :count_comparison,
      original_regex: ~S"Enum\.count\(([^)]+)\)\s*(>=?|<=?)\s*(\d+)",
      replacement_template: "length(\\1) \\2 \\3",
      fitness: 0.75
    },
    # Reduce average patterns (single-pass)
    %{
      type: :reduce_average,
      original_regex: ~S"Enum\.sum\(([^)]+)\)\s*/\s*length\(\1\)",
      replacement_template:
        "case \\1 do\n  [] -> 0.0\n  list -> {sum, count} = Enum.reduce(list, {0, 0}, fn x, {s, c} -> {s + x, c + 1} end); sum / count\nend",
      fitness: 0.7
    },
    # Map chain patterns
    %{
      type: :map_chain,
      original_regex: ~S"\|>\s*Enum\.map\(([^)]+)\)\s*\|>\s*Enum\.filter\(([^)]+)\)",
      replacement_template: "|> Enum.flat_map(fn x -> if \\2.(x), do: [\\1.(x)], else: [] end)",
      fitness: 0.65
    },
    # Guard clause patterns
    %{
      type: :guard_clause,
      original_regex: ~S"if\s+is_list\(([^)]+)\)\s+do",
      replacement_template: "when is_list(\\1) do",
      fitness: 0.8
    },
    # Enum optimization patterns
    %{
      type: :enum_optimization,
      original_regex: ~S"Enum\.map\(([^,]+),\s*&([^)]+)\)\s*\|>\s*Enum\.uniq\(\)",
      replacement_template: "Enum.uniq_by(\\1, &\\2)",
      fitness: 0.85
    },
    %{
      type: :enum_optimization,
      original_regex: ~S"Enum\.map\(([^,]+),\s*&([^)]+)\)\s*\|>\s*length\(\)",
      replacement_template: "Enum.count(\\1)",
      fitness: 0.9
    }
  ]

  # =====================
  # Public API
  # =====================

  @doc "Start the pattern evolution engine"
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Trigger an evolution cycle"
  @spec evolve() :: {:ok, map()} | {:error, term()}
  def evolve do
    GenServer.call(__MODULE__, :evolve, 60_000)
  end

  @doc "Get the current population of evolved patterns"
  @spec get_evolved_patterns() :: {:ok, population()} | {:error, term()}
  def get_evolved_patterns do
    GenServer.call(__MODULE__, :get_patterns, 5_000)
  end

  @doc "Get the best patterns discovered"
  @spec get_best_patterns(non_neg_integer()) :: {:ok, population()} | {:error, term()}
  def get_best_patterns(count \\ 10) do
    GenServer.call(__MODULE__, {:get_best, count}, 5_000)
  end

  @doc "Scan a file for optimization opportunities"
  @spec scan_file(String.t()) :: {:ok, [map()]} | {:error, term()}
  def scan_file(file_path) do
    GenServer.call(__MODULE__, {:scan_file, file_path}, 30_000)
  end

  @doc """
  Apply evolved patterns to a file.

  The write is delegated to `AutonomousPatternApplicator.apply_to_file/2`, which
  checks each substitution parses before keeping it, re-verifies the whole file
  after writing, and restores the original content when that verification fails.

  This engine previously wrote the file itself with no syntax check, no
  post-write verification and no revert, leaving broken source on disk.

  The delegation is deliberately on this client function rather than inside the
  GenServer callback: the applicator calls `get_best_patterns/1` back into this
  same process, so delegating from `handle_call/3` would deadlock until timeout.

  Application statistics are still recorded here. The applicator reports which
  patterns it actually kept, and only those are credited — the callback this
  replaced credited the whole population on every write, so a pattern that never
  matched anything gained exactly as much as one that did.
  """
  @spec apply_patterns(String.t()) :: {:ok, map()} | {:error, term()}
  def apply_patterns(file_path) do
    case AutonomousPatternApplicator.apply_to_file(file_path) do
      {:ok, %{optimizations: optimizations}} = result ->
        record_applications(Enum.map(optimizations, & &1.pattern_id))
        result

      {:error, _reason} = error ->
        error
    end
  end

  @doc "Get evolution statistics"
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  # =====================
  # GenServer Callbacks
  # =====================

  @impl true
  def init(opts) do
    config = Map.merge(@default_config, Enum.into(opts, %{}))

    # Initialize population with seed patterns
    population = initialize_population(@seed_patterns, config.population_size)

    state = %__MODULE__{
      population: population,
      generation: 0,
      best_patterns: [],
      fitness_history: [],
      config: config,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      status: :ready
    }

    Logger.info(
      "[PatternEvolutionEngine] Initialized with #{Enum.count(population)} patterns, " <>
        "#{Enum.count(@seed_patterns)} seed patterns"
    )

    # Schedule automatic evolution
    schedule_evolution(config.evolution_interval_ms)

    {:ok, state}
  end

  @impl true
  def handle_call(:evolve, _from, state) do
    Logger.info(
      "[PatternEvolutionEngine] Starting evolution cycle, generation #{state.generation + 1}"
    )

    state = %{state | status: :evolving}

    # Run evolution cycle
    {new_population, evolution_stats} = run_evolution_cycle(state.population, state.config)

    # Update best patterns
    best_patterns = select_elite(new_population, 10)

    # Update fitness history
    avg_fitness = calculate_average_fitness(new_population)
    fitness_history = [avg_fitness | Enum.take(state.fitness_history, 50)]

    new_state = %{
      state
      | population: new_population,
        generation: state.generation + 1,
        best_patterns: best_patterns,
        fitness_history: fitness_history,
        status: :ready
    }

    Logger.info(
      "[PatternEvolutionEngine] Evolution complete. Gen #{new_state.generation}, " <>
        "Avg fitness: #{Float.round(avg_fitness, 3)}, Best: #{Float.round(hd(best_patterns).fitness, 3)}"
    )

    {:reply, {:ok, evolution_stats}, new_state}
  end

  @impl true
  def handle_call(:get_patterns, _from, state) do
    {:reply, {:ok, state.population}, state}
  end

  @impl true
  def handle_call({:get_best, count}, _from, state) do
    best = select_elite(state.population, count)
    {:reply, {:ok, best}, state}
  end

  @impl true
  def handle_call({:scan_file, file_path}, _from, state) do
    case File.read(file_path) do
      {:ok, content} ->
        opportunities = scan_for_opportunities(content, state.population)
        {:reply, {:ok, opportunities}, state}

      {:error, reason} ->
        {:reply, {:error, {:file_read_failed, reason}}, state}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      generation: state.generation,
      population_size: length(state.population),
      best_pattern_count: length(state.best_patterns),
      average_fitness: calculate_average_fitness(state.population),
      total_applications: Enum.reduce(state.population, 0, &(&1.applications + &2)),
      best_fitness:
        case state.best_patterns do
          [best | _] -> best.fitness
          [] -> 0.0
        end,
      fitness_trend: calculate_fitness_trend(state.fitness_history),
      uptime_seconds:
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          state.started_at,
          :second
        ),
      status: state.status,
      pattern_types: count_pattern_types(state.population)
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_cast({:record_applications, pattern_ids}, state) do
    applied = MapSet.new(pattern_ids)

    population =
      Enum.map(state.population, fn pattern ->
        if MapSet.member?(applied, pattern.id) do
          %{
            pattern
            | applications: pattern.applications + 1,
              fitness: min(pattern.fitness * @application_fitness_boost, 1.0)
          }
        else
          pattern
        end
      end)

    {:noreply, %{state | population: population}}
  end

  @impl true
  def handle_info(:evolution_cycle, state) do
    # Automatic evolution cycle
    Logger.debug("[PatternEvolutionEngine] Automatic evolution cycle triggered")

    {new_population, _stats} = run_evolution_cycle(state.population, state.config)
    best_patterns = select_elite(new_population, 10)
    avg_fitness = calculate_average_fitness(new_population)
    fitness_history = [avg_fitness | Enum.take(state.fitness_history, 50)]

    new_state = %{
      state
      | population: new_population,
        generation: state.generation + 1,
        best_patterns: best_patterns,
        fitness_history: fitness_history
    }

    # Schedule next cycle
    schedule_evolution(state.config.evolution_interval_ms)

    {:noreply, new_state}
  end

  # =====================
  # Private Functions
  # =====================

  defp initialize_population(seed_patterns, target_size) do
    # Convert seed patterns to full pattern structs
    base_patterns =
      Enum.map(seed_patterns, fn seed ->
        %{
          id: generate_pattern_id(),
          type: seed.type,
          original_regex: seed.original_regex,
          replacement_template: seed.replacement_template,
          fitness: seed.fitness,
          generation: 0,
          mutations: 0,
          applications: 0,
          success_rate: 1.0
        }
      end)

    # Generate mutations to fill population
    additional_needed = target_size - Enum.count(base_patterns)

    if additional_needed > 0 do
      mutated =
        1..additional_needed
        |> Enum.map(fn _ ->
          base = Enum.random(base_patterns)
          mutate_pattern(base)
        end)

      base_patterns ++ mutated
    else
      Enum.take(base_patterns, target_size)
    end
  end

  defp run_evolution_cycle(population, config) do
    # 1. Calculate fitness for all patterns
    evaluated_population = evaluate_population(population)

    # 2. Select elite (elitism)
    elite_count = trunc(Enum.count(population) * config.elitism_rate)
    elite = select_elite(evaluated_population, elite_count)

    # 3. Generate offspring through crossover and mutation
    offspring_count = config.population_size - elite_count

    offspring =
      1..div(offspring_count, 2)
      |> Enum.flat_map(fn _ ->
        # Tournament selection
        parent1 = tournament_select(evaluated_population, config.tournament_size)
        parent2 = tournament_select(evaluated_population, config.tournament_size)

        # Crossover
        {child1, child2} =
          if :rand.uniform() < config.crossover_rate do
            crossover_patterns(parent1, parent2)
          else
            {parent1, parent2}
          end

        # Mutation
        [
          maybe_mutate(child1, config.mutation_rate),
          maybe_mutate(child2, config.mutation_rate)
        ]
      end)
      |> Enum.take(offspring_count)

    # 4. Combine elite and offspring
    new_population = (elite ++ offspring) |> Enum.take(config.population_size)

    # 5. Calculate evolution statistics
    stats = %{
      generation: hd(population).generation + 1,
      elite_preserved: elite_count,
      offspring_created: length(offspring),
      avg_fitness_before: calculate_average_fitness(population),
      avg_fitness_after: calculate_average_fitness(new_population),
      best_fitness: hd(select_elite(new_population, 1)).fitness,
      diversity: calculate_diversity(new_population)
    }

    {new_population, stats}
  end

  defp evaluate_population(population) do
    Enum.map(population, fn pattern ->
      # Fitness based on:
      # 1. Base fitness score
      # 2. Application success rate
      # 3. Pattern complexity (simpler is better)
      # 4. Generation survival bonus
      base_fitness = pattern.fitness
      success_bonus = pattern.success_rate * 0.1
      complexity_penalty = String.length(pattern.replacement_template) * 0.001
      survival_bonus = min(pattern.generation * 0.01, 0.1)

      evaluated_fitness =
        (base_fitness + success_bonus + survival_bonus - complexity_penalty)
        |> max(0.0)
        |> min(1.0)

      %{pattern | fitness: evaluated_fitness}
    end)
  end

  defp select_elite(population, count) do
    population
    |> Enum.sort_by(& &1.fitness, :desc)
    |> Enum.take(count)
  end

  defp tournament_select(population, tournament_size) do
    population
    |> Enum.take_random(min(tournament_size, Enum.count(population)))
    |> Enum.max_by(& &1.fitness)
  end

  defp crossover_patterns(parent1, parent2) do
    # Single-point crossover on regex patterns
    # Swap replacement templates
    child1 = %{
      parent1
      | id: generate_pattern_id(),
        replacement_template:
          if(:rand.uniform() < 0.5,
            do: parent1.replacement_template,
            else: parent2.replacement_template
          ),
        generation: max(parent1.generation, parent2.generation) + 1,
        mutations: 0,
        fitness: (parent1.fitness + parent2.fitness) / 2
    }

    child2 = %{
      parent2
      | id: generate_pattern_id(),
        replacement_template:
          if(:rand.uniform() < 0.5,
            do: parent2.replacement_template,
            else: parent1.replacement_template
          ),
        generation: max(parent1.generation, parent2.generation) + 1,
        mutations: 0,
        fitness: (parent1.fitness + parent2.fitness) / 2
    }

    {child1, child2}
  end

  defp maybe_mutate(pattern, mutation_rate) do
    if :rand.uniform() < mutation_rate do
      mutate_pattern(pattern)
    else
      pattern
    end
  end

  defp mutate_pattern(pattern) do
    mutation_type = Enum.random([:template_tweak, :type_shift, :fitness_jitter])

    mutated =
      case mutation_type do
        :template_tweak ->
          # Small modifications to replacement template
          tweaked_template = tweak_template(pattern.replacement_template)
          %{pattern | replacement_template: tweaked_template}

        :type_shift ->
          # Occasionally shift to related pattern type
          new_type = mutate_type(pattern.type)
          %{pattern | type: new_type}

        :fitness_jitter ->
          # Add small random fitness variation
          jitter = (:rand.uniform() - 0.5) * 0.1
          new_fitness = (pattern.fitness + jitter) |> max(0.0) |> min(1.0)
          %{pattern | fitness: new_fitness}
      end

    %{
      mutated
      | id: generate_pattern_id(),
        mutations: pattern.mutations + 1,
        generation: pattern.generation + 1
    }
  end

  defp tweak_template(template) do
    tweaks = [
      # Add whitespace handling
      {~r/\\s\+/, "\\s*"},
      {~r/\\s\*/, "\\s+"},
      # Swap capture group references
      {~r/\\1/, "\\1"},
      {~r/\\2/, "\\2"},
      # Add/remove newline handling
      {~r/\\n/, " "},
      {" ", "\\n"}
    ]

    {pattern, replacement} = Enum.random(tweaks)
    String.replace(template, pattern, replacement, global: false)
  end

  defp mutate_type(current_type) do
    type_neighbors = %{
      empty_check: [:count_comparison, :guard_clause],
      count_comparison: [:empty_check, :enum_optimization],
      reduce_average: [:map_chain, :enum_optimization],
      map_chain: [:reduce_average, :enum_optimization],
      guard_clause: [:empty_check],
      enum_optimization: [:map_chain, :reduce_average]
    }

    neighbors = Map.get(type_neighbors, current_type, [current_type])
    Enum.random(neighbors)
  end

  defp scan_for_opportunities(content, patterns) do
    patterns
    |> Enum.flat_map(fn pattern ->
      case Regex.compile(pattern.original_regex) do
        {:ok, regex} ->
          matches = Regex.scan(regex, content, return: :index)

          Enum.map(matches, fn [{start, length} | _captures] ->
            %{
              pattern_id: pattern.id,
              pattern_type: pattern.type,
              location: %{start: start, length: length},
              original: String.slice(content, start, length),
              suggested_replacement: pattern.replacement_template,
              fitness: pattern.fitness
            }
          end)

        {:error, _} ->
          []
      end
    end)
    |> Enum.sort_by(& &1.fitness, :desc)
  end

  # A cast, not a call: statistics must never turn a successful, verified file
  # write into a crash for the caller. Message ordering between two processes is
  # guaranteed, so a get_stats/0 call issued after this from the same process
  # observes the increment.
  defp record_applications([]), do: :ok

  defp record_applications(pattern_ids) when is_list(pattern_ids) do
    GenServer.cast(__MODULE__, {:record_applications, pattern_ids})
  end

  defp calculate_average_fitness(population) do
    case population do
      [] ->
        0.0

      [_ | _] ->
        total = Enum.reduce(population, 0.0, fn p, acc -> acc + p.fitness end)
        total / Enum.count(population)
    end
  end

  defp calculate_fitness_trend(fitness_history) do
    case fitness_history do
      [] ->
        :stable

      [_] ->
        :stable

      [recent, previous | _] ->
        diff = recent - previous

        cond do
          diff > 0.01 -> :improving
          diff < -0.01 -> :declining
          true -> :stable
        end
    end
  end

  defp calculate_diversity(population) do
    # Measure diversity by unique pattern types and template variations
    unique_types = population |> Enum.map(& &1.type) |> Enum.uniq() |> Enum.count()

    unique_templates =
      population |> Enum.map(& &1.replacement_template) |> Enum.uniq() |> Enum.count()

    population_count = Enum.count(population)
    (unique_types + unique_templates) / (2 * population_count)
  end

  defp count_pattern_types(population) do
    population
    |> Enum.group_by(& &1.type)
    |> Enum.map(fn {type, patterns} -> {type, Enum.count(patterns)} end)
    |> Enum.into(%{})
  end

  defp generate_pattern_id do
    "pattern_#{:crypto.strong_rand_bytes(8) |> Base.encode16() |> String.downcase()}"
  end

  defp schedule_evolution(interval_ms) do
    Process.send_after(self(), :evolution_cycle, interval_ms)
  end
end
