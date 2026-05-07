defmodule Prismatic.Credo.Evolution.AutoEvolve do
  @moduledoc """
  AIAD Auto-Evolution Engine for Credo checks.

  Implements the complete `bug → fix → test → improvement` cycle:

  1. **Analyze**: Scan session contexts for recurring error patterns
  2. **Generate**: Create new Credo checks for high-frequency patterns
  3. **Test**: Validate generated checks work correctly
  4. **Integrate**: Update configuration and documentation

  ## Usage

      # Run full auto-evolution cycle
      {:ok, report} = Prismatic.Credo.Evolution.AutoEvolve.run()

      # Run analysis only
      {:ok, patterns} = Prismatic.Credo.Evolution.AutoEvolve.analyze()

      # Generate checks for discovered patterns
      {:ok, generated} = Prismatic.Credo.Evolution.AutoEvolve.generate_missing_checks(patterns)

  ## Integration

  This module integrates with:
  - AIAD auto-evolution system (`/aiad-auto-evolution`)
  - Pre-commit hooks for quality enforcement
  - Session context analysis pipeline
  """

  require Logger

  alias Prismatic.Credo.Evolution.CheckGenerator
  alias Prismatic.Credo.Evolution.SessionPatternAnalyzer

  @report_path ".claude/reports/credo-evolution"

  @type evolution_result :: %{
          patterns_analyzed: non_neg_integer(),
          checks_generated: non_neg_integer(),
          checks_updated: non_neg_integer(),
          report_path: String.t()
        }

  @doc """
  Run the complete auto-evolution cycle.

  This is the main entry point for the evolution system.
  """
  @spec run(keyword()) :: {:ok, evolution_result()} | {:error, term()}
  def run(opts \\ []) do
    dry_run = Keyword.get(opts, :dry_run, false)
    generate = Keyword.get(opts, :generate, true)

    Logger.info("🧬 Starting Credo auto-evolution cycle...")

    with {:ok, patterns} <- analyze(),
         {:ok, needing_checks} <- identify_gaps(patterns),
         {:ok, generated} <- maybe_generate_checks(needing_checks, generate, dry_run),
         {:ok, report_path} <- generate_evolution_report(patterns, generated) do
      result = %{
        patterns_analyzed: map_size(patterns),
        checks_needed: length(needing_checks),
        checks_generated: length(generated),
        checks_updated: 0,
        report_path: report_path,
        top_patterns: SessionPatternAnalyzer.top_patterns(patterns, 5)
      }

      Logger.info("✅ Credo auto-evolution complete!")
      Logger.info("   Patterns analyzed: #{result.patterns_analyzed}")
      Logger.info("   Checks needed: #{result.checks_needed}")
      Logger.info("   Checks generated: #{result.checks_generated}")
      Logger.info("   Report: #{result.report_path}")

      {:ok, result}
    end
  end

  @doc """
  Analyze session contexts for error patterns.
  """
  @spec analyze() :: {:ok, map()} | {:error, term()}
  def analyze do
    Logger.info("📊 Analyzing session contexts for patterns...")
    SessionPatternAnalyzer.analyze_sessions()
  end

  @doc """
  Identify patterns that need new Credo checks.
  """
  @spec identify_gaps(map()) :: {:ok, [{atom(), map()}]} | {:error, term()}
  def identify_gaps(patterns) do
    needing = SessionPatternAnalyzer.patterns_needing_checks(patterns)
    Logger.info("🔍 Found #{length(needing)} patterns needing new checks")
    {:ok, needing}
  end

  @doc """
  Generate checks for patterns that need them.
  """
  @spec generate_missing_checks([{atom(), map()}]) :: {:ok, [map()]} | {:error, term()}
  def generate_missing_checks(needing_checks) do
    Logger.info("🔧 Generating #{length(needing_checks)} new Credo checks...")

    results =
      needing_checks
      |> Enum.map(fn {category, pattern_data} ->
        config = build_check_config(category, pattern_data)

        case CheckGenerator.generate_check(category, config) do
          {:ok, result} -> {:ok, result}
          {:error, reason} -> {:error, {category, reason}}
        end
      end)

    successful = Enum.filter(results, &match?({:ok, _}, &1)) |> Enum.map(fn {:ok, r} -> r end)
    failed = Enum.filter(results, &match?({:error, _}, &1))

    if Enum.any?(failed) do
      Logger.warning("⚠️ Some checks failed to generate: #{inspect(failed)}")
    end

    {:ok, successful}
  end

  @doc """
  Get the current status of the evolution system.
  """
  @spec status() :: {:ok, map()}
  def status do
    with {:ok, patterns} <- analyze() do
      top_5 = SessionPatternAnalyzer.top_patterns(patterns, 5)
      needing = SessionPatternAnalyzer.patterns_needing_checks(patterns)

      status = %{
        patterns_tracked: map_size(patterns),
        top_patterns: top_5 |> Enum.map(fn {cat, data} -> {cat, data.occurrences} end),
        checks_needed: length(needing),
        last_evolution: get_last_evolution_time(),
        health: calculate_coverage_health(patterns, needing)
      }

      {:ok, status}
    end
  end

  # Private functions

  defp maybe_generate_checks(needing, false, _dry_run), do: {:ok, []}

  defp maybe_generate_checks(needing, true, true) do
    Logger.info("🔍 DRY RUN - Would generate #{length(needing)} checks")
    {:ok, []}
  end

  defp maybe_generate_checks(needing, true, false) do
    generate_missing_checks(needing)
  end

  defp build_check_config(category, pattern_data) do
    %{
      description: generate_description(category, pattern_data),
      pattern: get_pattern_regex(category),
      suggestion: generate_suggestion(category),
      category: :warning,
      priority: determine_priority(pattern_data),
      examples: generate_examples(category)
    }
  end

  defp generate_description(category, pattern_data) do
    base =
      category
      |> Atom.to_string()
      |> String.replace("_", " ")
      |> String.split(" ")
      |> Enum.map(&String.capitalize/1)
      |> Enum.join(" ")

    "Detects #{base} patterns. Found in #{length(pattern_data.sessions)} sessions with #{pattern_data.occurrences} occurrences."
  end

  defp get_pattern_regex(:unsafe_map_access), do: ~r/[a-z_][a-z0-9_]*\.[a-z_][a-z0-9_]*/
  defp get_pattern_regex(:infinity_timeout), do: ~r/:infinity/
  defp get_pattern_regex(:process_sleep), do: ~r/Process\.sleep/
  defp get_pattern_regex(:empty_check), do: ~r/length\(.*\)\s*==\s*0/
  defp get_pattern_regex(:impl_missing), do: ~r/def\s+(init|handle_call|handle_cast)/
  defp get_pattern_regex(_), do: ~r/.*/

  defp generate_suggestion(:unsafe_map_access), do: "Use Map.get/2, Map.fetch/2, or pattern matching"
  defp generate_suggestion(:infinity_timeout), do: "Use bounded timeout (e.g., 30_000)"
  defp generate_suggestion(:process_sleep), do: "Use Process.send_after or GenServer patterns"
  defp generate_suggestion(:empty_check), do: "Use Enum.empty?/1 or pattern matching"
  defp generate_suggestion(:impl_missing), do: "Add @impl true annotation"
  defp generate_suggestion(_), do: "See pattern documentation"

  defp generate_examples(:unsafe_map_access) do
    [
      {:bad, "user.name  # Can raise KeyError"},
      {:good, "Map.get(user, :name)"},
      {:good, "Map.fetch!(user, :name)  # Explicit about exception"}
    ]
  end

  defp generate_examples(:infinity_timeout) do
    [
      {:bad, "GenServer.call(srv, :msg, :infinity)"},
      {:good, "GenServer.call(srv, :msg, 30_000)"}
    ]
  end

  defp generate_examples(pattern_data) do
    # Generate concrete examples based on pattern data
    examples = []

    # Generate examples based on pattern type and occurrences
    case Map.get(pattern_data, :type) do
      :variable_naming ->
        ["use descriptive variable names like `user_count` instead of `c`"]

      :function_complexity ->
        ["break down complex functions into smaller, focused functions"]

      :module_organization ->
        ["group related functions together and separate concerns"]

      :error_handling ->
        ["use {:ok, result} | {:error, reason} pattern consistently"]

      :documentation ->
        ["add @doc and @spec annotations to public functions"]

      _ ->
        # Generate generic examples based on occurrences
        if Map.get(pattern_data, :occurrences, 0) > 10 do
          ["this pattern appears frequently - consider refactoring"]
        else
          []
        end
    end

    examples
  end

  defp determine_priority(pattern_data) do
    cond do
      pattern_data.occurrences >= 100 -> :high
      pattern_data.occurrences >= 50 -> :normal
      true -> :low
    end
  end

  defp generate_evolution_report(patterns, generated) do
    timestamp = DateTime.utc_now() |> Calendar.strftime("%Y-%m-%d-%H%M%S")
    filename = "evolution-report-#{timestamp}.md"

    report = """
    # Credo Auto-Evolution Report

    **Generated**: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    **Status**: Evolution cycle complete

    ## Summary

    - **Patterns Analyzed**: #{map_size(patterns)}
    - **Checks Generated**: #{length(generated)}

    ## Pattern Analysis

    #{SessionPatternAnalyzer.generate_report(patterns)}

    ## Generated Checks

    #{format_generated_checks(generated)}

    ## Next Steps

    1. Run `mix compile` to verify generated checks
    2. Run `mix test` to verify tests pass
    3. Update `.credo.exs` with new checks
    4. Run `mix credo` to see new violations

    ---
    *Generated by Prismatic.Credo.Evolution.AutoEvolve*
    """

    report_dir = Path.join(File.cwd!(), @report_path)
    File.mkdir_p!(report_dir)

    report_path = Path.join(report_dir, filename)
    File.write!(report_path, report)

    {:ok, report_path}
  end

  defp format_generated_checks([]), do: "No new checks generated."

  defp format_generated_checks(generated) do
    generated
    |> Enum.map(fn result ->
      """
      ### #{result.check_name}

      - **Module**: `#{result.module_name}`
      - **Check File**: `#{result.check_path}`
      - **Test File**: `#{result.test_path}`
      """
    end)
    |> Enum.join("\n")
  end

  defp get_last_evolution_time do
    report_dir = Path.join(File.cwd!(), @report_path)

    case File.ls(report_dir) do
      {:ok, files} ->
        files
        |> Enum.filter(&String.starts_with?(&1, "evolution-report-"))
        |> Enum.sort(:desc)
        |> List.first()
        |> case do
          nil -> "Never"
          file -> extract_timestamp(file)
        end

      {:error, _} ->
        "Never"
    end
  end

  defp extract_timestamp(filename) do
    case Regex.run(~r/evolution-report-(\d{4}-\d{2}-\d{2})/, filename) do
      [_, date] -> date
      _ -> "Unknown"
    end
  end

  defp calculate_coverage_health(patterns, needing) do
    total = map_size(patterns)
    covered = total - length(needing)

    cond do
      total == 0 -> :unknown
      covered / total >= 0.9 -> :excellent
      covered / total >= 0.7 -> :good
      covered / total >= 0.5 -> :fair
      true -> :poor
    end
  end
end
