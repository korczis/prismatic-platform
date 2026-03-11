defmodule Mix.Tasks.Quality.Debt do
  @moduledoc """
  Architecture Debt Detector - Proactive technical debt detection and analysis.

  ## Usage

      mix quality.debt              # Quick scan
      mix quality.debt --full       # Full scan with report
      mix quality.debt --module X   # Analyze specific module
      mix quality.debt --format json # JSON output
      mix quality.debt --trend      # Trend analysis
      mix quality.debt --check-commit # Check staged changes
      mix quality.debt --recommendations # Get recommendations
  """

  use Mix.Task

  @shortdoc "Analyze architecture debt across the codebase"

  @requirements ["app.start"]

  @impl Mix.Task
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          full: :boolean,
          module: :string,
          format: :string,
          trend: :boolean,
          check_commit: :boolean,
          recommendations: :boolean,
          verbose: :boolean,
          threshold: :float
        ],
        aliases: [
          f: :full,
          m: :module,
          t: :trend,
          c: :check_commit,
          r: :recommendations,
          v: :verbose
        ]
      )

    Mix.shell().info("")
    Mix.shell().info("==================================================================")
    Mix.shell().info("ARCHITECTURE DEBT DETECTOR")
    Mix.shell().info("==================================================================")
    Mix.shell().info("")

    start_time = System.monotonic_time(:millisecond)
    result = run_analysis(opts)
    duration = System.monotonic_time(:millisecond) - start_time

    display_results(result, duration, opts)

    if Map.get(opts, :recommendations), do: display_recommendations(result)

    exit_code = calculate_exit_code(result, Map.get(opts, :threshold, 0.7))
    if exit_code != 0, do: exit({:shutdown, exit_code})
  end

  defp run_analysis(opts) do
    cond do
      Map.get(opts, :trend) -> analyze_trend()
      Map.get(opts, :check_commit) -> check_commit()
      Map.get(opts, :module) -> analyze_module(Map.get(opts, :module))
      Map.get(opts, :full) -> full_scan()
      true -> quick_scan()
    end
  end

  defp quick_scan do
    case get_detector_status() do
      {:ok, status} -> Map.put(status, :source, :genserver)
      {:error, _} -> direct_scan()
    end
  end

  defp full_scan do
    case trigger_scan() do
      {:ok, result} -> Map.put(result, :source, :genserver_fresh)
      {:error, _} -> direct_scan()
    end
  end

  defp direct_scan do
    Mix.shell().info("Analyzing files directly...")
    files = Path.wildcard("apps/*/lib/**/*.ex") |> Enum.reject(&String.contains?(&1, "/test/"))
    Mix.shell().info("Scanning #{length(files)} files...")

    file_results = Enum.map(files, &analyze_file/1)
    aggregate_results(file_results)
  end

  defp analyze_file(file) do
    try do
      content = File.read!(file)
      lines = String.split(content, "\n")
      complexity = analyze_complexity(content, lines)
      coupling = analyze_coupling(content)
      duplication = analyze_duplication(lines)
      debt_score = calculate_debt_score(complexity, coupling, duplication)

      %{
        file: file,
        debt_score: debt_score,
        debt_category: categorize_debt(debt_score),
        complexity: complexity,
        coupling: coupling,
        duplication: duplication,
        line_count: length(lines)
      }
    rescue
      _ -> %{file: file, debt_score: 0.0, debt_category: :none, error: true}
    end
  end

  defp analyze_complexity(content, lines) do
    patterns = [
      ~r/\bif\b/,
      ~r/\bcase\b/,
      ~r/\bcond\b/,
      ~r/\bwith\b/,
      ~r/\b(and|or)\b/,
      ~r/\|\|/,
      ~r/&&/,
      ~r/\brescue\b/,
      ~r/\bcatch\b/
    ]

    cyclomatic =
      patterns
      |> Enum.map(&(Regex.scan(&1, content) |> length()))
      |> Enum.sum()
      |> Kernel.+(1)

    nesting =
      lines
      |> Enum.map(fn l ->
        case Regex.run(~r/^(\s*)/, l) do
          [_, s] -> div(String.length(s), 2)
          _ -> 0
        end
      end)
      |> Enum.max(fn -> 0 end)

    func_count = Regex.scan(~r/^\s*(def|defp)\s+\w+/, content, multiline: true) |> length()
    avg_len = if func_count > 0, do: Float.round(length(lines) / func_count, 1), else: 0.0

    %{
      cyclomatic: cyclomatic,
      cognitive: cyclomatic * (1 + nesting * 0.1),
      nesting_depth: nesting,
      function_count: func_count,
      avg_function_length: avg_len
    }
  end

  defp analyze_coupling(content) do
    efferent = Regex.scan(~r/^\s*(alias|import|use)\s+/, content, multiline: true) |> length()
    %{efferent: efferent, afferent: 0, instability: if(efferent > 0, do: 1.0, else: 0.0)}
  end

  defp analyze_duplication(lines) do
    significant = lines |> Enum.map(&String.trim/1) |> Enum.filter(&(String.length(&1) > 10))
    frequencies = Enum.frequencies(significant)

    duplicated =
      frequencies
      |> Enum.filter(fn {_, c} -> c > 1 end)
      |> Enum.map(fn {_, c} -> c - 1 end)
      |> Enum.sum()

    total = length(lines) - Enum.count(lines, &(String.trim(&1) == ""))
    ratio = if total > 0, do: Float.round(duplicated / total, 3), else: 0.0
    %{duplicated_lines: duplicated, duplication_ratio: ratio, total_lines: total}
  end

  defp calculate_debt_score(c, k, d) do
    Float.round(
      min(1.0, c.cyclomatic / 50.0) * 0.4 +
        min(1.0, k.efferent / 30.0) * 0.3 +
        min(1.0, d.duplication_ratio * 5) * 0.3,
      3
    )
  end

  defp categorize_debt(s) when s >= 0.9, do: :critical
  defp categorize_debt(s) when s >= 0.7, do: :high
  defp categorize_debt(s) when s >= 0.5, do: :medium
  defp categorize_debt(s) when s >= 0.3, do: :low
  defp categorize_debt(_), do: :none

  defp aggregate_results(results) do
    valid = Enum.reject(results, &Map.get(&1, :error, false))

    if valid == [] do
      %{
        total_files: length(results),
        analyzed_files: 0,
        average_debt_score: 0.0,
        debt_category: :none,
        by_category: %{}
      }
    else
      total = valid |> Enum.map(&Map.get(&1, :debt_score, 0)) |> Enum.sum()
      avg = Float.round(total / length(valid), 3)

      by_cat =
        valid
        |> Enum.group_by(&Map.get(&1, :debt_category, :none))
        |> Enum.map(fn {k, v} -> {k, length(v)} end)
        |> Enum.into(%{})

      top =
        valid
        |> Enum.sort_by(&(-Map.get(&1, :debt_score, 0)))
        |> Enum.take(10)
        |> Enum.map(&%{file: &1.file, debt_score: &1.debt_score, category: &1.debt_category})

      %{
        total_files: length(results),
        analyzed_files: length(valid),
        average_debt_score: avg,
        debt_category: categorize_debt(avg),
        by_category: by_cat,
        top_debt_files: top,
        source: :direct
      }
    end
  end

  defp analyze_trend do
    case get_trend_data() do
      {:ok, trend} ->
        trend

      {:error, _} ->
        %{error: true, message: "Trend data not available", trend: :unknown, data_points: 0}
    end
  end

  defp check_commit do
    {output, code} = System.cmd("git", ["diff", "--cached", "--name-only"])

    if code != 0 do
      %{status: :error, message: "Git error", files_checked: 0}
    else
      files =
        output
        |> String.split("\n")
        |> Enum.filter(&String.ends_with?(&1, ".ex"))
        |> Enum.filter(&File.exists?/1)

      if files == [] do
        %{status: :pass, message: "No Elixir files staged", files_checked: 0}
      else
        results = Enum.map(files, &analyze_file/1)
        agg = aggregate_results(results)
        high = results |> Enum.filter(&(Map.get(&1, :debt_score, 0) > 0.7)) |> Enum.map(& &1.file)

        if high == [] do
          Map.merge(agg, %{
            status: :pass,
            message: "No high debt introduced",
            files_checked: length(files)
          })
        else
          Map.merge(agg, %{
            status: :fail,
            message: "High debt in staged files",
            files_checked: length(files),
            high_debt_files: high
          })
        end
      end
    end
  end

  defp analyze_module(name) do
    case analyze_module_via_genserver(name) do
      {:ok, result} -> result
      {:error, _} -> analyze_module_direct(name)
    end
  end

  defp analyze_module_direct(name) do
    atom =
      try do
        String.to_existing_atom("Elixir.#{name}")
      rescue
        _ -> nil
      end

    if atom && Code.ensure_loaded?(atom) do
      case atom.module_info(:compile)[:source] do
        nil ->
          %{error: true, message: "Source not found for #{name}"}

        src ->
          file = to_string(src)

          if File.exists?(file),
            do: analyze_file(file),
            else: %{error: true, message: "File not found: #{file}"}
      end
    else
      %{error: true, message: "Module not found: #{name}"}
    end
  end

  defp get_detector_status do
    try do
      case GenServer.call(Prismatic.Safety.ArchitectureDebtDetector, :get_status, 5000) do
        s when is_map(s) -> {:ok, s}
        _ -> {:error, :invalid}
      end
    catch
      :exit, _ -> {:error, :not_running}
    end
  end

  defp trigger_scan do
    try do
      case GenServer.call(Prismatic.Safety.ArchitectureDebtDetector, :scan_now, 60_000) do
        {:ok, r} -> {:ok, r}
        _ -> {:error, :failed}
      end
    catch
      :exit, _ -> {:error, :not_running}
    end
  end

  defp analyze_module_via_genserver(name) do
    try do
      case GenServer.call(
             Prismatic.Safety.ArchitectureDebtDetector,
             {:analyze_module, name},
             30_000
           ) do
        {:ok, r} -> {:ok, r}
        _ -> {:error, :failed}
      end
    catch
      :exit, _ -> {:error, :not_running}
    end
  end

  defp get_trend_data do
    try do
      case GenServer.call(Prismatic.Safety.ArchitectureDebtDetector, :analyze_trend, 10_000) do
        {:ok, t} -> {:ok, t}
        _ -> {:error, :unavailable}
      end
    catch
      :exit, _ -> {:error, :not_running}
    end
  end

  defp display_results(result, duration, opts) do
    if Map.get(result, :error) do
      Mix.shell().error("Error: #{result.message}")
    else
      cat = Map.get(result, :debt_category, :unknown)
      score = Map.get(result, :debt_score, Map.get(result, :average_debt_score, 0))
      Mix.shell().info("Debt Level: #{cat |> to_string() |> String.upcase()}")
      Mix.shell().info("Debt Score: #{Float.round(score * 100, 1)}%")
      Mix.shell().info("")

      if Map.has_key?(result, :total_files) do
        Mix.shell().info("Files: #{result.analyzed_files}/#{result.total_files}")
        by_cat = Map.get(result, :by_category, %{})

        Mix.shell().info(
          "Critical: #{Map.get(by_cat, :critical, 0)}, High: #{Map.get(by_cat, :high, 0)}, " <>
            "Medium: #{Map.get(by_cat, :medium, 0)}, Low: #{Map.get(by_cat, :low, 0)}, Clean: #{Map.get(by_cat, :none, 0)}"
        )
      end

      if Map.get(opts, :verbose) && Map.has_key?(result, :top_debt_files) do
        Mix.shell().info("\nTop Debt Files:")

        Enum.each(result.top_debt_files, fn f ->
          Mix.shell().info("  #{Float.round(f.debt_score * 100, 1)}% - #{f.file}")
        end)
      end

      if Map.has_key?(result, :status) do
        Mix.shell().info("\nCommit Check: #{if result.status == :pass, do: "PASS", else: "FAIL"}")
        Mix.shell().info("Message: #{result.message}")
      end
    end

    Mix.shell().info("\n==================================================================")
    Mix.shell().info("Completed in #{duration}ms")
    Mix.shell().info("==================================================================\n")
  end

  defp display_recommendations(result) do
    Mix.shell().info("\n== RECOMMENDATIONS ==\n")

    case Map.get(result, :debt_category, :none) do
      :critical -> Mix.shell().info("CRITICAL: Immediate refactoring required")
      :high -> Mix.shell().info("HIGH: Plan refactoring for next sprint")
      :medium -> Mix.shell().info("MEDIUM: Monitor and improve gradually")
      :low -> Mix.shell().info("LOW: Good code health")
      :none -> Mix.shell().info("CLEAN: Excellent code quality")
      _ -> Mix.shell().info("Analysis incomplete")
    end

    if Map.has_key?(result, :top_debt_files) && result.top_debt_files != [] do
      Mix.shell().info("\nPriority files:")

      result.top_debt_files
      |> Enum.take(5)
      |> Enum.each(fn f -> Mix.shell().info("  - #{f.file}") end)
    end
  end

  defp calculate_exit_code(result, threshold) do
    if Map.get(result, :error) do
      1
    else
      score = Map.get(result, :debt_score, Map.get(result, :average_debt_score, 0))
      cat = Map.get(result, :debt_category, :none)
      status = Map.get(result, :status)

      cond do
        status == :fail -> 1
        cat == :critical -> 2
        score > threshold -> 1
        true -> 0
      end
    end
  end
end
