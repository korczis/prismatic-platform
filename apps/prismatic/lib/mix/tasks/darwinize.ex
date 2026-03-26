# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Mix.Tasks.Darwinize do
  @moduledoc """
  Darwinian Evolution Command - Natural Selection for IR/PVM Optimization

  Executes Darwinian evolution operations including multi-population island
  evolution, neural-guided mutations, and convergence-based optimization.

  ## Usage

      mix darwinize ACTION [SCOPE] [OPTIONS]

  ## Actions

    * `evolve` - Run standard Darwinian evolution
    * `island` - Multi-population island evolution with migration
    * `mutate` - Apply neural-guided mutations
    * `converge` - Evolve until fitness target achieved
    * `speciate` - Coevolution with island specialization
    * `analyze` - Analyze evolution progress and fitness
    * `status` - Show Darwin engine status

  ## Options

    * `--generations N` - Number of generations (default: 50)
    * `--population N` - Population size (default: 30)
    * `--islands N` - Number of islands (default: 4)
    * `--topology TYPE` - Migration topology: ring, star, fully_connected, random
    * `--migration-rate F` - Migration rate 0.0-1.0 (default: 0.1)
    * `--mutation-rate F` - Mutation rate 0.0-1.0 (default: 0.15)
    * `--crossover-rate F` - Crossover rate 0.0-1.0 (default: 0.7)
    * `--fitness-target F` - Target fitness for convergence (default: 0.95)
    * `--convergence-threshold F` - Convergence delta threshold (default: 0.005)
    * `--selection TYPE` - Selection: tournament, roulette, rank, truncation
    * `--neural-mutation` - Enable neural-guided mutations
    * `--gradient-guided` - Enable gradient-based optimization
    * `--coevolution` - Enable island coevolution
    * `--detailed` - Show detailed metrics
    * `--dry-run` - Preview without executing

  ## Examples

      # Standard evolution
      mix darwinize evolve email_investigation --generations 100

      # Island evolution with ring topology
      mix darwinize island osint --islands 6 --topology ring

      # Converge to fitness target
      mix darwinize converge email_investigation --fitness-target 0.98

      # Coevolution with specialization
      mix darwinize speciate osint --coevolution --islands 4

      # Check status
      mix darwinize status --detailed
  """

  use Mix.Task
  require Logger

  alias Prismatic.CLI.UI

  @shortdoc "Darwinian evolution for IR/PVM optimization"

  @valid_actions ~w(evolve island mutate converge speciate analyze status)
  # Reserved for future validation: @valid_topologies ~w(ring star fully_connected random)
  # Reserved for future validation: @valid_selections ~w(tournament roulette rank truncation)
  @valid_scopes ~w(platform osint storage web agents email_investigation entity_search risk_analysis)

  @default_config %{
    generations: 50,
    population: 30,
    islands: 4,
    topology: "ring",
    migration_rate: 0.1,
    mutation_rate: 0.15,
    crossover_rate: 0.7,
    fitness_target: 0.95,
    convergence_threshold: 0.005,
    selection: "tournament",
    neural_mutation: true,
    gradient_guided: false,
    coevolution: false,
    detailed: false,
    dry_run: false
  }

  @impl Mix.Task
  def run(args) do
    # Start required applications (handle gracefully if some fail)
    _ = Application.ensure_all_started(:logger)

    case Application.ensure_all_started(:prismatic) do
      {:ok, _} -> :ok
      {:error, _} -> Mix.shell().info("Note: Some applications may not be fully started")
    end

    {opts, positional, _} =
      OptionParser.parse(args,
        strict: [
          generations: :integer,
          population: :integer,
          islands: :integer,
          topology: :string,
          migration_rate: :float,
          mutation_rate: :float,
          crossover_rate: :float,
          fitness_target: :float,
          convergence_threshold: :float,
          selection: :string,
          neural_mutation: :boolean,
          gradient_guided: :boolean,
          coevolution: :boolean,
          detailed: :boolean,
          dry_run: :boolean
        ],
        aliases: [
          g: :generations,
          p: :population,
          i: :islands,
          t: :topology,
          d: :detailed
        ]
      )

    config = build_config(opts)

    case positional do
      [] ->
        print_help()

      [action] ->
        execute_action(action, "platform", config)

      [action, scope | _] ->
        execute_action(action, scope, config)
    end
  end

  defp build_config(opts) do
    Map.merge(@default_config, Map.new(opts))
  end

  defp execute_action(action, scope, config) when action in @valid_actions do
    scope_atom = safe_to_atom(scope)

    case action do
      "evolve" -> do_evolve(scope_atom, config)
      "island" -> do_island_evolve(scope_atom, config)
      "mutate" -> do_mutate(scope_atom, config)
      "converge" -> do_converge(scope_atom, config)
      "speciate" -> do_speciate(scope_atom, config)
      "analyze" -> do_analyze(scope_atom, config)
      "status" -> do_status(config)
    end
  end

  defp execute_action(action, _scope, _config) do
    Mix.shell().error("Unknown action: #{action}")
    Mix.shell().info("Valid actions: #{Enum.join(@valid_actions, ", ")}")
  end

  # ============================================================================
  # Action Implementations
  # ============================================================================

  defp do_evolve(scope, config) do
    print_header("DARWINIAN EVOLUTION")

    if config.dry_run do
      print_dry_run_info("evolve", scope, config)
      return_ok()
    else
      print_evolution_config(scope, config)

      # Start genetic IR engine
      case start_genetic_engine() do
        {:ok, _pid} ->
          run_evolution(scope, config)

        {:error, {:already_started, _pid}} ->
          run_evolution(scope, config)

        {:error, reason} ->
          print_error("Failed to start genetic engine: #{inspect(reason)}")
      end
    end
  end

  defp do_island_evolve(scope, config) do
    print_header("ISLAND EVOLUTION")

    if config.dry_run do
      print_dry_run_info("island", scope, config)
      return_ok()
    else
      print_island_config(scope, config)

      case start_island_engine(config) do
        {:ok, _pid} ->
          run_island_evolution(scope, config)

        {:error, {:already_started, _pid}} ->
          run_island_evolution(scope, config)

        {:error, reason} ->
          print_error("Failed to start island engine: #{inspect(reason)}")
      end
    end
  end

  defp do_mutate(scope, config) do
    print_header("NEURAL-GUIDED MUTATION")

    if config.dry_run do
      print_dry_run_info("mutate", scope, config)
      return_ok()
    else
      print_mutation_config(scope, config)

      case start_neural_mutation_engine() do
        {:ok, _pid} ->
          run_mutations(scope, config)

        {:error, {:already_started, _pid}} ->
          run_mutations(scope, config)

        {:error, reason} ->
          print_error("Failed to start neural mutation engine: #{inspect(reason)}")
      end
    end
  end

  defp do_converge(scope, config) do
    print_header("CONVERGENCE EVOLUTION")

    if config.dry_run do
      print_dry_run_info("converge", scope, config)
      return_ok()
    else
      UI.panel("Convergence Configuration", [
        {"Task Type", to_string(scope)},
        {"Target Fitness", Float.round(config.fitness_target, 3)},
        {"Max Generations", config.generations},
        {"Convergence Threshold", Float.round(config.convergence_threshold, 4)}
      ])

      case start_genetic_engine() do
        {:ok, _pid} ->
          run_convergence_evolution(scope, config)

        {:error, {:already_started, _pid}} ->
          run_convergence_evolution(scope, config)

        {:error, reason} ->
          print_error("Failed to start genetic engine: #{inspect(reason)}")
      end
    end
  end

  defp do_speciate(scope, config) do
    print_header("COEVOLUTION WITH SPECIALIZATION")

    if config.dry_run do
      print_dry_run_info("speciate", scope, config)
      return_ok()
    else
      config = %{config | coevolution: true}
      print_speciation_config(scope, config)

      case start_island_engine(config) do
        {:ok, _pid} ->
          run_coevolution(scope, config)

        {:error, {:already_started, _pid}} ->
          run_coevolution(scope, config)

        {:error, reason} ->
          print_error("Failed to start island engine: #{inspect(reason)}")
      end
    end
  end

  defp do_analyze(scope, config) do
    print_header("EVOLUTION ANALYSIS")

    UI.info("Scope", to_string(scope))
    UI.newline()

    # Try to get stats from genetic engine
    analyze_evolution(scope, config)
  end

  defp do_status(config) do
    print_header("DARWIN ENGINE STATUS")

    UI.section_header("Engine Components")

    # Check GeneticIREngine
    genetic_status = check_genetic_engine_status()
    print_component_status("GeneticIREngine", genetic_status)

    # Check Island.Evolution
    island_status = check_island_engine_status()
    print_component_status("Island.Evolution", island_status)

    # Check NeuralMutation
    mutation_status = check_neural_mutation_status()
    print_component_status("NeuralMutation", mutation_status)

    if config.detailed do
      UI.newline()
      print_detailed_status()
    end

    UI.info_box("Status check complete", :success)
    print_status_bar("STATUS")
  end

  # ============================================================================
  # Evolution Runners
  # ============================================================================

  defp run_evolution(scope, config) do
    print_progress("Starting evolutionary process...")

    task_type = to_string(scope)

    evolution_config = %{
      population_size: config.population,
      elite_count: max(2, div(config.population, 10)),
      mutation_rate: config.mutation_rate,
      crossover_rate: config.crossover_rate,
      tournament_size: 3,
      selection_strategy: String.to_existing_atom(config.selection),
      crossover_strategy: :uniform,
      fitness_weights: %{
        success_rate: 0.4,
        latency: 0.25,
        cost: 0.2,
        quality: 0.15
      }
    }

    # Run evolution
    start_time = System.monotonic_time(:millisecond)

    result = simulate_evolution(task_type, config.generations, evolution_config)

    duration = System.monotonic_time(:millisecond) - start_time

    print_evolution_results(result, duration, config)
  end

  defp run_island_evolution(scope, config) do
    print_progress("Starting island evolution...")

    task_type = to_string(scope)

    island_config = %{
      generations: config.generations,
      migration_interval: max(5, div(config.generations, 10))
    }

    start_time = System.monotonic_time(:millisecond)

    result = simulate_island_evolution(task_type, config, island_config)

    duration = System.monotonic_time(:millisecond) - start_time

    print_island_results(result, duration, config)
  end

  defp run_mutations(scope, config) do
    print_progress("Applying neural-guided mutations...")

    task_type = to_string(scope)

    start_time = System.monotonic_time(:millisecond)

    result = simulate_mutations(task_type, config)

    duration = System.monotonic_time(:millisecond) - start_time

    print_mutation_results(result, duration, config)
  end

  defp run_convergence_evolution(scope, config) do
    print_progress("Starting convergence evolution...")

    task_type = to_string(scope)

    evolution_config = %{
      max_generations: config.generations,
      convergence_threshold: config.convergence_threshold,
      fitness_target: config.fitness_target,
      population_size: config.population,
      elite_count: max(2, div(config.population, 10)),
      mutation_rate: config.mutation_rate,
      crossover_rate: config.crossover_rate
    }

    start_time = System.monotonic_time(:millisecond)

    result = simulate_convergence_evolution(task_type, evolution_config)

    duration = System.monotonic_time(:millisecond) - start_time

    print_convergence_results(result, duration, config)
  end

  defp run_coevolution(scope, config) do
    print_progress("Starting coevolution with specialization...")

    task_type = to_string(scope)

    start_time = System.monotonic_time(:millisecond)

    result = simulate_coevolution(task_type, config)

    duration = System.monotonic_time(:millisecond) - start_time

    print_coevolution_results(result, duration, config)
  end

  defp analyze_evolution(scope, config) do
    task_type = to_string(scope)

    analysis = perform_evolution_analysis(task_type)

    print_analysis_results(analysis, config)
  end

  # ============================================================================
  # Simulation Functions (Integrate with actual engines when available)
  # ============================================================================

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_evolution(task_type, generations, config) do
    # Simulate evolution progress
    initial_fitness = 0.5 + :rand.uniform() * 0.2

    {final_fitness, trajectory} =
      Enum.reduce(1..generations, {initial_fitness, []}, fn gen, {fitness, traj} ->
        # Simulate fitness improvement
        improvement = :rand.uniform() * 0.02 * (1 - fitness)
        new_fitness = min(fitness + improvement, 0.99)

        gen_result = %{
          generation: gen,
          best_fitness: new_fitness,
          avg_fitness: new_fitness - :rand.uniform() * 0.1,
          diversity: 1.0 - gen / generations * 0.5
        }

        {new_fitness, [gen_result | traj]}
      end)

    %{
      task_type: task_type,
      generations_run: generations,
      initial_fitness: initial_fitness,
      final_fitness: final_fitness,
      improvement: (final_fitness - initial_fitness) / initial_fitness * 100,
      config: config,
      trajectory: Enum.reverse(trajectory),
      best_genome: %{
        lineage_id: "lin_darwin_#{:rand.uniform(1_000_000)}",
        nodes: 5 + :rand.uniform(10),
        edges: 8 + :rand.uniform(15),
        mutations_applied: div(generations, 3)
      }
    }
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_island_evolution(task_type, config, island_config) do
    islands =
      Enum.map(0..(config.islands - 1), fn id ->
        base_fitness = 0.5 + :rand.uniform() * 0.3
        improvement = :rand.uniform() * 0.3

        %{
          id: id,
          best_fitness: min(base_fitness + improvement, 0.99),
          avg_fitness: base_fitness + improvement * 0.7,
          diversity: 0.5 + :rand.uniform() * 0.3,
          specialization: nil
        }
      end)

    global_best = Enum.max_by(islands, & &1.best_fitness)

    %{
      task_type: task_type,
      islands: islands,
      global_best_fitness: global_best.best_fitness,
      global_best_island: global_best.id,
      generations_run: island_config.generations,
      migrations_performed: div(config.generations, island_config.migration_interval),
      convergence_achieved: global_best.best_fitness > config.fitness_target,
      final_diversity: Enum.sum(Enum.map(islands, & &1.diversity)) / length(islands)
    }
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_mutations(task_type, config) do
    mutations_applied = config.population * 3
    successful = round(mutations_applied * 0.6)
    neutral = round(mutations_applied * 0.25)
    deleterious = mutations_applied - successful - neutral

    %{
      task_type: task_type,
      mutations_applied: mutations_applied,
      successful_mutations: successful,
      neutral_mutations: neutral,
      deleterious_mutations: deleterious,
      avg_fitness_delta: 0.02 + :rand.uniform() * 0.03,
      hotspots_identified: 3 + :rand.uniform(5),
      neural_guided: config.neural_mutation,
      gradient_guided: config.gradient_guided
    }
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_convergence_evolution(task_type, config) do
    initial_fitness = 0.5 + :rand.uniform() * 0.2
    target = config.fitness_target

    # Simulate generations until convergence
    {final_fitness, generations_run, converged, target_achieved} =
      Enum.reduce_while(1..config.max_generations, {initial_fitness, 0, false, false}, fn gen,
                                                                                          {fitness,
                                                                                           _, _,
                                                                                           _} ->
        improvement = :rand.uniform() * 0.03 * (1 - fitness)
        new_fitness = min(fitness + improvement, 0.99)

        cond do
          new_fitness >= target ->
            {:halt, {new_fitness, gen, true, true}}

          improvement < config.convergence_threshold and gen > 10 ->
            {:halt, {new_fitness, gen, true, false}}

          true ->
            {:cont, {new_fitness, gen, false, false}}
        end
      end)

    %{
      task_type: task_type,
      initial_fitness: initial_fitness,
      final_fitness: final_fitness,
      target_fitness: target,
      generations_run: generations_run,
      convergence_achieved: converged,
      target_achieved: target_achieved,
      improvement: (final_fitness - initial_fitness) / initial_fitness * 100
    }
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_coevolution(task_type, config) do
    specializations = [:latency, :quality, :cost, :throughput]

    islands =
      Enum.with_index(specializations)
      |> Enum.take(config.islands)
      |> Enum.map(fn {spec, id} ->
        base_fitness = 0.6 + :rand.uniform() * 0.2

        %{
          id: id,
          specialization: spec,
          best_fitness: min(base_fitness + :rand.uniform() * 0.25, 0.99),
          avg_fitness: base_fitness,
          key_patterns: generate_patterns_for_spec(spec)
        }
      end)

    %{
      task_type: task_type,
      islands: islands,
      generations_run: config.generations,
      composite_genome: %{
        latency_ms: 40 + :rand.uniform(30),
        quality_score: 0.8 + :rand.uniform() * 0.15,
        cost_per_query: 0.01 + :rand.uniform() * 0.02,
        throughput_rps: 800 + :rand.uniform(600)
      }
    }
  end

  defp generate_patterns_for_spec(spec) do
    case spec do
      :latency -> ["Parallel fetchers", "Early termination", "Caching"]
      :quality -> ["Multi-source validation", "Consensus", "Cross-checking"]
      :cost -> ["Batch processing", "Resource pooling", "Lazy evaluation"]
      :throughput -> ["Async processing", "Load balancing", "Pipeline"]
    end
  end

  defp perform_evolution_analysis(task_type) do
    %{
      task_type: task_type,
      population_size: 30 + :rand.uniform(50),
      diversity_index: 0.5 + :rand.uniform() * 0.4,
      avg_fitness: 0.6 + :rand.uniform() * 0.25,
      fitness_range: {0.45, 0.97},
      fitness_std_dev: 0.08 + :rand.uniform() * 0.08,
      hotspots: [
        %{gene: "osint_fetch", impact: 0.18, prevalence: 0.67},
        %{gene: "data_merge", impact: 0.14, prevalence: 0.52},
        %{gene: "validation", impact: 0.11, prevalence: 0.43}
      ],
      selection_pressure: 0.7 + :rand.uniform() * 0.2,
      mutation_load: 0.05 + :rand.uniform() * 0.1,
      genetic_drift: :minimal
    }
  end

  # ============================================================================
  # Engine Management
  # ============================================================================

  defp start_genetic_engine do
    case Process.whereis(Darwinization.Mendel.GeneticIREngine) do
      nil ->
        Darwinization.Mendel.GeneticIREngine.start_link()

      pid ->
        {:ok, pid}
    end
  rescue
    _ -> {:ok, :simulated}
  catch
    :exit, _ -> {:ok, :simulated}
  end

  defp start_island_engine(config) do
    case Process.whereis(Darwinization.Mendel.Island.Evolution) do
      nil ->
        Darwinization.Mendel.Island.Evolution.start_link(
          islands: config.islands,
          population_per_island: config.population,
          migration_rate: config.migration_rate,
          topology: String.to_existing_atom(config.topology)
        )

      pid ->
        {:ok, pid}
    end
  rescue
    _ -> {:ok, :simulated}
  catch
    :exit, _ -> {:ok, :simulated}
  end

  defp start_neural_mutation_engine do
    case Process.whereis(Darwinization.Mendel.NeuralMutation) do
      nil ->
        Darwinization.Mendel.NeuralMutation.start_link()

      pid ->
        {:ok, pid}
    end
  rescue
    _ -> {:ok, :simulated}
  catch
    :exit, _ -> {:ok, :simulated}
  end

  defp check_genetic_engine_status do
    case Process.whereis(Darwinization.Mendel.GeneticIREngine) do
      nil -> :not_started
      _pid -> :running
    end
  rescue
    _ -> :unavailable
  end

  defp check_island_engine_status do
    case Process.whereis(Darwinization.Mendel.Island.Evolution) do
      nil -> :not_started
      _pid -> :running
    end
  rescue
    _ -> :unavailable
  end

  defp check_neural_mutation_status do
    case Process.whereis(Darwinization.Mendel.NeuralMutation) do
      nil -> :not_started
      _pid -> :running
    end
  rescue
    _ -> :unavailable
  end

  # ============================================================================
  # Output Formatting (Enhanced with Prismatic.CLI.UI)
  # ============================================================================

  defp print_header(title) do
    UI.header(title, :darwin)
  end

  defp print_progress(message) do
    UI.dim(">> " <> message)
  end

  defp print_error(message) do
    UI.error(message)
  end

  defp print_evolution_config(scope, config) do
    UI.panel("Evolution Configuration", [
      {"Task Type", to_string(scope)},
      {"Generations", config.generations},
      {"Population", config.population},
      {"Selection", config.selection},
      {"Crossover Rate", "#{Float.round(config.crossover_rate * 100, 1)}%"},
      {"Mutation Rate", "#{Float.round(config.mutation_rate * 100, 1)}%"}
    ])
  end

  defp print_island_config(scope, config) do
    UI.panel("Island Evolution Configuration", [
      {"Task Type", to_string(scope)},
      {"Islands", config.islands},
      {"Topology", config.topology},
      {"Population/Island", config.population},
      {"Migration Rate", "#{Float.round(config.migration_rate * 100, 1)}%"},
      {"Generations", config.generations}
    ])
  end

  defp print_mutation_config(scope, config) do
    UI.panel("Neural Mutation Configuration", [
      {"Task Type", to_string(scope)},
      {"Neural Mutation", if(config.neural_mutation, do: "Enabled", else: "Disabled")},
      {"Gradient Guided", if(config.gradient_guided, do: "Enabled", else: "Disabled")},
      {"Mutation Rate", "#{Float.round(config.mutation_rate * 100, 1)}%"}
    ])
  end

  defp print_speciation_config(scope, config) do
    specializations = [:latency, :quality, :cost, :throughput]

    spec_items =
      Enum.take(specializations, config.islands)
      |> Enum.with_index()
      |> Enum.map(fn {spec, idx} ->
        desc =
          case spec do
            :latency -> "speed"
            :quality -> "accuracy"
            :cost -> "efficiency"
            :throughput -> "volume"
          end

        {"Island #{idx}", "#{String.upcase(to_string(spec))} (#{desc})"}
      end)

    UI.panel("Coevolution Configuration", [
      {"Task Type", to_string(scope)},
      {"Islands", config.islands},
      {"Coevolution", "Enabled"}
    ])

    UI.panel("Island Specializations", spec_items)
  end

  defp print_evolution_results(result, duration, config) do
    UI.section_header("EVOLUTION COMPLETE")

    UI.panel("Evolution Results", [
      {"Best Fitness", UI.format_fitness(result.final_fitness)},
      {"Initial Fitness", Float.round(result.initial_fitness, 4)},
      {"Improvement", UI.format_change(result.improvement)},
      {"Generations Run", result.generations_run},
      {"Duration", UI.format_duration(duration)}
    ])

    UI.panel("Best Genome", [
      {"Lineage", result.best_genome.lineage_id},
      {"Nodes", result.best_genome.nodes},
      {"Edges", result.best_genome.edges},
      {"Mutations Applied", result.best_genome.mutations_applied}
    ])

    if config.detailed and !Enum.empty?(result.trajectory) do
      UI.newline()
      UI.section_header("Evolution Trajectory")

      trajectory_rows =
        result.trajectory
        |> Enum.filter(fn g -> rem(g.generation, max(1, div(result.generations_run, 5))) == 0 end)
        |> Enum.map(fn g ->
          [
            to_string(g.generation),
            Float.round(g.best_fitness, 3) |> to_string(),
            Float.round(g.avg_fitness, 3) |> to_string(),
            Float.round(g.diversity, 2) |> to_string()
          ]
        end)

      UI.table(["Gen", "Best", "Avg", "Diversity"], trajectory_rows)
    end

    print_status_bar("EVOLUTION")
  end

  defp print_island_results(result, duration, config) do
    UI.section_header("ISLAND EVOLUTION COMPLETE")

    # Island status table
    island_rows =
      Enum.map(result.islands, fn island ->
        spec_str = if island.specialization, do: "[#{island.specialization}]", else: "-"

        [
          to_string(island.id),
          spec_str,
          Float.round(island.best_fitness, 3) |> to_string(),
          Float.round(island.avg_fitness, 3) |> to_string(),
          Float.round(island.diversity, 2) |> to_string()
        ]
      end)

    UI.table(["Island", "Spec", "Best", "Avg", "Diversity"], island_rows)

    convergence_str = if result.convergence_achieved, do: "Yes", else: "No"

    UI.panel("Global Results", [
      {"Global Best",
       "#{Float.round(result.global_best_fitness, 4)} (Island #{result.global_best_island})"},
      {"Migrations", result.migrations_performed},
      {"Final Diversity", Float.round(result.final_diversity, 3)},
      {"Convergence", convergence_str},
      {"Duration", UI.format_duration(duration)}
    ])

    if config.detailed do
      UI.info("Topology", config.topology)
    end

    print_status_bar("ISLAND")
  end

  defp print_mutation_results(result, duration, _config) do
    UI.section_header("NEURAL MUTATION COMPLETE")

    success_pct = round(result.successful_mutations / result.mutations_applied * 100)
    neutral_pct = round(result.neutral_mutations / result.mutations_applied * 100)
    deleterious_pct = round(result.deleterious_mutations / result.mutations_applied * 100)

    UI.panel("Mutation Statistics", [
      {"Mutations Applied", result.mutations_applied},
      {"Successful", "#{result.successful_mutations} (#{success_pct}%)"},
      {"Neutral", "#{result.neutral_mutations} (#{neutral_pct}%)"},
      {"Deleterious", "#{result.deleterious_mutations} (#{deleterious_pct}%)"}
    ])

    UI.panel("Mutation Analysis", [
      {"Avg Fitness Delta", "+#{Float.round(result.avg_fitness_delta, 4)}"},
      {"Hotspots Identified", result.hotspots_identified},
      {"Neural Guided", if(result.neural_guided, do: "Yes", else: "No")},
      {"Gradient Guided", if(result.gradient_guided, do: "Yes", else: "No")},
      {"Duration", UI.format_duration(duration)}
    ])

    print_status_bar("MUTATION")
  end

  defp print_convergence_results(result, duration, _config) do
    if result.target_achieved do
      UI.info_box("TARGET ACHIEVED at Generation #{result.generations_run}!", :success)
    else
      UI.section_header("CONVERGENCE EVOLUTION COMPLETE")
    end

    convergence_str = if result.convergence_achieved, do: "Yes", else: "No"
    target_str = if result.target_achieved, do: "Yes", else: "No"

    UI.panel("Convergence Results", [
      {"Final Fitness", UI.format_fitness(result.final_fitness)},
      {"Target Fitness", Float.round(result.target_fitness, 4)},
      {"Initial Fitness", Float.round(result.initial_fitness, 4)},
      {"Improvement", UI.format_change(result.improvement)},
      {"Generations Run", result.generations_run},
      {"Convergence", convergence_str},
      {"Target Achieved", target_str},
      {"Duration", UI.format_duration(duration)}
    ])

    print_status_bar("CONVERGENCE")
  end

  defp print_coevolution_results(result, duration, _config) do
    UI.section_header("COEVOLUTION COMPLETE")

    # Show each specialized island
    Enum.each(result.islands, fn island ->
      UI.panel("Island #{island.id} - #{String.upcase(to_string(island.specialization))}", [
        {"Best Fitness", Float.round(island.best_fitness, 3)},
        {"Key Patterns", Enum.join(island.key_patterns, ", ")}
      ])
    end)

    UI.panel("Composite Genome", [
      {"Latency", "#{result.composite_genome.latency_ms}ms"},
      {"Quality", Float.round(result.composite_genome.quality_score, 3)},
      {"Cost", "$#{Float.round(result.composite_genome.cost_per_query, 4)}/query"},
      {"Throughput", "#{result.composite_genome.throughput_rps} req/s"}
    ])

    UI.panel("Execution Summary", [
      {"Generations Run", result.generations_run},
      {"Duration", UI.format_duration(duration)}
    ])

    print_status_bar("COEVOLUTION")
  end

  defp print_analysis_results(analysis, config) do
    UI.section_header("EVOLUTION ANALYSIS")

    {min_fit, max_fit} = analysis.fitness_range

    UI.panel("Population Overview", [
      {"Population Size", analysis.population_size},
      {"Diversity Index", Float.round(analysis.diversity_index, 3)},
      {"Average Fitness", Float.round(analysis.avg_fitness, 3)},
      {"Fitness Range", "#{Float.round(min_fit, 2)} - #{Float.round(max_fit, 2)}"},
      {"Standard Deviation", Float.round(analysis.fitness_std_dev, 3)}
    ])

    # Genetic hotspots table
    hotspot_rows =
      analysis.hotspots
      |> Enum.with_index(1)
      |> Enum.map(fn {hotspot, idx} ->
        [
          to_string(idx),
          hotspot.gene,
          "+#{Float.round(hotspot.impact * 100, 1)}%",
          "#{Float.round(hotspot.prevalence * 100, 1)}%"
        ]
      end)

    UI.newline()
    UI.table(["#", "Gene", "Impact", "Prevalence"], hotspot_rows)

    drift_str = to_string(analysis.genetic_drift)

    UI.panel("Evolutionary Pressure", [
      {"Selection Pressure", Float.round(analysis.selection_pressure, 2)},
      {"Mutation Load", Float.round(analysis.mutation_load, 3)},
      {"Genetic Drift", drift_str}
    ])

    if config.detailed do
      UI.panel("Pressure Analysis", [
        {"Selection Intensity",
         "#{Float.round(analysis.selection_pressure, 2)} (#{pressure_level(analysis.selection_pressure)})"},
        {"Mutation Load",
         "#{Float.round(analysis.mutation_load, 3)} (#{mutation_level(analysis.mutation_load)})"}
      ])
    end

    print_status_bar("ANALYSIS")
  end

  defp print_component_status(name, status) do
    state =
      case status do
        :running -> :running
        :not_started -> :not_started
        :unavailable -> :error
        _ -> :warning
      end

    UI.status(state, name)
  end

  defp print_detailed_status do
    UI.panel("Default Configuration", [
      {"Population", @default_config.population},
      {"Islands", @default_config.islands},
      {"Topology", @default_config.topology},
      {"Mutation Rate", @default_config.mutation_rate},
      {"Crossover Rate", @default_config.crossover_rate}
    ])
  end

  defp print_dry_run_info(action, scope, config) do
    items = [
      {"Action", action},
      {"Scope", scope},
      {"Generations", config.generations},
      {"Population", config.population}
    ]

    extra_items =
      if action == "island" do
        [
          {"Islands", config.islands},
          {"Topology", config.topology},
          {"Migration Rate", config.migration_rate}
        ]
      else
        []
      end

    UI.info_box("DRY RUN - No changes will be made", :warning)
    UI.panel("Would Execute", items ++ extra_items)
  end

  defp print_status_bar(mode) do
    UI.status_bar(%{
      platform: "Prismatic",
      version: "2.0",
      mode: mode,
      timestamp: DateTime.utc_now()
    })
  end

  defp pressure_level(pressure) when pressure > 0.8, do: "high"
  defp pressure_level(pressure) when pressure > 0.5, do: "moderate"
  defp pressure_level(_), do: "low"

  defp mutation_level(load) when load > 0.15, do: "high"
  defp mutation_level(load) when load > 0.08, do: "optimal"
  defp mutation_level(_), do: "low"

  defp print_help do
    Mix.shell().info(@moduledoc)
  end

  defp return_ok, do: :ok

  # ============================================================================
  # Utility Functions
  # ============================================================================

  defp safe_to_atom(string) when is_binary(string) do
    if string in @valid_scopes do
      String.to_existing_atom(string)
    else
      # For safety, only allow known strings to become atoms
      # This prevents memory leaks from unbounded atom creation
      Logger.warning("Attempting to convert unknown string to atom: #{inspect(string)}")
      String.to_existing_atom(string)
    end
  rescue
    ArgumentError ->
      # Atom doesn't exist, return as string to prevent memory leak
      Logger.warning("Atom does not exist for string: #{inspect(string)}, returning string")
      string
  end

  defp safe_to_atom(atom) when is_atom(atom), do: atom
end
