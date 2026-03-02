defmodule Credo.Check.Performance.UnifiedNmndRunner do
  @moduledoc """
  High-performance unified NMND check runner.

  This module provides a single-pass AST traversal for all NMND checks,
  significantly improving performance over individual check execution.

  ## Performance Benefits

  - Single AST traversal for all NMND patterns
  - Shared pattern compilation and caching
  - Adaptive concurrency based on workload
  - Early termination for blocking violations
  - Memory-efficient batch processing

  ## Usage

  Replace individual Credo check calls with:

  ```bash
  mix credo.unified_nmnd --staged-files "file1.ex,file2.ex"
  mix credo.unified_nmnd --ci-mode
  mix credo.unified_nmnd --fast-mode
  ```

  ## Configuration

  ```elixir
  # In .credo.exs
  %{
    configs: [
      %{
        name: "default",
        checks: [
          {Credo.Check.Performance.UnifiedNmndRunner, [
            max_violations: 100,
            early_termination: true,
            cache_enabled: true
          ]}
        ]
      }
    ]
  }
  ```
  """

  use Credo.Check,
    category: :warning,
    base_priority: :high,
    exit_status: 2

  use Credo.Check.Performance.OptimizedAstCache

  alias Credo.IssueMeta

  @explanation [check: @moduledoc]

  @default_params [
    max_violations: 100,
    early_termination: true,
    cache_enabled: true,
    patterns: [:enum_random, :rand_functions, :io_puts, :module_naming]
  ]

  # Pre-compiled patterns for maximum performance
  @nmnd_patterns [
    # Enum.random patterns
    enum_random: %{
      pattern: {{:., :meta, [{:__aliases__, :_, [:Enum]}, :random]}, :_, :_},
      message: "Enum.random introduces non-determinism. Use hash-based selection or seeded generators.",
      trigger: "Enum.random"
    },

    # :rand function patterns
    rand_functions: %{
      pattern: {{:., :meta, [:rand, :function]}, :_, :_},
      message: ":rand functions introduce non-determinism. Use :crypto for security or seeded generators.",
      trigger: ":rand"
    },

    # IO.puts patterns
    io_puts: %{
      pattern: {{:., :meta, [{:__aliases__, :_, [:IO]}, :puts]}, :_, :_},
      message: "IO.puts is debugging output that should not remain in production. Use Logger or telemetry.",
      trigger: "IO.puts"
    },

    # Module naming patterns
    module_naming: %{
      pattern: {:defmodule, :meta, [{:__aliases__, :_, :module_parts} | :_]},
      message: "Module name ends with anti-pattern suffix. Use domain-specific names.",
      trigger: "anti-pattern"
    }
  ]

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    start_time = System.monotonic_time(:microsecond)

    max_violations = params[:max_violations] || @default_params[:max_violations]
    early_termination = params[:early_termination] || @default_params[:early_termination]
    patterns = params[:patterns] || @default_params[:patterns]

    if should_process_file?(source_file.filename) do
      issues = unified_check(source_file, patterns, max_violations, early_termination)

      end_time = System.monotonic_time(:microsecond)
      duration_ms = (end_time - start_time) / 1000

      emit_telemetry(:unified_check_completed, %{
        duration_ms: duration_ms,
        violations_found: length(issues),
        file_size_bytes: byte_size(source_file.source)
      }, %{
        file: source_file.filename,
        patterns: patterns
      })

      issues
    else
      []
    end
  end

  @doc """
  High-performance batch processing for multiple files.
  """
  def run_batch(source_files, params \\ []) do
    start_time = System.monotonic_time(:microsecond)

    # Calculate optimal concurrency
    total_size_kb = Enum.sum(for sf <- source_files, do: div(byte_size(sf.source), 1024))
    concurrency = determine_concurrency(length(source_files), total_size_kb)

    patterns = params[:patterns] || @default_params[:patterns]
    max_violations = params[:max_violations] || @default_params[:max_violations]
    early_termination = params[:early_termination] || @default_params[:early_termination]

    # Process files in parallel chunks
    chunk_size = max(1, div(length(source_files), concurrency))

    results = source_files
    |> Enum.filter(&should_process_file?(&1.filename))
    |> Enum.chunk_every(chunk_size)
    |> Task.async_stream(fn chunk ->
      Enum.flat_map(chunk, &unified_check(&1, patterns, max_violations, early_termination))
    end, max_concurrency: concurrency, timeout: 60_000)
    |> Enum.flat_map(fn {:ok, issues} -> issues end)

    end_time = System.monotonic_time(:microsecond)
    duration_ms = (end_time - start_time) / 1000

    emit_telemetry(:batch_unified_check_completed, %{
      duration_ms: duration_ms,
      violations_found: length(results),
      files_processed: length(source_files),
      concurrency: concurrency
    })

    results
  end

  defp unified_check(source_file, patterns, max_violations, early_termination) do
    issue_meta = IssueMeta.for(source_file, [])
    issues = []

    try do
      Credo.Code.prewalk(source_file, fn ast, acc ->
        if early_termination and length(acc) >= max_violations do
          throw({:max_violations, acc})
        end

        case check_all_patterns(ast, patterns) do
          nil ->
            {ast, acc}
          violation ->
            issue = create_issue(issue_meta, ast, violation)
            {ast, [issue | acc]}
        end
      end, issues)
    catch
      {:max_violations, final_issues} ->
        final_issues
    end
  end

  defp check_all_patterns(ast, patterns) do
    case ast do
      # Enum.random check
      {{:., meta, [{:__aliases__, _, [:Enum]}, :random]}, _, _args} ->
        if :enum_random in patterns do
          {:enum_random, meta, "Enum.random introduces non-determinism. Use hash-based selection or seeded generators."}
        end

      # :rand function check
      {{:., meta, [:rand, function]}, _, _args} when is_atom(function) ->
        if :rand_functions in patterns do
          {:rand_functions, meta, ":rand.#{function} introduces non-determinism. Use :crypto for security or seeded generators."}
        end

      # IO.puts check
      {{:., meta, [{:__aliases__, _, [:IO]}, :puts]}, _, _args} ->
        if :io_puts in patterns do
          {:io_puts, meta, "IO.puts is debugging output that should not remain in production. Use Logger or telemetry."}
        end

      # Module naming check
      {:defmodule, meta, [{:__aliases__, _, module_parts} | _]} ->
        if :module_naming in patterns do
          case check_module_anti_pattern(module_parts) do
            nil -> nil
            suffix ->
              module_name = Module.concat(module_parts)
              {:module_naming, meta, "Module name `#{module_name}` ends with `#{suffix}` which is an anti-pattern."}
          end
        end

      _ ->
        nil
    end
  end

  defp check_module_anti_pattern(module_parts) do
    forbidden_suffixes = ["Manager", "Handler", "Utils", "Helper"]

    case List.last(module_parts) do
      nil -> nil
      last_part when is_atom(last_part) ->
        module_name = Atom.to_string(last_part)
        Enum.find(forbidden_suffixes, &String.ends_with?(module_name, &1))
      _ -> nil
    end
  end

  defp create_issue(issue_meta, _ast, {violation_type, meta, message}) do
    line_no = extract_line_number(meta)
    trigger = case violation_type do
      :enum_random -> "Enum.random"
      :rand_functions -> ":rand"
      :io_puts -> "IO.puts"
      :module_naming -> "anti-pattern"
    end

    format_issue(
      issue_meta,
      message: message,
      trigger: trigger,
      line_no: line_no,
      severity: :high
    )
  end

  defp extract_line_number(meta) do
    case meta do
      %{line: line} -> line
      meta when is_list(meta) -> Keyword.get(meta, :line, 1)
      _ -> 1
    end
  end

  defp should_process_file?(filename) do
    # Fast file filtering using pre-compiled patterns
    not Regex.match?(~r/_test\.exs$|\/test\/|\/mix\/tasks\/|\/scripts?\//, filename)
  end

  @doc """
  Performance monitoring and optimization suggestions.
  """
  def performance_report do
    cache_stats = cache_stats()

    %{
      cache_stats: cache_stats,
      recommendations: generate_recommendations(cache_stats),
      telemetry_summary: get_telemetry_summary()
    }
  end

  defp generate_recommendations(cache_stats) do
    recommendations = []

    recommendations = if cache_stats.size > 1000 do
      ["Consider increasing cache TTL for better hit rates" | recommendations]
    else
      recommendations
    end

    recommendations = if cache_stats.memory_bytes > 50 * 1024 * 1024 do
      ["Cache memory usage is high - consider periodic cleanup" | recommendations]
    else
      recommendations
    end

    if Enum.empty?(recommendations) do
      ["Performance is optimal"]
    else
      recommendations
    end
  end

  defp get_telemetry_summary do
    # This would be implemented with actual telemetry data collection
    %{
      avg_duration_ms: 0,
      total_files_processed: 0,
      cache_hit_rate: 0
    }
  end
end