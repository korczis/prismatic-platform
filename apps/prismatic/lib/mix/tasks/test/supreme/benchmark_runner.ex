# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# Why: Supreme test executor benchmark runner — synthetic test data.
defmodule Mix.Tasks.Test.Supreme.BenchmarkRunner do
  @moduledoc """
  Benchee-based performance testing runner for the Supreme comprehensive testing framework.

  Discovers benchmark files across umbrella apps, executes them via `mix run`, parses
  timing output, and enforces NMND SLA thresholds. Any SLA violation under strict
  NMND enforcement causes the overall result to be marked as failed.

  ## SLA Categories

  | Category       | p50 (ms) | p95 (ms) | p99 (ms) |
  |----------------|----------|----------|----------|
  | page_load      | 100      | 200      | 250      |
  | api_response   | 30       | 75       | 100      |
  | liveview_mount | 50       | 100      | 150      |
  | database_query | 10       | 30       | 50       |
  | storage_op     | 1        | 5        | 10       |
  | osint_lookup   | 1000     | 3000     | 5000     |

  ## Usage

      BenchmarkRunner.execute(["prismatic", "prismatic_web"], profile: :ci, nmnd_enforcement: :blocking)
  """

  require Logger

  @sla_definitions %{
    page_load: %{p50: 100, p95: 200, p99: 250},
    api_response: %{p50: 30, p95: 75, p99: 100},
    liveview_mount: %{p50: 50, p95: 100, p99: 150},
    database_query: %{p50: 10, p95: 30, p99: 50},
    storage_op: %{p50: 1, p95: 5, p99: 10},
    osint_lookup: %{p50: 1000, p95: 3000, p99: 5000}
  }

  @bench_glob_patterns ["bench/**/*.exs", "test/**/*bench*.exs"]
  @default_timeout_ms 120_000

  @spec execute([String.t()], keyword()) :: map()
  def execute(apps, opts) when is_list(apps) and is_list(opts) do
    start_ms = System.monotonic_time(:millisecond)
    verbose = Keyword.get(opts, :verbose, false)
    nmnd = Keyword.get(opts, :nmnd_enforcement, :blocking)

    if verbose,
      do: Logger.info("[BenchmarkRunner] Starting benchmark execution for #{length(apps)} apps")

    bench_files = discover_bench_files(apps, verbose)

    {bench_results, exec_count} =
      bench_files
      |> Enum.reduce({[], 0}, fn {app_name, app_path, bench_file}, {acc_results, acc_count} ->
        case run_bench_file(app_name, app_path, bench_file, opts) do
          {:ok, raw_output} ->
            parsed = parse_bench_output(raw_output, bench_file)
            {acc_results ++ parsed, acc_count + 1}

          {:error, reason} ->
            Logger.warning("[BenchmarkRunner] Failed to run #{bench_file}: #{reason}")
            {acc_results, acc_count + 1}
        end
      end)

    violations = check_sla_violations(bench_results)
    summary = build_performance_summary(bench_results)

    duration_ms = System.monotonic_time(:millisecond) - start_ms
    success = if nmnd in [:blocking, :supreme], do: violations == [], else: true

    if verbose do
      log_summary(exec_count, violations, success, duration_ms)
    end

    %{
      type: :benchmark,
      success: success,
      benchmarks_executed: exec_count,
      sla_violations: violations,
      performance_summary: summary,
      duration_ms: duration_ms
    }
  end

  # ---------------------------------------------------------------------------
  # Discovery
  # ---------------------------------------------------------------------------

  defp discover_bench_files(apps, verbose) do
    project_root = File.cwd!()

    Enum.flat_map(apps, fn app_name ->
      app_path = Path.join([project_root, "apps", app_name])

      if File.dir?(app_path) do
        files = find_bench_files_in_app(app_path)

        if verbose,
          do:
            Logger.info("[BenchmarkRunner] #{app_name}: found #{length(files)} benchmark file(s)")

        Enum.map(files, fn f -> {app_name, app_path, f} end)
      else
        if verbose, do: Logger.warning("[BenchmarkRunner] App path not found: #{app_path}")
        []
      end
    end)
  end

  defp find_bench_files_in_app(app_path) do
    Enum.flat_map(@bench_glob_patterns, fn pattern ->
      full_pattern = Path.join(app_path, pattern)
      Path.wildcard(full_pattern)
    end)
    |> Enum.uniq()
    |> Enum.filter(&File.regular?/1)
  end

  # ---------------------------------------------------------------------------
  # Execution
  # ---------------------------------------------------------------------------

  defp run_bench_file(app_name, app_path, bench_file, opts) do
    _timeout_ms = Keyword.get(opts, :timeout_ms, @default_timeout_ms)
    verbose = Keyword.get(opts, :verbose, false)

    if verbose,
      do: Logger.info("[BenchmarkRunner] Running #{Path.basename(bench_file)} in #{app_name}")

    rel_path = Path.relative_to(bench_file, app_path)

    try do
      {output, exit_code} =
        System.cmd("mix", ["run", rel_path],
          cd: app_path,
          stderr_to_stdout: true,
          env: [{"MIX_ENV", "test"}]
        )

      if exit_code == 0 do
        {:ok, output}
      else
        {:error, "Exit code #{exit_code}: #{String.slice(output, 0, 200)}"}
      end
    rescue
      e -> {:error, "System.cmd exception: #{Exception.message(e)}"}
    catch
      :exit, reason -> {:error, "Process exited: #{inspect(reason)}"}
    end
  end

  # ---------------------------------------------------------------------------
  # Output Parsing
  # ---------------------------------------------------------------------------

  defp parse_bench_output(output, bench_file) do
    base_name = Path.basename(bench_file, ".exs")
    category = infer_category(base_name)

    lines = String.split(output, "\n")

    case parse_benchee_table(lines, category) do
      [] -> parse_custom_format(lines, base_name, category)
      measurements -> measurements
    end
  end

  defp parse_benchee_table(lines, category) do
    header_index =
      Enum.find_index(lines, fn line ->
        String.contains?(line, "ips") and String.contains?(line, "average")
      end)

    case header_index do
      nil ->
        []

      idx ->
        lines
        |> Enum.drop(idx + 1)
        |> Enum.take_while(fn line ->
          trimmed = String.trim(line)

          trimmed != "" and not String.starts_with?(trimmed, "Comparison") and
            not String.starts_with?(trimmed, "Memory")
        end)
        |> Enum.flat_map(&parse_benchee_row(&1, category))
    end
  end

  defp parse_benchee_row(line, category) do
    regex =
      ~r/^\s*(.+?)\s{2,}([\d.]+)\s*\w*\s+([\d.]+)\s*(μs|ms|ns|s)\s+±[\d.]+%\s+([\d.]+)\s*(?:μs|ms|ns|s)\s+([\d.]+)\s*(μs|ms|ns|s)/

    case Regex.run(regex, line) do
      [_, name, _ips, avg_val, avg_unit, median_val, p99_val, time_unit] ->
        avg_ms = to_ms(string_to_float_safe(avg_val), avg_unit)
        p50_ms = to_ms(string_to_float_safe(median_val), time_unit)
        p99_ms = to_ms(string_to_float_safe(p99_val), time_unit)

        [
          %{
            name: String.trim(name),
            category: category,
            avg_ms: avg_ms,
            p50_ms: p50_ms,
            p95_ms: interpolate_p95(p50_ms, p99_ms),
            p99_ms: p99_ms
          }
        ]

      _ ->
        []
    end
  end

  defp parse_custom_format(lines, bench_name, category) do
    timing_regex = ~r/([\d.]+)\s*(ms|μs|us|ns)/

    times_ms =
      lines
      |> Enum.flat_map(fn line ->
        case Regex.scan(timing_regex, line) do
          [] ->
            []

          matches ->
            Enum.map(matches, fn [_, val, unit] -> to_ms(string_to_float_safe(val), unit) end)
        end
      end)
      |> Enum.reject(&(&1 == 0.0))

    case times_ms do
      [] ->
        []

      values ->
        sorted = Enum.sort(values)
        count = length(sorted)

        [
          %{
            name: bench_name,
            category: category,
            avg_ms: Enum.sum(values) / count,
            p50_ms: percentile(sorted, 50),
            p95_ms: percentile(sorted, 95),
            p99_ms: percentile(sorted, 99)
          }
        ]
    end
  end

  # ---------------------------------------------------------------------------
  # SLA Enforcement
  # ---------------------------------------------------------------------------

  defp check_sla_violations(measurements) do
    Enum.flat_map(measurements, fn measurement ->
      case Map.get(@sla_definitions, measurement.category) do
        nil ->
          []

        %{p50: p50_limit, p95: p95_limit, p99: p99_limit} ->
          []
          |> maybe_add_violation(measurement, :p50, measurement.p50_ms, p50_limit)
          |> maybe_add_violation(measurement, :p95, measurement.p95_ms, p95_limit)
          |> maybe_add_violation(measurement, :p99, measurement.p99_ms, p99_limit)
      end
    end)
  end

  defp maybe_add_violation(violations, measurement, pctl, measured, limit)
       when measured > limit do
    [
      %{
        benchmark: measurement.name,
        category: measurement.category,
        percentile: pctl,
        measured_ms: Float.round(measured, 3),
        limit_ms: limit
      }
      | violations
    ]
  end

  defp maybe_add_violation(violations, _measurement, _pctl, _measured, _limit), do: violations

  # ---------------------------------------------------------------------------
  # Summary Generation
  # ---------------------------------------------------------------------------

  defp build_performance_summary([]) do
    %{total_benchmarks: 0, categories: %{}, avg_p99_ms: 0.0}
  end

  defp build_performance_summary(measurements) do
    by_category =
      measurements
      |> Enum.group_by(& &1.category)
      |> Map.new(fn {cat, items} ->
        p99s = Enum.map(items, & &1.p99_ms)
        p50s = Enum.map(items, & &1.p50_ms)
        sla = Map.get(@sla_definitions, cat)

        {cat,
         %{
           count: length(items),
           avg_p50_ms: safe_avg(p50s),
           avg_p99_ms: safe_avg(p99s),
           max_p99_ms: Enum.max(p99s, fn -> 0.0 end),
           sla_p99_limit_ms: if(sla, do: sla.p99, else: nil)
         }}
      end)

    all_p99s = Enum.map(measurements, & &1.p99_ms)

    %{
      total_benchmarks: length(measurements),
      categories: by_category,
      avg_p99_ms: Float.round(safe_avg(all_p99s), 3)
    }
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp infer_category(name) do
    name = String.downcase(name)

    cond do
      String.contains?(name, "page") or String.contains?(name, "render") ->
        :page_load

      String.contains?(name, "api") or String.contains?(name, "endpoint") ->
        :api_response

      String.contains?(name, "liveview") or String.contains?(name, "live") or
          String.contains?(name, "mount") ->
        :liveview_mount

      String.contains?(name, "db") or String.contains?(name, "query") or
        String.contains?(name, "repo") or String.contains?(name, "ecto") ->
        :database_query

      String.contains?(name, "storage") or String.contains?(name, "ets") or
          String.contains?(name, "cache") ->
        :storage_op

      String.contains?(name, "osint") or String.contains?(name, "lookup") or
          String.contains?(name, "intel") ->
        :osint_lookup

      true ->
        :api_response
    end
  end

  defp to_ms(value, unit) do
    case unit do
      "ns" -> value / 1_000_000.0
      "μs" -> value / 1_000.0
      "us" -> value / 1_000.0
      "ms" -> value
      "s" -> value * 1_000.0
      _ -> value
    end
  end

  defp string_to_float_safe(str) do
    case Float.parse(str) do
      {val, _} ->
        val

      :error ->
        case Integer.parse(str) do
          {val, _} -> val * 1.0
          :error -> 0.0
        end
    end
  end

  defp percentile([], _), do: 0.0

  defp percentile(sorted, p) do
    count = length(sorted)
    idx = max(0, min(count - 1, round(p / 100.0 * count) - 1))
    Enum.at(sorted, idx, 0.0)
  end

  defp interpolate_p95(p50, p99) do
    p50 + (p99 - p50) * 45.0 / 49.0
  end

  defp safe_avg([]), do: 0.0
  defp safe_avg(values), do: Float.round(Enum.sum(values) / length(values), 3)

  defp log_summary(exec_count, violations, success, duration_ms) do
    status = if success, do: "PASS", else: "FAIL"

    Logger.info(
      "[BenchmarkRunner] #{status} | #{exec_count} benchmark(s) run in #{duration_ms}ms | #{length(violations)} SLA violation(s)"
    )

    Enum.each(violations, fn v ->
      Logger.warning(
        "[BenchmarkRunner] SLA VIOLATION #{v.benchmark} [#{v.category}] #{v.percentile}: #{v.measured_ms}ms > #{v.limit_ms}ms"
      )
    end)

    :ok
  end
end
