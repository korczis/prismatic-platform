defmodule Prismatic.Benchmark.PerformanceMonitor do
  @moduledoc """
  Performance monitoring and regression detection for benchmark automation.

  This module provides comprehensive performance monitoring capabilities:

  - **Baseline Management**: Store and version performance baselines
  - **Regression Detection**: Automatic detection of performance regressions
  - **Trend Analysis**: Historical performance trend tracking
  - **Budget Enforcement**: Performance budget validation
  - **Alerting**: Automated alerts for performance issues
  - **Reporting**: Detailed performance reports and dashboards

  ## Usage

      # Check for performance regressions
      {:ok, analysis} = PerformanceMonitor.analyze_results(current_results, baseline)

      # Validate performance budgets
      {:ok, validation} = PerformanceMonitor.validate_budgets(current_results)

      # Generate performance report
      report = PerformanceMonitor.generate_report(analysis)

      # Emit performance alerts
      PerformanceMonitor.check_and_alert(analysis)
  """

  require Logger

  @performance_budgets %{
    "Entity Detection (Small)" => 50,
    "Entity Detection (Medium)" => 50,
    "Entity Detection (Large)" => 50,
    "Threat Detection (5 indicators)" => 100,
    "Threat Detection (20 indicators)" => 100,
    "Threat Detection (50 indicators)" => 100,
    "Quality Validation (Small dataset)" => 20,
    "Quality Validation (Medium dataset)" => 20,
    "Quality Validation (Large dataset)" => 20,
    "Pattern Detection (Small data)" => 200,
    "Pattern Detection (Medium data)" => 200,
    "Pattern Detection (Large data)" => 200,
    "Competitive Analysis (Basic)" => 500,
    "Competitive Analysis (Standard)" => 500,
    "Competitive Analysis (Comprehensive)" => 500,
    "Unified Detection (Entity only)" => 100,
    "Unified Detection (2 vectors)" => 300,
    "Unified Detection (All 5 vectors)" => 1000
  }

  @regression_tolerance 0.20  # 20%
  @critical_regression 0.50  # 50%

  @type benchmark_result :: %{
          name: String.t(),
          median_ms: float(),
          mean_ms: float(),
          p99_ms: float()
        }

  @type analysis_result :: %{
          status: :ok | :warning | :critical,
          regressions: list(),
          improvements: list(),
          budget_violations: list(),
          summary: map()
        }

  @doc """
  Analyze benchmark results against baseline for regression detection.

  ## Parameters

  - `current_results`: Current benchmark results
  - `baseline`: Baseline benchmark results (optional)

  ## Returns

  - `{:ok, analysis}`: Analysis results with regression detection
  - `{:error, reason}`: Error if analysis fails
  """
  @spec analyze_results(list(benchmark_result()), list(benchmark_result()) | nil) ::
          {:ok, analysis_result()} | {:error, term()}
  def analyze_results(current_results, baseline \\ nil) do
    analysis = %{
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      has_baseline: !is_nil(baseline),
      regressions: [],
      critical_regressions: [],
      improvements: [],
      stable: [],
      budget_violations: [],
      status: :ok
    }

    # Budget validation (always performed)
    analysis = validate_budgets_internal(analysis, current_results)

    # Regression detection (only if baseline exists)
    analysis =
      if baseline do
        detect_regressions(analysis, current_results, baseline)
      else
        analysis
      end

    # Determine overall status
    analysis = determine_status(analysis)

    {:ok, analysis}
  end

  @doc """
  Validate performance budgets for current results.
  """
  @spec validate_budgets(list(benchmark_result())) :: {:ok, map()} | {:error, term()}
  def validate_budgets(results) do
    violations =
      Enum.reduce(results, [], fn result, acc ->
        budget = Map.get(@performance_budgets, result.name)

        if budget && result.median_ms > budget do
          violation = %{
            name: result.name,
            actual_ms: result.median_ms,
            budget_ms: budget,
            excess_pct: ((result.median_ms - budget) / budget) * 100
          }

          [violation | acc]
        else
          acc
        end
      end)

    status = if Enum.empty?(violations), do: :ok, else: :budget_exceeded

    {:ok, %{status: status, violations: violations, total_benchmarks: length(results)}}
  end

  @doc """
  Generate comprehensive performance report.
  """
  @spec generate_report(analysis_result()) :: String.t()
  def generate_report(analysis) do
    """
    # Performance Analysis Report

    **Generated**: #{DateTime.to_iso8601(analysis.timestamp)}
    **Status**: #{format_status(analysis.status)}

    ## Summary

    - Total Regressions: #{length(analysis.regressions)}
    - Critical Regressions: #{length(analysis.critical_regressions)}
    - Improvements: #{length(analysis.improvements)}
    - Budget Violations: #{length(analysis.budget_violations)}

    #{if !Enum.empty?(analysis.critical_regressions) do
      """
      ## Critical Regressions (>50% slower)

      #{format_regressions(analysis.critical_regressions)}
      """
    else
      ""
    end}

    #{if !Enum.empty?(analysis.regressions) do
      """
      ## Performance Regressions (>20% slower)

      #{format_regressions(analysis.regressions)}
      """
    else
      ""
    end}

    #{if !Enum.empty?(analysis.improvements) do
      """
      ## Performance Improvements

      #{format_improvements(analysis.improvements)}
      """
    else
      ""
    end}

    #{if !Enum.empty?(analysis.budget_violations) do
      """
      ## Budget Violations

      #{format_budget_violations(analysis.budget_violations)}
      """
    else
      ""
    end}

    ---

    *Generated by Prismatic Platform Benchmark Automation*
    """
  end

  @doc """
  Check for performance issues and emit alerts if needed.
  """
  @spec check_and_alert(analysis_result()) :: :ok
  def check_and_alert(analysis) do
    cond do
      !Enum.empty?(analysis.critical_regressions) ->
        emit_alert(:critical, "Critical performance regressions detected", analysis)

      !Enum.empty?(analysis.regressions) ->
        emit_alert(:warning, "Performance regressions detected", analysis)

      !Enum.empty?(analysis.budget_violations) ->
        emit_alert(:warning, "Performance budget violations detected", analysis)

      true ->
        Logger.info("Performance monitoring: All checks passed")
    end

    :ok
  end

  @doc """
  Load baseline from file.
  """
  @spec load_baseline(String.t()) :: {:ok, list(benchmark_result())} | {:error, term()}
  def load_baseline(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        baseline = Jason.decode!(content, keys: :atoms)
        {:ok, baseline.results}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Save baseline to file.
  """
  @spec save_baseline(list(benchmark_result()), String.t()) :: :ok | {:error, term()}
  def save_baseline(results, file_path) do
    baseline = %{
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second) |> DateTime.to_iso8601(),
      results: results,
      version: "1.0"
    }

    case File.write(file_path, Jason.encode!(baseline, pretty: true)) do
      :ok -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  # Private functions

  defp validate_budgets_internal(analysis, results) do
    violations =
      Enum.reduce(results, [], fn result, acc ->
        budget = Map.get(@performance_budgets, result.name)

        if budget && result.median_ms > budget do
          violation = %{
            name: result.name,
            actual_ms: result.median_ms,
            budget_ms: budget,
            excess_pct: Float.round(((result.median_ms - budget) / budget) * 100, 2)
          }

          [violation | acc]
        else
          acc
        end
      end)

    Map.put(analysis, :budget_violations, violations)
  end

  defp detect_regressions(analysis, current_results, baseline_results) do
    baseline_map = Map.new(baseline_results, &{&1.name, &1})

    {regressions, critical_regressions, improvements, stable} =
      Enum.reduce(current_results, {[], [], [], []}, fn result, {reg, crit, imp, stab} ->
        baseline = Map.get(baseline_map, result.name)

        if baseline do
          regression_pct = ((result.median_ms - baseline.median_ms) / baseline.median_ms) * 100

          regression_data = %{
            name: result.name,
            baseline_ms: baseline.median_ms,
            current_ms: result.median_ms,
            regression_pct: Float.round(regression_pct, 2)
          }

          cond do
            regression_pct > (@critical_regression * 100) ->
              {reg, [regression_data | crit], imp, stab}

            regression_pct > (@regression_tolerance * 100) ->
              {[regression_data | reg], crit, imp, stab}

            regression_pct < -10 ->
              {reg, crit, [regression_data | imp], stab}

            true ->
              {reg, crit, imp, [regression_data | stab]}
          end
        else
          {reg, crit, imp, stab}
        end
      end)

    analysis
    |> Map.put(:regressions, regressions)
    |> Map.put(:critical_regressions, critical_regressions)
    |> Map.put(:improvements, improvements)
    |> Map.put(:stable, stable)
  end

  defp determine_status(analysis) do
    status =
      cond do
        !Enum.empty?(analysis.critical_regressions) -> :critical
        !Enum.empty?(analysis.regressions) -> :warning
        !Enum.empty?(analysis.budget_violations) -> :warning
        true -> :ok
      end

    Map.put(analysis, :status, status)
  end

  defp format_status(:ok), do: "✅ PASSED"
  defp format_status(:warning), do: "⚠️  WARNING"
  defp format_status(:critical), do: "🔥 CRITICAL"

  defp format_regressions(regressions) do
    Enum.map_join(regressions, "\n", fn reg ->
      "- **#{reg.name}**: #{reg.baseline_ms}ms → #{reg.current_ms}ms (+#{reg.regression_pct}%)"
    end)
  end

  defp format_improvements(improvements) do
    Enum.map_join(improvements, "\n", fn imp ->
      "- **#{imp.name}**: #{imp.baseline_ms}ms → #{imp.current_ms}ms (#{imp.regression_pct}%)"
    end)
  end

  defp format_budget_violations(violations) do
    Enum.map_join(violations, "\n", fn vio ->
      "- **#{vio.name}**: #{vio.actual_ms}ms / #{vio.budget_ms}ms (#{vio.excess_pct}% over budget)"
    end)
  end

  defp emit_alert(severity, message, analysis) do
    :telemetry.execute(
      [:prismatic, :benchmark, :alert],
      %{severity: severity, timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)},
      %{message: message, analysis: analysis}
    )

    case severity do
      :critical ->
        Logger.error("[PERFORMANCE ALERT] #{message}")
        Logger.error("Critical regressions: #{length(analysis.critical_regressions)}")

      :warning ->
        Logger.warning("[PERFORMANCE ALERT] #{message}")
        Logger.warning("Regressions: #{length(analysis.regressions)}")

      _ ->
        Logger.info("[PERFORMANCE ALERT] #{message}")
    end
  end
end
