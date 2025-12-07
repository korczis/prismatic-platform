defmodule Mix.Tasks.Mendelize do
  @moduledoc """
  Mendelian genetic algorithm operations for evolutionary code optimization.

  The mendelize command enables biologically-inspired genetic algorithm operations
  for code evolution, pattern optimization, and adaptive system improvement
  across the Prismatic ecosystem.

  ## Actions

    * `breed` - Generate new genetic variants through controlled breeding
    * `mutate` - Apply controlled mutations for variation generation
    * `crossover` - Combine genetic material from successful patterns
    * `select` - Apply selection pressure based on fitness functions
    * `evolve` - Run complete evolutionary cycles with all genetic operations
    * `analyze` - Analyze genetic diversity and evolutionary progress
    * `status` - Show genetic population health and metrics

  ## Usage

      mix mendelize breed quality-functions --population-size 100
      mix mendelize mutate performance-algorithms --mutation-rate 0.15
      mix mendelize crossover optimization-patterns --crossover-rate 0.8
      mix mendelize select high-performers --fitness-threshold 0.95
      mix mendelize evolve --generations 20 --population-size 75
      mix mendelize analyze population-diversity --detailed
      mix mendelize status --detailed

  ## Options

    * `--population-size` - Size of genetic population (default: 50)
    * `--generations` - Number of evolutionary generations (default: 10)
    * `--mutation-rate` - Probability of mutation 0.0-1.0 (default: 0.1)
    * `--crossover-rate` - Probability of crossover 0.0-1.0 (default: 0.7)
    * `--fitness-threshold` - Minimum fitness for selection (default: 0.9)
    * `--elitism` - Number of elite individuals to preserve (default: 5)
    * `--detailed` - Show detailed genetic analysis and metrics
    * `--async` - Use async parallel genetic operations (default: true)
    * `--dry-run` - Preview operations without executing

  """

  use Mix.Task

  require Logger

  @shortdoc "Mendelian genetic algorithm operations for evolutionary code optimization"

  @valid_actions ~w(breed mutate crossover select evolve analyze status)
  @default_scope "platform"

  # Valid genetic scopes for evolution - defined at compile time for safe atom conversion
  @valid_scopes ~w(osint nabla catch societies storage web agents platform all)a

  @impl Mix.Task
  @spec run([String.t()]) :: :ok
  def run(args) do
    # Start essential dependencies only
    with :ok <- Application.start(:logger),
         :ok <- Application.start(:jason),
         {:ok, _} <- Application.ensure_all_started(:telemetry) do
      :ok
    else
      {:error, {:already_started, _}} -> :ok
      # Continue without full application stack
      {:error, _reason} -> :ok
    end

    {opts, positional, _invalid} =
      OptionParser.parse(args,
        switches: [
          population_size: :integer,
          generations: :integer,
          mutation_rate: :float,
          crossover_rate: :float,
          fitness_threshold: :float,
          elitism: :integer,
          detailed: :boolean,
          async: :boolean,
          dry_run: :boolean
        ],
        aliases: [
          p: :population_size,
          g: :generations,
          m: :mutation_rate,
          c: :crossover_rate,
          f: :fitness_threshold,
          e: :elitism,
          d: :detailed,
          a: :async,
          n: :dry_run
        ]
      )

    action = List.first(positional) || "status"
    scope_args = Enum.drop(positional, 1)

    if action not in @valid_actions do
      Mix.shell().error("Invalid action: #{action}")
      Mix.shell().info("Valid actions: #{Enum.join(@valid_actions, ", ")}")
      exit({:shutdown, 1})
    end

    execute_action(action, scope_args, opts)
  end

  @spec execute_action(String.t(), [String.t()], keyword()) :: :ok
  defp execute_action("breed", scope_args, opts) do
    scope = parse_scope(scope_args, opts)
    dry_run = Keyword.get(opts, :dry_run, false)
    population_size = Keyword.get(opts, :population_size, 50)
    async = Keyword.get(opts, :async, true)

    print_header("GENETIC BREEDING")

    if dry_run do
      Mix.shell().info(
        "#{IO.ANSI.yellow()}DRY RUN MODE - No genetic changes will be made#{IO.ANSI.reset()}"
      )
    end

    Mix.shell().info("Scope: #{inspect(scope)}")
    Mix.shell().info("Population Size: #{population_size}")
    Mix.shell().info("Async Mode: #{async}")
    Mix.shell().info("")

    case ensure_genetics_commander_running() do
      {:ok, _pid} ->
        breeding_opts = [
          population_size: population_size,
          async: async,
          dry_run: dry_run
        ]

        Mix.shell().info("#{IO.ANSI.cyan()}Selecting parent genetics...#{IO.ANSI.reset()}")

        case Prismatic.Genetics.Commander.breed(scope, breeding_opts) do
          {:ok, result} ->
            print_breeding_result(result)

          {:error, reason} ->
            Mix.shell().error("Breeding failed: #{inspect(reason)}")
        end

      {:error, reason} ->
        Mix.shell().error("Failed to start Genetics Commander: #{inspect(reason)}")
    end

    :ok
  end

  defp execute_action("mutate", scope_args, opts) do
    scope = parse_scope(scope_args, opts)
    mutation_rate = Keyword.get(opts, :mutation_rate, 0.1)
    dry_run = Keyword.get(opts, :dry_run, false)
    detailed = Keyword.get(opts, :detailed, false)

    print_header("GENETIC MUTATION")

    if dry_run do
      Mix.shell().info("#{IO.ANSI.yellow()}DRY RUN MODE#{IO.ANSI.reset()}")
    end

    Mix.shell().info("Scope: #{inspect(scope)}")
    Mix.shell().info("Mutation Rate: #{Float.round(mutation_rate * 100, 1)}%")
    Mix.shell().info("")

    case ensure_genetics_commander_running() do
      {:ok, _pid} ->
        mutation_opts = [
          mutation_rate: mutation_rate,
          dry_run: dry_run,
          detailed: detailed
        ]

        Mix.shell().info("#{IO.ANSI.cyan()}Applying genetic mutations...#{IO.ANSI.reset()}")

        case Prismatic.Genetics.Commander.mutate(scope, mutation_opts) do
          {:ok, result} ->
            print_mutation_result(result, detailed)

          {:error, reason} ->
            Mix.shell().error("Mutation failed: #{inspect(reason)}")
        end

      {:error, reason} ->
        Mix.shell().error("Failed to start Genetics Commander: #{inspect(reason)}")
    end

    :ok
  end

  defp execute_action("crossover", scope_args, opts) do
    scope = parse_scope(scope_args, opts)
    crossover_rate = Keyword.get(opts, :crossover_rate, 0.7)
    dry_run = Keyword.get(opts, :dry_run, false)

    print_header("GENETIC CROSSOVER")

    if dry_run do
      Mix.shell().info("#{IO.ANSI.yellow()}DRY RUN MODE#{IO.ANSI.reset()}")
    end

    Mix.shell().info("Scope: #{inspect(scope)}")
    Mix.shell().info("Crossover Rate: #{Float.round(crossover_rate * 100, 1)}%")
    Mix.shell().info("")

    case ensure_genetics_commander_running() do
      {:ok, _pid} ->
        crossover_opts = [
          crossover_rate: crossover_rate,
          dry_run: dry_run
        ]

        Mix.shell().info("#{IO.ANSI.cyan()}Performing genetic crossover...#{IO.ANSI.reset()}")

        case Prismatic.Genetics.Commander.crossover(scope, crossover_opts) do
          {:ok, result} ->
            print_crossover_result(result)

          {:error, reason} ->
            Mix.shell().error("Crossover failed: #{inspect(reason)}")
        end

      {:error, reason} ->
        Mix.shell().error("Failed to start Genetics Commander: #{inspect(reason)}")
    end

    :ok
  end

  defp execute_action("select", scope_args, opts) do
    scope = parse_scope(scope_args, opts)
    fitness_threshold = Keyword.get(opts, :fitness_threshold, 0.9)
    elitism = Keyword.get(opts, :elitism, 5)
    dry_run = Keyword.get(opts, :dry_run, false)

    print_header("GENETIC SELECTION")

    if dry_run do
      Mix.shell().info("#{IO.ANSI.yellow()}DRY RUN MODE#{IO.ANSI.reset()}")
    end

    Mix.shell().info("Scope: #{inspect(scope)}")
    Mix.shell().info("Fitness Threshold: #{Float.round(fitness_threshold * 100, 1)}%")
    Mix.shell().info("Elitism: #{elitism} individuals")
    Mix.shell().info("")

    case ensure_genetics_commander_running() do
      {:ok, _pid} ->
        selection_opts = [
          fitness_threshold: fitness_threshold,
          elitism: elitism,
          dry_run: dry_run
        ]

        Mix.shell().info("#{IO.ANSI.cyan()}Applying selection pressure...#{IO.ANSI.reset()}")

        case Prismatic.Genetics.Commander.select(scope, selection_opts) do
          {:ok, result} ->
            print_selection_result(result)

          {:error, reason} ->
            Mix.shell().error("Selection failed: #{inspect(reason)}")
        end

      {:error, reason} ->
        Mix.shell().error("Failed to start Genetics Commander: #{inspect(reason)}")
    end

    :ok
  end

  defp execute_action("evolve", _scope_args, opts) do
    generations = Keyword.get(opts, :generations, 10)
    population_size = Keyword.get(opts, :population_size, 50)
    mutation_rate = Keyword.get(opts, :mutation_rate, 0.1)
    crossover_rate = Keyword.get(opts, :crossover_rate, 0.7)
    elitism = Keyword.get(opts, :elitism, 5)
    dry_run = Keyword.get(opts, :dry_run, false)

    print_header("GENETIC EVOLUTION")

    if dry_run do
      Mix.shell().info("#{IO.ANSI.yellow()}DRY RUN MODE#{IO.ANSI.reset()}")
    end

    Mix.shell().info("Generations: #{generations}")
    Mix.shell().info("Population Size: #{population_size}")
    Mix.shell().info("Mutation Rate: #{Float.round(mutation_rate * 100, 1)}%")
    Mix.shell().info("Crossover Rate: #{Float.round(crossover_rate * 100, 1)}%")
    Mix.shell().info("Elitism: #{elitism}")
    Mix.shell().info("")

    case ensure_genetics_commander_running() do
      {:ok, _pid} ->
        evolution_opts = [
          generations: generations,
          population_size: population_size,
          mutation_rate: mutation_rate,
          crossover_rate: crossover_rate,
          elitism: elitism,
          dry_run: dry_run
        ]

        Mix.shell().info("#{IO.ANSI.cyan()}Starting evolutionary process...#{IO.ANSI.reset()}")

        case Prismatic.Genetics.Commander.evolve(evolution_opts) do
          {:ok, result} ->
            print_evolution_result(result)

          {:error, reason} ->
            Mix.shell().error("Evolution failed: #{inspect(reason)}")
        end

      {:error, reason} ->
        Mix.shell().error("Failed to start Genetics Commander: #{inspect(reason)}")
    end

    :ok
  end

  defp execute_action("analyze", scope_args, opts) do
    scope = parse_scope(scope_args, opts)
    detailed = Keyword.get(opts, :detailed, false)

    print_header("GENETIC ANALYSIS")

    Mix.shell().info("Scope: #{inspect(scope)}")
    Mix.shell().info("")

    case ensure_genetics_commander_running() do
      {:ok, _pid} ->
        analysis_opts = [
          scope: scope,
          detailed: detailed
        ]

        Mix.shell().info("#{IO.ANSI.cyan()}Analyzing genetic population...#{IO.ANSI.reset()}")

        case Prismatic.Genetics.Commander.analyze(analysis_opts) do
          {:ok, result} ->
            print_analysis_result(result, detailed)

          {:error, reason} ->
            Mix.shell().error("Analysis failed: #{inspect(reason)}")
        end

      {:error, reason} ->
        Mix.shell().error("Failed to start Genetics Commander: #{inspect(reason)}")
    end

    :ok
  end

  defp execute_action("status", _scope_args, opts) do
    detailed = Keyword.get(opts, :detailed, false)

    print_header("GENETIC POPULATION STATUS")

    case ensure_genetics_commander_running() do
      {:ok, _pid} ->
        case Prismatic.Genetics.Commander.get_population_health() do
          {:ok, health} ->
            print_status(health, detailed)

          {:error, reason} ->
            Mix.shell().error("Status check failed: #{inspect(reason)}")
        end

      {:error, reason} ->
        # Even if Commander is not running, show basic status
        Mix.shell().info("#{IO.ANSI.yellow()}Genetics Commander not running#{IO.ANSI.reset()}")
        Mix.shell().info("Run 'mix mendelize status' after starting the server")
        Mix.shell().info("")
        Mix.shell().info("Error: #{inspect(reason)}")
    end

    :ok
  end

  # Helper functions

  # ARCHER SUPREME: Safe scope atom conversion using whitelist (memory safety)
  @spec parse_scope([String.t()], keyword()) :: atom() | [atom()] | String.t()
  defp parse_scope([], opts) do
    scope_string = Keyword.get(opts, :scope, @default_scope)
    safe_scope_atom(scope_string)
  end

  defp parse_scope([single], _opts) when is_binary(single) do
    if String.contains?(single, ",") do
      single
      |> String.split(",")
      |> Enum.map(&String.trim/1)
      |> Enum.map(&safe_scope_atom/1)
    else
      safe_scope_atom(single)
    end
  end

  defp parse_scope(multiple, _opts) when is_list(multiple) do
    Enum.map(multiple, &safe_scope_atom/1)
  end

  # Convert string to scope atom using whitelist
  defp safe_scope_atom(scope) when is_atom(scope), do: scope

  defp safe_scope_atom(scope) when is_binary(scope) do
    case Enum.find(@valid_scopes, fn s -> Atom.to_string(s) == scope end) do
      nil -> raise "Invalid scope: #{scope}. Valid scopes: #{inspect(@valid_scopes)}"
      atom -> atom
    end
  end

  @spec ensure_genetics_commander_running() :: {:ok, pid()} | {:error, term()}
  defp ensure_genetics_commander_running do
    case Process.whereis(Prismatic.Genetics.Commander) do
      nil ->
        # Try to start the Commander
        case Prismatic.Genetics.Commander.start_link([]) do
          {:ok, pid} -> {:ok, pid}
          {:error, {:already_started, pid}} -> {:ok, pid}
          error -> error
        end

      pid ->
        {:ok, pid}
    end
  end

  @spec print_header(String.t()) :: :ok
  defp print_header(title) do
    Mix.shell().info("""
    #{IO.ANSI.cyan()}================================================================#{IO.ANSI.reset()}
    #{IO.ANSI.magenta()}#{title}#{IO.ANSI.reset()}
    #{IO.ANSI.cyan()}================================================================#{IO.ANSI.reset()}
    """)
  end

  @spec print_breeding_result(map()) :: :ok
  defp print_breeding_result(result) do
    Mix.shell().info("""

    #{IO.ANSI.green()}BREEDING COMPLETE#{IO.ANSI.reset()}

    #{IO.ANSI.blue()}Parent Selection:#{IO.ANSI.reset()}
      Elite Parents: #{Map.get(result, :elite_parents, 0)}
      Selection Method: #{Map.get(result, :selection_method, "Tournament")}
      Breeding Pool: #{Map.get(result, :breeding_pool_size, 0)} individuals

    #{IO.ANSI.blue()}Breeding Operations:#{IO.ANSI.reset()}
      Crossover Events: #{Map.get(result, :crossover_events, 0)}
      Mutation Events: #{Map.get(result, :mutation_events, 0)}
      Total Offspring: #{Map.get(result, :offspring_count, 0)}

    #{IO.ANSI.blue()}Offspring Quality:#{IO.ANSI.reset()}
      Fitness > Parents: #{Map.get(result, :improved_offspring, 0)} (#{Float.round(Map.get(result, :improvement_rate, 0.0) * 100, 1)}%)
      Novel Patterns: #{Map.get(result, :novel_patterns, 0)}
      Average Fitness: #{Float.round(Map.get(result, :avg_fitness, 0.0), 3)}

    #{IO.ANSI.blue()}Duration:#{IO.ANSI.reset()} #{Map.get(result, :duration_ms, 0)}ms
    """)

    :ok
  end

  @spec print_mutation_result(map(), boolean()) :: :ok
  defp print_mutation_result(result, detailed) do
    Mix.shell().info("""

    #{IO.ANSI.green()}MUTATION COMPLETE#{IO.ANSI.reset()}

    #{IO.ANSI.blue()}Mutation Summary:#{IO.ANSI.reset()}
      Point Mutations: #{Map.get(result, :point_mutations, 0)}
      Insertion Mutations: #{Map.get(result, :insertion_mutations, 0)}
      Deletion Mutations: #{Map.get(result, :deletion_mutations, 0)}
      Inversion Mutations: #{Map.get(result, :inversion_mutations, 0)}

    #{IO.ANSI.blue()}Impact Analysis:#{IO.ANSI.reset()}
      Beneficial Mutations: #{Map.get(result, :beneficial_mutations, 0)}
      Neutral Mutations: #{Map.get(result, :neutral_mutations, 0)}
      Detrimental Mutations: #{Map.get(result, :detrimental_mutations, 0)}
      Success Rate: #{Float.round(Map.get(result, :success_rate, 0.0) * 100, 1)}%

    #{IO.ANSI.blue()}Fitness Impact:#{IO.ANSI.reset()} #{format_fitness_change(Map.get(result, :fitness_change, 0.0))}
    """)

    if detailed do
      mutations = Map.get(result, :mutation_details, [])

      if length(mutations) > 0 do
        Mix.shell().info("#{IO.ANSI.blue()}Mutation Details:#{IO.ANSI.reset()}")

        Enum.with_index(mutations, 1)
        # Show only first 10
        |> Enum.take(10)
        |> Enum.each(fn {mutation, idx} ->
          Mix.shell().info(
            "  #{idx}. #{mutation.type} on #{mutation.gene_id}: #{format_fitness_change(mutation.fitness_impact)}"
          )
        end)

        if length(mutations) > 10 do
          Mix.shell().info("  ... and #{length(mutations) - 10} more mutations")
        end
      end
    end

    :ok
  end

  @spec print_crossover_result(map()) :: :ok
  defp print_crossover_result(result) do
    Mix.shell().info("""

    #{IO.ANSI.green()}CROSSOVER COMPLETE#{IO.ANSI.reset()}

    #{IO.ANSI.blue()}Crossover Operations:#{IO.ANSI.reset()}
      Single-point: #{Map.get(result, :single_point, 0)}
      Multi-point: #{Map.get(result, :multi_point, 0)}
      Uniform: #{Map.get(result, :uniform, 0)}
      Total Events: #{Map.get(result, :total_crossovers, 0)}

    #{IO.ANSI.blue()}Recombination Results:#{IO.ANSI.reset()}
      Successful Crossovers: #{Map.get(result, :successful_crossovers, 0)}
      Novel Combinations: #{Map.get(result, :novel_combinations, 0)}
      Average Offspring Fitness: #{Float.round(Map.get(result, :avg_offspring_fitness, 0.0), 3)}

    #{IO.ANSI.blue()}Genetic Diversity:#{IO.ANSI.reset()} #{format_diversity_change(Map.get(result, :diversity_change, 0.0))}
    """)

    :ok
  end

  @spec print_selection_result(map()) :: :ok
  defp print_selection_result(result) do
    Mix.shell().info("""

    #{IO.ANSI.green()}SELECTION COMPLETE#{IO.ANSI.reset()}

    #{IO.ANSI.blue()}Selection Pressure:#{IO.ANSI.reset()}
      Individuals Evaluated: #{Map.get(result, :individuals_evaluated, 0)}
      Survivors: #{Map.get(result, :survivors, 0)}
      Selection Intensity: #{Float.round(Map.get(result, :selection_intensity, 0.0), 2)}

    #{IO.ANSI.blue()}Fitness Distribution:#{IO.ANSI.reset()}
      Min Fitness: #{Float.round(Map.get(result, :min_fitness, 0.0), 3)}
      Max Fitness: #{Float.round(Map.get(result, :max_fitness, 0.0), 3)}
      Mean Fitness: #{Float.round(Map.get(result, :mean_fitness, 0.0), 3)}

    #{IO.ANSI.blue()}Elite Preservation:#{IO.ANSI.reset()}
      Elite Individuals: #{Map.get(result, :elite_count, 0)}
      Elite Avg Fitness: #{Float.round(Map.get(result, :elite_avg_fitness, 0.0), 3)}
    """)

    :ok
  end

  @spec print_evolution_result(map()) :: :ok
  defp print_evolution_result(result) do
    generations = Map.get(result, :generations_completed, 0)

    Mix.shell().info("""

    #{IO.ANSI.green()}EVOLUTION COMPLETE#{IO.ANSI.reset()}

    #{IO.ANSI.blue()}Evolution Summary:#{IO.ANSI.reset()}
      Generations Completed: #{generations}
      Population Size: #{Map.get(result, :population_size, 0)}
      Total Individuals Evaluated: #{Map.get(result, :total_evaluations, 0)}

    #{IO.ANSI.blue()}Fitness Progress:#{IO.ANSI.reset()}
      Initial Best Fitness: #{Float.round(Map.get(result, :initial_best_fitness, 0.0), 3)}
      Final Best Fitness: #{Float.round(Map.get(result, :final_best_fitness, 0.0), 3)}
      Improvement: #{format_fitness_change(Map.get(result, :fitness_improvement, 0.0))}

    #{IO.ANSI.blue()}Population Health:#{IO.ANSI.reset()}
      Genetic Diversity: #{Float.round(Map.get(result, :final_diversity, 0.0), 2)}
      Convergence: #{format_convergence_status(Map.get(result, :convergence_status, :unknown))}

    #{IO.ANSI.blue()}Duration:#{IO.ANSI.reset()} #{Map.get(result, :duration_ms, 0)}ms
    """)

    :ok
  end

  @spec print_analysis_result(map(), boolean()) :: :ok
  defp print_analysis_result(result, detailed) do
    Mix.shell().info("""

    #{IO.ANSI.green()}GENETIC ANALYSIS COMPLETE#{IO.ANSI.reset()}

    #{IO.ANSI.blue()}Population Overview:#{IO.ANSI.reset()}
      Population Size: #{Map.get(result, :population_size, 0)}
      Genetic Diversity Index: #{Float.round(Map.get(result, :diversity_index, 0.0), 2)}
      Average Fitness: #{Float.round(Map.get(result, :avg_fitness, 0.0), 3)}

    #{IO.ANSI.blue()}Fitness Landscape:#{IO.ANSI.reset()}
      Fitness Range: #{Float.round(Map.get(result, :min_fitness, 0.0), 2)} - #{Float.round(Map.get(result, :max_fitness, 0.0), 2)}
      Standard Deviation: #{Float.round(Map.get(result, :fitness_std, 0.0), 3)}
      Modal Fitness: #{Float.round(Map.get(result, :modal_fitness, 0.0), 3)}
    """)

    if detailed do
      hotspots = Map.get(result, :genetic_hotspots, [])

      if length(hotspots) > 0 do
        Mix.shell().info("#{IO.ANSI.blue()}Genetic Hotspots:#{IO.ANSI.reset()}")

        Enum.with_index(hotspots, 1)
        |> Enum.each(fn {hotspot, idx} ->
          Mix.shell().info("""
            #{idx}. #{hotspot.name}
               Fitness Impact: +#{Float.round(hotspot.fitness_impact * 100, 1)}%
               Prevalence: #{Float.round(hotspot.prevalence * 100, 1)}% of population
          """)
        end)
      end

      lineages = Map.get(result, :lineage_analysis, %{})

      Mix.shell().info("""

      #{IO.ANSI.blue()}Evolutionary Pressure:#{IO.ANSI.reset()}
        Selection Intensity: #{Float.round(Map.get(lineages, :selection_intensity, 0.0), 2)}
        Mutation Load: #{Float.round(Map.get(lineages, :mutation_load, 0.0), 2)}
        Genetic Drift: #{format_genetic_drift(Map.get(lineages, :genetic_drift, :minimal))}
      """)
    end

    :ok
  end

  @spec print_status(map(), boolean()) :: :ok
  defp print_status(health, detailed) do
    overall = Map.get(health, :overall_health, 0.0)
    component_health = Map.get(health, :component_health, %{})

    Mix.shell().info("""
    #{IO.ANSI.blue()}Population Health:#{IO.ANSI.reset()} #{format_health_score(overall)}

    #{IO.ANSI.blue()}Component Health:#{IO.ANSI.reset()}
      Genetic Pool: #{format_component_status(Map.get(component_health, :genetic_pool, :unknown))}
      Breeding System: #{format_component_status(Map.get(component_health, :breeding_system, :unknown))}
      Mutation Engine: #{format_component_status(Map.get(component_health, :mutation_engine, :unknown))}
      Selection Process: #{format_component_status(Map.get(component_health, :selection_process, :unknown))}
      Fitness Evaluator: #{format_component_status(Map.get(component_health, :fitness_evaluator, :unknown))}
    """)

    if detailed do
      genetics_status = Map.get(health, :genetics_status, %{})
      recommendations = Map.get(health, :recommendations, [])

      Mix.shell().info("""
      #{IO.ANSI.blue()}Genetic Status:#{IO.ANSI.reset()}
        Active Generations: #{Map.get(genetics_status, :active_generations, 0)}
        Last Evolution: #{Map.get(genetics_status, :last_evolution, "Never")}
        Population Diversity: #{Float.round(Map.get(genetics_status, :diversity, 0.0), 2)}
      """)

      if length(recommendations) > 0 do
        Mix.shell().info("#{IO.ANSI.blue()}Recommendations:#{IO.ANSI.reset()}")

        Enum.each(recommendations, fn rec ->
          Mix.shell().info("  - #{rec}")
        end)
      end
    end

    :ok
  end

  # Formatting helpers

  @spec format_health_score(float()) :: String.t()
  defp format_health_score(score) when is_float(score) do
    percentage = Float.round(score * 100, 1)

    color =
      cond do
        percentage >= 90 -> IO.ANSI.green()
        percentage >= 70 -> IO.ANSI.yellow()
        true -> IO.ANSI.red()
      end

    "#{color}#{percentage}%#{IO.ANSI.reset()}"
  end

  defp format_health_score(_), do: "#{IO.ANSI.yellow()}N/A#{IO.ANSI.reset()}"

  @spec format_component_status(atom()) :: String.t()
  defp format_component_status(:healthy), do: "#{IO.ANSI.green()}HEALTHY#{IO.ANSI.reset()}"
  defp format_component_status(:degraded), do: "#{IO.ANSI.yellow()}DEGRADED#{IO.ANSI.reset()}"
  defp format_component_status(:unhealthy), do: "#{IO.ANSI.red()}UNHEALTHY#{IO.ANSI.reset()}"
  defp format_component_status(_), do: "#{IO.ANSI.cyan()}UNKNOWN#{IO.ANSI.reset()}"

  @spec format_fitness_change(float()) :: String.t()
  defp format_fitness_change(change) when change > 0 do
    "#{IO.ANSI.green()}+#{Float.round(change * 100, 1)}%#{IO.ANSI.reset()}"
  end

  defp format_fitness_change(change) when change < 0 do
    "#{IO.ANSI.red()}#{Float.round(change * 100, 1)}%#{IO.ANSI.reset()}"
  end

  defp format_fitness_change(_), do: "#{IO.ANSI.yellow()}0.0%#{IO.ANSI.reset()}"

  @spec format_diversity_change(float()) :: String.t()
  defp format_diversity_change(change) when change > 0 do
    "#{IO.ANSI.green()}+#{Float.round(change * 100, 1)}% increased#{IO.ANSI.reset()}"
  end

  defp format_diversity_change(change) when change < 0 do
    "#{IO.ANSI.yellow()}#{Float.round(change * 100, 1)}% decreased#{IO.ANSI.reset()}"
  end

  defp format_diversity_change(_), do: "#{IO.ANSI.cyan()}stable#{IO.ANSI.reset()}"

  @spec format_convergence_status(atom()) :: String.t()
  defp format_convergence_status(:converged), do: "#{IO.ANSI.green()}CONVERGED#{IO.ANSI.reset()}"

  defp format_convergence_status(:converging),
    do: "#{IO.ANSI.yellow()}CONVERGING#{IO.ANSI.reset()}"

  defp format_convergence_status(:diverging), do: "#{IO.ANSI.red()}DIVERGING#{IO.ANSI.reset()}"
  defp format_convergence_status(_), do: "#{IO.ANSI.cyan()}STABLE#{IO.ANSI.reset()}"

  @spec format_genetic_drift(atom()) :: String.t()
  defp format_genetic_drift(:minimal), do: "#{IO.ANSI.green()}Minimal#{IO.ANSI.reset()}"
  defp format_genetic_drift(:moderate), do: "#{IO.ANSI.yellow()}Moderate#{IO.ANSI.reset()}"
  defp format_genetic_drift(:high), do: "#{IO.ANSI.red()}High#{IO.ANSI.reset()}"
  defp format_genetic_drift(_), do: "#{IO.ANSI.cyan()}Unknown#{IO.ANSI.reset()}"
end
