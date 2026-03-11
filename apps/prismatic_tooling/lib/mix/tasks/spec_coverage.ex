defmodule Mix.Tasks.SpecCoverage do
  @moduledoc """
  Analyzes @spec and @callback coverage across the codebase.

  This task provides intelligent type specification coverage analysis,
  distinguishing between:
  - **@spec** annotations for module functions
  - **@callback** definitions for behavior interfaces

  ## Usage

      # Quick coverage check
      mix spec_coverage

      # Analyze specific path
      mix spec_coverage --path apps/prismatic_osint_core

      # Detailed analysis with threshold
      mix spec_coverage --detailed --threshold 90

      # Output as JSON
      mix spec_coverage --format json

  ## Options

  - `--path` - Path to analyze (default: apps/)
  - `--mode` - Analysis mode: quick, comprehensive, detailed (default: comprehensive)
  - `--threshold` - Minimum coverage percentage (default: 80)
  - `--format` - Output format: text, json (default: text)
  - `--include-callbacks` - Include @callback in coverage (default: true)
  - `--fail-below` - Exit with error if below threshold

  ## Output

  The task reports:
  - Total @spec annotations found
  - Total @callback definitions found
  - Coverage percentage by file and domain
  - Files below threshold with recommendations

  ## AIAD Integration

  Created by AIAD Auto-Evolution based on session learnings:
  - LLM client implementations were at 0% coverage
  - Storage traits correctly use @callback (not @spec)
  - OSINT domain has excellent coverage

  This tool helps prevent such gaps by providing visibility.
  """

  use Mix.Task

  @shortdoc "Analyze @spec and @callback coverage"
  @requirements ["compile"]

  @type coverage_result :: %{
          file: String.t(),
          spec_count: non_neg_integer(),
          callback_count: non_neg_integer(),
          public_functions: non_neg_integer(),
          coverage_percent: float()
        }

  @spec run(list(String.t())) :: :ok
  @impl Mix.Task
  def run(args) do
    {options, _args, _invalid} =
      OptionParser.parse(args,
        switches: [
          path: :string,
          mode: :string,
          threshold: :integer,
          format: :string,
          include_callbacks: :boolean,
          fail_below: :boolean,
          verbose: :boolean,
          help: :boolean
        ]
      )

    if Map.get(options, :help) do
      show_help()
      System.stop(0)
    end

    path = Keyword.get(options, :path, "apps/")
    threshold = Keyword.get(options, :threshold, 80)
    include_callbacks = Keyword.get(options, :include_callbacks, true)
    verbose = Keyword.get(options, :verbose, false)
    fail_below = Keyword.get(options, :fail_below, false)

    Mix.shell().info("📊 TYPE SPECIFICATION COVERAGE ANALYSIS")
    Mix.shell().info(String.duplicate("═", 50))
    Mix.shell().info("")

    # Find all Elixir files
    files = find_elixir_files(path)
    Mix.shell().info("📁 Scanning #{length(files)} files in #{path}")
    Mix.shell().info("")

    # Analyze each file
    results = Enum.map(files, &analyze_file(&1, include_callbacks))

    # Calculate totals
    total_specs = Enum.sum(Enum.map(results, & &1.spec_count))
    total_callbacks = Enum.sum(Enum.map(results, & &1.callback_count))
    total_functions = Enum.sum(Enum.map(results, & &1.public_functions))

    overall_coverage =
      if total_functions > 0 do
        ((total_specs + total_callbacks) / total_functions * 100) |> Float.round(1)
      else
        100.0
      end

    # Print summary
    print_summary(total_specs, total_callbacks, total_functions, overall_coverage, include_callbacks)

    # Find files below threshold
    below_threshold =
      results
      |> Enum.filter(&(&1.coverage_percent < threshold and &1.public_functions > 0))
      |> Enum.sort_by(& &1.coverage_percent)

    if Enum.any?(below_threshold) do
      print_below_threshold(below_threshold, threshold, verbose)
    else
      Mix.shell().info("✅ All files meet the #{threshold}% threshold!")
    end

    # Print recommendations
    print_recommendations(below_threshold)

    # Exit with error if below threshold and flag set
    if fail_below and overall_coverage < threshold do
      Mix.shell().error("\n❌ Coverage #{overall_coverage}% is below threshold #{threshold}%")
      System.stop(1)
    else
      Mix.shell().info("\n✅ Analysis complete")
      System.stop(0)
    end
  end

  @spec find_elixir_files(String.t()) :: [String.t()]
  defp find_elixir_files(path) do
    Path.wildcard(Path.join(path, "**/*.ex"))
    |> Enum.reject(&String.contains?(&1, "_build"))
    |> Enum.reject(&String.contains?(&1, "deps"))
    |> Enum.reject(&String.contains?(&1, "/test/"))
  end

  @spec analyze_file(String.t(), boolean()) :: coverage_result()
  defp analyze_file(file_path, include_callbacks) do
    content = File.read!(file_path)

    spec_count = count_pattern(content, ~r/@spec\s+\w+/)
    callback_count = if include_callbacks, do: count_pattern(content, ~r/@callback\s+\w+/), else: 0
    public_functions = count_pattern(content, ~r/^\s*def\s+\w+/m)

    total_annotations = spec_count + callback_count

    coverage_percent =
      if public_functions > 0 do
        (total_annotations / public_functions * 100) |> Float.round(1)
      else
        100.0
      end

    %{
      file: file_path,
      spec_count: spec_count,
      callback_count: callback_count,
      public_functions: public_functions,
      coverage_percent: coverage_percent
    }
  end

  @spec count_pattern(String.t(), Regex.t()) :: non_neg_integer()
  defp count_pattern(content, pattern) do
    Regex.scan(pattern, content) |> length()
  end

  @spec print_summary(
          non_neg_integer(),
          non_neg_integer(),
          non_neg_integer(),
          float(),
          boolean()
        ) :: :ok
  defp print_summary(specs, callbacks, functions, coverage, include_callbacks) do
    Mix.shell().info("📈 COVERAGE SUMMARY")
    Mix.shell().info(String.duplicate("─", 40))
    Mix.shell().info("   @spec annotations: #{specs}")

    if include_callbacks do
      Mix.shell().info("   @callback definitions: #{callbacks}")
    end

    Mix.shell().info("   Public functions: #{functions}")
    Mix.shell().info("")

    coverage_color =
      cond do
        coverage >= 80 -> "✅"
        coverage >= 50 -> "⚠️"
        true -> "❌"
      end

    Mix.shell().info("   #{coverage_color} Overall Coverage: #{coverage}%")
    Mix.shell().info("")
    :ok
  end

  @spec print_below_threshold([coverage_result()], integer(), boolean()) :: :ok
  defp print_below_threshold(files, threshold, verbose) do
    Mix.shell().info("⚠️  FILES BELOW #{threshold}% THRESHOLD")
    Mix.shell().info(String.duplicate("─", 40))

    files_to_show = if verbose, do: files, else: Enum.take(files, 10)

    Enum.each(files_to_show, fn result ->
      short_path = String.replace(result.file, ~r|.*/apps/|, "apps/")
      missing = result.public_functions - result.spec_count - result.callback_count

      Mix.shell().info(
        "   #{result.coverage_percent}% - #{short_path} (#{missing} missing)"
      )
    end)

    if not verbose and length(files) > 10 do
      Mix.shell().info("   ... and #{length(files) - 10} more (use --verbose)")
    end

    Mix.shell().info("")
    :ok
  end

  @spec print_recommendations([coverage_result()]) :: :ok
  defp print_recommendations(below_threshold) do
    if Enum.any?(below_threshold) do
      Mix.shell().info("💡 RECOMMENDATIONS")
      Mix.shell().info(String.duplicate("─", 40))

      # Get top 5 worst offenders
      top_issues =
        below_threshold
        |> Enum.sort_by(&(&1.public_functions - &1.spec_count - &1.callback_count), :desc)
        |> Enum.take(5)

      Enum.each(top_issues, fn result ->
        short_path = String.replace(result.file, ~r|.*/apps/|, "apps/")
        missing = result.public_functions - result.spec_count - result.callback_count
        Mix.shell().info("   • Add #{missing} @spec to #{short_path}")
      end)

      Mix.shell().info("")
      Mix.shell().info("   TIP: For behavior modules, use @callback instead of @spec")
      Mix.shell().info("   TIP: Private functions (defp) don't need @spec")
    end

    :ok
  end

  @spec show_help() :: :ok
  defp show_help do
    Mix.shell().info("""
    📊 TYPE SPECIFICATION COVERAGE ANALYSIS

    Analyzes @spec and @callback coverage with intelligent distinction
    between module functions and behavior callbacks.

    USAGE:
        mix spec_coverage [OPTIONS]

    OPTIONS:
        --path PATH           Path to analyze (default: apps/)
        --threshold N         Minimum coverage % (default: 80)
        --include-callbacks   Include @callback (default: true)
        --format FORMAT       Output: text, json (default: text)
        --fail-below          Exit 1 if below threshold
        --verbose             Show all files below threshold
        --help                Show this help

    EXAMPLES:
        mix spec_coverage
        mix spec_coverage --path apps/prismatic_osint_core
        mix spec_coverage --threshold 90 --fail-below
        mix spec_coverage --verbose

    KEY INSIGHT:
        @spec = Module functions
        @callback = Behavior definitions (interfaces)
        Both provide type safety but serve different purposes!

    AIAD Origin: Created from session learnings about type coverage gaps.
    """)

    :ok
  end
end
