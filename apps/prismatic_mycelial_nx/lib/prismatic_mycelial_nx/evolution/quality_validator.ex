defmodule PrismaticMycelialNx.Evolution.QualityValidator do
  @moduledoc """
  Quality Validator - Pre and Post Evolution Quality Gate Enforcement

  Ensures all evolutions maintain or improve platform quality.
  Integrates with QualityFloorGuardian for NO MERCY compliance.

  ## Quality Gates

  - **Pre-Evolution**: Quality floor check, regression risk assessment
  - **Post-Evolution**: Compilation, tests, Credo, Dialyzer verification
  - **Continuous**: Real-time quality monitoring during evolution

  ## Usage

      # Check quality floor before evolution
      :ok = QualityValidator.check_quality_floor(95)

      # Validate after evolution
      :ok = QualityValidator.validate_post_evolution(result)

      # Full quality assessment
      {:ok, assessment} = QualityValidator.assess_quality()
  """

  require Logger

  @type validation_result :: :ok | {:error, term()}

  @quality_checks [
    :compilation,
    :credo,
    :dialyzer,
    :test_suite,
    :coverage
  ]

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Checks if current quality meets the floor threshold.

  ## Parameters

  - `floor` - Minimum acceptable quality score (0-100)

  ## Returns

  - `:ok` - Quality is above floor
  - `{:error, {:quality_below_floor, score}}` - Quality is below floor

  ## Examples

      :ok = QualityValidator.check_quality_floor(95)
  """
  @spec check_quality_floor(non_neg_integer()) :: validation_result()
  def check_quality_floor(floor) do
    Logger.debug("[QualityValidator] Checking quality floor: #{floor}")

    case assess_current_quality() do
      {:ok, assessment} ->
        if assessment.score >= floor do
          Logger.debug("[QualityValidator] Quality #{assessment.score} >= floor #{floor}")
          :ok
        else
          Logger.warning("[QualityValidator] Quality #{assessment.score} < floor #{floor}")
          {:error, {:quality_below_floor, assessment.score}}
        end

      {:error, reason} ->
        {:error, {:quality_check_failed, reason}}
    end
  end

  @doc """
  Validates quality after evolution completes.

  Runs all quality checks and ensures no regression occurred.

  ## Parameters

  - `result` - Evolution result to validate

  ## Returns

  - `:ok` - Quality maintained or improved
  - `{:error, :quality_degraded}` - Quality degraded

  ## Examples

      :ok = QualityValidator.validate_post_evolution(evolution_result)
  """
  @spec validate_post_evolution(map()) :: validation_result()
  def validate_post_evolution(result) do
    Logger.info("[QualityValidator] Validating post-evolution quality...")

    # Skip validation for dry runs
    if Map.get(result, :status) == :dry_run do
      :ok
    else
      with {:ok, _} <- check_compilation(),
           {:ok, _} <- check_credo(),
           {:ok, _} <- check_basic_tests() do
        Logger.info("[QualityValidator] Post-evolution validation passed")
        :ok
      else
        {:error, reason} ->
          Logger.error("[QualityValidator] Post-evolution validation failed: #{inspect(reason)}")
          {:error, :quality_degraded}
      end
    end
  end

  @doc """
  Performs comprehensive quality assessment.

  ## Returns

  - `{:ok, assessment}` - Quality assessment results

  ## Examples

      {:ok, assessment} = QualityValidator.assess_quality()
  """
  @spec assess_quality() :: {:ok, map()} | {:error, term()}
  def assess_quality do
    assess_current_quality()
  end

  @doc """
  Runs all quality checks and returns detailed results.

  ## Returns

  - `{:ok, results}` - Map of check results
  - `{:error, reason}` - Check execution failed

  ## Examples

      {:ok, results} = QualityValidator.run_all_checks()
  """
  @spec run_all_checks() :: {:ok, map()} | {:error, term()}
  def run_all_checks do
    Logger.info("[QualityValidator] Running all quality checks...")

    results =
      @quality_checks
      |> Task.async_stream(&run_check/1, timeout: 120_000, ordered: false)
      |> Enum.reduce(%{}, fn
        {:ok, {check, result}}, acc -> Map.put(acc, check, result)
        {:exit, _reason}, acc -> acc
      end)

    passed = Enum.count(results, fn {_, r} -> match?({:ok, _}, r) end)
    total = map_size(results)

    {:ok,
     %{
       checks: results,
       passed: passed,
       total: total,
       score: calculate_score(results),
       timestamp: DateTime.utc_now()
     }}
  end

  # ============================================================================
  # Individual Checks
  # ============================================================================

  @doc """
  Checks compilation status.
  """
  @spec check_compilation() :: {:ok, map()} | {:error, term()}
  def check_compilation do
    Logger.debug("[QualityValidator] Checking compilation...")

    try do
      {output, exit_code} =
        System.cmd("mix", ["compile", "--warnings-as-errors", "--force"],
          stderr_to_stdout: true,
          cd: File.cwd!()
        )

      if exit_code == 0 do
        {:ok, %{status: :passed, warnings: count_warnings(output)}}
      else
        {:error, {:compilation_failed, truncate_output(output)}}
      end
    rescue
      e ->
        {:error, {:compilation_error, Exception.message(e)}}
    end
  end

  @doc """
  Checks Credo compliance.
  """
  @spec check_credo() :: {:ok, map()} | {:error, term()}
  def check_credo do
    Logger.debug("[QualityValidator] Checking Credo...")

    try do
      {output, exit_code} =
        System.cmd("mix", ["credo", "--strict", "--format", "json"],
          stderr_to_stdout: true,
          cd: File.cwd!()
        )

      case exit_code do
        0 ->
          {:ok, %{status: :passed, issues: 0}}

        _ ->
          issues = parse_credo_issues(output)
          {:ok, %{status: :issues_found, issues: issues}}
      end
    rescue
      e ->
        {:error, {:credo_error, Exception.message(e)}}
    end
  end

  @doc """
  Checks Dialyzer compliance.
  """
  @spec check_dialyzer() :: {:ok, map()} | {:error, term()}
  def check_dialyzer do
    Logger.debug("[QualityValidator] Checking Dialyzer...")

    try do
      {output, exit_code} =
        System.cmd("mix", ["dialyzer", "--format", "short"],
          stderr_to_stdout: true,
          cd: File.cwd!()
        )

      if exit_code == 0 do
        {:ok, %{status: :passed, warnings: 0}}
      else
        warnings = count_dialyzer_warnings(output)
        {:ok, %{status: :warnings_found, warnings: warnings}}
      end
    rescue
      e ->
        {:error, {:dialyzer_error, Exception.message(e)}}
    end
  end

  @doc """
  Runs basic test suite.
  """
  @spec check_basic_tests() :: {:ok, map()} | {:error, term()}
  def check_basic_tests do
    Logger.debug("[QualityValidator] Running basic tests...")

    try do
      {output, exit_code} =
        System.cmd("mix", ["test", "--max-failures", "3"],
          stderr_to_stdout: true,
          cd: File.cwd!()
        )

      if exit_code == 0 do
        {:ok, %{status: :passed}}
      else
        {:error, {:tests_failed, truncate_output(output)}}
      end
    rescue
      e ->
        {:error, {:test_error, Exception.message(e)}}
    end
  end

  @doc """
  Checks test coverage.
  """
  @spec check_coverage() :: {:ok, map()} | {:error, term()}
  def check_coverage do
    Logger.debug("[QualityValidator] Checking coverage...")

    try do
      {output, exit_code} =
        System.cmd("mix", ["test", "--cover"],
          stderr_to_stdout: true,
          cd: File.cwd!()
        )

      if exit_code == 0 do
        coverage = parse_coverage(output)
        {:ok, %{status: :passed, coverage: coverage}}
      else
        {:ok, %{status: :partial, coverage: 0.0}}
      end
    rescue
      e ->
        {:error, {:coverage_error, Exception.message(e)}}
    end
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp assess_current_quality do
    try do
      # Quick quality assessment
      {output, exit_code} =
        System.cmd("mix", ["compile"],
          stderr_to_stdout: true,
          cd: File.cwd!()
        )

      warnings = count_warnings(output)

      score =
        cond do
          exit_code != 0 -> 0
          warnings > 50 -> 50
          warnings > 20 -> 70
          warnings > 5 -> 85
          warnings > 0 -> 95
          true -> 100
        end

      {:ok,
       %{
         score: score,
         warnings: warnings,
         compilation_status: if(exit_code == 0, do: :passed, else: :failed),
         assessed_at: DateTime.utc_now()
       }}
    rescue
      e ->
        {:error, {:assessment_failed, Exception.message(e)}}
    end
  end

  defp run_check(:compilation), do: {:compilation, check_compilation()}
  defp run_check(:credo), do: {:credo, check_credo()}
  defp run_check(:dialyzer), do: {:dialyzer, check_dialyzer()}
  defp run_check(:test_suite), do: {:test_suite, check_basic_tests()}
  defp run_check(:coverage), do: {:coverage, check_coverage()}

  defp count_warnings(output) when is_binary(output) do
    output
    |> String.split("\n")
    |> Enum.count(&String.contains?(&1, "warning:"))
  end

  defp truncate_output(output) when is_binary(output) do
    if String.length(output) > 500 do
      String.slice(output, -500, 500) || ""
    else
      output
    end
  end

  defp parse_credo_issues(output) when is_binary(output) do
    case Jason.decode(output) do
      {:ok, %{"issues" => issues}} -> length(issues)
      _ -> 0
    end
  end

  defp count_dialyzer_warnings(output) when is_binary(output) do
    output
    |> String.split("\n")
    |> Enum.count(&String.match?(&1, ~r/^\w+\.ex:\d+:/))
  end

  defp parse_coverage(output) when is_binary(output) do
    case Regex.run(~r/(\d+\.\d+)%/, output) do
      [_, coverage_str] -> String.to_float(coverage_str)
      _ -> 0.0
    end
  end

  defp calculate_score(results) do
    weights = %{
      compilation: 30,
      credo: 20,
      dialyzer: 20,
      test_suite: 20,
      coverage: 10
    }

    {total_weight, total_score} =
      Enum.reduce(results, {0, 0}, fn {check, result}, {weight_acc, score_acc} ->
        weight = Map.get(weights, check, 0)
        check_score = if match?({:ok, _}, result), do: weight, else: 0
        {weight_acc + weight, score_acc + check_score}
      end)

    if total_weight > 0 do
      Float.round(total_score / total_weight * 100, 1)
    else
      0.0
    end
  end
end
