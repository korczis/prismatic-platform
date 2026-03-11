defmodule Mix.Tasks.EvolvePatterns do
  @moduledoc """
  Autonomous Pattern Evolution - Genetic Algorithm-based code optimization.

  This task uses genetic algorithms to evolve and apply optimization patterns
  across the codebase. It discovers novel patterns through crossover and mutation,
  then applies high-fitness patterns while maintaining 100/100 quality score.

  ## Usage

      # Scan codebase for optimization opportunities
      mix evolve_patterns --scan

      # Run evolution cycle (discover new patterns)
      mix evolve_patterns --evolve

      # Apply evolved patterns to codebase
      mix evolve_patterns --apply

      # Full cycle: evolve then apply
      mix evolve_patterns --full

      # Apply to specific file
      mix evolve_patterns --apply --file apps/prismatic/lib/prismatic/example.ex

      # Apply to specific directory
      mix evolve_patterns --apply --dir apps/prismatic/lib

      # Show evolution statistics
      mix evolve_patterns --stats

  ## Options

      --scan          Scan for optimization opportunities without changes
      --evolve        Run genetic evolution cycle
      --apply         Apply evolved patterns to codebase
      --full          Run evolution cycle then apply patterns
      --file PATH     Apply to specific file
      --dir PATH      Apply to specific directory
      --stats         Show evolution engine statistics
      --limit N       Limit files to process (default: 50)
      --min-fitness N Minimum pattern fitness to apply (default: 0.7)
      --verbose       Enable verbose output

  ## Examples

      # Quick scan to see opportunities
      mix evolve_patterns --scan --limit 20

      # Full evolution cycle with application
      mix evolve_patterns --full --limit 30

      # Conservative application (high fitness only)
      mix evolve_patterns --apply --min-fitness 0.9 --verbose
  """

  use Mix.Task

  @shortdoc "Autonomous Pattern Evolution using genetic algorithms"

  @impl Mix.Task
  def run(args) do
    {opts, _args, _invalid} =
      OptionParser.parse(args,
        switches: [
          scan: :boolean,
          evolve: :boolean,
          apply: :boolean,
          full: :boolean,
          file: :string,
          dir: :string,
          stats: :boolean,
          limit: :integer,
          min_fitness: :float,
          verbose: :boolean
        ],
        aliases: [
          s: :scan,
          e: :evolve,
          a: :apply,
          f: :file,
          d: :dir,
          l: :limit,
          v: :verbose
        ]
      )

    # Start required applications
    Mix.Task.run("app.start", [])

    # Start the pattern evolution engine if not running
    ensure_engine_started()

    cond do
      Map.get(opts, :stats) ->
        show_stats()

      Map.get(opts, :scan) ->
        run_scan(opts)

      Map.get(opts, :evolve) ->
        run_evolve(opts)

      Map.get(opts, :apply) ->
        run_apply(opts)

      Map.get(opts, :full) ->
        run_full_cycle(opts)

      true ->
        show_help()
    end
  end

  defp ensure_engine_started do
    case Process.whereis(Prismatic.Evolution.PatternEvolutionEngine) do
      nil ->
        {:ok, _pid} = Prismatic.Evolution.PatternEvolutionEngine.start_link([])
        Mix.shell().info("Pattern Evolution Engine started")

      _pid ->
        :ok
    end
  end

  defp show_stats do
    stats = Prismatic.Evolution.PatternEvolutionEngine.get_stats()

    Mix.shell().info("""

    ============================================================
    PATTERN EVOLUTION ENGINE STATISTICS
    ============================================================

    Generation:           #{stats.generation}
    Population Size:      #{stats.population_size}
    Best Patterns:        #{stats.best_pattern_count}
    Average Fitness:      #{Float.round(stats.average_fitness, 4)}
    Best Fitness:         #{Float.round(stats.best_fitness, 4)}
    Fitness Trend:        #{stats.fitness_trend}
    Uptime (seconds):     #{stats.uptime_seconds}
    Status:               #{stats.status}

    Pattern Type Distribution:
    #{format_pattern_types(stats.pattern_types)}

    ============================================================
    """)
  end

  defp run_scan(opts) do
    limit = Keyword.get(opts, :limit, 100)
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("\nScanning codebase for optimization opportunities (limit: #{limit})...")

    case Prismatic.Evolution.AutonomousPatternApplicator.scan_codebase(limit: limit) do
      {:ok, opportunities} ->
        Mix.shell().info("\nFound #{Enum.count(opportunities)} optimization opportunities:\n")

        opportunities
        |> Enum.take(if(verbose, do: 50, else: 20))
        |> Enum.with_index(1)
        |> Enum.each(fn {opp, index} ->
          file_name = Path.basename(opp.file)
          fitness = Float.round(opp.fitness, 3)

          Mix.shell().info("  #{index}. [#{opp.pattern_type}] #{file_name} (fitness: #{fitness})")

          if verbose do
            Mix.shell().info("     Original: #{String.slice(opp.original, 0, 60)}...")
          end
        end)

        opportunities_count = Enum.count(opportunities)

        if opportunities_count > 20 and not verbose do
          Mix.shell().info(
            "\n  ... and #{opportunities_count - 20} more (use --verbose to see all)"
          )
        end

        # Summary by type
        type_summary =
          opportunities
          |> Enum.group_by(& &1.pattern_type)
          |> Enum.map(fn {type, opps} -> {type, Enum.count(opps)} end)
          |> Enum.sort_by(&elem(&1, 1), :desc)

        Mix.shell().info("\nSummary by Pattern Type:")

        Enum.each(type_summary, fn {type, count} ->
          Mix.shell().info("  #{type}: #{count} opportunities")
        end)

      {:error, reason} ->
        Mix.shell().error("Scan failed: #{inspect(reason)}")
    end
  end

  defp run_evolve(opts) do
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("\nRunning genetic evolution cycle...")

    case Prismatic.Evolution.PatternEvolutionEngine.evolve() do
      {:ok, stats} ->
        Mix.shell().info("""

        Evolution Cycle Complete!
        --------------------------
        Generation:          #{stats.generation}
        Elite Preserved:     #{stats.elite_preserved}
        Offspring Created:   #{stats.offspring_created}
        Avg Fitness Before:  #{Float.round(stats.avg_fitness_before, 4)}
        Avg Fitness After:   #{Float.round(stats.avg_fitness_after, 4)}
        Best Fitness:        #{Float.round(stats.best_fitness, 4)}
        Diversity Index:     #{Float.round(stats.diversity, 4)}
        """)

        if verbose do
          {:ok, best} = Prismatic.Evolution.PatternEvolutionEngine.get_best_patterns(5)

          Mix.shell().info("Top 5 Evolved Patterns:")

          Enum.with_index(best, 1)
          |> Enum.each(fn {pattern, i} ->
            Mix.shell().info("""
              #{i}. [#{pattern.type}] Fitness: #{Float.round(pattern.fitness, 3)}
                 Gen: #{pattern.generation}, Mutations: #{pattern.mutations}
                 Regex: #{String.slice(pattern.original_regex, 0, 50)}...
            """)
          end)
        end

      {:error, reason} ->
        Mix.shell().error("Evolution failed: #{inspect(reason)}")
    end
  end

  defp run_apply(opts) do
    limit = Keyword.get(opts, :limit, 50)
    min_fitness = Keyword.get(opts, :min_fitness, 0.7)
    verbose = Keyword.get(opts, :verbose, false)

    cond do
      Map.get(opts, :file) ->
        apply_to_file(Map.get(opts, :file), min_fitness, verbose)

      Map.get(opts, :dir) ->
        apply_to_directory(Map.get(opts, :dir), limit, min_fitness, verbose)

      true ->
        apply_to_codebase(limit, min_fitness, verbose)
    end
  end

  defp apply_to_file(file_path, min_fitness, verbose) do
    Mix.shell().info("\nApplying patterns to #{file_path}...")

    case Prismatic.Evolution.AutonomousPatternApplicator.apply_to_file(
           file_path,
           min_fitness: min_fitness
         ) do
      {:ok, result} ->
        Mix.shell().info("""

        Application Complete!
        ----------------------
        File:              #{result.file}
        Patterns Applied:  #{result.patterns_applied}
        Quality Preserved: #{result.quality_preserved}
        Elapsed:           #{result.elapsed_ms}ms
        """)

        if verbose and result.patterns_applied > 0 do
          Mix.shell().info("Optimizations Applied:")

          Enum.each(result.optimizations, fn opt ->
            Mix.shell().info("  - [#{opt.pattern_type}] fitness: #{Float.round(opt.fitness, 3)}")
          end)
        end

      {:error, reason} ->
        Mix.shell().error("Application failed: #{inspect(reason)}")
    end
  end

  defp apply_to_directory(dir_path, limit, min_fitness, verbose) do
    Mix.shell().info("\nApplying patterns to #{dir_path} (limit: #{limit})...")

    case Prismatic.Evolution.AutonomousPatternApplicator.apply_to_directory(
           dir_path,
           limit: limit,
           min_fitness: min_fitness
         ) do
      {:ok, results} ->
        total_applied = Enum.reduce(results, 0, fn r, acc -> acc + r.patterns_applied end)
        files_modified = Enum.count(results, fn r -> r.patterns_applied > 0 end)

        Mix.shell().info("""

        Application Complete!
        ----------------------
        Files Processed:   #{Enum.count(results)}
        Files Modified:    #{files_modified}
        Patterns Applied:  #{total_applied}
        """)

        if verbose do
          results
          |> Enum.filter(fn r -> r.patterns_applied > 0 end)
          |> Enum.each(fn r ->
            Mix.shell().info("  #{Path.basename(r.file)}: #{r.patterns_applied} patterns")
          end)
        end

      {:error, reason} ->
        Mix.shell().error("Application failed: #{inspect(reason)}")
    end
  end

  defp apply_to_codebase(limit, min_fitness, verbose) do
    Mix.shell().info(
      "\nApplying patterns to codebase (limit: #{limit}, min_fitness: #{min_fitness})..."
    )

    {:ok, summary} =
      Prismatic.Evolution.AutonomousPatternApplicator.apply_to_codebase(
        limit: limit,
        min_fitness: min_fitness
      )

    Mix.shell().info("""

    Codebase Application Complete!
    --------------------------------
    Files Processed:       #{summary.files_processed}
    Total Patterns Applied: #{summary.total_patterns_applied}
    Apps Covered:          #{summary.apps_covered}
    Quality Status:        #{summary.quality_status}
    """)

    if verbose and summary.total_patterns_applied > 0 do
      Mix.shell().info("Modified Files:")

      summary.results
      |> Enum.filter(fn r -> r.patterns_applied > 0 end)
      |> Enum.take(20)
      |> Enum.each(fn r ->
        Mix.shell().info("  #{Path.basename(r.file)}: #{r.patterns_applied} patterns")
      end)
    end
  end

  defp run_full_cycle(opts) do
    Mix.shell().info("\n======== FULL EVOLUTION CYCLE ========\n")

    # Step 1: Evolution
    Mix.shell().info("Step 1/2: Running genetic evolution...")
    run_evolve(opts)

    # Step 2: Application
    Mix.shell().info("\nStep 2/2: Applying evolved patterns...")
    run_apply(opts)

    Mix.shell().info("\n======== CYCLE COMPLETE ========\n")
  end

  defp format_pattern_types(types) do
    types
    |> Enum.map(fn {type, count} -> "      #{type}: #{count}" end)
    |> Enum.join("\n")
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end
end
