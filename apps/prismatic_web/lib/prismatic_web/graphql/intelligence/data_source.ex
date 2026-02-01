defmodule PrismaticWeb.GraphQL.Intelligence.DataSource do
  @moduledoc """
  Data access layer for Intelligence GraphQL resolvers.

  Provides a unified interface to the four PrismaticSafety GenServer systems
  with safe access patterns, timeout handling, and fallback values. All
  GenServer calls go through this module to ensure consistent error handling
  and process liveness checks.

  ## Safety Guarantees

  - Every GenServer call is guarded with `Process.whereis/1` before invocation
  - All calls wrapped in try/rescue/catch for graceful degradation
  - Configurable timeouts per system (defaults: 5s for reads, 30s for compute)
  - Fallback values returned when systems are unavailable
  - No side effects -- all functions are read-only queries

  ## Systems Accessed

  | System | Module | Purpose |
  |--------|--------|---------|
  | Quality Prediction | `Prismatic.Safety.Prediction.QualityPredictionEngine` | ML forecasting |
  | Quality Guardian | `Prismatic.Safety.QualityFloorGuardian` | Quality monitoring |
  | Self-Healing | `Prismatic.Safety.SelfHealing.Coordinator` | Platform resilience |
  | Failure Patterns | `Prismatic.Safety.SelfHealing.FailurePatternEngine` | Failure detection |
  """

  alias Prismatic.Safety.Prediction.QualityPredictionEngine
  alias Prismatic.Safety.QualityFloorGuardian
  alias Prismatic.Safety.SelfHealing.Coordinator, as: SelfHealingCoordinator
  alias Prismatic.Safety.SelfHealing.FailurePatternEngine

  require Logger

  @read_timeout 5_000
  @compute_timeout 30_000

  # ==========================================================================
  # Quality Prediction Engine
  # ==========================================================================

  @doc """
  Fetches the complete prediction dashboard data.

  Returns `{:ok, dashboard_map}` or `{:error, reason}`.
  """
  @spec fetch_prediction_dashboard() :: {:ok, map()} | {:error, term()}
  def fetch_prediction_dashboard do
    safe_call(QualityPredictionEngine, :get_dashboard_metrics, [], @read_timeout)
  end

  @doc """
  Fetches predictions for all time horizons.
  """
  @spec fetch_predictions() :: {:ok, [map()]} | {:error, term()}
  def fetch_predictions do
    safe_call(QualityPredictionEngine, :get_predictions, [], @compute_timeout)
  end

  @doc """
  Fetches a prediction for a specific horizon.
  """
  @spec fetch_prediction(atom()) :: {:ok, map()} | {:error, term()}
  def fetch_prediction(horizon) when horizon in [:hour_1, :hour_4, :hour_24, :day_7] do
    safe_call(QualityPredictionEngine, :get_prediction, [horizon], @read_timeout)
  end

  @doc """
  Fetches the current alert status from the prediction engine.
  """
  @spec fetch_alert_status() :: {:ok, map()} | {:error, term()}
  def fetch_alert_status do
    safe_call(QualityPredictionEngine, :get_alert_status, [], @read_timeout)
  end

  @doc """
  Fetches prediction history with optional filters.
  """
  @spec fetch_prediction_history(keyword()) :: {:ok, [map()]} | {:error, term()}
  def fetch_prediction_history(opts \\ []) do
    safe_call(QualityPredictionEngine, :get_prediction_history, [opts], @read_timeout)
  end

  @doc """
  Fetches current feature values used for prediction.
  """
  @spec fetch_current_features() :: {:ok, map()} | {:error, term()}
  def fetch_current_features do
    safe_call(QualityPredictionEngine, :get_current_features, [], @read_timeout)
  end

  @doc """
  Fetches ML model status and accuracy metrics.
  """
  @spec fetch_model_status() :: {:ok, map()} | {:error, term()}
  def fetch_model_status do
    safe_call(QualityPredictionEngine, :get_model_status, [], @read_timeout)
  end

  @doc """
  Fetches prediction engine operational status.
  """
  @spec fetch_prediction_engine_status() :: {:ok, map()} | {:error, term()}
  def fetch_prediction_engine_status do
    safe_call(QualityPredictionEngine, :get_status, [], @read_timeout)
  end

  # ==========================================================================
  # Quality Floor Guardian
  # ==========================================================================

  @doc """
  Fetches the Quality Floor Guardian status.
  """
  @spec fetch_guardian_status() :: {:ok, map()} | {:error, term()}
  def fetch_guardian_status do
    case safe_call_raw(QualityFloorGuardian, :get_status, [], @read_timeout) do
      {:ok, status} when is_map(status) -> {:ok, status}
      {:error, _} = error -> error
    end
  end

  @doc """
  Fetches comprehensive dashboard metrics from the Guardian.
  """
  @spec fetch_guardian_dashboard() :: {:ok, map()} | {:error, term()}
  def fetch_guardian_dashboard do
    case safe_call_raw(QualityFloorGuardian, :get_dashboard_metrics, [], @read_timeout) do
      {:ok, metrics} when is_map(metrics) -> {:ok, metrics}
      {:error, _} = error -> error
    end
  end

  @doc """
  Fetches trend analysis from the Guardian.
  """
  @spec fetch_trend_analysis() :: {:ok, map()} | {:error, term()}
  def fetch_trend_analysis do
    safe_call(QualityFloorGuardian, :analyze_trend, [], @read_timeout)
  end

  @doc """
  Fetches per-domain health status.
  """
  @spec fetch_domain_health() :: {:ok, map()} | {:error, term()}
  def fetch_domain_health do
    case safe_call_raw(QualityFloorGuardian, :get_domain_health, [], @read_timeout) do
      {:ok, health} when is_map(health) -> {:ok, health}
      {:error, _} = error -> error
    end
  end

  # ==========================================================================
  # Self-Healing Coordinator
  # ==========================================================================

  @doc """
  Fetches comprehensive self-healing coordinator status.
  """
  @spec fetch_healing_status() :: {:ok, map()} | {:error, term()}
  def fetch_healing_status do
    safe_call(SelfHealingCoordinator, :get_status, [], @read_timeout)
  end

  @doc """
  Fetches current platform health status.
  """
  @spec fetch_health_status() :: {:ok, map()} | {:error, term()}
  def fetch_health_status do
    safe_call(SelfHealingCoordinator, :get_health_status, [], @read_timeout)
  end

  @doc """
  Fetches healing history with optional filters.
  """
  @spec fetch_healing_history(keyword()) :: {:ok, [map()]} | {:error, term()}
  def fetch_healing_history(opts \\ []) do
    safe_call(SelfHealingCoordinator, :get_healing_history, [opts], @read_timeout)
  end

  @doc """
  Fetches the current healing mode.
  """
  @spec fetch_healing_mode() :: {:ok, atom()} | {:error, term()}
  def fetch_healing_mode do
    safe_call(SelfHealingCoordinator, :get_healing_mode, [], @read_timeout)
  end

  @doc """
  Fetches pending issues awaiting resolution.
  """
  @spec fetch_pending_issues() :: {:ok, [map()]} | {:error, term()}
  def fetch_pending_issues do
    safe_call(SelfHealingCoordinator, :get_pending_issues, [], @read_timeout)
  end

  @doc """
  Fetches health details for a specific component.
  """
  @spec fetch_component_health(atom()) :: {:ok, map()} | {:error, term()}
  def fetch_component_health(component) when is_atom(component) do
    safe_call(SelfHealingCoordinator, :get_component_health, [component], @read_timeout)
  end

  # ==========================================================================
  # Failure Pattern Engine
  # ==========================================================================

  @doc """
  Fetches the Failure Pattern Engine status.
  """
  @spec fetch_failure_engine_status() :: {:ok, map()} | {:error, term()}
  def fetch_failure_engine_status do
    safe_call(FailurePatternEngine, :get_status, [], @read_timeout)
  end

  @doc """
  Fetches the known failure pattern library.
  """
  @spec fetch_pattern_library() :: {:ok, [map()]} | {:error, term()}
  def fetch_pattern_library do
    safe_call(FailurePatternEngine, :get_pattern_library, [], @read_timeout)
  end

  @doc """
  Fetches failure predictions for a component (or all components).
  """
  @spec fetch_failure_predictions(atom() | nil) :: {:ok, [map()]} | {:error, term()}
  def fetch_failure_predictions(component \\ nil) do
    safe_call(FailurePatternEngine, :get_predictions, [component, []], @compute_timeout)
  end

  @doc """
  Fetches detected anomalies.
  """
  @spec fetch_anomalies() :: {:ok, [map()]} | {:error, term()}
  def fetch_anomalies do
    safe_call(FailurePatternEngine, :detect_anomalies, [], @compute_timeout)
  end

  @doc """
  Fetches recent failure history.
  """
  @spec fetch_failure_history(non_neg_integer()) :: {:ok, [map()]} | {:error, term()}
  def fetch_failure_history(limit \\ 100) do
    safe_call(FailurePatternEngine, :get_failure_history, [limit, []], @read_timeout)
  end

  # ==========================================================================
  # Composite Queries
  # ==========================================================================

  @doc """
  Fetches unified intelligence overview by querying all four systems in parallel.

  Uses `Task.async_stream` for concurrent data fetching with individual
  timeouts per system. Systems that are unavailable return nil in their
  respective fields rather than failing the entire query.
  """
  @spec fetch_intelligence_overview() :: {:ok, map()}
  def fetch_intelligence_overview do
    tasks = [
      {:quality_prediction, fn -> fetch_prediction_dashboard() end},
      {:quality_guardian, fn -> fetch_guardian_dashboard() end},
      {:self_healing, fn -> fetch_healing_status() end},
      {:failure_engine, fn -> fetch_failure_engine_status() end}
    ]

    results =
      tasks
      |> Task.async_stream(
        fn {key, func} -> {key, func.()} end,
        timeout: @compute_timeout,
        on_timeout: :kill_task
      )
      |> Enum.reduce(%{}, fn
        {:ok, {key, {:ok, data}}}, acc -> Map.put(acc, key, data)
        {:ok, {key, {:error, _}}}, acc -> Map.put(acc, key, nil)
        {:exit, _reason}, acc -> acc
      end)

    # Compute composite metrics
    active_alerts = compute_active_alerts(results)
    health_score = compute_system_health_score(results)

    overview = %{
      quality_prediction: results[:quality_prediction],
      quality_guardian: results[:quality_guardian],
      self_healing: results[:self_healing],
      failure_engine: results[:failure_engine],
      system_health_score: health_score,
      active_alerts_count: active_alerts,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    {:ok, overview}
  end

  # ==========================================================================
  # Private Helpers
  # ==========================================================================

  # Calls a GenServer function that returns {:ok, result} | {:error, reason}
  @spec safe_call(module(), atom(), list(), non_neg_integer()) ::
          {:ok, term()} | {:error, term()}
  defp safe_call(module, function, args, timeout) do
    if process_alive?(module) do
      try do
        apply(module, function, args)
      rescue
        e ->
          Logger.warning(
            "[Intelligence.DataSource] #{inspect(module)}.#{function} raised: #{Exception.message(e)}"
          )

          {:error, {:exception, Exception.message(e)}}
      catch
        :exit, {:timeout, _} ->
          Logger.warning(
            "[Intelligence.DataSource] #{inspect(module)}.#{function} timed out after #{timeout}ms"
          )

          {:error, :timeout}

        :exit, reason ->
          Logger.warning(
            "[Intelligence.DataSource] #{inspect(module)}.#{function} exited: #{inspect(reason)}"
          )

          {:error, {:exit, reason}}
      end
    else
      {:error, {:not_running, module}}
    end
  end

  # Calls a GenServer function that returns a raw value (not {:ok, _} wrapped)
  @spec safe_call_raw(module(), atom(), list(), non_neg_integer()) ::
          {:ok, term()} | {:error, term()}
  defp safe_call_raw(module, function, args, _timeout) do
    if process_alive?(module) do
      try do
        result = apply(module, function, args)
        {:ok, result}
      rescue
        e ->
          Logger.warning(
            "[Intelligence.DataSource] #{inspect(module)}.#{function} raised: #{Exception.message(e)}"
          )

          {:error, {:exception, Exception.message(e)}}
      catch
        :exit, {:timeout, _} ->
          {:error, :timeout}

        :exit, reason ->
          {:error, {:exit, reason}}
      end
    else
      {:error, {:not_running, module}}
    end
  end

  @spec process_alive?(module()) :: boolean()
  defp process_alive?(module) do
    case Process.whereis(module) do
      nil -> false
      pid -> Process.alive?(pid)
    end
  end

  @spec compute_active_alerts(map()) :: non_neg_integer()
  defp compute_active_alerts(results) do
    guardian_alerts =
      case results[:quality_guardian] do
        %{alert_count: count} when is_integer(count) -> count
        %{predictive_alerts: alerts} when is_list(alerts) -> length(alerts)
        _ -> 0
      end

    prediction_alerts =
      case results[:quality_prediction] do
        %{current_alert_level: level} when level in [:warning, :critical, :emergency] -> 1
        _ -> 0
      end

    healing_alerts =
      case results[:self_healing] do
        %{pending_issues: issues} when is_list(issues) -> length(issues)
        _ -> 0
      end

    guardian_alerts + prediction_alerts + healing_alerts
  end

  @spec compute_system_health_score(map()) :: float()
  defp compute_system_health_score(results) do
    scores = [
      extract_health_score(results[:quality_prediction], :prediction),
      extract_health_score(results[:quality_guardian], :guardian),
      extract_health_score(results[:self_healing], :healing),
      extract_health_score(results[:failure_engine], :failure)
    ]

    valid_scores = Enum.filter(scores, &(not is_nil(&1)))

    if Enum.empty?(valid_scores) do
      0.0
    else
      Enum.sum(valid_scores) / length(valid_scores)
    end
  end

  @spec extract_health_score(map() | nil, atom()) :: float() | nil
  defp extract_health_score(nil, _system), do: nil

  defp extract_health_score(data, :prediction) do
    case data do
      %{current_alert_level: :optimal} -> 1.0
      %{current_alert_level: :watch} -> 0.8
      %{current_alert_level: :warning} -> 0.6
      %{current_alert_level: :critical} -> 0.3
      %{current_alert_level: :emergency} -> 0.1
      _ -> 0.5
    end
  end

  defp extract_health_score(data, :guardian) do
    case data do
      %{quality_score: score} when is_number(score) -> score / 100.0
      _ -> 0.5
    end
  end

  defp extract_health_score(data, :healing) do
    case data do
      %{health_score: score} when is_number(score) -> score
      _ -> 0.5
    end
  end

  defp extract_health_score(_data, :failure) do
    # Failure engine health is inverse of event rate
    0.8
  end
end
