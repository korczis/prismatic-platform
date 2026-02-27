defmodule PrismaticWeb.GraphQL.Intelligence.Resolvers do
  @moduledoc """
  GraphQL resolver implementations for the Intelligence systems API.

  Each resolver function follows the standard GraphQL signature:

      resolve(parent, args, resolution) :: {:ok, result} | {:error, reason}

  Resolvers delegate all data fetching to `DataSource` and all data
  transformation to `Serializer`. This module is purely orchestration --
  no direct GenServer calls, no data transformation logic.

  ## Query Organization

  | Query | Resolver | Source System |
  |-------|----------|--------------|
  | `intelligenceOverview` | `resolve_overview/3` | All 4 systems |
  | `qualityPredictions` | `resolve_predictions/3` | PredictionEngine |
  | `qualityPrediction` | `resolve_prediction/3` | PredictionEngine |
  | `predictionDashboard` | `resolve_prediction_dashboard/3` | PredictionEngine |
  | `alertStatus` | `resolve_alert_status/3` | PredictionEngine |
  | `currentFeatures` | `resolve_features/3` | PredictionEngine |
  | `modelStatus` | `resolve_model_status/3` | PredictionEngine |
  | `predictionHistory` | `resolve_prediction_history/3` | PredictionEngine |
  | `qualityGuardianStatus` | `resolve_guardian_status/3` | Guardian |
  | `qualityDashboard` | `resolve_quality_dashboard/3` | Guardian |
  | `trendAnalysis` | `resolve_trend_analysis/3` | Guardian |
  | `domainHealth` | `resolve_domain_health/3` | Guardian |
  | `healingStatus` | `resolve_healing_status/3` | Coordinator |
  | `healthStatus` | `resolve_health_status/3` | Coordinator |
  | `healingHistory` | `resolve_healing_history/3` | Coordinator |
  | `pendingIssues` | `resolve_pending_issues/3` | Coordinator |
  | `failureEngineStatus` | `resolve_failure_engine_status/3` | FailureEngine |
  | `failurePatterns` | `resolve_failure_patterns/3` | FailureEngine |
  | `failurePredictions` | `resolve_failure_predictions/3` | FailureEngine |
  | `anomalies` | `resolve_anomalies/3` | FailureEngine |
  | `failureHistory` | `resolve_failure_history/3` | FailureEngine |

  ## Error Handling

  All errors from DataSource are transformed into GraphQL-compatible
  error tuples with human-readable messages. System unavailability
  returns structured error objects rather than null data.
  """

  alias PrismaticWeb.GraphQL.Intelligence.DataSource
  alias PrismaticWeb.GraphQL.Intelligence.Serializer

  require Logger

  # ==========================================================================
  # Unified Overview
  # ==========================================================================

  @doc """
  Resolves the unified intelligence overview.

  Fetches data from all four intelligence systems in parallel and returns
  a composite view. Individual system failures result in null fields
  rather than query failure.
  """
  @spec resolve_overview(map(), map(), map()) :: {:ok, map()}
  def resolve_overview(_parent, _args, _resolution) do
    {:ok, overview} = DataSource.fetch_intelligence_overview()
    {:ok, Serializer.serialize_overview(overview)}
  end

  # ==========================================================================
  # Quality Prediction Resolvers
  # ==========================================================================

  @doc """
  Resolves all quality predictions across all time horizons.
  """
  @spec resolve_predictions(map(), map(), map()) :: {:ok, [map()]} | {:error, String.t()}
  def resolve_predictions(_parent, _args, _resolution) do
    case DataSource.fetch_predictions() do
      {:ok, predictions} ->
        {:ok, Enum.map(predictions, &Serializer.serialize_prediction/1)}

      {:error, reason} ->
        {:error, format_error("quality predictions", reason)}
    end
  end

  @doc """
  Resolves a single quality prediction for a specific horizon.

  ## Args
    - `horizon` - One of: "HOUR_1", "HOUR_4", "HOUR_24", "DAY_7"
  """
  @spec resolve_prediction(map(), map(), map()) :: {:ok, map()} | {:error, String.t()}
  def resolve_prediction(_parent, %{horizon: horizon_str}, _resolution) do
    with {:ok, horizon} <- parse_horizon(horizon_str),
         {:ok, prediction} <- DataSource.fetch_prediction(horizon) do
      {:ok, Serializer.serialize_prediction(prediction)}
    else
      {:error, reason} ->
        {:error, format_error("quality prediction", reason)}
    end
  end

  @doc """
  Resolves the complete prediction dashboard data.
  """
  @spec resolve_prediction_dashboard(map(), map(), map()) :: {:ok, map()} | {:error, String.t()}
  def resolve_prediction_dashboard(_parent, _args, _resolution) do
    case DataSource.fetch_prediction_dashboard() do
      {:ok, dashboard} ->
        {:ok, Serializer.serialize_prediction_dashboard(dashboard)}

      {:error, reason} ->
        {:error, format_error("prediction dashboard", reason)}
    end
  end

  @doc """
  Resolves the current alert status from predictions.
  """
  @spec resolve_alert_status(map(), map(), map()) :: {:ok, map()} | {:error, String.t()}
  def resolve_alert_status(_parent, _args, _resolution) do
    case DataSource.fetch_alert_status() do
      {:ok, status} ->
        {:ok, Serializer.serialize_alert_status(status)}

      {:error, reason} ->
        {:error, format_error("alert status", reason)}
    end
  end

  @doc """
  Resolves the current feature values used for ML predictions.
  """
  @spec resolve_features(map(), map(), map()) :: {:ok, map()} | {:error, String.t()}
  def resolve_features(_parent, _args, _resolution) do
    case DataSource.fetch_current_features() do
      {:ok, features} ->
        {:ok, Serializer.serialize_feature_set(features)}

      {:error, reason} ->
        {:error, format_error("current features", reason)}
    end
  end

  @doc """
  Resolves ML model status and accuracy metrics.
  """
  @spec resolve_model_status(map(), map(), map()) :: {:ok, map()} | {:error, String.t()}
  def resolve_model_status(_parent, _args, _resolution) do
    case DataSource.fetch_model_status() do
      {:ok, status} ->
        {:ok, Serializer.serialize_model_status(status)}

      {:error, reason} ->
        {:error, format_error("model status", reason)}
    end
  end

  @doc """
  Resolves prediction history with optional filters.

  ## Args
    - `limit` - Maximum entries (default: 100)
    - `horizon` - Filter by horizon (optional)
  """
  @spec resolve_prediction_history(map(), map(), map()) :: {:ok, [map()]} | {:error, String.t()}
  def resolve_prediction_history(_parent, args, _resolution) do
    opts = build_history_opts(args)

    case DataSource.fetch_prediction_history(opts) do
      {:ok, history} ->
        {:ok, Enum.map(history, &Serializer.serialize_prediction/1)}

      {:error, reason} ->
        {:error, format_error("prediction history", reason)}
    end
  end

  # ==========================================================================
  # Quality Guardian Resolvers
  # ==========================================================================

  @doc """
  Resolves the Quality Floor Guardian status.
  """
  @spec resolve_guardian_status(map(), map(), map()) :: {:ok, map()} | {:error, String.t()}
  def resolve_guardian_status(_parent, _args, _resolution) do
    case DataSource.fetch_guardian_status() do
      {:ok, status} ->
        {:ok, Serializer.serialize_guardian_status(status)}

      {:error, reason} ->
        {:error, format_error("quality guardian status", reason)}
    end
  end

  @doc """
  Resolves comprehensive quality dashboard metrics.
  """
  @spec resolve_quality_dashboard(map(), map(), map()) :: {:ok, map()} | {:error, String.t()}
  def resolve_quality_dashboard(_parent, _args, _resolution) do
    case DataSource.fetch_guardian_dashboard() do
      {:ok, metrics} ->
        {:ok, Serializer.serialize_quality_dashboard(metrics)}

      {:error, reason} ->
        {:error, format_error("quality dashboard", reason)}
    end
  end

  @doc """
  Resolves quality trend analysis with regression risk assessment.
  """
  @spec resolve_trend_analysis(map(), map(), map()) :: {:ok, map()} | {:error, String.t()}
  def resolve_trend_analysis(_parent, _args, _resolution) do
    case DataSource.fetch_trend_analysis() do
      {:ok, analysis} ->
        {:ok, Serializer.serialize_trend_analysis(analysis)}

      {:error, reason} ->
        {:error, format_error("trend analysis", reason)}
    end
  end

  @doc """
  Resolves per-domain quality health status.
  """
  @spec resolve_domain_health(map(), map(), map()) :: {:ok, map()} | {:error, String.t()}
  def resolve_domain_health(_parent, _args, _resolution) do
    case DataSource.fetch_domain_health() do
      {:ok, health} ->
        {:ok, Serializer.serialize_domain_health(health)}

      {:error, reason} ->
        {:error, format_error("domain health", reason)}
    end
  end

  # ==========================================================================
  # Self-Healing Resolvers
  # ==========================================================================

  @doc """
  Resolves self-healing coordinator comprehensive status.
  """
  @spec resolve_healing_status(map(), map(), map()) :: {:ok, map()} | {:error, String.t()}
  def resolve_healing_status(_parent, _args, _resolution) do
    case DataSource.fetch_healing_status() do
      {:ok, status} ->
        {:ok, Serializer.serialize_healing_status(status)}

      {:error, reason} ->
        {:error, format_error("healing status", reason)}
    end
  end

  @doc """
  Resolves current platform health status.
  """
  @spec resolve_health_status(map(), map(), map()) :: {:ok, map()} | {:error, String.t()}
  def resolve_health_status(_parent, _args, _resolution) do
    case DataSource.fetch_health_status() do
      {:ok, status} ->
        {:ok, Serializer.serialize_health_check(status)}

      {:error, reason} ->
        {:error, format_error("health status", reason)}
    end
  end

  @doc """
  Resolves healing history with optional filters.

  ## Args
    - `limit` - Maximum entries (default: 50)
  """
  @spec resolve_healing_history(map(), map(), map()) :: {:ok, [map()]} | {:error, String.t()}
  def resolve_healing_history(_parent, args, _resolution) do
    opts = [limit: Map.get(args, :limit, 50)]

    case DataSource.fetch_healing_history(opts) do
      {:ok, events} ->
        {:ok, Enum.map(events, &Serializer.serialize_healing_event/1)}

      {:error, reason} ->
        {:error, format_error("healing history", reason)}
    end
  end

  @doc """
  Resolves pending issues awaiting resolution.
  """
  @spec resolve_pending_issues(map(), map(), map()) :: {:ok, [map()]} | {:error, String.t()}
  def resolve_pending_issues(_parent, _args, _resolution) do
    case DataSource.fetch_pending_issues() do
      {:ok, issues} ->
        {:ok, Enum.map(issues, &Serializer.serialize_pending_issue/1)}

      {:error, reason} ->
        {:error, format_error("pending issues", reason)}
    end
  end

  # ==========================================================================
  # Failure Pattern Resolvers
  # ==========================================================================

  @doc """
  Resolves Failure Pattern Engine operational status.
  """
  @spec resolve_failure_engine_status(map(), map(), map()) ::
          {:ok, map()} | {:error, String.t()}
  def resolve_failure_engine_status(_parent, _args, _resolution) do
    case DataSource.fetch_failure_engine_status() do
      {:ok, status} ->
        {:ok, Serializer.serialize_failure_engine_status(status)}

      {:error, reason} ->
        {:error, format_error("failure engine status", reason)}
    end
  end

  @doc """
  Resolves known failure patterns from the pattern library.
  """
  @spec resolve_failure_patterns(map(), map(), map()) :: {:ok, [map()]} | {:error, String.t()}
  def resolve_failure_patterns(_parent, _args, _resolution) do
    case DataSource.fetch_pattern_library() do
      {:ok, patterns} ->
        {:ok, Enum.map(patterns, &Serializer.serialize_failure_pattern/1)}

      {:error, reason} ->
        {:error, format_error("failure patterns", reason)}
    end
  end

  @doc """
  Resolves failure predictions for a component or all components.

  ## Args
    - `component` - Optional component name to filter predictions
  """
  @spec resolve_failure_predictions(map(), map(), map()) ::
          {:ok, [map()]} | {:error, String.t()}
  def resolve_failure_predictions(_parent, args, _resolution) do
    component =
      case Map.get(args, :component) do
        nil -> nil
        str when is_binary(str) -> String.to_existing_atom(str)
      end

    case DataSource.fetch_failure_predictions(component) do
      {:ok, predictions} ->
        {:ok, Enum.map(predictions, &Serializer.serialize_failure_prediction/1)}

      {:error, reason} ->
        {:error, format_error("failure predictions", reason)}
    end
  rescue
    ArgumentError ->
      {:error, "Unknown component: #{Map.get(args, :component)}"}
  end

  @doc """
  Resolves detected anomalies in system behavior.
  """
  @spec resolve_anomalies(map(), map(), map()) :: {:ok, [map()]} | {:error, String.t()}
  def resolve_anomalies(_parent, _args, _resolution) do
    case DataSource.fetch_anomalies() do
      {:ok, anomalies} ->
        {:ok, Enum.map(anomalies, &Serializer.serialize_anomaly/1)}

      {:error, reason} ->
        {:error, format_error("anomalies", reason)}
    end
  end

  @doc """
  Resolves recent failure event history.

  ## Args
    - `limit` - Maximum entries (default: 100)
  """
  @spec resolve_failure_history(map(), map(), map()) :: {:ok, [map()]} | {:error, String.t()}
  def resolve_failure_history(_parent, args, _resolution) do
    limit = Map.get(args, :limit, 100)

    case DataSource.fetch_failure_history(limit) do
      {:ok, events} ->
        {:ok, Enum.map(events, &Serializer.serialize_failure_event/1)}

      {:error, reason} ->
        {:error, format_error("failure history", reason)}
    end
  end

  # ==========================================================================
  # Private Helpers
  # ==========================================================================

  @spec parse_horizon(String.t()) :: {:ok, atom()} | {:error, String.t()}
  defp parse_horizon("HOUR_1"), do: {:ok, :hour_1}
  defp parse_horizon("HOUR_4"), do: {:ok, :hour_4}
  defp parse_horizon("HOUR_24"), do: {:ok, :hour_24}
  defp parse_horizon("DAY_7"), do: {:ok, :day_7}
  defp parse_horizon(invalid), do: {:error, "Invalid horizon: #{invalid}"}

  @spec build_history_opts(map()) :: keyword()
  defp build_history_opts(args) do
    opts = []
    opts = if Map.has_key?(args, :limit), do: [{:limit, args.limit} | opts], else: opts

    opts =
      if Map.has_key?(args, :horizon) do
        case parse_horizon(args.horizon) do
          {:ok, horizon} -> [{:horizon, horizon} | opts]
          {:error, _} -> opts
        end
      else
        opts
      end

    opts
  end

  @spec format_error(String.t(), term()) :: String.t()
  defp format_error(context, {:not_running, module}) do
    "#{context}: #{inspect(module)} is not running"
  end

  defp format_error(context, :timeout) do
    "#{context}: request timed out"
  end

  defp format_error(context, {:exception, message}) do
    "#{context}: #{message}"
  end

  defp format_error(context, {:exit, reason}) do
    "#{context}: process exited (#{inspect(reason)})"
  end

  defp format_error(context, reason) when is_binary(reason) do
    "#{context}: #{reason}"
  end

  defp format_error(context, reason) do
    "#{context}: #{inspect(reason)}"
  end
end
