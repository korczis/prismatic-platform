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
  6. **Coverage Enforcement Gate** - `mix coverage.enforce --check-only` (opt-in with
     `include_coverage_enforcement: true`). Its task is not compiled into any application,
     so the gate reports `:error` with `{:gate_unavailable, :coverage_enforcement}` instead
     of running a command that can only fail.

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

  ## Verdicts, deadlines and recursion

  Every gate command runs through `Prismatic.Autoevolve.GateCommand`, which enforces a real
  deadline and kills the command's whole OS process tree when it passes or when the caller
  dies. The deadline is `min(gate timeout, config.timeout_ms)`.

  A gate that ends in `:timeout` or `:error` produced **no verdict**: it is listed in
  `:inconclusive_gates`, carries no penalty, and never turns the overall status into
  `:fail`. The overall status is `:fail` when any gate failed, otherwise `:error` when any
  gate was inconclusive, otherwise `:pass`. When no gate produced a verdict the result's
  `:quality_score` is `nil`, and `get_current_quality_score/0` returns
  `{:error, :no_verdict}` (or `{:error, {:incomplete, gates}}` when only some gates ran)
  instead of a number that would read as a measurement.

  Gate children run with `PRISMATIC_QUALITY_GATE_CHILD=1`. `run_quality_gates/1` refuses
  with `{:error, :nested_gate_run}` inside such a child, so the `mix test` gate can never
  recurse into a test that runs the gates again.

  The `:gate_overrides` config key replaces a gate's `:command` or `:timeout_ms` (for
  example `%{format: %{command: ["sh", "-c", "exit 0"]}}`); tests use it so they never spawn
  `mix`.

  `config :prismatic, Prismatic.Autoevolve.QualityGates, real_commands: false` (set in
  `config/test.exs`) makes every gate that still has its built-in `mix` command end in
  `:error` without spawning anything. Any caller reached from a test (the PQI singleton's
  `heal/2`, an `AutonomousEngine` without an injected runner) therefore cannot start
  `mix compile --force` or `mix test --cover` from inside the suite.
  """

  require Logger
  alias Prismatic.Autoevolve.GateCommand
  alias Prismatic.Autoevolve.RealityArtifacts

  @type gate_name ::
          :compilation
          | :credo
          | :tests
          | :coverage_enforcement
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
          inconclusive_gates: [gate_name()],
          quality_score: float() | nil,
          evidence: RealityArtifacts.evidence_collection(),
          duration_ms: non_neg_integer()
        }

  @type gate_config :: %{
          optional(:timeout_ms) => pos_integer(),
          optional(:include_dialyzer) => boolean(),
          optional(:include_coverage_enforcement) => boolean(),
          optional(:strict_mode) => boolean(),
          optional(:working_dir) => String.t() | nil,
          optional(:gate_overrides) => %{optional(gate_name()) => map()}
        }

  @type score_error ::
          :no_verdict | :nested_gate_run | {:incomplete, [gate_name()]} | term()

  # A gate in one of these states ran no check, so it says nothing about the code.
  @inconclusive_statuses [:error, :timeout]

  @default_config %{
    # 5 minutes default; also the cap on every gate's own timeout
    timeout_ms: 300_000,
    # Dialyzer is slow, disabled by default
    include_dialyzer: false,
    strict_mode: true,
    # Resolved at run time (File.cwd!/0) when nil; a compile-time cwd would be wrong
    working_dir: nil,
    gate_overrides: %{}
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
      # Why no `--formatter json`: Mix resolves the value with Module.concat/1, and
      # `Elixir.json` is no module, so the gate crashed and failed on every tree.
      command: ["mix", "test", "--cover"],
      # 5 minutes
      timeout_ms: 300_000,
      weight: 0.25
    },
    coverage_enforcement: %{
      command: ["mix", "coverage.enforce", "--check-only"],
      # 2 minutes
      timeout_ms: 120_000,
      # ARCHER SUPREME: Coverage enforcement as quality gate
      weight: 0.20,
      # Why: Mix.Tasks.Coverage.Enforce lives in the umbrella-root lib/mix/tasks/, which no
      # application compiles (root mix.exs). Running it ends in "task could not be found",
      # a :fail that says nothing about the code, so the gate reports :error instead.
      unavailable: {:gate_unavailable, "mix coverage.enforce is not compiled into any app"}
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
      result.overall_status  # :pass | :fail | :error (no verdict)
      result.quality_score   # 85.6, or nil when no gate produced a verdict
      result.gates          # [%{name: :compilation, status: :pass, ...}, ...]

      # With custom config
      config = %{include_dialyzer: true, timeout_ms: 600_000}
      {:ok, result} = run_quality_gates(config)
  """
  @spec run_quality_gates(gate_config()) ::
          {:ok, quality_gates_result()} | {:error, :nested_gate_run}
  def run_quality_gates(config \\ %{}) do
    if GateCommand.nested?() do
      Logger.warning("Refusing to run quality gates inside a gate child process")
      {:error, :nested_gate_run}
    else
      do_run_quality_gates(Map.merge(@default_config, config))
    end
  end

  defp do_run_quality_gates(config) do
    start_time = System.monotonic_time(:millisecond)

    Logger.info("Starting quality gates execution", config: config)

    gates_to_run = determine_gates_to_run(config)

    gate_results =
      Enum.map(gates_to_run, fn gate_name ->
        run_single_gate(gate_name, config)
      end)

    end_time = System.monotonic_time(:millisecond)
    total_duration = end_time - start_time

    overall_status = overall_status(gate_results)
    inconclusive = inconclusive_gates(gate_results)
    quality_score = score_or_nil(gate_results, inconclusive)
    evidence = create_evidence_from_gates(gate_results)

    result = %{
      overall_status: overall_status,
      gates: gate_results,
      inconclusive_gates: inconclusive,
      quality_score: quality_score,
      evidence: evidence,
      duration_ms: total_duration
    }

    Logger.info("Quality gates completed",
      overall_status: overall_status,
      quality_score: quality_score,
      inconclusive_gates: inconclusive,
      gates_count: length(gate_results),
      duration_ms: total_duration
    )

    {:ok, result}
  end

  @doc """
  Runs a single quality gate.

  The gate's deadline is `min(gate timeout, config.timeout_ms)`. A command that outlives it
  is killed together with its child processes and the gate reports `:timeout`.
  """
  @spec run_single_gate(gate_name(), gate_config()) :: gate_result()
  def run_single_gate(gate_name, config \\ %{}) do
    config = Map.merge(@default_config, config)
    gate_def = gate_definition(gate_name, config)
    timeout_ms = min(gate_def.timeout_ms, config.timeout_ms)

    Logger.debug("Running gate", gate: gate_name, timeout_ms: timeout_ms)

    start_time = System.monotonic_time(:millisecond)

    {status, output, metadata} =
      cond do
        overridden?(gate_name, config) ->
          execute_gate_command(gate_def.command, timeout_ms, working_dir(config))

        Map.has_key?(gate_def, :unavailable) ->
          {reason, message} = gate_def.unavailable
          {:error, message, %{reason: {reason, gate_name}}}

        real_commands_allowed?() ->
          execute_gate_command(gate_def.command, timeout_ms, working_dir(config))

        true ->
          {:error, "built-in gate commands are disabled in this environment",
           %{reason: :real_gate_commands_disabled}}
      end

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

  Only gates that produced a verdict contribute; an inconclusive gate (`:error` or
  `:timeout`) carries no penalty. Callers must check `inconclusive_gates/1` before reading
  the score as a measurement of the whole tree.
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
  Combines gate statuses into one: `:fail` when any gate failed, otherwise `:error` when any
  gate produced no verdict, otherwise `:pass`.
  """
  @spec overall_status([gate_result()]) :: gate_status()
  def overall_status(gate_results) do
    cond do
      Enum.any?(gate_results, &(&1.status == :fail)) -> :fail
      Enum.any?(gate_results, &(&1.status in @inconclusive_statuses)) -> :error
      true -> :pass
    end
  end

  @doc """
  Returns the names of the gates that produced no verdict (`:error` or `:timeout`).
  """
  @spec inconclusive_gates([gate_result()]) :: [gate_name()]
  def inconclusive_gates(gate_results) do
    for %{status: status, name: name} <- gate_results, status in @inconclusive_statuses, do: name
  end

  @doc """
  Gets current quality score by running gates.

  Returns `{:ok, score}` only when every gate produced a verdict. When none did the result
  is `{:error, :no_verdict}`, and when only some did it is `{:error, {:incomplete, gates}}`:
  an unmeasured gate carries no penalty, so a partial score would read better than the tree.
  """
  @spec get_current_quality_score() :: {:ok, float()} | {:error, score_error()}
  def get_current_quality_score do
    case run_quality_gates(%{include_dialyzer: false, timeout_ms: 180_000}) do
      {:ok, %{quality_score: nil}} -> {:error, :no_verdict}
      {:ok, %{inconclusive_gates: [], quality_score: score}} -> {:ok, score}
      {:ok, %{inconclusive_gates: gates}} -> {:error, {:incomplete, gates}}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Returns the gates `run_quality_gates/1` runs for `config`, in order.

  `:coverage_enforcement` runs only with `include_coverage_enforcement: true` and
  `:dialyzer` only with `include_dialyzer: true`.
  """
  @spec gates_to_run(gate_config()) :: [gate_name()]
  def gates_to_run(config \\ %{}), do: determine_gates_to_run(Map.merge(@default_config, config))

  @doc """
  Returns the built-in command (argv) of a gate, before any `:gate_overrides`.
  """
  @spec gate_command(gate_name()) :: [String.t()]
  def gate_command(gate_name), do: Map.fetch!(@gate_definitions, gate_name).command

  # Private functions

  defp gate_definition(gate_name, config) do
    base = Map.fetch!(@gate_definitions, gate_name)
    override = config |> Map.get(:gate_overrides, %{}) |> Map.get(gate_name, %{})
    Map.merge(base, Map.take(override, [:command, :timeout_ms]))
  end

  defp overridden?(gate_name, config) do
    config |> Map.get(:gate_overrides, %{}) |> Map.get(gate_name, %{}) |> Map.has_key?(:command)
  end

  defp real_commands_allowed? do
    :prismatic |> Application.get_env(__MODULE__, []) |> Keyword.get(:real_commands, true)
  end

  defp working_dir(%{working_dir: dir}) when is_binary(dir), do: dir
  defp working_dir(_config), do: File.cwd!()

  # DECISION:LOCAL_OK gate-run quality score, nil when no gate measured — #2088 — 2026-10-19
  defp score_or_nil(gate_results, inconclusive) do
    if length(inconclusive) == length(gate_results) do
      nil
    else
      calculate_quality_score(gate_results)
    end
  end

  # Why coverage enforcement is opt-in: its task is not compiled into any application (see
  # @gate_definitions), so a default run that included it could never pass.
  defp determine_gates_to_run(config) do
    [:compilation, :credo, :tests] ++
      if(Map.get(config, :include_coverage_enforcement) == true,
        do: [:coverage_enforcement],
        else: []
      ) ++
      [:format] ++
      if Map.get(config, :include_dialyzer) == true, do: [:dialyzer], else: []
  end

  defp execute_gate_command(command, timeout_ms, working_dir) do
    case GateCommand.run(command, timeout_ms: timeout_ms, cd: working_dir) do
      {:ok, output, 0} ->
        {:pass, output, parse_command_output(command, output)}

      {:ok, output, exit_code} ->
        {:fail, output, %{exit_code: exit_code}}

      {:timeout, output} ->
        {:timeout, output, %{timeout_ms: timeout_ms}}

      {:error, reason} ->
        {:error, inspect(reason), %{reason: reason}}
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

    # nil when the output carries no total: an unread coverage figure is not 0 %.
    coverage =
      case Regex.run(coverage_regex, output) do
        [_, percentage] -> String.to_float(percentage)
        _ -> nil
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

  # An inconclusive gate ran no check, so it carries no penalty for any gate.
  defp calculate_gate_penalty(%{status: status}) when status in @inconclusive_statuses, do: 0.0

  defp calculate_gate_penalty(%{name: :compilation, status: :pass, metadata: metadata}) do
    # Penalty based on warnings (max 20 points)
    warnings = Map.get(metadata, :warnings_count, 0)
    min(20.0, warnings * 2.0)
  end

  defp calculate_gate_penalty(%{name: :compilation, status: :fail}) do
    # Compilation failure is serious
    50.0
  end

  defp calculate_gate_penalty(%{name: :credo, status: :pass, metadata: metadata}) do
    # Penalty based on Credo issues (max 15 points)
    issues = Map.get(metadata, :credo_issues, 0)
    min(15.0, issues * 1.0)
  end

  defp calculate_gate_penalty(%{name: :credo, status: :fail}) do
    # Credo failure
    25.0
  end

  defp calculate_gate_penalty(%{name: :tests, status: :pass, metadata: metadata}) do
    # Penalty based on coverage and failures
    coverage = Map.get(metadata, :coverage_percentage)
    failures = Map.get(metadata, :test_failures, 0)

    # Expect 95%+ coverage; an unmeasured coverage figure carries no penalty.
    coverage_penalty = if is_number(coverage), do: max(0.0, (95.0 - coverage) * 0.5), else: 0.0
    failure_penalty = failures * 10.0

    min(30.0, coverage_penalty + failure_penalty)
  end

  defp calculate_gate_penalty(%{name: :tests, status: :fail}) do
    # Test failure is critical
    60.0
  end

  defp calculate_gate_penalty(%{name: :dialyzer, status: :pass, metadata: metadata}) do
    # Penalty based on Dialyzer errors
    errors = Map.get(metadata, :dialyzer_errors, 0)
    min(25.0, errors * 2.0)
  end

  defp calculate_gate_penalty(%{name: :dialyzer, status: :fail}) do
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

  defp calculate_gate_penalty(%{name: :coverage_enforcement, status: :fail}) do
    # Coverage enforcement failure is critical
    50.0
  end

  defp calculate_gate_penalty(%{name: :format, status: :fail}) do
    5.0
  end

  defp calculate_gate_penalty(_), do: 0.0

  defp create_evidence_from_gates(gate_results) do
    artifacts = Enum.map(gate_results, & &1.artifact)
    RealityArtifacts.create_evidence(artifacts)
  end
end
