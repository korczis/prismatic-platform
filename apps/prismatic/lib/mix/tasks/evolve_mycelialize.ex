defmodule Mix.Tasks.EvolveMycelialize do
  @shortdoc "Execute evolution-mycelial fusion cycle"
  @moduledoc """
  Execute evolution-mycelial fusion operations with steroids enhancement.

  ## Usage

      mix evolve_mycelialize [MODE] [OPTIONS]

  ## Modes

  - `fusion` (default) - Full evolution + mycelial integration
  - `evolve-first` - Evolution cycle followed by automatic propagation
  - `mycelial-inject` - Inject mycelial patterns into evolution planning
  - `parallel` - Simultaneous evolution and propagation
  - `autonomous` - Self-directing intelligent mode
  - `steroids` - Maximum capability enhancement
  - `genetic` - Meta-evolution of propagation patterns

  ## Options

  - `--scope` - Target scope (ecosystem, evolution, mycelial, quality, patterns, agents, cross-domain, aiad)
  - `--intelligence-level` - Steroids level 1-10 (default: 5)
  - `--no-injection` - Skip mycelial pattern injection
  - `--no-propagate` - Skip automatic propagation
  - `--genetic` - Enable genetic pattern evolution
  - `--dry-run` - Preview operations without executing
  - `--verbose` - Detailed output with metrics

  ## Examples

      # Full fusion cycle
      mix evolve_mycelialize

      # Maximum steroids mode
      mix evolve_mycelialize steroids --intelligence-level 10 --genetic

      # Dry run preview
      mix evolve_mycelialize fusion --dry-run --verbose

      # Evolution-first with quality focus
      mix evolve_mycelialize evolve-first --scope quality

  """

  use Mix.Task
  require Logger

  @impl true
  def run(args) do
    # Start application
    Mix.Task.run("app.start")

    {opts, positional, _} =
      OptionParser.parse(args,
        strict: [
          scope: :string,
          intelligence_level: :integer,
          no_injection: :boolean,
          no_propagate: :boolean,
          genetic: :boolean,
          dry_run: :boolean,
          verbose: :boolean
        ],
        aliases: [
          s: :scope,
          i: :intelligence_level,
          g: :genetic,
          d: :dry_run,
          v: :verbose
        ]
      )

    mode = parse_mode(positional)
    scope = parse_scope(Keyword.get(opts, :scope, "ecosystem"))
    intelligence_level = Keyword.get(opts, :intelligence_level, 5)
    dry_run = Keyword.get(opts, :dry_run, false)
    verbose = Keyword.get(opts, :verbose, false)

    # Validate intelligence level
    intelligence_level = max(1, min(10, intelligence_level))

    Mix.shell().info("")
    Mix.shell().info("=" |> String.duplicate(70))
    Mix.shell().info("EVOLUTION-MYCELIAL FUSION")
    Mix.shell().info("=" |> String.duplicate(70))
    Mix.shell().info("")
    Mix.shell().info("Mode: #{mode}")
    Mix.shell().info("Scope: #{scope}")

    Mix.shell().info(
      "Intelligence Level: #{intelligence_level} (#{intelligence_multiplier(intelligence_level)}x amplification)"
    )

    Mix.shell().info("Dry Run: #{dry_run}")
    Mix.shell().info("")

    if dry_run do
      Mix.shell().info("[DRY RUN] Preview mode - no changes will be applied")
      Mix.shell().info("")
    end

    # Build fusion options
    fusion_opts = [
      mode: mode,
      scope: scope,
      intelligence_level: intelligence_level,
      mycelial_injection: not Keyword.get(opts, :no_injection, false),
      auto_propagate: not Keyword.get(opts, :no_propagate, false),
      genetic_evolution: Keyword.get(opts, :genetic, false),
      dry_run: dry_run
    ]

    # Execute fusion
    case execute_fusion(fusion_opts, verbose) do
      {:ok, result} ->
        display_results(result, verbose)
        Mix.shell().info("")
        Mix.shell().info("=" |> String.duplicate(70))
        Mix.shell().info("FUSION CYCLE COMPLETE")
        Mix.shell().info("=" |> String.duplicate(70))

      {:error, reason} ->
        Mix.shell().error("Fusion cycle failed: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp parse_mode([mode | _]) do
    case mode do
      "fusion" -> :fusion
      "evolve-first" -> :evolve_first
      "mycelial-inject" -> :mycelial_inject
      "parallel" -> :parallel
      "autonomous" -> :autonomous
      "steroids" -> :steroids
      "genetic" -> :genetic
      _ -> :fusion
    end
  end

  defp parse_mode([]), do: :fusion

  defp parse_scope(scope_str) do
    case scope_str do
      "ecosystem" -> :ecosystem
      "evolution" -> :evolution
      "mycelial" -> :mycelial
      "quality" -> :quality
      "patterns" -> :patterns
      "agents" -> :agents
      "cross-domain" -> :cross_domain
      "aiad" -> :aiad
      _ -> :ecosystem
    end
  end

  defp intelligence_multiplier(level) when level <= 3, do: 2
  defp intelligence_multiplier(level) when level <= 6, do: 5
  defp intelligence_multiplier(level) when level <= 8, do: 8
  defp intelligence_multiplier(_level), do: 10

  defp execute_fusion(opts, verbose) do
    if verbose do
      Mix.shell().info("Initializing fusion engine...")
    end

    # Check if EvolutionFusion is started
    case Process.whereis(Prismatic.Mycelium.EvolutionFusion) do
      nil ->
        # Start the fusion engine
        case Prismatic.Mycelium.EvolutionFusion.start_link([]) do
          {:ok, _pid} -> :ok
          {:error, {:already_started, _pid}} -> :ok
          error -> error
        end

      _pid ->
        :ok
    end

    # Execute fusion cycle
    start_time = System.monotonic_time(:millisecond)

    if verbose do
      Mix.shell().info("")
      Mix.shell().info("Phase 1: Steroids Activation")
    end

    result = Prismatic.Mycelium.EvolutionFusion.execute_fusion_cycle(opts)

    duration_ms = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, fusion_result} ->
        {:ok, Map.put(fusion_result, :total_duration_ms, duration_ms)}

      error ->
        error
    end
  end

  defp display_results(result, verbose) do
    Mix.shell().info("")
    Mix.shell().info("-" |> String.duplicate(70))
    Mix.shell().info("FUSION RESULTS")
    Mix.shell().info("-" |> String.duplicate(70))
    Mix.shell().info("")

    # Evolution results
    evolution = Map.get(result, :evolution, %{})
    Mix.shell().info("Evolution Phase:")
    Mix.shell().info("  Improvements Applied: #{Map.get(evolution, :improvements_applied, 0)}")
    Mix.shell().info("  Quality Preserved: #{Map.get(evolution, :quality_preserved, true)}")
    Mix.shell().info("  Effectiveness: #{format_percent(Map.get(evolution, :effectiveness, 0))}")
    Mix.shell().info("")

    # Propagation results
    propagation = Map.get(result, :propagation, %{})
    Mix.shell().info("Propagation Phase:")
    Mix.shell().info("  Patterns Propagated: #{Map.get(propagation, :patterns_discovered, 0)}")
    Mix.shell().info("  Success Rate: #{format_percent(Map.get(propagation, :success_rate, 0))}")

    Mix.shell().info(
      "  Network Health: #{format_percent(Map.get(propagation, :network_health, 0))}"
    )

    Mix.shell().info("")

    # Emergence results
    emergence = Map.get(result, :emergence, %{})
    Mix.shell().info("Emergence Detection:")
    Mix.shell().info("  Emergent Patterns: #{Map.get(emergence, :emergent_count, 0)}")
    Mix.shell().info("  Collective Behaviors: #{Map.get(emergence, :collective_behaviors, 0)}")
    Mix.shell().info("  New Capabilities: #{Map.get(emergence, :new_capabilities_count, 0)}")
    Mix.shell().info("")

    # Genetic evolution results (if enabled)
    genetic = Map.get(result, :genetic)

    if genetic do
      Mix.shell().info("Genetic Evolution:")
      Mix.shell().info("  Patterns Evolved: #{Map.get(genetic, :evolved_count, 0)}")
      Mix.shell().info("  Fitness Improvement: #{Map.get(genetic, :fitness_improvement, 0)}%")
      Mix.shell().info("  Mutations Applied: #{Map.get(genetic, :mutations_applied, 0)}")
      Mix.shell().info("")
    end

    # Synthesis
    synthesis = Map.get(result, :synthesis, %{})
    Mix.shell().info("Intelligence Synthesis:")

    Mix.shell().info(
      "  Fusion Effectiveness: #{format_percent(Map.get(synthesis, :fusion_effectiveness, 0))}"
    )

    Mix.shell().info(
      "  Intelligence Gain: +#{format_percent(Map.get(synthesis, :intelligence_gain, 0))}"
    )

    Mix.shell().info("  Quality Preserved: #{Map.get(synthesis, :quality_preserved, true)}")
    Mix.shell().info("")

    # Recommendations
    recommendations = Map.get(synthesis, :recommendations, [])

    if !Enum.empty?(recommendations) and verbose do
      Mix.shell().info("Recommendations:")

      Enum.each(recommendations, fn rec ->
        Mix.shell().info("  - #{rec}")
      end)

      Mix.shell().info("")
    end

    # Timing
    duration_ms = Map.get(result, :total_duration_ms, 0)
    Mix.shell().info("Duration: #{format_duration(duration_ms)}")

    Mix.shell().info(
      "Steroids Effectiveness: #{format_percent(Map.get(result, :steroids_effectiveness, 0))}"
    )
  end

  defp format_percent(value) when is_float(value), do: "#{Float.round(value * 100, 1)}%"
  defp format_percent(value) when is_integer(value), do: "#{value}%"
  defp format_percent(_), do: "N/A"

  defp format_duration(ms) when ms < 1000, do: "#{ms}ms"
  defp format_duration(ms) when ms < 60_000, do: "#{Float.round(ms / 1000, 1)}s"
  defp format_duration(ms), do: "#{Float.round(ms / 60_000, 1)}min"
end
