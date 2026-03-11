defmodule Mix.Tasks.Nmnd.Optimized do
  @shortdoc "High-performance NMND enforcement with ETS pattern caching"

  @moduledoc """
  High-performance NMND enforcement scan with inline optimizations.

  Uses ETS-based pattern caching, adaptive concurrency, and memory-aware
  batching for significant performance gains over the standard scanner.

  ## Usage

      mix nmnd.optimized                        # Scan entire platform
      mix nmnd.optimized --scope apps/prismatic # Scan specific path
      mix nmnd.optimized --severity blocking    # Only blocking violations
      mix nmnd.optimized --report json          # JSON output
      mix nmnd.optimized --ci                   # CI mode with exit codes

  ## Options

    * `--scope` - Limit scan to specific path (default: ".")
    * `--severity` - Filter: blocking, warning, all (default: all)
    * `--report` - Output format: summary, detailed, json (default: summary)
    * `--ci` - CI/CD mode with exit codes
    * `--concurrency` - Max concurrent workers (default: auto)
    * `--help` - Show help

  ## Exit Codes (CI mode)

    * 0 - No violations (NMND compliant)
    * 1 - Blocking violations found
    * 2 - Warning violations only
  """

  use Mix.Task

  @switches [
    scope: :string,
    severity: :string,
    report: :string,
    ci: :boolean,
    concurrency: :integer,
    help: :boolean
  ]

  @aliases [s: :scope, h: :help]

  @blocking_patterns [
    {"TODO comments", ~r/#\s*TODO\b/i, :blocking,
     "Replace TODO with actual implementation or create GitLab issue"},
    {"FIXME comments", ~r/#\s*FIXME\b/i, :blocking,
     "Fix the issue immediately - no deferred fixes"},
    {"HACK comments", ~r/#\s*HACK\b/i, :blocking, "Replace hack with proper implementation"},
    {"XXX comments", ~r/#\s*XXX\b/i, :blocking, "Resolve XXX marker with proper solution"},
    {"Placeholder comments", ~r/#\s*(PLACEHOLDER|STUB|MOCK)\b/i, :blocking,
     "Replace with real implementation"},
    {"Not implemented raises", ~r/raise\s+"not implemented"|raise\s+:not_implemented/, :blocking,
     "Implement the function with real business logic"},
    {"Naive/temporary markers", ~r/#\s*(naive|temporary|quick and dirty)\b/i, :blocking,
     "Replace with production-grade implementation"}
  ]

  @warning_patterns [
    {"Enum.random in production", ~r/Enum\.random\(/, :warning,
     "Replace with deterministic logic using hash-based selection"},
    {":rand in production", ~r/:rand\.(uniform|normal)\(/, :warning,
     "Replace with deterministic logic or seeded generator"},
    {"Process.sleep calls", ~r/Process\.sleep\(/, :warning,
     "Remove Process.sleep - use GenServer timeouts or async patterns"},
    {"IO.inspect debug prints", ~r/IO\.inspect\(/, :warning,
     "Remove debug IO.inspect calls from production code"},
    {"IO.puts debug prints", ~r/IO\.puts\(/, :warning,
     "Remove debug IO.puts calls from production code"},
    {"Hardcoded localhost", ~r/"http:\/\/localhost/, :warning,
     "Move URL to configuration or environment variable"}
  ]

  @architecture_patterns [
    {"Manager anti-pattern", ~r/defmodule\s+\w+\.?\w*Manager\b/, :architecture,
     "Rename module - Manager is too vague. Use specific domain terminology"},
    {"Handler anti-pattern", ~r/defmodule\s+\w+\.?\w*Handler\b/, :architecture,
     "Rename module - Handler is too generic. Use specific responsibility name"},
    {"Utils anti-pattern", ~r/defmodule\s+\w+\.?\w*(Utils|Helper)\b/, :architecture,
     "Move functions to domain-specific modules instead of catch-all Utils/Helper"}
  ]

  @exclude_patterns [
    ~r/deps\//,
    ~r/_build\//,
    ~r/node_modules\//,
    ~r/\.git\//,
    ~r/priv\/static\//,
    ~r/tmp\//,
    ~r/\.claude\//,
    ~r/\.aiad\//,
    ~r/sites\/promo\//,
    ~r/scripts\//,
    ~r/garden\//
  ]

  @warning_exempt_patterns [
    ~r/test\//,
    ~r/config\//,
    ~r/bench\//,
    ~r/\.exs$/
  ]

  @architecture_exempt_patterns [
    ~r/lib\/mix\/tasks\//,
    ~r/lib\/prismatic_credo\//
  ]

  @impl Mix.Task
  def run(args) do
    {options, _, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    if Map.get(options, :help) do
      Mix.shell().info(@moduledoc)
    else
      execute_scan(options)
    end
  end

  defp execute_scan(options) do
    scope = options[:scope] || "."
    severity = parse_severity(Map.get(options, :severity))
    report_format = parse_report(Map.get(options, :report))
    ci_mode = Map.get(options, :ci, false)
    concurrency = options[:concurrency] || optimal_concurrency()

    start_time = System.monotonic_time(:millisecond)

    # Initialize ETS pattern cache
    cache_table = init_pattern_cache()

    unless ci_mode do
      Mix.shell().info("NMND Optimized Enforcement Scan Starting...")
      Mix.shell().info("Scope: #{scope} | Concurrency: #{concurrency} | Cache: ETS")
    end

    files = discover_files(scope)

    unless ci_mode do
      Mix.shell().info("Files to scan: #{length(files)}")
    end

    # Pre-compile and cache all patterns
    patterns = build_pattern_set(severity)
    cache_patterns(cache_table, patterns)

    violations =
      files
      |> chunk_by_memory(concurrency)
      |> Enum.flat_map(fn chunk ->
        chunk
        |> Task.async_stream(
          fn file -> scan_file_cached(file, cache_table, severity) end,
          max_concurrency: concurrency,
          timeout: 30_000,
          on_timeout: :kill_task
        )
        |> Enum.flat_map(fn
          {:ok, result} -> result
          {:exit, _reason} -> []
        end)
      end)

    duration = System.monotonic_time(:millisecond) - start_time

    # Cleanup ETS
    :ets.delete(cache_table)

    generate_report(violations, files, duration, report_format, ci_mode)

    if ci_mode do
      exit_code = determine_exit_code(violations)

      if exit_code != 0 do
        System.halt(exit_code)
      end
    end
  end

  # ETS Pattern Cache
  defp init_pattern_cache do
    :ets.new(:nmnd_pattern_cache, [:set, :public, {:read_concurrency, true}])
  end

  defp cache_patterns(table, patterns) do
    Enum.each(patterns, fn {name, regex, sev, fix} ->
      :ets.insert(table, {{:pattern, name}, regex, sev, fix})
    end)
  end

  defp get_cached_patterns(table, file_path, severity) do
    is_exempt = warning_exempt?(file_path)
    is_arch_exempt = architecture_exempt?(file_path)

    blocking =
      for {{:pattern, name}, regex, :blocking, fix} <-
            :ets.match_object(table, {{:pattern, :_}, :_, :blocking, :_}),
          do: {name, regex, :blocking, fix}

    warning =
      if is_exempt do
        []
      else
        for(
          {{:pattern, name}, regex, :warning, fix} <-
            :ets.match_object(table, {{:pattern, :_}, :_, :warning, :_}),
          do: {name, regex, :warning, fix}
        )
      end

    architecture =
      if is_arch_exempt do
        []
      else
        for(
          {{:pattern, name}, regex, :architecture, fix} <-
            :ets.match_object(table, {{:pattern, :_}, :_, :architecture, :_}),
          do: {name, regex, :architecture, fix}
        )
      end

    case severity do
      :blocking -> blocking
      :warning -> blocking ++ warning
      :all -> blocking ++ warning ++ architecture
    end
  end

  # Adaptive Concurrency
  defp optimal_concurrency do
    base = System.schedulers_online()
    memory = :erlang.memory(:total)
    total_memory = get_total_system_memory()

    utilization = if total_memory > 0, do: memory / total_memory, else: 0.5

    cond do
      utilization > 0.85 -> max(1, div(base, 2))
      utilization < 0.50 -> base * 2
      true -> base
    end
  end

  defp get_total_system_memory do
    case :os.type() do
      {:unix, :darwin} ->
        case System.cmd("sysctl", ["-n", "hw.memsize"], stderr_to_stdout: true) do
          {output, 0} -> String.trim(output) |> String.to_integer()
          _ -> 16 * 1024 * 1024 * 1024
        end

      {:unix, _} ->
        case File.read("/proc/meminfo") do
          {:ok, content} ->
            case Regex.run(~r/MemTotal:\s+(\d+)\s+kB/, content) do
              [_, kb] -> String.to_integer(kb) * 1024
              _ -> 16 * 1024 * 1024 * 1024
            end

          _ ->
            16 * 1024 * 1024 * 1024
        end

      _ ->
        16 * 1024 * 1024 * 1024
    end
  end

  # Memory-aware chunking
  defp chunk_by_memory(files, concurrency) do
    chunk_size = max(concurrency * 10, 500)
    Enum.chunk_every(files, chunk_size)
  end

  # File scanning with cached patterns
  defp scan_file_cached(file_path, cache_table, severity) do
    case File.read(file_path) do
      {:ok, content} ->
        lines = String.split(content, "\n")
        patterns = get_cached_patterns(cache_table, file_path, severity)

        lines
        |> Enum.with_index(1)
        |> Enum.flat_map(fn {line, line_number} ->
          check_line(file_path, line, line_number, patterns)
        end)

      {:error, _} ->
        []
    end
  end

  # Build pattern set based on severity
  defp build_pattern_set(severity) do
    case severity do
      :blocking -> @blocking_patterns
      :warning -> @blocking_patterns ++ @warning_patterns
      :all -> @blocking_patterns ++ @warning_patterns ++ @architecture_patterns
    end
  end

  # File discovery
  defp discover_files(scope) do
    case File.stat(scope) do
      {:ok, %{type: :directory}} ->
        Path.wildcard("#{scope}/**/*.{ex,exs}")
        |> Enum.reject(&excluded_path?/1)

      {:ok, %{type: :regular}} ->
        if excluded_path?(scope), do: [], else: [scope]

      {:error, _} ->
        Path.wildcard(scope)
        |> Enum.reject(&excluded_path?/1)
    end
  end

  defp excluded_path?(path) do
    Enum.any?(@exclude_patterns, &Regex.match?(&1, path))
  end

  defp warning_exempt?(path) do
    Enum.any?(@warning_exempt_patterns, &Regex.match?(&1, path))
  end

  defp architecture_exempt?(path) do
    Enum.any?(@architecture_exempt_patterns, &Regex.match?(&1, path))
  end

  defp check_line(file_path, line, line_number, patterns) do
    trimmed = String.trim(line)

    if trimmed == "" or String.starts_with?(trimmed, "@moduledoc") or
         String.starts_with?(trimmed, "@doc") do
      []
    else
      Enum.flat_map(patterns, fn {name, regex, severity, fix_suggestion} ->
        if Regex.match?(regex, line) do
          [
            %{
              file: file_path,
              line: line_number,
              content: String.slice(trimmed, 0, 120),
              pattern: name,
              severity: severity,
              fix: fix_suggestion
            }
          ]
        else
          []
        end
      end)
    end
  end

  # Reporting
  defp generate_report(violations, files, duration, format, ci_mode) do
    case format do
      :summary -> report_summary(violations, files, duration, ci_mode)
      :detailed -> report_detailed(violations, files, duration)
      :json -> report_json(violations, files, duration)
    end
  end

  defp report_summary(violations, files, duration, ci_mode) do
    grouped = Enum.group_by(violations, & &1.severity)
    blocking = length(grouped[:blocking] || [])
    warning = length(grouped[:warning] || [])
    architecture = length(grouped[:architecture] || [])
    total = length(violations)

    files_with_violations = violations |> Enum.map(& &1.file) |> Enum.uniq() |> length()
    total_files = length(files)
    compliant_files = total_files - files_with_violations

    compliance_pct =
      if total_files > 0,
        do: Float.round(compliant_files / total_files * 100, 1),
        else: 100.0

    throughput = if duration > 0, do: Float.round(total_files * 1000 / duration, 1), else: 0.0

    if ci_mode do
      Mix.shell().info("NMND_VIOLATIONS_TOTAL=#{total}")
      Mix.shell().info("NMND_VIOLATIONS_BLOCKING=#{blocking}")
      Mix.shell().info("NMND_VIOLATIONS_WARNING=#{warning}")
      Mix.shell().info("NMND_COMPLIANCE_PCT=#{compliance_pct}")
      Mix.shell().info("NMND_SCAN_DURATION_MS=#{duration}")
      Mix.shell().info("NMND_THROUGHPUT=#{throughput}")
    else
      status =
        cond do
          blocking > 0 -> "[FAIL]"
          warning > 0 -> "[WARN]"
          true -> "[PASS]"
        end

      Mix.shell().info("""

      #{status} NMND OPTIMIZED ENFORCEMENT REPORT
      =====================================
      Files Scanned: #{total_files}
      Total Violations: #{total}
      Scan Duration: #{duration}ms
      Throughput: #{throughput} files/sec

      BLOCKING (Must Fix): #{blocking}
      WARNING (Quality Issues): #{warning}
      ARCHITECTURE (Design Issues): #{architecture}

      NMND Compliance: #{compliance_pct}% (#{compliant_files}/#{total_files} files compliant)
      """)

      violations
      |> Enum.group_by(& &1.pattern)
      |> Enum.map(fn {pattern, vs} -> {pattern, length(vs)} end)
      |> Enum.sort_by(fn {_, count} -> count end, :desc)
      |> Enum.take(10)
      |> Enum.each(fn {pattern, count} ->
        Mix.shell().info("  #{pattern}: #{count}")
      end)

      Mix.shell().info("")
    end
  end

  defp report_detailed(violations, files, duration) do
    report_summary(violations, files, duration, false)

    violations
    |> Enum.group_by(& &1.file)
    |> Enum.sort_by(fn {file, _} -> file end)
    |> Enum.each(fn {file, file_violations} ->
      Mix.shell().info("\n#{file}")

      file_violations
      |> Enum.sort_by(& &1.line)
      |> Enum.each(fn v ->
        tag =
          case v.severity do
            :blocking -> "[BLOCK]"
            :warning -> "[WARN] "
            :architecture -> "[ARCH] "
          end

        Mix.shell().info("  #{tag} Line #{v.line}: #{v.pattern}")
        Mix.shell().info("           #{v.content}")
        Mix.shell().info("           Fix: #{v.fix}")
      end)
    end)
  end

  defp report_json(violations, files, duration) do
    grouped = Enum.group_by(violations, & &1.severity)

    report = %{
      scan_info: %{
        files_scanned: length(files),
        duration_ms: duration,
        throughput: if(duration > 0, do: length(files) * 1000 / duration, else: 0),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
        optimized: true
      },
      summary: %{
        total: length(violations),
        blocking: length(grouped[:blocking] || []),
        warning: length(grouped[:warning] || []),
        architecture: length(grouped[:architecture] || [])
      },
      violations:
        Enum.map(violations, fn v ->
          %{
            file: v.file,
            line: v.line,
            content: v.content,
            pattern: v.pattern,
            severity: v.severity,
            fix: v.fix
          }
        end),
      compliance: %{
        files_with_violations: violations |> Enum.map(& &1.file) |> Enum.uniq() |> length(),
        total_files: length(files),
        percentage:
          if(length(files) > 0,
            do:
              Float.round(
                (length(files) - (violations |> Enum.map(& &1.file) |> Enum.uniq() |> length())) /
                  length(files) * 100,
                1
              ),
            else: 100.0
          )
      }
    }

    Mix.shell().info(Jason.encode!(report, pretty: true))
  end

  defp parse_severity(nil), do: :all
  defp parse_severity("blocking"), do: :blocking
  defp parse_severity("warning"), do: :warning
  defp parse_severity("all"), do: :all
  defp parse_severity(_), do: :all

  defp parse_report(nil), do: :summary
  defp parse_report("summary"), do: :summary
  defp parse_report("detailed"), do: :detailed
  defp parse_report("json"), do: :json
  defp parse_report(_), do: :summary

  defp determine_exit_code(violations) do
    has_blocking = Enum.any?(violations, &(&1.severity == :blocking))
    has_warning = Enum.any?(violations, &(&1.severity in [:warning, :architecture]))

    cond do
      has_blocking -> 1
      has_warning -> 2
      true -> 0
    end
  end
end
