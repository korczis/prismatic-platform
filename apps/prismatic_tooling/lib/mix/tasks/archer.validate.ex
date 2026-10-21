defmodule Mix.Tasks.Archer.Validate do
  @shortdoc "Validates all quality gates"

  @moduledoc """
  Comprehensive quality gate validation suite for ARCHER SUPREME.

  Validates that all quality gates pass after automated warning elimination:
  - Compilation (dev/test/prod environments)
  - Test suite execution
  - Credo strict mode
  - Zero regression verification

  ## Usage

      # Full validation suite
      mix archer.validate

      # Quick validation (compilation only)
      mix archer.validate --quick

      # Save validation report
      mix archer.validate --output .archer/validation-report.json

  ## Options

    * `--quick` - Run only compilation checks (skip tests)
    * `--output` - Output validation report (default: .archer/validation-report.json)
    * `--threshold` - Warning increase threshold (default: 0)

  ## Quality Gates

  1. **Compilation (dev)** - Must pass `mix compile.strict --force` (#2070)
  2. **Compilation (test)** - Must compile in test environment
  3. **Compilation (prod)** - Must compile in production environment
  4. **Test Suite** - All tests must pass
  5. **Credo** - No new violations in strict mode
  6. **Warning Count** - Must not increase from baseline; counted by
     `mix compile.strict` (#2141), and a count that cannot be read fails

  ## Exit Codes

    * 0 - All gates passed
    * 1 - One or more gates failed

  ## Output Format

      {
        "timestamp": "2025-11-22T10:30:00Z",
        "status": "passed",
        "gates": {
          "compilation_dev": "passed",
          "compilation_test": "passed",
          "compilation_prod": "passed",
          "tests": "passed",
          "credo": "passed",
          "warnings": "passed"
        },
        "details": {...}
      }
  """

  use Mix.Task

  alias PrismaticCore.Utils.CompileStrict

  @output_file ".archer/validation-report.json"
  @baseline_file ".archer/warnings.json"

  @typedoc "Runs a command the way `System.cmd/3` does."
  @type cmd_fun :: (String.t(), [String.t()], keyword() -> {String.t(), non_neg_integer()})

  @typedoc "A warning count, or why it could not be read."
  @type count_result :: {:ok, non_neg_integer()} | {:error, String.t()}

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [quick: :boolean, output: :string, threshold: :integer],
        aliases: [q: :quick, o: :output, t: :threshold]
      )

    quick = Map.get(opts, :quick, false)
    output_file = Map.get(opts, :output) || @output_file
    threshold = Map.get(opts, :threshold, 0)

    Mix.shell().info("🎯 ARCHER SUPREME - Quality Gate Validation")
    Mix.shell().info("")

    # Ensure output directory exists
    output_dir = Path.dirname(output_file)
    File.mkdir_p!(output_dir)

    # Count the warnings once; the baseline falls back to this count when no
    # baseline file exists.
    current_warnings = current_warning_count()
    baseline_warnings = load_baseline_warnings(current_warnings)

    # Run validation gates
    results = %{
      compilation_dev: validate_compilation("dev"),
      compilation_test: if(quick, do: {:skipped, "Quick mode"}, else: validate_compilation("test")),
      compilation_prod: if(quick, do: {:skipped, "Quick mode"}, else: validate_compilation("prod")),
      tests: if(quick, do: {:skipped, "Quick mode"}, else: validate_tests()),
      credo: if(quick, do: {:skipped, "Quick mode"}, else: validate_credo()),
      warnings: validate_warning_count(baseline_warnings, threshold, current_warnings)
    }

    # Determine overall status
    overall_status = determine_status(results)

    # Generate report
    report = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      status: overall_status,
      quick_mode: quick,
      gates: format_gate_results(results),
      details: results,
      baseline_warnings: count_or_nil(baseline_warnings),
      metadata: %{
        validator_version: "1.0.0",
        platform: "Prismatic Platform"
      }
    }

    # Write report
    json = Jason.encode!(report, pretty: true)
    File.write!(output_file, json)

    # Print summary
    print_summary(results, overall_status)

    Mix.shell().info("")
    Mix.shell().info("Output: #{output_file}")
    Mix.shell().info("")

    # Exit with appropriate code
    if overall_status == "passed" do
      :ok
    else
      exit({:shutdown, 1})
    end
  end

  @doc """
  Runs the compilation gate for `env` and returns its verdict.

  The gate is `mix compile.strict --force`. It used to be a root compile with
  `--warnings-as-errors`, which exits 0 while a child app prints a warning, so
  its exit status passed a tree with warnings (#2070). `cmd` defaults to
  `System.cmd/3` and is injectable for tests.
  """
  @spec validate_compilation(String.t(), cmd_fun()) ::
          {:passed, String.t()} | {:failed, String.t(), map()}
  def validate_compilation(env, cmd \\ &System.cmd/3) do
    Mix.shell().info("Validating compilation (#{env})...")

    {output, exit_code} =
      cmd.("mix", ["compile.strict", "--force"],
        stderr_to_stdout: true,
        env: [{"MIX_ENV", env}]
      )

    case exit_code do
      0 ->
        {:passed, "Compilation succeeded"}

      _ ->
        # Extract error details
        error_lines =
          output
          |> String.split("\n")
          |> Enum.filter(&(String.contains?(&1, "error:") or String.contains?(&1, "warning:")))
          |> Enum.take(10)

        {:failed, "Compilation failed", %{exit_code: exit_code, errors: error_lines}}
    end
  end

  defp validate_tests do
    Mix.shell().info("Running test suite...")

    {output, exit_code} =
      System.cmd("mix", ["test"],
        stderr_to_stdout: true,
        env: [{"MIX_ENV", "test"}]
      )

    case exit_code do
      0 ->
        # Extract test count
        test_count = extract_test_count(output)
        {:passed, "All tests passed", %{test_count: test_count}}

      _ ->
        # Extract failure details
        failures = extract_failures(output)
        {:failed, "Tests failed", %{exit_code: exit_code, failures: failures}}
    end
  end

  defp validate_credo do
    Mix.shell().info("Running Credo strict mode...")

    {output, exit_code} =
      System.cmd("mix", ["credo", "--strict"],
        stderr_to_stdout: true,
        env: [{"MIX_ENV", "dev"}]
      )

    case exit_code do
      0 ->
        {:passed, "No Credo violations"}

      _ ->
        # Extract violation count
        violations = extract_credo_violations(output)
        {:failed, "Credo violations found", %{violations: violations}}
    end
  end

  @doc """
  Judges the current warning count against the baseline.

  Either count may be `{:error, reason}`: a count that could not be read fails
  the gate instead of reading as 0 warnings (#2141).
  """
  @spec validate_warning_count(count_result(), integer(), count_result()) ::
          {:passed, String.t(), map()} | {:failed, String.t(), map()}
  def validate_warning_count(baseline, threshold, current) do
    Mix.shell().info("Checking warning count...")

    case {baseline, current} do
      {_baseline, {:error, reason}} ->
        {:failed, "Warning count could not be read", %{reason: reason}}

      {{:error, reason}, _current} ->
        {:failed, "Baseline warning count could not be read", %{reason: reason}}

      {{:ok, baseline_count}, {:ok, current_count}} ->
        compare_warning_counts(baseline_count, current_count, threshold)
    end
  end

  defp compare_warning_counts(baseline, current, threshold) do
    difference = current - baseline

    cond do
      difference > threshold ->
        {:failed, "Warning count increased",
         %{
           baseline: baseline,
           current: current,
           increase: difference,
           threshold: threshold
         }}

      difference < 0 ->
        {:passed, "Warnings reduced",
         %{
           baseline: baseline,
           current: current,
           reduction: abs(difference)
         }}

      true ->
        {:passed, "Warning count unchanged",
         %{
           baseline: baseline,
           current: current
         }}
    end
  end

  defp load_baseline_warnings(current), do: read_baseline(@baseline_file, current)

  @doc """
  The baseline recorded in the JSON file at `path`, or `current` when no
  baseline file exists.

  A file that cannot be read or is not valid JSON is `{:error, reason}`, like
  a file without `total_warnings` (`baseline_from_json/1`): the gate then
  fails with the reason instead of the task raising.
  """
  @spec read_baseline(Path.t(), count_result()) :: count_result()
  def read_baseline(path, current) do
    with true <- File.exists?(path),
         {:ok, text} <- File.read(path),
         {:ok, data} <- Jason.decode(text) do
      baseline_from_json(data)
    else
      false -> current
      {:error, %Jason.DecodeError{} = error} -> {:error, "#{path}: #{Exception.message(error)}"}
      {:error, reason} -> {:error, "#{path}: #{:file.format_error(reason)}"}
    end
  end

  @doc """
  Reads the baseline warning count from the decoded `.archer/warnings.json`.

  A file without a non-negative integer `total_warnings` is an error. It used
  to read as a baseline of 0, which made every existing warning look new.
  """
  @spec baseline_from_json(term()) :: count_result()
  def baseline_from_json(%{"total_warnings" => count}) when is_integer(count) and count >= 0, do: {:ok, count}

  def baseline_from_json(_data), do: {:error, "#{@baseline_file} has no non-negative integer total_warnings"}

  @doc """
  Counts the warnings `mix compile.strict` reports for the dev environment.

  This used to count `warning:` lines in a root `mix compile --force`. At the
  umbrella root that compile reaches no app compiler on a warm build (#2070),
  so it printed nothing and the count was 0 for a tree with warnings; its exit
  status was ignored, so code that did not compile counted 0 as well (#2141).
  A compile error or a run whose verdict could not be read is now
  `{:error, reason}`. `cmd` defaults to `System.cmd/3` and is injectable for
  tests.
  """
  @spec current_warning_count(cmd_fun()) :: count_result()
  def current_warning_count(cmd \\ &System.cmd/3) do
    CompileStrict.warning_count(CompileStrict.run(env: "dev", runner: cmd))
  end

  defp count_or_nil({:ok, count}), do: count
  defp count_or_nil({:error, _reason}), do: nil

  defp extract_test_count(output) do
    case Regex.run(~r/(\d+) tests?, (\d+) failures?/, output) do
      [_, total, _failures] -> String.to_integer(total)
      _ -> 0
    end
  end

  defp extract_failures(output) do
    output
    |> String.split("\n")
    |> Enum.filter(&String.contains?(&1, "failure"))
    |> Enum.take(5)
  end

  defp extract_credo_violations(output) do
    # Count lines with violation markers
    output
    |> String.split("\n")
    |> Enum.filter(&String.contains?(&1, "│"))
    |> length()
  end

  defp determine_status(results) do
    failed? =
      Enum.any?(results, fn {_gate, result} ->
        case result do
          {:failed, _, _} -> true
          {:failed, _} -> true
          _ -> false
        end
      end)

    if failed?, do: "failed", else: "passed"
  end

  defp format_gate_results(results) do
    Map.new(results, fn {gate, result} ->
      status =
        case result do
          {:passed, _} -> "passed"
          {:passed, _, _} -> "passed"
          {:failed, _} -> "failed"
          {:failed, _, _} -> "failed"
          {:skipped, _} -> "skipped"
          _ -> "unknown"
        end

      {gate, status}
    end)
  end

  defp print_summary(results, overall_status) do
    Mix.shell().info("")
    Mix.shell().info("📊 Validation Results:")
    Mix.shell().info("")

    for {gate, result} <- results do
      status_icon =
        case result do
          {:passed, _} -> "✅"
          {:passed, _, _} -> "✅"
          {:failed, _} -> "❌"
          {:failed, _, _} -> "❌"
          {:skipped, _} -> "⏭️ "
          _ -> "❓"
        end

      message =
        case result do
          {:passed, msg} -> msg
          {:passed, msg, _} -> msg
          {:failed, msg} -> msg
          {:failed, msg, _} -> msg
          {:skipped, msg} -> msg
          _ -> "Unknown"
        end

      gate_name = gate |> to_string() |> String.replace("_", " ") |> String.capitalize()
      Mix.shell().info("  #{status_icon} #{gate_name}: #{message}")
    end

    Mix.shell().info("")
    Mix.shell().info("Overall Status: #{String.upcase(overall_status)}")

    if overall_status == "passed" do
      Mix.shell().info("✅ All quality gates passed!")
    else
      Mix.shell().error("❌ One or more quality gates failed")
    end
  end
end
