# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: Complexity audit mix task emits human-readable complexity report.
#
defmodule Mix.Tasks.Complexity do
  @moduledoc """
  Analyze code complexity across the codebase.

  Measures various complexity metrics to identify modules and functions
  that may benefit from refactoring.

  ## Usage

      mix complexity              # Analyze all modules
      mix complexity --app prismatic  # Specific app
      mix complexity --threshold 10   # Only show complexity > threshold
      mix complexity --json       # JSON output
      mix complexity --top 20     # Show top N complex files

  ## Metrics

  - **Cyclomatic**: Branch count (if, case, cond, with, try)
  - **Cognitive**: Mental effort to understand (nesting, recursion)
  - **LOC**: Lines of code per function
  - **Depth**: Maximum nesting depth
  - **Arity**: Function parameter count

  ## Thresholds

  - Cyclomatic: 10+ is high, 20+ is very high
  - Cognitive: 15+ is high, 25+ is very high
  - LOC per function: 50+ is high, 100+ is very high
  - Nesting depth: 4+ is high, 6+ is very high
  """

  use Mix.Task

  @shortdoc "Analyze code complexity"

  @switches [
    app: :string,
    threshold: :integer,
    json: :boolean,
    top: :integer,
    verbose: :boolean,
    metric: :string
  ]

  @branch_keywords ~w(if unless case cond with try receive)

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    unless Map.get(opts, :json) do
      IO.puts("")
      IO.puts("\e[1;35m🧮 CODE COMPLEXITY ANALYZER\e[0m")
      IO.puts("\e[90m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\e[0m")
      IO.puts("")
    end

    start_time = System.monotonic_time(:millisecond)

    files = collect_files(opts)
    results = analyze_files(files, opts)
    filtered = filter_results(results, opts)
    sorted = sort_results(filtered, opts)

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    stats = calculate_stats(results)

    output = %{
      results: sorted,
      stats: stats,
      files_analyzed: length(files),
      duration_ms: duration,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    if Map.get(opts, :json) do
      IO.puts(Jason.encode!(output, pretty: true))
    else
      output_results(output, opts)
    end
  end

  defp collect_files(opts) do
    base_path = Path.join(File.cwd!(), "apps")

    paths =
      case Map.get(opts, :app) do
        nil ->
          Path.wildcard(Path.join(base_path, "*/lib/**/*.ex"))

        app ->
          Path.wildcard(Path.join([base_path, app, "lib/**/*.ex"]))
      end

    # Filter out test files and generated files
    Enum.reject(paths, fn path ->
      String.contains?(path, "/test/") ||
        String.contains?(path, "_test.ex") ||
        String.contains?(path, "/priv/")
    end)
  end

  defp analyze_files(files, opts) do
    files
    |> Task.async_stream(
      fn path -> analyze_file(path, opts) end,
      max_concurrency: System.schedulers_online() * 2,
      timeout: 30_000
    )
    |> Enum.flat_map(fn
      {:ok, result} when not is_nil(result) -> [result]
      _ -> []
    end)
  end

  defp analyze_file(path, _opts) do
    case File.read(path) do
      {:ok, content} ->
        lines = String.split(content, "\n")
        line_count = length(lines)

        # Skip tiny files
        if line_count < 10 do
          nil
        else
          functions = extract_functions(content)
          module_name = extract_module_name(content)

          cyclomatic = calculate_cyclomatic(content)
          cognitive = calculate_cognitive(content)
          max_depth = calculate_max_depth(content)
          max_arity = calculate_max_arity(functions)
          avg_function_length = calculate_avg_function_length(functions, line_count)

          # Calculate composite score
          composite_score =
            calculate_composite_score(
              cyclomatic,
              cognitive,
              max_depth,
              avg_function_length
            )

          %{
            file: path,
            module: module_name,
            line_count: line_count,
            function_count: length(functions),
            cyclomatic: cyclomatic,
            cognitive: cognitive,
            max_depth: max_depth,
            max_arity: max_arity,
            avg_function_length: avg_function_length,
            composite_score: composite_score,
            functions: Enum.take(Enum.sort_by(functions, & &1.complexity, :desc), 5),
            warnings: generate_warnings(cyclomatic, cognitive, max_depth, avg_function_length)
          }
        end

      _ ->
        nil
    end
  end

  defp extract_module_name(content) do
    case Regex.run(~r/defmodule\s+([A-Z][\w\.]+)/, content) do
      [_, name] -> name
      _ -> "Unknown"
    end
  end

  defp extract_functions(content) do
    # Match function definitions with their bodies
    pattern = ~r/(?:def|defp)\s+(\w+)\s*\(([^)]*)\)/

    Regex.scan(pattern, content)
    |> Enum.map(fn
      [full_match, name, args] ->
        arity = count_arity(args)
        # Estimate complexity based on surrounding context
        complexity = estimate_function_complexity(content, full_match, name)

        %{
          name: name,
          arity: arity,
          complexity: complexity
        }

      _ ->
        nil
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq_by(fn f -> {f.name, f.arity} end)
  end

  defp count_arity(""), do: 0

  defp count_arity(args) do
    args
    |> String.split(",")
    |> Enum.count(fn arg ->
      trimmed = String.trim(arg)
      trimmed != "" && !String.starts_with?(trimmed, "\\\\")
    end)
  end

  defp estimate_function_complexity(content, _full_match, name) do
    # Find function body and count branches
    pattern = ~r/(?:def|defp)\s+#{Regex.escape(name)}\s*\([^)]*\)[^d]*?(?:do|,\s*do:)/

    case Regex.run(pattern, content) do
      [match] ->
        # Count branches in the match context
        branches =
          Enum.reduce(@branch_keywords, 0, fn keyword, acc ->
            acc + count_occurrences(match, keyword)
          end)

        max(1, branches)

      _ ->
        1
    end
  end

  defp calculate_cyclomatic(content) do
    # Cyclomatic complexity = E - N + 2P
    # Simplified: count decision points + 1

    branch_count =
      Enum.reduce(@branch_keywords, 0, fn keyword, acc ->
        acc + count_keyword_occurrences(content, keyword)
      end)

    # Count pattern matching clauses
    pattern_count = count_pattern_clauses(content)

    # Count boolean operators
    bool_count = count_boolean_operators(content)

    1 + branch_count + pattern_count + bool_count
  end

  defp calculate_cognitive(content) do
    # Cognitive complexity measures mental effort
    # Penalizes nesting and recursion more heavily

    lines = String.split(content, "\n")
    base_complexity = calculate_cyclomatic(content)

    # Add nesting penalty
    nesting_penalty =
      Enum.reduce(lines, 0, fn line, acc ->
        depth = count_leading_spaces(line) |> div(2)
        if depth > 2, do: acc + (depth - 2), else: acc
      end)

    # Add recursion penalty (self-calls)
    recursion_penalty = count_recursion(content)

    base_complexity + div(nesting_penalty, 10) + recursion_penalty * 2
  end

  defp calculate_max_depth(content) do
    lines = String.split(content, "\n")

    Enum.reduce(lines, 0, fn line, max_depth ->
      # Count indentation as proxy for nesting
      depth = count_leading_spaces(line) |> div(2)
      max(max_depth, depth)
    end)
  end

  defp calculate_max_arity(functions) do
    if Enum.empty?(functions) do
      0
    else
      Enum.max_by(functions, & &1.arity).arity
    end
  end

  defp calculate_avg_function_length(functions, total_lines) do
    count = length(functions)

    if count == 0 do
      0
    else
      # Rough estimate: total lines / function count
      div(total_lines, count)
    end
  end

  defp calculate_composite_score(cyclomatic, cognitive, max_depth, avg_length) do
    # Weighted composite score
    cyclomatic_weight = 0.3
    cognitive_weight = 0.35
    depth_weight = 0.2
    length_weight = 0.15

    normalized_cyclomatic = min(cyclomatic / 50.0, 1.0)
    normalized_cognitive = min(cognitive / 100.0, 1.0)
    normalized_depth = min(max_depth / 10.0, 1.0)
    normalized_length = min(avg_length / 100.0, 1.0)

    score =
      (normalized_cyclomatic * cyclomatic_weight +
         normalized_cognitive * cognitive_weight +
         normalized_depth * depth_weight +
         normalized_length * length_weight) * 100

    Float.round(score, 1)
  end

  defp generate_warnings(cyclomatic, cognitive, max_depth, avg_length) do
    warnings = []

    warnings =
      if cyclomatic > 20 do
        ["Very high cyclomatic complexity (#{cyclomatic})" | warnings]
      else
        if cyclomatic > 10 do
          ["High cyclomatic complexity (#{cyclomatic})" | warnings]
        else
          warnings
        end
      end

    warnings =
      if cognitive > 25 do
        ["Very high cognitive complexity (#{cognitive})" | warnings]
      else
        if cognitive > 15 do
          ["High cognitive complexity (#{cognitive})" | warnings]
        else
          warnings
        end
      end

    warnings =
      if max_depth > 6 do
        ["Very deep nesting (#{max_depth} levels)" | warnings]
      else
        if max_depth > 4 do
          ["Deep nesting (#{max_depth} levels)" | warnings]
        else
          warnings
        end
      end

    warnings =
      if avg_length > 100 do
        ["Very long functions (avg #{avg_length} lines)" | warnings]
      else
        if avg_length > 50 do
          ["Long functions (avg #{avg_length} lines)" | warnings]
        else
          warnings
        end
      end

    warnings
  end

  defp count_keyword_occurrences(content, keyword) do
    # Match keyword followed by space or newline (not part of identifier)
    pattern = ~r/\b#{Regex.escape(keyword)}\b\s/
    length(Regex.scan(pattern, content))
  end

  defp count_occurrences(content, keyword) do
    String.split(content, keyword) |> length() |> Kernel.-(1) |> max(0)
  end

  defp count_pattern_clauses(content) do
    # Count -> arrows (pattern match clauses)
    arrow_count = length(Regex.scan(~r/\s->\s/, content))
    # Subtract obvious non-pattern matches (type specs, etc)
    spec_count = length(Regex.scan(~r/@spec/, content))
    max(0, arrow_count - spec_count)
  end

  defp count_boolean_operators(content) do
    and_count = length(Regex.scan(~r/\b(and|&&)\b/, content))
    or_count = length(Regex.scan(~r/\b(or|\|\|)\b/, content))
    and_count + or_count
  end

  defp count_leading_spaces(line) do
    case Regex.run(~r/^(\s*)/, line) do
      [_, spaces] -> String.length(spaces)
      _ -> 0
    end
  end

  defp count_recursion(content) do
    # Find function names and check if they call themselves
    functions =
      Regex.scan(~r/def(?:p)?\s+(\w+)/, content)
      |> Enum.map(fn [_, name] -> name end)
      |> Enum.uniq()

    Enum.reduce(functions, 0, fn name, acc ->
      # Check if function name appears after its definition
      pattern = ~r/def(?:p)?\s+#{Regex.escape(name)}.*?(?:#{Regex.escape(name)}\s*\()/s
      if Regex.match?(pattern, content), do: acc + 1, else: acc
    end)
  end

  defp filter_results(results, opts) do
    threshold = Map.get(opts, :threshold, 0)

    Enum.filter(results, fn r ->
      r.composite_score >= threshold
    end)
  end

  defp sort_results(results, opts) do
    metric = opts[:metric] || "composite"

    sorted =
      case metric do
        "cyclomatic" -> Enum.sort_by(results, & &1.cyclomatic, :desc)
        "cognitive" -> Enum.sort_by(results, & &1.cognitive, :desc)
        "depth" -> Enum.sort_by(results, & &1.max_depth, :desc)
        "lines" -> Enum.sort_by(results, & &1.line_count, :desc)
        _ -> Enum.sort_by(results, & &1.composite_score, :desc)
      end

    top = Map.get(opts, :top, 30)
    Enum.take(sorted, top)
  end

  defp calculate_stats(results) do
    if Enum.empty?(results) do
      %{
        total_files: 0,
        avg_cyclomatic: 0,
        avg_cognitive: 0,
        avg_depth: 0,
        total_lines: 0,
        total_functions: 0,
        high_complexity_count: 0,
        very_high_complexity_count: 0
      }
    else
      count = length(results)
      total_cyclomatic = Enum.sum(Enum.map(results, & &1.cyclomatic))
      total_cognitive = Enum.sum(Enum.map(results, & &1.cognitive))
      total_depth = Enum.sum(Enum.map(results, & &1.max_depth))
      total_lines = Enum.sum(Enum.map(results, & &1.line_count))
      total_functions = Enum.sum(Enum.map(results, & &1.function_count))

      high_count =
        Enum.count(results, fn r -> r.composite_score >= 30 && r.composite_score < 50 end)

      very_high_count = Enum.count(results, fn r -> r.composite_score >= 50 end)

      %{
        total_files: count,
        avg_cyclomatic: Float.round(total_cyclomatic / count, 1),
        avg_cognitive: Float.round(total_cognitive / count, 1),
        avg_depth: Float.round(total_depth / count, 1),
        total_lines: total_lines,
        total_functions: total_functions,
        high_complexity_count: high_count,
        very_high_complexity_count: very_high_count
      }
    end
  end

  defp output_results(output, opts) do
    # Output high complexity files
    high_complexity = Enum.filter(output.results, fn r -> r.composite_score >= 50 end)

    medium_complexity =
      Enum.filter(output.results, fn r ->
        r.composite_score >= 30 && r.composite_score < 50
      end)

    unless Enum.empty?(high_complexity) do
      IO.puts("\e[1;31m🔴 VERY HIGH COMPLEXITY\e[0m")
      IO.puts("")
      Enum.each(high_complexity, &output_file(&1, opts))
      IO.puts("")
    end

    unless Enum.empty?(medium_complexity) do
      IO.puts("\e[1;33m🟡 HIGH COMPLEXITY\e[0m")
      IO.puts("")
      Enum.each(Enum.take(medium_complexity, 15), &output_file(&1, opts))
      IO.puts("")
    end

    remaining = Enum.filter(output.results, fn r -> r.composite_score < 30 end)

    unless Enum.empty?(remaining) do
      IO.puts("\e[1m📋 OTHER FILES\e[0m")
      IO.puts("")
      Enum.each(Enum.take(remaining, 10), &output_file(&1, opts))
      IO.puts("")
    end

    output_stats(output.stats, output.duration_ms)
  end

  defp output_file(result, opts) do
    score_color =
      cond do
        result.composite_score >= 50 -> "31"
        result.composite_score >= 30 -> "33"
        true -> "32"
      end

    short_path = String.replace(result.file, File.cwd!() <> "/", "")

    IO.puts(
      "  \e[#{score_color}m#{Float.round(result.composite_score, 1)}%\e[0m #{result.module}"
    )

    IO.puts("     \e[90m#{short_path}\e[0m")

    IO.puts(
      "     \e[36mCyclomatic:\e[0m #{result.cyclomatic}  \e[36mCognitive:\e[0m #{result.cognitive}  \e[36mDepth:\e[0m #{result.max_depth}  \e[36mFunctions:\e[0m #{result.function_count}"
    )

    if Map.get(opts, :verbose) && !Enum.empty?(result.warnings) do
      Enum.each(result.warnings, fn warning ->
        IO.puts("     \e[33m⚠ #{warning}\e[0m")
      end)
    end

    IO.puts("")
  end

  defp output_stats(stats, duration) do
    IO.puts("\e[90m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\e[0m")
    IO.puts("\e[1m📊 SUMMARY\e[0m")
    IO.puts("")
    IO.puts("  Files analyzed: #{stats.total_files}")
    IO.puts("  Total lines: #{format_number(stats.total_lines)}")
    IO.puts("  Total functions: #{format_number(stats.total_functions)}")
    IO.puts("")
    IO.puts("  \e[1mAverages:\e[0m")
    IO.puts("    Cyclomatic complexity: #{stats.avg_cyclomatic}")
    IO.puts("    Cognitive complexity: #{stats.avg_cognitive}")
    IO.puts("    Max nesting depth: #{stats.avg_depth}")
    IO.puts("")

    if stats.very_high_complexity_count > 0 do
      IO.puts("  \e[31mVery high complexity files: #{stats.very_high_complexity_count}\e[0m")
    end

    if stats.high_complexity_count > 0 do
      IO.puts("  \e[33mHigh complexity files: #{stats.high_complexity_count}\e[0m")
    end

    IO.puts("")
    IO.puts("  \e[90mAnalysis completed in #{duration}ms\e[0m")
    IO.puts("")
  end

  defp format_number(num) when num >= 1_000_000, do: "#{Float.round(num / 1_000_000, 2)}M"
  defp format_number(num) when num >= 1_000, do: "#{Float.round(num / 1_000, 1)}K"
  defp format_number(num), do: "#{num}"
end
