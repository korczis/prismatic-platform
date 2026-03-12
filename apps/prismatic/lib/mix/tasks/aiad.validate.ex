defmodule Mix.Tasks.Aiad.Validate do
  @shortdoc "Validate AIAD invariants from DSL specification"

  @moduledoc """
  Mix task for AIAD invariant validation.

  This task parses the AIAD DSL file and executes all invariant validations,
  providing a comprehensive report of the platform's compliance with the
  constitutional invariants.

  ## Usage

      # Validate all invariants
      mix aiad.validate

      # Validate specific level
      mix aiad.validate --level L0
      mix aiad.validate --level L1
      mix aiad.validate --level L2

      # Validate specific invariant
      mix aiad.validate --invariant I0.1

      # Skip certain invariants
      mix aiad.validate --skip I1.2,I1.3

      # Only run specific invariants
      mix aiad.validate --only I0.1,I0.2,I0.3

      # Output JSON report
      mix aiad.validate --json

      # Output to file
      mix aiad.validate --output report.json

      # Verbose output
      mix aiad.validate --verbose

      # Quick check (skip slow validators)
      mix aiad.validate --quick

      # Parse only (no execution)
      mix aiad.validate --parse-only

  ## Options

      --level        Validate only specific level (L0, L1, L2)
      --invariant    Validate specific invariant by ID
      --skip         Comma-separated list of invariants to skip
      --only         Comma-separated list of invariants to run
      --json         Output results as JSON
      --output       Write results to file
      --verbose      Show detailed output
      --quick        Skip slow validators (dialyzer, full tests)
      --parse-only   Parse DSL without executing validators
      --stats        Show DSL statistics only

  ## Exit Codes

      0 - All validations passed
      1 - One or more validations failed
      2 - Parse or configuration error

  ## Examples

      # Full validation
      $ mix aiad.validate
      AIAD Invariant Validation
      ==========================

      Level L0 (Existential):
        [PASS] I0.1 Reproducibility (234ms)
        [PASS] I0.2 Bootability (156ms)
        [PASS] I0.3 Audit Continuity (12ms)

      Level L1 (Consistency):
        [PASS] I1.1 Type Safety (45ms)
        [SKIP] I1.2 Test Integrity (deferred)
        [PASS] I1.3 Credo Compliance (1234ms)

      Level L2 (Quality):
        [PASS] I2.1 Documentation Coverage (89ms)
        [PASS] I2.2 Performance Baseline (23ms)
        [PASS] I2.3 AIAD Compliance (34ms)

      Summary:
        Total: 9 | Passed: 8 | Failed: 0 | Skipped: 1
        Duration: 1827ms
        Evolution Allowed: YES

      # JSON output for CI integration
      $ mix aiad.validate --json
      {
        "version": "1.0.0",
        "summary": {"total": 9, "passed": 8, "failed": 0},
        "evolution_allowed": true
      }

  ## NO MERCY, NO DOUBTS Enforcement

  This task enforces the NO MERCY, NO DOUBTS doctrine:

  - L0 violations trigger KILL_SWITCH (exit code 1)
  - L1 violations block evolution (exit code 1)
  - L2 violations are logged but allowed (exit code 0)

  Use --strict to fail on L2 violations as well.
  """

  use Mix.Task

  alias Prismatic.Evolution.AIADParser
  alias Prismatic.Evolution.AIADValidator

  @dsl_path ".aiad/invariants/invariants.aiad.dsl"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          level: :string,
          invariant: :string,
          skip: :string,
          only: :string,
          json: :boolean,
          output: :string,
          verbose: :boolean,
          quick: :boolean,
          parse_only: :boolean,
          stats: :boolean,
          strict: :boolean
        ],
        aliases: [
          l: :level,
          i: :invariant,
          s: :skip,
          o: :output,
          v: :verbose,
          q: :quick
        ]
      )

    # Start required applications
    Mix.Task.run("app.start", ["--no-start"])

    cond do
      Keyword.get(opts, :stats) ->
        run_stats(opts)

      Keyword.get(opts, :parse_only) ->
        run_parse_only(opts)

      Keyword.get(opts, :invariant) ->
        run_single_invariant(opts)

      Keyword.get(opts, :level) ->
        run_level(opts)

      true ->
        run_all(opts)
    end
  end

  defp run_stats(opts) do
    json_output = Keyword.get(opts, :json, false)
    output_file = Keyword.get(opts, :output)

    case parse_dsl() do
      {:ok, parsed} ->
        stats = AIADParser.get_stats(parsed)

        if json_output do
          output = Jason.encode!(stats, pretty: true)
          output_result(output, output_file)
        else
          print_stats(stats)
        end

      {:error, reason} ->
        print_error("Failed to parse DSL: #{inspect(reason)}")
        exit({:shutdown, 2})
    end
  end

  defp run_parse_only(opts) do
    json_output = Keyword.get(opts, :json, false)
    verbose = Keyword.get(opts, :verbose, false)

    case parse_dsl() do
      {:ok, parsed} ->
        if json_output do
          {:ok, json_map} = AIADParser.to_json(parsed)
          IO.puts(Jason.encode!(json_map, pretty: true))
        else
          stats = AIADParser.get_stats(parsed)
          print_parse_success(stats, verbose, parsed)
        end

      {:error, reason} ->
        print_error("Failed to parse DSL: #{inspect(reason)}")
        exit({:shutdown, 2})
    end
  end

  defp run_single_invariant(opts) do
    invariant_id = Keyword.get(opts, :invariant)
    json_output = Keyword.get(opts, :json, false)
    output_file = Keyword.get(opts, :output)

    # Ensure validator is started
    ensure_validator_started()

    case AIADValidator.validate_invariant(invariant_id, build_validator_opts(opts)) do
      {:ok, result} ->
        if json_output do
          output = Jason.encode!(format_result_for_json(result), pretty: true)
          output_result(output, output_file)
        else
          print_single_result(result)
        end

        exit_for_result(result, opts)

      {:error, {:invariant_not_found, id}} ->
        print_error("Invariant not found: #{id}")
        exit({:shutdown, 2})

      {:error, reason} ->
        print_error("Validation failed: #{inspect(reason)}")
        exit({:shutdown, 2})
    end
  end

  defp run_level(opts) do
    level_str = Keyword.get(opts, :level)
    # Safe atom conversion using existing atoms to prevent atom table exhaustion
    level = safe_level_atom(level_str)
    json_output = Keyword.get(opts, :json, false)
    output_file = Keyword.get(opts, :output)

    unless level in [:L0, :L1, :L2] do
      print_error("Invalid level: #{level_str}. Must be L0, L1, or L2.")
      exit({:shutdown, 2})
    end

    ensure_validator_started()

    case AIADValidator.validate_level(level, build_validator_opts(opts)) do
      {:ok, results} ->
        if json_output do
          output = Jason.encode!(format_results_for_json(results), pretty: true)
          output_result(output, output_file)
        else
          print_level_results(level, results)
        end

        exit_for_results(results, opts)

      {:error, reason} ->
        print_error("Validation failed: #{inspect(reason)}")
        exit({:shutdown, 2})
    end
  end

  defp run_all(opts) do
    json_output = Keyword.get(opts, :json, false)
    output_file = Keyword.get(opts, :output)
    verbose = Keyword.get(opts, :verbose, false)

    ensure_validator_started()

    case AIADValidator.validate_all(build_validator_opts(opts)) do
      {:ok, report} ->
        if json_output do
          {:ok, json_report} = AIADValidator.generate_report()
          output = Jason.encode!(json_report, pretty: true)
          output_result(output, output_file)
        else
          print_full_report(report, verbose)
        end

        exit_for_report(report, opts)

      {:error, reason} ->
        print_error("Validation failed: #{inspect(reason)}")
        exit({:shutdown, 2})
    end
  end

  # Helpers

  defp parse_dsl do
    dsl_file = Path.join(File.cwd!(), @dsl_path)
    AIADParser.parse_file(dsl_file)
  end

  defp ensure_validator_started do
    case Process.whereis(AIADValidator) do
      nil ->
        {:ok, _pid} = AIADValidator.start_link([])

      _pid ->
        :ok
    end
  end

  defp build_validator_opts(opts) do
    validator_opts = []

    # Skip list
    validator_opts =
      case Keyword.get(opts, :skip) do
        nil -> validator_opts
        skip_str -> Keyword.put(validator_opts, :skip, String.split(skip_str, ","))
      end

    # Only list
    validator_opts =
      case Keyword.get(opts, :only) do
        nil -> validator_opts
        only_str -> Keyword.put(validator_opts, :only, String.split(only_str, ","))
      end

    # Quick mode
    validator_opts =
      if Keyword.get(opts, :quick) do
        current_skip = Keyword.get(validator_opts, :skip, [])
        Keyword.put(validator_opts, :skip, current_skip ++ ["I1.2"])
      else
        validator_opts
      end

    validator_opts
  end

  # Printing functions

  defp print_stats(stats) do
    IO.puts("""

    AIAD DSL Statistics
    ===================

    Version: #{stats.version}

    Invariants:
      Total: #{stats.invariant_count}
      L0 (Existential): #{stats.by_level[:L0]}
      L1 (Consistency): #{stats.by_level[:L1]}
      L2 (Quality): #{stats.by_level[:L2]}

    Validators: #{stats.validator_count}
    Audit Enabled: #{stats.audit_enabled}
    """)
  end

  defp print_parse_success(stats, verbose, parsed) do
    IO.puts("""

    AIAD DSL Parse Successful
    =========================

    File: #{@dsl_path}
    Version: #{stats.version}
    Invariants: #{stats.invariant_count}
    Validators: #{stats.validator_count}
    """)

    if verbose do
      IO.puts("\nInvariant Details:")

      for {level, invariants} <- parsed.invariants do
        IO.puts("\n  #{level}:")

        for inv <- invariants do
          IO.puts("    - #{inv.id} \"#{inv.name}\" [#{inv.enforcement}]")
        end
      end
    end
  end

  defp print_single_result(result) do
    status_str = format_status(result.status)
    enforcement_str = format_enforcement(result.enforcement_action)

    IO.puts("""

    AIAD Invariant Validation
    =========================

    Invariant: #{result.invariant_id}
    Level: #{result.level}
    Status: #{status_str}
    Duration: #{result.duration_ms}ms
    Enforcement: #{enforcement_str}

    Message: #{result.message}
    """)
  end

  defp print_level_results(level, results) do
    IO.puts("""

    AIAD Level #{level} Validation
    ==============================
    """)

    for result <- results do
      print_result_line(result)
    end

    summary = calculate_summary(results)
    print_summary(summary)
  end

  defp print_full_report(report, verbose) do
    IO.puts("""

    AIAD Invariant Validation
    =========================
    """)

    for level <- [:L0, :L1, :L2] do
      results = Map.get(report.results, level, [])

      if Enum.any?(results) do
        IO.puts("\nLevel #{level} (#{level_description(level)}):")

        for result <- results do
          print_result_line(result)

          if verbose and result.status == :fail do
            IO.puts("      Message: #{result.message}")
          end
        end
      end
    end

    IO.puts("")
    print_summary(report.summary)

    IO.puts("""

    Duration: #{report.duration_ms}ms
    Evolution Allowed: #{if report.evolution_allowed, do: "YES", else: "NO"}
    Kill Switch Active: #{if report.kill_switch_active, do: "YES", else: "NO"}
    """)
  end

  defp print_result_line(result) do
    status_str = format_status(result.status)
    time_str = "(#{result.duration_ms}ms)"

    IO.puts("  #{status_str} #{result.invariant_id} #{time_str}")
  end

  defp print_summary(summary) do
    IO.puts("""
    Summary:
      Total: #{summary.total}
      Passed: #{summary.passed}
      Failed: #{summary.failed}
      Skipped: #{summary.skipped}
      Errors: #{summary.errors}
    """)
  end

  defp print_error(message) do
    IO.puts(:stderr, "\n[ERROR] #{message}\n")
  end

  defp format_status(:pass), do: "[PASS]"
  defp format_status(:fail), do: "[FAIL]"
  defp format_status(:skip), do: "[SKIP]"
  defp format_status(:error), do: "[ERR!]"

  defp format_enforcement(:KILL_SWITCH), do: "KILL_SWITCH"
  defp format_enforcement(:BLOCK_EVOLUTION), do: "BLOCK_EVOLUTION"
  defp format_enforcement(:LOG_VIOLATION), do: "LOG_VIOLATION"
  defp format_enforcement(:AUTO_CORRECT), do: "AUTO_CORRECT"
  defp format_enforcement(other), do: to_string(other)

  defp level_description(:L0), do: "Existential"
  defp level_description(:L1), do: "Consistency"
  defp level_description(:L2), do: "Quality"

  defp format_result_for_json(result) do
    %{
      invariant_id: result.invariant_id,
      level: to_string(result.level),
      status: to_string(result.status),
      message: result.message,
      duration_ms: result.duration_ms,
      enforcement_action: to_string(result.enforcement_action),
      timestamp: DateTime.to_iso8601(result.timestamp)
    }
  end

  defp format_results_for_json(results) do
    Enum.map(results, &format_result_for_json/1)
  end

  defp output_result(output, nil) do
    IO.puts(output)
  end

  defp output_result(output, file_path) do
    File.write!(file_path, output)
    IO.puts("Results written to: #{file_path}")
  end

  defp calculate_summary(results) do
    %{
      total: length(results),
      passed: Enum.count(results, &(&1.status == :pass)),
      failed: Enum.count(results, &(&1.status == :fail)),
      skipped: Enum.count(results, &(&1.status == :skip)),
      errors: Enum.count(results, &(&1.status == :error))
    }
  end

  # Exit code logic

  defp exit_for_result(result, opts) do
    strict = Keyword.get(opts, :strict, false)

    case result.status do
      :fail when result.level in [:L0, :L1] ->
        exit({:shutdown, 1})

      :fail when result.level == :L2 and strict ->
        exit({:shutdown, 1})

      :error ->
        exit({:shutdown, 1})

      _ ->
        :ok
    end
  end

  defp exit_for_results(results, opts) do
    strict = Keyword.get(opts, :strict, false)

    has_critical_failure =
      Enum.any?(results, fn r ->
        r.status == :fail and r.level in [:L0, :L1]
      end)

    has_l2_failure =
      Enum.any?(results, fn r ->
        r.status == :fail and r.level == :L2
      end)

    has_error = Enum.any?(results, &(&1.status == :error))

    cond do
      has_critical_failure or has_error ->
        exit({:shutdown, 1})

      has_l2_failure and strict ->
        exit({:shutdown, 1})

      true ->
        :ok
    end
  end

  defp exit_for_report(report, opts) do
    strict = Keyword.get(opts, :strict, false)

    cond do
      report.kill_switch_active ->
        exit({:shutdown, 1})

      not report.evolution_allowed ->
        exit({:shutdown, 1})

      strict and report.summary.failed > 0 ->
        exit({:shutdown, 1})

      true ->
        :ok
    end
  end

  # Safe level atom conversion with exhaustive whitelist to prevent atom table exhaustion
  defp safe_level_atom("L0"), do: :L0
  defp safe_level_atom("L1"), do: :L1
  defp safe_level_atom("L2"), do: :L2
  defp safe_level_atom("L3"), do: :L3
  defp safe_level_atom("L4"), do: :L4
  defp safe_level_atom("L5"), do: :L5
  defp safe_level_atom(_other), do: :unknown
end
