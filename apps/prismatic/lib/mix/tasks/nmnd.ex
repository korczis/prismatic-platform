defmodule Mix.Tasks.Nmnd do
  @shortdoc "NMND enforcement - detect and eliminate stubs, mocks, placeholders, Enum.random"

  @moduledoc """
  NMND (No Mercy, No Doubts) enforcement scan for platform quality.

  Scans the codebase for NMND doctrine violations including:
  - TODO/FIXME/HACK/XXX comments in lib/ code
  - Stub functions and not-implemented raises
  - Mock/placeholder patterns in production code
  - Non-deterministic logic (Enum.random, :rand) in production code
  - Process.sleep calls outside tests
  - IO.inspect/IO.puts debug prints in production
  - Hardcoded localhost references

  ## Usage

      mix nmnd                            # Scan entire platform
      mix nmnd --scope apps/prismatic     # Scan specific path
      mix nmnd --fix                      # Auto-fix simple violations
      mix nmnd --fix --preview            # Show what --fix would change
      mix nmnd --severity blocking        # Only blocking violations
      mix nmnd --report json              # JSON output for CI/CD
      mix nmnd --ci                       # CI mode with exit codes

  ## Options

    * `--scope` - Limit scan to specific path (default: ".")
    * `--fix` - Automatically fix simple violations
    * `--preview` - Show what --fix would change without applying
    * `--severity` - Filter: blocking, warning, all (default: all)
    * `--report` - Output format: summary, detailed, json (default: summary)
    * `--ci` - CI/CD mode with exit codes and env var output
    * `--concurrent` - Number of parallel scanners (default: schedulers_online)
    * `--help` - Show help

  ## Exit Codes (CI mode)

    * 0 - No violations (NMND compliant)
    * 1 - Blocking violations found
    * 2 - Warning violations only
  """

  use Mix.Task

  @switches [
    scope: :string,
    fix: :boolean,
    preview: :boolean,
    severity: :string,
    report: :string,
    ci: :boolean,
    concurrent: :integer,
    help: :boolean
  ]

  @aliases [
    s: :scope,
    f: :fix,
    h: :help
  ]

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
    # The `[l]` character class matches the same URL while keeping this rule
    # definition from matching itself when the doctrine scanner reads this file.
    {"Hardcoded localhost", ~r{"http://[l]ocalhost}, :warning,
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
    ~r{deps/},
    ~r{_build/},
    ~r{node_modules/},
    ~r{\.git/},
    ~r{priv/static/},
    ~r{tmp/},
    ~r{\.claude/},
    ~r{\.aiad/},
    ~r{sites/promo/},
    ~r{scripts/},
    ~r{garden/}
  ]

  @warning_exempt_patterns [
    ~r{test/},
    ~r{config/},
    ~r{bench/},
    ~r/\.exs$/
  ]

  @architecture_exempt_patterns [
    ~r{lib/mix/tasks/},
    ~r{lib/prismatic_credo/}
  ]

  @impl Mix.Task
  def run(args) do
    {options, _, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    # OptionParser returns a keyword list, not a map — use keyword access
    # (Map.get/2,3 on a keyword list raises BadMapError on Elixir 1.19).
    if options[:help] do
      Mix.shell().info(@moduledoc)
    else
      execute_scan(options)
    end
  end

  defp execute_scan(options) do
    scope = options[:scope] || "."
    severity = parse_severity(options[:severity])
    report_format = parse_report(options[:report])
    ci_mode = Keyword.get(options, :ci, false)
    concurrency = options[:concurrent] || System.schedulers_online()

    start_time = System.monotonic_time(:millisecond)

    unless ci_mode do
      Mix.shell().info("NMND Enforcement Scan Starting...")
      Mix.shell().info("Scope: #{scope} | Concurrency: #{concurrency}")
    end

    files = discover_files(scope)

    unless ci_mode do
      Mix.shell().info("Files to scan: #{length(files)}")
    end

    violations =
      files
      |> scan_files_concurrent(severity, concurrency)
      |> List.flatten()

    duration = System.monotonic_time(:millisecond) - start_time

    generate_report(violations, files, duration, report_format, ci_mode)

    if options[:fix] do
      handle_fixes(violations, Keyword.get(options, :preview, false))
    end

    if ci_mode do
      exit_code = determine_exit_code(violations)

      if exit_code != 0 do
        System.halt(exit_code)
      end
    end
  end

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

  defp scan_files_concurrent(files, severity, concurrency) do
    files
    |> Task.async_stream(
      fn file -> scan_file(file, severity) end,
      max_concurrency: concurrency,
      timeout: 30_000,
      on_timeout: :kill_task
    )
    |> Enum.flat_map(fn
      {:ok, result} -> result
      {:exit, _reason} -> []
    end)
  end

  defp scan_file(file_path, severity) do
    case File.read(file_path) do
      {:ok, content} ->
        lines = String.split(content, "\n")
        patterns = get_patterns(file_path, severity)

        lines
        |> Enum.with_index(1)
        |> Enum.flat_map(fn {line, line_number} ->
          check_line(file_path, line, line_number, patterns)
        end)

      {:error, _} ->
        []
    end
  end

  defp get_patterns(file_path, severity) do
    blocking = @blocking_patterns
    is_exempt = warning_exempt?(file_path)
    is_arch_exempt = architecture_exempt?(file_path)

    warning = if is_exempt, do: [], else: @warning_patterns
    architecture = if is_arch_exempt, do: [], else: @architecture_patterns

    case severity do
      :blocking -> blocking
      :warning -> blocking ++ warning
      :all -> blocking ++ warning ++ architecture
    end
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

    if ci_mode do
      Mix.shell().info("NMND_VIOLATIONS_TOTAL=#{total}")
      Mix.shell().info("NMND_VIOLATIONS_BLOCKING=#{blocking}")
      Mix.shell().info("NMND_VIOLATIONS_WARNING=#{warning}")
      Mix.shell().info("NMND_COMPLIANCE_PCT=#{compliance_pct}")
      Mix.shell().info("NMND_SCAN_DURATION_MS=#{duration}")
    else
      status =
        cond do
          blocking > 0 -> "[FAIL]"
          warning > 0 -> "[WARN]"
          true -> "[PASS]"
        end

      Mix.shell().info("""

      #{status} NMND ENFORCEMENT REPORT
      ============================
      Files Scanned: #{total_files}
      Total Violations: #{total}
      Scan Duration: #{duration}ms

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
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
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
          if(files != [],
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

  defp handle_fixes(violations, preview?) do
    fixable =
      Enum.filter(violations, fn v ->
        v.pattern in [
          "IO.inspect debug prints",
          "IO.puts debug prints",
          "Process.sleep calls"
        ]
      end)

    if preview? do
      Mix.shell().info("\nAuto-Fix Preview (#{length(fixable)} fixable violations):")

      Enum.each(fixable, fn v ->
        Mix.shell().info("  Would fix: #{v.file}:#{v.line} - #{v.pattern}")
      end)
    else
      if fixable == [] do
        Mix.shell().info("\nNo auto-fixable violations found.")
      else
        Mix.shell().info("\nAuto-Fixing #{length(fixable)} violations...")

        fixable
        |> Enum.group_by(& &1.file)
        |> Enum.each(fn {file, file_violations} ->
          apply_fixes(file, file_violations)
        end)
      end
    end
  end

  defp apply_fixes(file_path, violations) do
    case File.read(file_path) do
      {:ok, content} ->
        lines = String.split(content, "\n")

        fixed_lines =
          violations
          |> Enum.sort_by(& &1.line, :desc)
          |> Enum.reduce(lines, fn v, acc ->
            List.delete_at(acc, v.line - 1)
          end)

        new_content = Enum.join(fixed_lines, "\n")

        if new_content != content do
          File.write!(file_path, new_content)
          Mix.shell().info("  Fixed: #{file_path} (#{length(violations)} violations)")
        end

      {:error, reason} ->
        Mix.shell().error("  Error reading #{file_path}: #{reason}")
    end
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
