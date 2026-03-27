defmodule Mix.Tasks.Hygiene.Scan do
  @moduledoc """
  Static hygiene scanner for enforcing code quality gates.

  Scans for:
  - Decimal.* function calls in guard clauses (compilation failure)
  - Process.sleep/:timer.sleep in lib/ directories (blocks processes)
  - String.to_atom/1 outside whitelist (memory leak vulnerability)
  - Untracked task comments without ticket references (tracking requirement)

  ## Usage

      mix hygiene.scan
      mix hygiene.scan --strict
      mix hygiene.scan --baseline

  ## Options

  - `--strict` - Exit with code 1 if any violations found
  - `--baseline` - Generate baseline JSON report
  - `--format json` - Output in JSON format

  ## Exit Codes

  - 0: No violations found (or warnings only in non-strict mode)
  - 1: Violations found in strict mode
  - 2: Scan execution error
  """

  use Mix.Task

  @shortdoc "Static hygiene scanner for code quality gates"

  # Violation rules as function to avoid compile-time regex issues
  defp violations do
    %{
      decimal_guard: %{
        pattern: ~r/\bwhen\s+.*Decimal\./,
        message: "Decimal.* function call in guard clause (compilation failure)",
        severity: :error,
        suggestion: "Extract logic to function body: if Decimal.positive?(amount) do ..."
      },
      process_sleep: %{
        pattern: ~r/\b(Process\.sleep|:timer\.sleep)\(/,
        message: "Process.sleep/:timer.sleep blocks processes (kills throughput)",
        severity: :error,
        suggestion: "Use Process.send_after(self(), :retry, 1000) or exponential backoff"
      },
      string_to_atom: %{
        pattern: ~r/String\.to_atom\(/,
        message: "String.to_atom creates unbounded atoms (memory leak vulnerability)",
        severity: :error,
        suggestion: "Use String.to_existing_atom/1 with whitelist: @valid_atoms ~w(foo bar)a"
      },
      malformed_todo: %{
        pattern: ~r/#\s*TODO[^(]/,
        message: "TODO without ticket reference (tracking requirement)",
        severity: :warning,
        suggestion: "Format: \"TODO(PLAT-456): Description [priority:high, security]\""
      }
    }
  end

  @scan_paths [
    "apps/*/lib/**/*.ex",
    "apps/*/lib/**/*.exs",
    "lib/**/*.ex",
    "lib/**/*.exs"
  ]

  @whitelist_config "config/hygiene_whitelist.exs"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _} =
      OptionParser.parse!(args, strict: [strict: :boolean, baseline: :boolean, format: :string])

    strict_mode? = Keyword.get(opts, :strict, false)
    baseline_mode? = Keyword.get(opts, :baseline, false)
    format = Keyword.get(opts, :format, "text")

    whitelist = load_whitelist()

    Mix.shell().info("🔍 HYGIENE SCAN: Static Analysis Quality Gates")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    files = collect_files()
    Mix.shell().info("Scanning #{Enum.count(files)} Elixir source files...")
    Mix.shell().info("")

    results = scan_files(files, whitelist)

    case format do
      "json" -> output_json(results)
      _ -> output_text(results)
    end

    if baseline_mode? do
      generate_baseline(results)
    end

    # Exit code logic
    error_count = count_errors(results)
    warning_count = count_warnings(results)

    cond do
      error_count > 0 and strict_mode? ->
        Mix.shell().error("")
        Mix.shell().error("❌ HYGIENE SCAN FAILED: #{error_count} critical violations found")
        Mix.shell().error("Fix violations and re-run scan")
        exit({:shutdown, 1})

      error_count > 0 ->
        Mix.shell().error("")
        Mix.shell().error("⚠️  #{error_count} violations found (non-blocking in non-strict mode)")
        Mix.shell().error("Run with --strict to enforce blocking")

      warning_count > 0 ->
        Mix.shell().info("")
        Mix.shell().info("⚠️  #{warning_count} warnings found")

      true ->
        Mix.shell().info("")
        Mix.shell().info("✅ HYGIENE SCAN PASSED: No violations detected")
    end
  end

  # Private Functions

  defp collect_files do
    @scan_paths
    |> Enum.flat_map(&Path.wildcard/1)
    |> Enum.uniq()
    |> Enum.filter(&File.regular?/1)
    |> Enum.sort()
  end

  defp load_whitelist do
    if File.exists?(@whitelist_config) do
      # SEAL:CODE_EVAL_OK — loading hardcoded whitelist config
      {config, _} = Code.eval_file(@whitelist_config)
      config
    else
      %{}
    end
  end

  defp scan_files(files, whitelist) do
    files
    |> Enum.flat_map(fn file ->
      scan_file(file, whitelist)
    end)
    |> Enum.group_by(& &1.violation_type)
  end

  defp scan_file(file, whitelist) do
    content = File.read!(file)
    lines = String.split(content, "\n")

    lines
    |> Enum.with_index(1)
    |> Enum.flat_map(fn {line, line_num} ->
      detect_violations(file, line, line_num, whitelist)
    end)
  end

  defp detect_violations(file, line, line_num, whitelist) do
    violations()
    |> Enum.flat_map(fn {type, config} ->
      if Regex.match?(config.pattern, line) and not whitelisted?(file, type, whitelist) do
        [
          %{
            file: file,
            line: line_num,
            content: String.trim(line),
            violation_type: type,
            message: config.message,
            severity: config.severity,
            suggestion: config.suggestion
          }
        ]
      else
        []
      end
    end)
  end

  defp whitelisted?(file, violation_type, whitelist) do
    patterns = Map.get(whitelist, violation_type, [])

    Enum.any?(patterns, fn pattern ->
      cond do
        is_binary(pattern) -> String.contains?(file, pattern)
        is_struct(pattern, Regex) -> Regex.match?(pattern, file)
        true -> false
      end
    end)
  end

  defp output_text(results) do
    total_violations =
      Enum.reduce(results, 0, fn {_, violations}, acc -> acc + Enum.count(violations) end)

    if total_violations == 0 do
      Mix.shell().info("✅ No violations detected")
    else
      output_violations(results)
    end
  end

  defp output_violations(results) do
    Enum.each(violations(), fn {type, config} ->
      violations_list = Map.get(results, type, [])

      if Enum.any?(violations_list) do
        severity_icon = if config.severity == :error, do: "❌", else: "⚠️ "
        Mix.shell().info("")
        Mix.shell().info("#{severity_icon} #{String.upcase(to_string(type))}: #{config.message}")
        Mix.shell().info("   Count: #{Enum.count(violations_list)}")
        Mix.shell().info("   Severity: #{config.severity}")
        Mix.shell().info("")
        Mix.shell().info("   💡 #{config.suggestion}")
        Mix.shell().info("")

        violations_list
        |> Enum.take(5)
        |> Enum.each(fn v ->
          Mix.shell().info("   #{v.file}:#{v.line}")
          Mix.shell().info("     #{v.content}")
          Mix.shell().info("")
        end)

        if Enum.count(violations_list) > 5 do
          Mix.shell().info("   ... and #{Enum.count(violations_list) - 5} more violations")
          Mix.shell().info("")
        end
      end
    end)
  end

  defp output_json(results) do
    json_data = %{
      scan_timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      total_files: length(collect_files()),
      violations: results,
      summary: %{
        decimal_guard: length(Map.get(results, :decimal_guard, [])),
        process_sleep: length(Map.get(results, :process_sleep, [])),
        string_to_atom: length(Map.get(results, :string_to_atom, [])),
        malformed_todo: length(Map.get(results, :malformed_todo, []))
      }
    }

    Mix.shell().info(Jason.encode!(json_data, pretty: true))
  end

  defp generate_baseline(results) do
    baseline = %{
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      total_files: length(collect_files()),
      violation_counts: %{
        decimal_guard: length(Map.get(results, :decimal_guard, [])),
        process_sleep: length(Map.get(results, :process_sleep, [])),
        string_to_atom: length(Map.get(results, :string_to_atom, [])),
        malformed_todo: length(Map.get(results, :malformed_todo, []))
      },
      violations_by_file: group_by_file(results)
    }

    baseline_file = "HygieneBaseline.json"
    File.write!(baseline_file, Jason.encode!(baseline, pretty: true))

    Mix.shell().info("")
    Mix.shell().info("📊 Baseline generated: #{baseline_file}")
    Mix.shell().info("")
  end

  defp group_by_file(results) do
    results
    |> Enum.flat_map(fn {_type, violations} -> violations end)
    |> Enum.group_by(& &1.file)
    |> Enum.map(fn {file, violations} ->
      {file, Enum.count(violations)}
    end)
    |> Enum.into(%{})
  end

  defp count_errors(results) do
    violation_rules = violations()

    results
    |> Enum.filter(fn {type, _violations} ->
      violation_rules[type].severity == :error
    end)
    |> Enum.reduce(0, fn {_type, violations}, acc -> acc + Enum.count(violations) end)
  end

  defp count_warnings(results) do
    violation_rules = violations()

    results
    |> Enum.filter(fn {type, _violations} ->
      violation_rules[type].severity == :warning
    end)
    |> Enum.reduce(0, fn {_type, violations}, acc -> acc + Enum.count(violations) end)
  end
end
