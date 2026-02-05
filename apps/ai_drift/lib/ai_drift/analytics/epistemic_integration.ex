defmodule AiDrift.Analytics.EpistemicIntegration do
  @moduledoc """
  Integration module for connecting the Epistemic Engine with the Analytics pipeline.

  Provides high-level functions for coordinating between:
  - Analytics Engine (trends and distributions)
  - Risk Accumulation (cumulative risk scores)
  - Drift Detector (drift detection events)
  - Epistemic Engine (state machine)

  This module acts as the orchestration layer, collecting metrics from various
  sources and feeding them into the Epistemic Engine for state determination.
  """

  alias AiDrift.Analytics.{Engine, EpistemicEngine}
  alias AiDrift.Governance.RiskAccumulation
  alias AiDrift.Detection.DriftDetector

  require Logger

  @doc """
  Performs a complete epistemic evaluation for a system.

  Collects metrics from all relevant sources and updates the Epistemic Engine.

  ## Examples

      iex> evaluate_system("system_001", "tenant_123")
      {:ok, %{
        state: :watch,
        confidence: 0.78,
        evidence: ["Drift magnitude above threshold...", ...],
        metrics: %{
          drift_magnitude: 0.42,
          cumulative_risk: 0.55,
          baseline_stability: 0.73,
          confidence_trend: -0.05
        }
      }}
  """
  @spec evaluate_system(String.t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def evaluate_system(system_id, tenant_id, opts \\ []) do
    with {:ok, metrics} <- collect_metrics(system_id, tenant_id, opts),
         {:ok, epistemic_result} <- EpistemicEngine.update_metrics(system_id, metrics) do
      {:ok, Map.put(epistemic_result, :metrics, metrics)}
    end
  end

  @doc """
  Collects all relevant metrics for epistemic evaluation.

  Sources:
  - Drift magnitude from recent detections
  - Cumulative risk from RiskAccumulation
  - Baseline stability from drift detector
  - Confidence trends from analytics
  """
  @spec collect_metrics(String.t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def collect_metrics(system_id, tenant_id, opts \\ []) do
    # Start collecting metrics in parallel
    tasks = [
      Task.async(fn -> get_drift_magnitude(system_id, tenant_id, opts) end),
      Task.async(fn -> get_cumulative_risk(system_id) end),
      Task.async(fn -> get_baseline_stability(system_id, tenant_id) end),
      Task.async(fn -> get_confidence_trend(system_id, tenant_id, opts) end),
      Task.async(fn -> get_human_timing_context(system_id) end)
    ]

    # Wait for all tasks with timeout
    timeout = Keyword.get(opts, :timeout, 5000)

    results = Task.yield_many(tasks, timeout)
    |> Enum.map(fn {task, res} ->
      case res do
        {:ok, result} -> result
        {:exit, reason} ->
          Task.shutdown(task, :brutal_kill)
          {:error, reason}
        nil ->
          Task.shutdown(task, :brutal_kill)
          {:error, :timeout}
      end
    end)

    # Process results
    case process_metric_results(results) do
      {:ok, metrics} ->
        Logger.debug(
          "[EpistemicIntegration] Collected metrics for #{system_id}: #{inspect(metrics)}"
        )
        {:ok, metrics}

      error ->
        Logger.error("[EpistemicIntegration] Failed to collect metrics for #{system_id}: #{inspect(error)}")
        error
    end
  end

  @doc """
  Generates a comprehensive epistemic report for a system.

  Includes:
  - Current epistemic state
  - Historical transitions
  - Risk accumulation data
  - Trend analysis
  - Evidence chains
  """
  @spec generate_epistemic_report(String.t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def generate_epistemic_report(system_id, tenant_id, opts \\ []) do
    from_date = Keyword.get(opts, :from, DateTime.add(DateTime.utc_now(), -7, :day))
    to_date = Keyword.get(opts, :to, DateTime.utc_now())

    with {:ok, epistemic_state} <- EpistemicEngine.get_state(system_id),
         {:ok, epistemic_history} <- EpistemicEngine.get_history(system_id, limit: 100),
         {:ok, risk_report} <- RiskAccumulation.generate_risk_report(system_id, from_date, to_date),
         {:ok, trend_data} <- get_trend_analysis(system_id, tenant_id, from_date, to_date) do

      report = %{
        system_id: system_id,
        tenant_id: tenant_id,
        generated_at: DateTime.utc_now(),
        period: %{from: from_date, to: to_date},

        epistemic: %{
          current_state: epistemic_state.state,
          confidence: epistemic_state.confidence,
          persistence: epistemic_state.persistence,
          last_transition: epistemic_state.last_transition,
          evidence: epistemic_state.evidence
        },

        transitions: format_transitions(epistemic_history.transitions),

        risk: %{
          current: risk_report.current_risk,
          peak: risk_report.peak_risk,
          average: risk_report.average_risk,
          trend: risk_report.risk_trend
        },

        metrics_trend: trend_data,

        recommendations: generate_recommendations(epistemic_state, risk_report)
      }

      {:ok, report}
    end
  end

  @doc """
  Sets up monitoring for automatic epistemic evaluation.

  Periodically evaluates the system and triggers alerts based on state changes.
  """
  @spec monitor_system(String.t(), String.t(), keyword()) :: {:ok, pid()} | {:error, term()}
  def monitor_system(system_id, tenant_id, opts \\ []) do
    interval = Keyword.get(opts, :interval, 60_000)  # Default 1 minute
    callback = Keyword.get(opts, :callback, &default_monitor_callback/2)

    Task.start_link(fn ->
      monitor_loop(system_id, tenant_id, interval, callback)
    end)
  end

  # Private Functions

  defp get_drift_magnitude(system_id, tenant_id, _opts) do
    # Get recent drift detections
    case DriftDetector.get_recent_detections(system_id, tenant_id, limit: 5) do
      {:ok, detections} when is_list(detections) and length(detections) > 0 ->
        # Average magnitude of recent detections
        avg_magnitude = detections
        |> Enum.map(& &1.magnitude)
        |> Enum.sum()
        |> Kernel./(length(detections))

        {:ok, {:drift_magnitude, avg_magnitude}}

      _ ->
        {:ok, {:drift_magnitude, 0.0}}
    end
  rescue
    _ -> {:ok, {:drift_magnitude, 0.0}}
  end

  defp get_cumulative_risk(system_id) do
    case RiskAccumulation.get_accumulated_risk(system_id) do
      {:ok, accumulated} ->
        {:ok, {:cumulative_risk, accumulated.compound_score}}

      {:error, :not_found} ->
        {:ok, {:cumulative_risk, 0.0}}

      error ->
        error
    end
  end

  defp get_baseline_stability(system_id, _tenant_id) do
    # Check baseline manager for stability metrics
    # For now, using a simplified calculation
    case DriftDetector.get_baseline_info(system_id) do
      {:ok, baseline_info} ->
        stability = calculate_stability(baseline_info)
        {:ok, {:baseline_stability, stability}}

      _ ->
        {:ok, {:baseline_stability, 1.0}}  # Assume stable if no data
    end
  rescue
    _ -> {:ok, {:baseline_stability, 1.0}}
  end

  defp get_confidence_trend(system_id, tenant_id, opts) do
    # Calculate trend of model confidence over time
    lookback = Keyword.get(opts, :lookback_hours, 24)

    end_date = DateTime.utc_now()
    start_date = DateTime.add(end_date, -lookback, :hour)

    case Engine.calculate_trends(%{
      "system_id" => system_id,
      "tenant_id" => tenant_id,
      "metric" => "confidence",
      "start_date" => DateTime.to_iso8601(start_date),
      "end_date" => DateTime.to_iso8601(end_date)
    }) do
      {:ok, trend_data} ->
        # Slope indicates trend direction
        slope = get_in(trend_data, [:statistics, :slope]) || 0.0
        {:ok, {:confidence_trend, slope}}

      _ ->
        {:ok, {:confidence_trend, nil}}  # No trend data available
    end
  rescue
    _ -> {:ok, {:confidence_trend, nil}}
  end

  defp get_human_timing_context(_system_id) do
    # Get human interaction timing context if available
    # This would integrate with governance timing context
    {:ok, {:human_timing_context, nil}}
  end

  defp process_metric_results(results) do
    # Check for errors
    errors = Enum.filter(results, fn
      {:error, _} -> true
      _ -> false
    end)

    if length(errors) > 0 do
      {:error, {:partial_failure, errors}}
    else
      # Build metrics map
      metrics = results
      |> Enum.filter(fn {:ok, _} -> true; _ -> false end)
      |> Enum.map(fn {:ok, {key, value}} -> {key, value} end)
      |> Map.new()

      {:ok, metrics}
    end
  end

  defp calculate_stability(baseline_info) do
    # Simplified stability calculation
    # In production, this would analyze baseline variance, update frequency, etc.
    cond do
      Map.get(baseline_info, :age_days, 0) < 7 -> 0.5  # New baseline, less stable
      Map.get(baseline_info, :update_count, 0) > 10 -> 0.7  # Many updates, moderately stable
      true -> 0.9  # Mature, stable baseline
    end
  end

  defp get_trend_analysis(system_id, tenant_id, from_date, to_date) do
    # Get trends for key metrics
    metrics = ["drift_score", "confidence", "risk_score"]

    trends = Enum.map(metrics, fn metric ->
      case Engine.calculate_trends(%{
        "system_id" => system_id,
        "tenant_id" => tenant_id,
        "metric" => metric,
        "start_date" => DateTime.to_iso8601(from_date),
        "end_date" => DateTime.to_iso8601(to_date)
      }) do
        {:ok, trend} -> {String.to_atom(metric), trend.trend}
        _ -> {String.to_atom(metric), "unknown"}
      end
    end)

    {:ok, Map.new(trends)}
  rescue
    _ -> {:ok, %{}}
  end

  defp format_transitions(transitions) do
    Enum.map(transitions, fn t ->
      %{
        from: t.from,
        to: t.to,
        timestamp: t.timestamp,
        evidence: Enum.take(t.evidence, 2)  # Limit evidence for readability
      }
    end)
  end

  defp generate_recommendations(epistemic_state, risk_report) do
    recommendations = []

    recommendations = case epistemic_state.state do
      :unstable ->
        ["Immediate investigation required" | recommendations]

      :watch ->
        ["Monitor closely for next 24 hours" | recommendations]

      :unknown ->
        ["Gather more data for accurate assessment" | recommendations]

      _ ->
        recommendations
    end

    recommendations = if risk_report.risk_trend == :increasing do
      ["Review risk mitigation strategies" | recommendations]
    else
      recommendations
    end

    recommendations = if epistemic_state.confidence && epistemic_state.confidence < 0.5 do
      ["Low confidence - validate data sources" | recommendations]
    else
      recommendations
    end

    Enum.take(recommendations, 3)
  end

  defp monitor_loop(system_id, tenant_id, interval, callback) do
    case evaluate_system(system_id, tenant_id) do
      {:ok, result} ->
        callback.(system_id, result)

      {:error, reason} ->
        Logger.error("[EpistemicIntegration] Monitor failed for #{system_id}: #{inspect(reason)}")
    end

    Process.sleep(interval)
    monitor_loop(system_id, tenant_id, interval, callback)
  end

  defp default_monitor_callback(system_id, result) do
    Logger.info(
      "[EpistemicMonitor] #{system_id} - State: #{result.state}, Confidence: #{result.confidence}"
    )

    # Trigger alerts for state changes
    if result.state in [:unstable, :unknown] do
      Logger.warning(
        "[EpistemicMonitor] ALERT: #{system_id} entered #{result.state} state. Evidence: #{inspect(result.evidence)}"
      )
    end
  end
end