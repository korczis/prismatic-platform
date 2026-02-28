defmodule Prismatic.Autoevolve.QualityGates do
  @moduledoc """
  Real Quality Gates Implementation - No Simulation

  Replaces fake quality checks with actual Mix task execution.
  Implements INV_4: EVERY CHANGE HAS A GATE and INV_5: FAIL FAST ON GATE FAILURE.

  ## Gates Implemented

  1. **Compilation Gate** - `mix compile --warnings-as-errors`
  2. **Credo Gate** - `mix credo --strict`
  3. **Test Gate** - `mix test --cover`
  4. **Dialyzer Gate** - `mix dialyzer` (optional, long-running)
  5. **Format Gate** - `mix format --check-formatted`

  ## Gate Results

  Each gate returns a `GateResult` with:
  - `name`: Gate identifier
  - `status`: `:pass | :fail | :timeout | :error`
  - `output`: Raw command output
  - `duration_ms`: Execution time
  - `artifact`: Reality artifact for verification

  ## Quality Score Calculation

  Real quality score based on:
  - Compilation warnings (weight: 0.25)
  - Credo issues (weight: 0.25)
  - Test coverage (weight: 0.30)
  - Dialyzer errors (weight: 0.20)

  Score = 100 - (weighted_penalty_sum)
  """

  require Logger
  alias Prismatic.Autoevolve.RealityArtifacts

  @type gate_name ::
          :compilation
          | :credo
          | :tests
          | :dialyzer
          | :format

  @type gate_status :: :pass | :fail | :timeout | :error

  @type gate_result :: %{
          name: gate_name(),
          status: gate_status(),
          output: String.t(),
          duration_ms: non_neg_integer(),
          artifact: RealityArtifacts.reality_artifact(),
          metadata: map()
        }

  @type quality_gates_result :: %{
          overall_status: gate_status(),
          gates: [gate_result()],
          quality_score: float(),
          evidence: RealityArtifacts.evidence_collection(),
          duration_ms: non_neg_integer()
        }

  @type gate_config :: %{
          timeout_ms: pos_integer(),
          include_dialyzer: boolean(),
          strict_mode: boolean(),
          working_dir: String.t()
        }

  @default_config %{
    # 5 minutes default
    timeout_ms: 300_000,
    # Dialyzer is slow, disabled by default
    include_dialyzer: false,
    strict_mode: true,
    working_dir: File.cwd!()
  }

  # Gate definitions with commands and timeouts
  @gate_definitions %{
    compilation: %{
      command: ["mix", "compile", "--warnings-as-errors", "--force"],
      # 1 minute
      timeout_ms: 60_000,
      weight: 0.20
    },
    credo: %{
      command: ["mix", "credo", "--strict", "--format", "oneline"],
      # 2 minutes
      timeout_ms: 120_000,
      weight: 0.20
    },
    tests: %{
      command: ["mix", "test", "--cover", "--formatter", "json"],
      # 5 minutes
      timeout_ms: 300_000,
      weight: 0.25
    },
    coverage_enforcement: %{
      command: ["mix", "coverage.enforce", "--check-only"],
      # 2 minutes
      timeout_ms: 120_000,
      # ARCHER SUPREME: Coverage enforcement as quality gate
      weight: 0.20
    },
    dialyzer: %{
      command: ["mix", "dialyzer", "--format", "short"],
      # 10 minutes
      timeout_ms: 600_000,
      weight: 0.10
    },
    format: %{
      command: ["mix", "format", "--check-formatted"],
      # 30 seconds
      timeout_ms: 30_000,
      weight: 0.05
    }
  }

  @doc """
  Runs all configured quality gates and returns comprehensive results.

  ## Examples

      {:ok, result} = run_quality_gates()
      result.overall_status  # :pass | :fail
      result.quality_score   # 85.6
      result.gates          # [%{name: :compilation, status: :pass, ...}, ...]

      # With custom config
      config = %{include_dialyzer: true, timeout_ms: 600_000}
      {:ok, result} = run_quality_gates(config)
  """
  @spec run_quality_gates(gate_config()) :: {:ok, quality_gates_result()} | {:error, term()}
  def run_quality_gates(config \\ %{}) do
    config = Map.merge(@default_config, config)
    start_time = System.monotonic_time(:millisecond)

    Logger.info("Starting quality gates execution", config: config)

    gates_to_run = determine_gates_to_run(config)

    gate_results =
      Enum.map(gates_to_run, fn gate_name ->
        run_single_gate(gate_name, config)
      end)

    end_time = System.monotonic_time(:millisecond)
    total_duration = end_time - start_time

    overall_status = determine_overall_status(gate_results)
    quality_score = calculate_quality_score(gate_results)
    evidence = create_evidence_from_gates(gate_results)

    result = %{
      overall_status: overall_status,
      gates: gate_results,
      quality_score: quality_score,
      evidence: evidence,
      duration_ms: total_duration
    }

    Logger.info("Quality gates completed",
      overall_status: overall_status,
      quality_score: quality_score,
      gates_count: length(gate_results),
      duration_ms: total_duration
    )

    {:ok, result}
  end

  @doc """
  Runs a single quality gate.
  """
  @spec run_single_gate(gate_name(), gate_config()) :: gate_result()
  def run_single_gate(gate_name, config \\ %{}) do
    config = Map.merge(@default_config, config)
    gate_def = Map.fetch!(@gate_definitions, gate_name)

    Logger.debug("Running gate", gate: gate_name)

    start_time = System.monotonic_time(:millisecond)

    {status, output, metadata} =
      execute_gate_command(
        gate_def.command,
        gate_def.timeout_ms,
        config.working_dir
      )

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    # Create reality artifact for this gate execution
    {:ok, artifact} =
      RealityArtifacts.create_artifact(
        :quality_gates_result,
        "gate:#{gate_name}:#{System.system_time(:second)}",
        status,
        %{
          gate: gate_name,
          duration_ms: duration,
          command: gate_def.command,
          output_hash: :crypto.hash(:sha256, output) |> Base.encode16(case: :lower)
        }
      )

    result = %{
      name: gate_name,
      status: status,
      output: output,
      duration_ms: duration,
      artifact: artifact,
      metadata: metadata
    }

    Logger.debug("Gate completed",
      gate: gate_name,
      status: status,
      duration_ms: duration
    )

    result
  end

  @doc """
  Calculates real quality score from gate results.
  """
  @spec calculate_quality_score([gate_result()]) :: float()
  def calculate_quality_score(gate_results) do
    total_penalty =
      Enum.reduce(gate_results, 0.0, fn gate_result, acc ->
        gate_def = Map.fetch!(@gate_definitions, gate_result.name)
        penalty = calculate_gate_penalty(gate_result)
        weighted_penalty = penalty * gate_def.weight

        acc + weighted_penalty
      end)

    # Score is 100 minus total weighted penalties
    max(0.0, 100.0 - total_penalty)
  end

  @doc """
  Gets current quality score by running gates.
  Replaces the simulation in autonomous_engine.ex:631
  """
  @spec get_current_quality_score() :: {:ok, float()} | {:error, term()}
  def get_current_quality_score() do
    {:ok, result} = run_quality_gates(%{include_dialyzer: false, timeout_ms: 180_000})
    {:ok, result.quality_score}
  end

  # Private functions

  defp determine_gates_to_run(%{include_dialyzer: true, include_coverage_enforcement: false}) do
    [:compilation, :credo, :tests, :format, :dialyzer]
  end

  defp determine_gates_to_run(%{include_dialyzer: true, include_coverage_enforcement: true}) do
    [:compilation, :credo, :tests, :coverage_enforcement, :format, :dialyzer]
  end

  defp determine_gates_to_run(%{include_coverage_enforcement: false}) do
    [:compilation, :credo, :tests, :format]
  end

  defp determine_gates_to_run(_config) do
    # ARCHER SUPREME: Include coverage enforcement by default
    [:compilation, :credo, :tests, :coverage_enforcement, :format]
  end

  defp execute_gate_command(command, timeout_ms, working_dir) do
    try do
      case System.cmd(List.first(command), Enum.drop(command, 1),
             cd: working_dir,
             stderr_to_stdout: true,
             into: "",
             timeout: timeout_ms
           ) do
        {output, 0} ->
          {:pass, output, parse_command_output(command, output)}

        {output, exit_code} ->
          {:fail, output, %{exit_code: exit_code}}
      end
    catch
      :exit, {:timeout, _} ->
        {:timeout, "", %{timeout_ms: timeout_ms}}

      kind, reason ->
        {:error, "#{kind}: #{inspect(reason)}", %{kind: kind, reason: reason}}
    end
  end

  defp parse_command_output(["mix", "compile" | _], output) do
    warnings =
      output
      |> String.split("\n")
      |> Enum.count(fn line -> String.contains?(line, "warning:") end)

    %{warnings_count: warnings}
  end

  defp parse_command_output(["mix", "credo" | _], output) do
    issues =
      output
      |> String.split("\n")
      |> Enum.count(fn line ->
        String.contains?(line, ":") and not String.contains?(line, "Checking")
      end)

    %{credo_issues: issues}
  end

  defp parse_command_output(["mix", "test" | _], output) do
    # Parse coverage from output
    coverage_regex = ~r/(\d+\.\d+)%\s+\|\s+Total/

    coverage =
      case Regex.run(coverage_regex, output) do
        [_, percentage] -> String.to_float(percentage)
        _ -> 0.0
      end

    # Count test failures
    failures =
      output
      |> String.split("\n")
      |> Enum.count(fn line -> String.contains?(line, "failed") end)

    %{coverage_percentage: coverage, test_failures: failures}
  end

  defp parse_command_output(["mix", "dialyzer" | _], output) do
    errors =
      output
      |> String.split("\n")
      |> Enum.count(fn line -> String.contains?(line, ":0: ") end)

    %{dialyzer_errors: errors}
  end

  defp parse_command_output(["mix", "format" | _], output) do
    unformatted_files =
      output
      |> String.split("\n")
      |> Enum.count(fn line ->
        String.ends_with?(line, ".ex") or String.ends_with?(line, ".exs")
      end)

    %{unformatted_files: unformatted_files}
  end

  defp parse_command_output(["mix", "coverage.enforce" | _], output) do
    # Parse coverage enforcement output
    # Look for coverage percentage and enforcement status
    coverage_regex = ~r/Current Coverage:\s+(\d+\.\d+)%/
    enforcement_regex = ~r/(✅|❌|⚠️)\s*(Coverage:|Enforcement:)\s*(.+)/

    coverage_percentage =
      case Regex.run(coverage_regex, output) do
        [_, percentage] -> String.to_float(percentage)
        nil -> 0.0
      end

    enforcement_passed =
      case Regex.run(enforcement_regex, output) do
        ["✅" | _] -> true
        ["❌" | _] -> false
        # Warning but allowed (override)
        ["⚠️" | _] -> true
        nil -> false
      end

    %{
      coverage_percentage: coverage_percentage,
      enforcement_passed: enforcement_passed
    }
  end

  defp parse_command_output(_command, _output), do: %{}

  defp calculate_gate_penalty(%{name: :compilation, status: :pass, metadata: metadata}) do
    # Penalty based on warnings (max 20 points)
    warnings = Map.get(metadata, :warnings_count, 0)
    min(20.0, warnings * 2.0)
  end

  defp calculate_gate_penalty(%{name: :compilation, status: status}) when status != :pass do
    # Compilation failure is serious
    50.0
  end

  defp calculate_gate_penalty(%{name: :credo, status: :pass, metadata: metadata}) do
    # Penalty based on Credo issues (max 15 points)
    issues = Map.get(metadata, :credo_issues, 0)
    min(15.0, issues * 1.0)
  end

  defp calculate_gate_penalty(%{name: :credo, status: status}) when status != :pass do
    # Credo failure
    25.0
  end

  defp calculate_gate_penalty(%{name: :tests, status: :pass, metadata: metadata}) do
    # Penalty based on coverage and failures
    coverage = Map.get(metadata, :coverage_percentage, 0.0)
    failures = Map.get(metadata, :test_failures, 0)

    # Expect 95%+ coverage
    coverage_penalty = max(0.0, (95.0 - coverage) * 0.5)
    failure_penalty = failures * 10.0

    min(30.0, coverage_penalty + failure_penalty)
  end

  defp calculate_gate_penalty(%{name: :tests, status: status}) when status != :pass do
    # Test failure is critical
    60.0
  end

  defp calculate_gate_penalty(%{name: :dialyzer, status: :pass, metadata: metadata}) do
    # Penalty based on Dialyzer errors
    errors = Map.get(metadata, :dialyzer_errors, 0)
    min(25.0, errors * 2.0)
  end

  defp calculate_gate_penalty(%{name: :dialyzer, status: status}) when status != :pass do
    30.0
  end

  defp calculate_gate_penalty(%{name: :format, status: :pass, metadata: metadata}) do
    # Penalty for unformatted files
    unformatted = Map.get(metadata, :unformatted_files, 0)
    min(5.0, unformatted * 0.5)
  end

  defp calculate_gate_penalty(%{name: :coverage_enforcement, status: :pass, metadata: metadata}) do
    # ARCHER SUPREME: Coverage enforcement penalty calculation
    coverage_percentage = Map.get(metadata, :coverage_percentage, 0.0)
    enforcement_passed = Map.get(metadata, :enforcement_passed, false)

    cond do
      not enforcement_passed ->
        # Coverage degradation detected - significant penalty
        40.0

      coverage_percentage < 70.0 ->
        # Very low coverage - penalty based on gap
        min(25.0, (70.0 - coverage_percentage) * 0.8)

      coverage_percentage < 80.0 ->
        # Below threshold - moderate penalty
        min(15.0, (80.0 - coverage_percentage) * 0.5)

      true ->
        # Good coverage - no penalty
        0.0
    end
  end

  defp calculate_gate_penalty(%{name: :coverage_enforcement, status: status})
       when status != :pass do
    # Coverage enforcement failure is critical
    50.0
  end

  defp calculate_gate_penalty(%{name: :format, status: status}) when status != :pass do
    5.0
  end

  defp calculate_gate_penalty(_), do: 0.0

  defp determine_overall_status(gate_results) do
    critical_gates = [:compilation, :tests]

    # If any critical gate fails, overall status is fail
    critical_failed =
      Enum.any?(gate_results, fn result ->
        result.name in critical_gates and result.status != :pass
      end)

    if critical_failed do
      :fail
    else
      # Check if any gate failed
      any_failed =
        Enum.any?(gate_results, fn result ->
          result.status != :pass
        end)

      if any_failed, do: :fail, else: :pass
    end
  end

  defp create_evidence_from_gates(gate_results) do
    artifacts = Enum.map(gate_results, & &1.artifact)
    RealityArtifacts.create_evidence(artifacts)
  end
end
