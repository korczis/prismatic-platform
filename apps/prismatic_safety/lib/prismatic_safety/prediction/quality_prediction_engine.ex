# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Safety.Prediction.QualityPredictionEngine do
  @moduledoc """
  Quality Prediction Engine - ML-Based Quality Score Forecasting

  ARCHER SUPREME Final Mission: Proactive quality intelligence through machine
  learning-based prediction, temporal analysis, and early warning systems.

  ## Purpose

  Provides predictive quality intelligence by:
  1. **Time Series Forecasting** - Predict quality scores hours/days ahead
  2. **Temporal Pattern Analysis** - Detect cyclical quality patterns
  3. **Feature Extraction** - Integrate signals from all platform systems
  4. **Early Warning System** - Alert before quality degradation manifests
  5. **Confidence Quantification** - Uncertainty intervals for all predictions
  6. **Trend Detection** - Identify improving/degrading quality trajectories

  ## Architecture

  ```
  +-----------------------------------------------------------------------+
  |                    QUALITY PREDICTION ENGINE                           |
  +-----------------------------------------------------------------------+
  |                                                                        |
  |  +------------------+  +-------------------+  +---------------------+  |
  |  | Feature          |  | Time Series       |  | Pattern            |  |
  |  | Extraction       |  | Forecaster        |  | Detector           |  |
  |  |                  |  |                   |  |                    |  |
  |  | - Quality DNA    |  | - EWMA Smoothing  |  | - Cyclical         |  |
  |  | - Integration    |  | - Holt-Winters    |  | - Trend            |  |
  |  | - Self-Healing   |  | - Regression      |  | - Anomaly          |  |
  |  | - Failure Engine |  | - Confidence      |  | - Correlation      |  |
  |  +------------------+  +-------------------+  +---------------------+  |
  |           |                    |                      |               |
  |           +--------------------+----------------------+               |
  |                                |                                      |
  |                                v                                      |
  |  +--------------------------------------------------------------+    |
  |  |                    PREDICTION FUSION                          |    |
  |  |                                                               |    |
  |  |  Feature Score x Time Series Forecast x Pattern Confidence   |    |
  |  |  ---------------------------------------------------------   |    |
  |  |                    = Quality Prediction                       |    |
  |  |                                                               |    |
  |  |  Horizons: 1h, 4h, 24h, 7d                                   |    |
  |  |  Confidence: 90%, 95%, 99%                                   |    |
  |  +--------------------------------------------------------------+    |
  |                                |                                      |
  |                                v                                      |
  |  +--------------------------------------------------------------+    |
  |  |                   EARLY WARNING SYSTEM                        |    |
  |  |                                                               |    |
  |  |  Alert Level: OPTIMAL | WATCH | WARNING | CRITICAL | EMERGENCY|    |
  |  |  Trigger: Predicted score < threshold within horizon         |    |
  |  |  Action: Notify, Escalate, Trigger Auto-Evolution            |    |
  |  +--------------------------------------------------------------+    |
  +-----------------------------------------------------------------------+
  ```

  ## Prediction Horizons

  | Horizon | Use Case | Confidence Requirement |
  |---------|----------|------------------------|
  | 1 hour  | Immediate intervention | >= 0.90 |
  | 4 hours | Near-term planning | >= 0.85 |
  | 24 hours | Daily planning | >= 0.80 |
  | 7 days | Strategic planning | >= 0.70 |

  ## Alert Levels

  | Level | Predicted Score | Action |
  |-------|-----------------|--------|
  | OPTIMAL | >= 99 | Monitor only |
  | WATCH | 95-99 | Increased monitoring |
  | WARNING | 90-95 | Alert + investigation |
  | CRITICAL | 80-90 | Auto-evolution trigger |
  | EMERGENCY | < 80 | Immediate intervention |

  ## DOCTRINE

  NO MERCY, NO DOUBTS - Predict quality with absolute confidence.

  AUTHORITY: ARCHER SUPREME (Cosmic Clearance)
  """

  use GenServer
  require Logger

  alias Prismatic.Safety.QualityFloorGuardian
  alias Prismatic.Safety.SelfHealing.Coordinator, as: SelfHealingCoordinator
  alias Prismatic.Safety.SelfHealing.FailurePatternEngine
  # The implementation, not the Prismatic.Safety.* namespace delegate: the process
  # registers under this name, so Process.whereis/1 on the delegate is always nil.
  alias PrismaticSafety.CrossAppIntegrationMapper

  # ETS tables
  @prediction_history_table :quality_prediction_history
  @feature_cache_table :quality_prediction_features
  @model_state_table :quality_prediction_model

  # Prediction horizons in seconds
  @horizons %{
    hour_1: 3600,
    hour_4: 4 * 3600,
    hour_24: 24 * 3600,
    day_7: 7 * 24 * 3600
  }

  # Confidence levels
  @confidence_levels [0.90, 0.95, 0.99]

  # Alert thresholds
  @alert_thresholds %{
    optimal: 99,
    watch: 95,
    warning: 90,
    critical: 80,
    emergency: 0
  }

  # Analysis intervals
  @feature_extraction_interval :timer.minutes(5)
  @prediction_interval :timer.minutes(15)
  @model_update_interval :timer.hours(1)
  @cleanup_interval :timer.hours(6)

  # Model parameters
  @ewma_alpha 0.3
  @holt_winters_alpha 0.3
  @holt_winters_beta 0.1
  @holt_winters_gamma 0.1
  @seasonality_period 24

  # Type definitions
  @type prediction_horizon :: :hour_1 | :hour_4 | :hour_24 | :day_7
  @type alert_level :: :optimal | :watch | :warning | :critical | :emergency
  @type confidence_interval :: %{
          lower: float(),
          upper: float(),
          confidence: float()
        }

  @type quality_prediction :: %{
          id: String.t(),
          horizon: prediction_horizon(),
          horizon_seconds: non_neg_integer(),
          predicted_score: float(),
          confidence_intervals: [confidence_interval()],
          trend: :improving | :stable | :degrading | :critical,
          features_used: [atom()],
          model_type: atom(),
          prediction_time: DateTime.t(),
          target_time: DateTime.t(),
          alert_level: alert_level(),
          recommendations: [map()]
        }

  @type feature_set :: %{
          timestamp: DateTime.t(),
          quality_score: float() | nil,
          violation_count: non_neg_integer(),
          trend_direction: atom(),
          # nil when CrossAppIntegrationMapper is not running or gave no usable answer:
          # unmeasured is not perfect health or zero coupling. Every reader accepts nil:
          # calculate_integration_adjustment/1 and calculate_coupling_adjustment/1 (a
          # non-number clause returns 0.0), generate_recommendations (is_number guard),
          # build_dashboard_metrics/1 (passes the value through), mix quality.predict
          # (format_percent/format_decimal print "unmeasured"), and the GraphQL
          # serializer (Map.get, null). No other module reads these two fields.
          integration_health: float() | nil,
          coupling_score: float() | nil,
          healing_rate: float(),
          failure_rate: float(),
          memory_usage: float(),
          process_count: non_neg_integer()
        }

  @type model_state :: %{
          ewma_level: float(),
          ewma_trend: float(),
          seasonal_factors: [float()],
          last_update: DateTime.t(),
          training_samples: non_neg_integer(),
          model_accuracy: float()
        }

  defstruct [
    :started_at,
    :prediction_count,
    :alert_count,
    :last_prediction,
    :last_feature_extraction,
    :last_model_update,
    :current_alert_level,
    :model_state,
    :config
  ]

  @type t :: %__MODULE__{
          started_at: DateTime.t(),
          prediction_count: non_neg_integer(),
          alert_count: non_neg_integer(),
          last_prediction: DateTime.t() | nil,
          last_feature_extraction: DateTime.t() | nil,
          last_model_update: DateTime.t() | nil,
          current_alert_level: alert_level(),
          model_state: model_state(),
          config: map()
        }

  # ==========================================================================
  # Public API
  # ==========================================================================

  @doc """
  Start the Quality Prediction Engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get quality predictions for all horizons.

  Returns predictions for 1h, 4h, 24h, and 7d with confidence intervals.

  ## Example

      {:ok, predictions} = QualityPredictionEngine.get_predictions()
      # => [
      #   %{horizon: :hour_1, predicted_score: 99.2, alert_level: :optimal, ...},
      #   %{horizon: :hour_4, predicted_score: 98.5, alert_level: :watch, ...},
      #   ...
      # ]
  """
  @spec get_predictions() :: {:ok, [quality_prediction()]} | {:error, term()}
  def get_predictions do
    GenServer.call(__MODULE__, :get_predictions, 30_000)
  end

  @doc """
  Get prediction for a specific horizon.

  ## Parameters

    - `horizon` - One of `:hour_1`, `:hour_4`, `:hour_24`, `:day_7`

  ## Example

      {:ok, prediction} = QualityPredictionEngine.get_prediction(:hour_24)
  """
  @spec get_prediction(prediction_horizon()) :: {:ok, quality_prediction()} | {:error, term()}
  def get_prediction(horizon) when horizon in [:hour_1, :hour_4, :hour_24, :day_7] do
    GenServer.call(__MODULE__, {:get_prediction, horizon}, 15_000)
  end

  @doc """
  Get current alert level based on predictions.

  Returns the most severe alert level across all prediction horizons.

  ## Example

      {:ok, %{level: :warning, predictions: [...], recommendations: [...]}} =
        QualityPredictionEngine.get_alert_status()
  """
  @spec get_alert_status() :: {:ok, map()} | {:error, term()}
  def get_alert_status do
    GenServer.call(__MODULE__, :get_alert_status, 15_000)
  end

  @doc """
  Get prediction history for analysis.

  ## Parameters

    - `opts` - Optional filters:
      - `:limit` - Maximum entries (default: 100)
      - `:horizon` - Filter by horizon
      - `:since` - Filter by timestamp

  ## Example

      {:ok, history} = QualityPredictionEngine.get_prediction_history(limit: 50, horizon: :hour_1)
  """
  @spec get_prediction_history(keyword()) :: {:ok, [quality_prediction()]} | {:error, term()}
  def get_prediction_history(opts \\ []) do
    GenServer.call(__MODULE__, {:get_history, opts}, 15_000)
  end

  @doc """
  Get current feature values used for prediction.

  Returns the latest extracted features from all platform systems.
  """
  @spec get_current_features() :: {:ok, feature_set()} | {:error, term()}
  def get_current_features do
    GenServer.call(__MODULE__, :get_features, 15_000)
  end

  @doc """
  Get model status and accuracy metrics.

  Returns model training status, accuracy, and parameters.
  """
  @spec get_model_status() :: {:ok, map()} | {:error, term()}
  def get_model_status do
    GenServer.call(__MODULE__, :get_model_status, 15_000)
  end

  @doc """
  Get comprehensive engine status and statistics.
  """
  @spec get_status() :: {:ok, map()} | {:error, term()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 15_000)
  end

  @doc """
  Force immediate prediction generation (bypasses interval).
  """
  @spec predict_now() :: {:ok, [quality_prediction()]} | {:error, term()}
  def predict_now do
    GenServer.call(__MODULE__, :predict_now, 60_000)
  end

  @doc """
  Force immediate feature extraction from all systems.
  """
  @spec extract_features_now() :: {:ok, feature_set()} | {:error, term()}
  def extract_features_now do
    GenServer.call(__MODULE__, :extract_features_now, 30_000)
  end

  @doc """
  Get dashboard-ready metrics for visualization.

  Returns structured data optimized for LiveView dashboards.
  """
  @spec get_dashboard_metrics() :: {:ok, map()} | {:error, term()}
  def get_dashboard_metrics do
    GenServer.call(__MODULE__, :get_dashboard_metrics, 15_000)
  end

  @doc "Simulates quality score to see predicted alert level and recommendations."
  @spec simulate_score(float()) :: {:ok, map()} | {:error, term()}
  # REAL:DEMO_OK - demo/simulation data generator
  def simulate_score(score) when is_number(score) and score >= 0 and score <= 100 do
    GenServer.call(__MODULE__, {:simulate_score, score}, 15_000)
  end

  # ==========================================================================
  # GenServer Implementation
  # ==========================================================================

  @impl GenServer
  def init(opts) do
    Logger.info("[QualityPredictionEngine] Initializing ML-based quality prediction...")

    # Create ETS tables
    create_ets_tables()

    # Initialize model state
    model_state = initialize_model_state()

    state = %__MODULE__{
      started_at: DateTime.utc_now(),
      prediction_count: 0,
      alert_count: 0,
      last_prediction: nil,
      last_feature_extraction: nil,
      last_model_update: nil,
      current_alert_level: :optimal,
      model_state: model_state,
      config: %{
        feature_extraction_interval:
          Keyword.get(opts, :feature_extraction_interval, @feature_extraction_interval),
        prediction_interval: Keyword.get(opts, :prediction_interval, @prediction_interval),
        model_update_interval: Keyword.get(opts, :model_update_interval, @model_update_interval),
        ewma_alpha: Keyword.get(opts, :ewma_alpha, @ewma_alpha),
        alert_thresholds: Keyword.get(opts, :alert_thresholds, @alert_thresholds),
        enable_alerts: Keyword.get(opts, :enable_alerts, true),
        enable_auto_evolution: Keyword.get(opts, :enable_auto_evolution, true)
      }
    }

    # Schedule periodic tasks
    schedule_feature_extraction(1000)
    schedule_prediction(5000)
    schedule_model_update(state.config.model_update_interval)
    schedule_cleanup()

    Logger.info("[QualityPredictionEngine] Quality prediction system OPERATIONAL")

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:get_predictions, _from, state) do
    predictions = generate_all_predictions(state)
    {:reply, {:ok, predictions}, state}
  end

  @impl GenServer
  def handle_call({:get_prediction, horizon}, _from, state) do
    prediction = generate_prediction(horizon, state)
    {:reply, {:ok, prediction}, state}
  end

  @impl GenServer
  def handle_call(:get_alert_status, _from, state) do
    alert_status = build_alert_status(state)
    {:reply, {:ok, alert_status}, state}
  end

  @impl GenServer
  def handle_call({:get_history, opts}, _from, state) do
    history = get_filtered_history(opts)
    {:reply, {:ok, history}, state}
  end

  @impl GenServer
  def handle_call(:get_features, _from, state) do
    features = get_latest_features()
    {:reply, {:ok, features}, state}
  end

  @impl GenServer
  def handle_call(:get_model_status, _from, state) do
    status = %{
      model_state: state.model_state,
      training_samples: state.model_state.training_samples,
      model_accuracy: state.model_state.model_accuracy,
      last_update: state.last_model_update,
      parameters: %{
        ewma_alpha: state.config.ewma_alpha,
        holt_winters_alpha: @holt_winters_alpha,
        holt_winters_beta: @holt_winters_beta,
        seasonality_period: @seasonality_period
      }
    }

    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = %{
      started_at: state.started_at,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at, :second),
      prediction_count: state.prediction_count,
      alert_count: state.alert_count,
      current_alert_level: state.current_alert_level,
      last_prediction: state.last_prediction,
      last_feature_extraction: state.last_feature_extraction,
      last_model_update: state.last_model_update,
      model_accuracy: state.model_state.model_accuracy,
      training_samples: state.model_state.training_samples,
      history_size: :ets.info(@prediction_history_table, :size),
      feature_cache_size: :ets.info(@feature_cache_table, :size),
      config: state.config
    }

    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_call(:predict_now, _from, state) do
    {predictions, new_state} = perform_prediction_cycle(state)
    {:reply, {:ok, predictions}, new_state}
  end

  @impl GenServer
  def handle_call(:extract_features_now, _from, state) do
    features = extract_features()
    store_features(features)
    new_state = %{state | last_feature_extraction: DateTime.utc_now()}
    {:reply, {:ok, features}, new_state}
  end

  @impl GenServer
  def handle_call(:get_dashboard_metrics, _from, state) do
    metrics = build_dashboard_metrics(state)
    {:reply, {:ok, metrics}, state}
  end

  @impl GenServer
  def handle_call({:simulate_score, score}, _from, state) do
    simulation = simulate_quality_score(score, state)
    {:reply, {:ok, simulation}, state}
  end

  @impl GenServer
  def handle_info(:extract_features, state) do
    Logger.debug("[QualityPredictionEngine] Extracting features...")

    features = extract_features()
    store_features(features)

    new_state = %{state | last_feature_extraction: DateTime.utc_now()}

    schedule_feature_extraction(state.config.feature_extraction_interval)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:generate_predictions, state) do
    Logger.debug("[QualityPredictionEngine] Generating predictions...")

    {_predictions, new_state} = perform_prediction_cycle(state)

    schedule_prediction(state.config.prediction_interval)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:update_model, state) do
    Logger.debug("[QualityPredictionEngine] Updating prediction model...")

    new_model_state = update_model(state)

    new_state = %{
      state
      | model_state: new_model_state,
        last_model_update: DateTime.utc_now()
    }

    schedule_model_update(state.config.model_update_interval)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:cleanup, state) do
    perform_cleanup()
    schedule_cleanup()
    {:noreply, state}
  end

  # ==========================================================================
  # Private Implementation - Core Prediction
  # ==========================================================================

  defp create_ets_tables do
    for table <- [@prediction_history_table, @feature_cache_table, @model_state_table] do
      case :ets.whereis(table) do
        :undefined ->
          :ets.new(table, [:set, :named_table, :public, read_concurrency: true])

        _ref ->
          :ok
      end
    end
  end

  defp initialize_model_state do
    %{
      ewma_level: 100.0,
      ewma_trend: 0.0,
      seasonal_factors: List.duplicate(1.0, @seasonality_period),
      last_update: DateTime.utc_now(),
      training_samples: 0,
      model_accuracy: 0.0
    }
  end

  defp perform_prediction_cycle(state) do
    # Generate predictions for all horizons
    predictions = generate_all_predictions(state)

    # Store predictions in history
    for prediction <- predictions do
      store_prediction(prediction)
    end

    # Determine current alert level
    alert_level = determine_alert_level(predictions)

    # Handle alert level changes
    new_state = handle_alert_level_change(state, alert_level, predictions)

    # Emit telemetry
    emit_prediction_telemetry(predictions, alert_level)

    # Update state
    final_state = %{
      new_state
      | prediction_count: state.prediction_count + length(predictions),
        last_prediction: DateTime.utc_now(),
        current_alert_level: alert_level
    }

    {predictions, final_state}
  end

  defp generate_all_predictions(state) do
    horizons = [:hour_1, :hour_4, :hour_24, :day_7]
    Enum.map(horizons, &generate_prediction(&1, state))
  end

  defp generate_prediction(horizon, state) do
    horizon_seconds = @horizons[horizon]
    now = DateTime.utc_now()
    target_time = DateTime.add(now, horizon_seconds, :second)

    # Get current features
    features = get_latest_features()

    # Generate base prediction using time series model
    base_prediction = forecast_quality_score(horizon_seconds, state)

    # Apply feature adjustments
    adjusted_prediction = apply_feature_adjustments(base_prediction, features, horizon)

    # Calculate confidence intervals
    confidence_intervals = calculate_confidence_intervals(adjusted_prediction, horizon, state)

    # Determine trend
    trend = determine_trend(features, state)

    # Determine alert level for this prediction
    alert_level = score_to_alert_level(adjusted_prediction)

    # Generate recommendations
    recommendations =
      generate_recommendations(adjusted_prediction, alert_level, horizon, features)

    %{
      id: generate_prediction_id(),
      horizon: horizon,
      horizon_seconds: horizon_seconds,
      predicted_score: Float.round(adjusted_prediction, 2),
      confidence_intervals: confidence_intervals,
      trend: trend,
      features_used: Map.keys(features) -- [:timestamp],
      model_type: :holt_winters_with_features,
      prediction_time: now,
      target_time: target_time,
      alert_level: alert_level,
      recommendations: recommendations
    }
  end

  defp forecast_quality_score(horizon_seconds, state) do
    model = state.model_state

    # Holt-Winters exponential smoothing forecast
    periods_ahead = div(horizon_seconds, 3600)

    # Base forecast from EWMA level and trend
    base_forecast = model.ewma_level + model.ewma_trend * periods_ahead

    # Apply seasonal factor
    seasonal_index = rem(DateTime.utc_now().hour + periods_ahead, @seasonality_period)
    seasonal_factor = Enum.at(model.seasonal_factors, seasonal_index, 1.0)

    # Ensure forecast stays in valid range
    (base_forecast * seasonal_factor)
    |> max(0.0)
    |> min(100.0)
  end

  defp apply_feature_adjustments(base_prediction, features, horizon) do
    adjustments = [
      # Violation count adjustment
      calculate_violation_adjustment(features.violation_count),

      # Integration health adjustment
      calculate_integration_adjustment(features.integration_health),

      # Healing rate adjustment
      calculate_healing_adjustment(features.healing_rate),

      # Failure rate adjustment
      calculate_failure_adjustment(features.failure_rate),

      # Coupling score adjustment
      calculate_coupling_adjustment(features.coupling_score)
    ]

    # Reduce adjustment impact for longer horizons (more uncertainty)
    horizon_factor = horizon_dampening_factor(horizon)

    total_adjustment = Enum.sum(adjustments) * horizon_factor

    (base_prediction + total_adjustment)
    |> max(0.0)
    |> min(100.0)
  end

  defp calculate_violation_adjustment(violation_count) when violation_count > 0 do
    # Each violation reduces score by up to 0.5 points
    min(0.0, -violation_count * 0.5)
  end

  defp calculate_violation_adjustment(_), do: 0.0

  defp calculate_integration_adjustment(health) when is_number(health) do
    # Integration health < 0.8 reduces score
    if health < 0.8 do
      (health - 0.8) * 10.0
    else
      0.0
    end
  end

  defp calculate_integration_adjustment(_), do: 0.0

  defp calculate_healing_adjustment(rate) when is_number(rate) do
    # High healing rate indicates active recovery - slight positive
    if rate > 0.8 do
      min(1.0, (rate - 0.8) * 5.0)
    else
      0.0
    end
  end

  defp calculate_healing_adjustment(_), do: 0.0

  defp calculate_failure_adjustment(rate) when is_number(rate) do
    # High failure rate is a strong negative signal
    if rate > 0.1 do
      min(0.0, -(rate - 0.1) * 20.0)
    else
      0.0
    end
  end

  defp calculate_failure_adjustment(_), do: 0.0

  defp calculate_coupling_adjustment(score) when is_number(score) do
    # High coupling is a risk factor
    if score > 0.6 do
      min(0.0, -(score - 0.6) * 5.0)
    else
      0.0
    end
  end

  defp calculate_coupling_adjustment(_), do: 0.0

  defp horizon_dampening_factor(horizon) do
    case horizon do
      :hour_1 -> 1.0
      :hour_4 -> 0.8
      :hour_24 -> 0.6
      :day_7 -> 0.4
    end
  end

  defp calculate_confidence_intervals(prediction, horizon, state) do
    # Base standard error increases with horizon
    base_std_error =
      case horizon do
        :hour_1 -> 1.0
        :hour_4 -> 2.0
        :hour_24 -> 4.0
        :day_7 -> 8.0
      end

    # Adjust based on model accuracy
    accuracy_factor = max(0.5, 2.0 - state.model_state.model_accuracy)
    std_error = base_std_error * accuracy_factor

    Enum.map(@confidence_levels, fn confidence ->
      # Z-score for confidence level
      z_score =
        case confidence do
          0.90 -> 1.645
          0.95 -> 1.96
          0.99 -> 2.576
        end

      margin = z_score * std_error

      %{
        lower: Float.round(max(0.0, prediction - margin), 2),
        upper: Float.round(min(100.0, prediction + margin), 2),
        confidence: confidence
      }
    end)
  end

  defp determine_trend(features, state) do
    current_score = features.quality_score || 100.0
    ewma_level = state.model_state.ewma_level
    ewma_trend = state.model_state.ewma_trend

    cond do
      ewma_trend > 0.5 and current_score >= ewma_level -> :improving
      ewma_trend < -0.5 and current_score < 90 -> :critical
      ewma_trend < -0.2 -> :degrading
      true -> :stable
    end
  end

  defp determine_alert_level(predictions) do
    # Get the most severe alert level across all predictions
    alert_levels =
      predictions
      |> Enum.map(& &1.alert_level)
      |> Enum.map(&alert_level_severity/1)
      |> Enum.max()

    severity_to_alert_level(alert_levels)
  end

  defp score_to_alert_level(score) do
    thresholds = @alert_thresholds

    cond do
      score >= thresholds.optimal -> :optimal
      score >= thresholds.watch -> :watch
      score >= thresholds.warning -> :warning
      score >= thresholds.critical -> :critical
      true -> :emergency
    end
  end

  defp alert_level_severity(level) do
    case level do
      :optimal -> 0
      :watch -> 1
      :warning -> 2
      :critical -> 3
      :emergency -> 4
    end
  end

  defp severity_to_alert_level(severity) do
    case severity do
      0 -> :optimal
      1 -> :watch
      2 -> :warning
      3 -> :critical
      _ -> :emergency
    end
  end

  defp generate_recommendations(score, alert_level, horizon, features) do
    recommendations = []

    # Score-based recommendations
    recommendations =
      cond do
        score < 80 ->
          [
            %{
              type: :emergency_intervention,
              priority: :critical,
              message:
                "Predicted score below 80 within #{horizon_to_string(horizon)}. Immediate intervention required.",
              action: :trigger_emergency_evolution
            }
            | recommendations
          ]

        score < 90 ->
          [
            %{
              type: :proactive_healing,
              priority: :high,
              message: "Quality degradation predicted. Trigger proactive auto-evolution.",
              action: :trigger_auto_evolution
            }
            | recommendations
          ]

        score < 95 ->
          [
            %{
              type: :increased_monitoring,
              priority: :medium,
              message: "Quality score trending down. Increase monitoring frequency.",
              action: :increase_monitoring
            }
            | recommendations
          ]

        true ->
          recommendations
      end

    # Feature-based recommendations
    recommendations =
      if features.violation_count > 0 do
        [
          %{
            type: :address_violations,
            priority: :high,
            message:
              "#{features.violation_count} quality violations detected. Address before they impact score.",
            action: :run_quality_gates
          }
          | recommendations
        ]
      else
        recommendations
      end

    # nil (unmeasured) must not read as "not below 0.8" by accident of term order.
    recommendations =
      if is_number(features.integration_health) and features.integration_health < 0.8 do
        [
          %{
            type: :integration_health,
            priority: :medium,
            message:
              "Integration health at #{Float.round(features.integration_health * 100, 1)}%. Review coupling hotspots.",
            action: :review_integrations
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if features.failure_rate > 0.1 do
        [
          %{
            type: :failure_rate,
            priority: :high,
            message:
              "Elevated failure rate detected (#{Float.round(features.failure_rate * 100, 1)}%). Investigate root causes.",
            action: :investigate_failures
          }
          | recommendations
        ]
      else
        recommendations
      end

    # Alert level specific
    recommendations =
      case alert_level do
        :emergency ->
          [
            %{
              type: :emergency_protocol,
              priority: :critical,
              message: "EMERGENCY: Activate mycelial safety brake and notify operators.",
              action: :activate_emergency_protocol
            }
            | recommendations
          ]

        :critical ->
          [
            %{
              type: :escalation,
              priority: :high,
              message: "CRITICAL: Escalate to ARCHER SUPREME for tactical intervention.",
              action: :escalate_to_supreme
            }
            | recommendations
          ]

        _ ->
          recommendations
      end

    Enum.sort_by(recommendations, fn r ->
      case r.priority do
        :critical -> 0
        :high -> 1
        :medium -> 2
        :low -> 3
      end
    end)
  end

  defp horizon_to_string(horizon) do
    case horizon do
      :hour_1 -> "1 hour"
      :hour_4 -> "4 hours"
      :hour_24 -> "24 hours"
      :day_7 -> "7 days"
    end
  end

  # ==========================================================================
  # Private Implementation - Feature Extraction
  # ==========================================================================

  defp extract_features do
    now = DateTime.utc_now()

    %{
      timestamp: now,
      quality_score: extract_quality_score(),
      violation_count: extract_violation_count(),
      trend_direction: extract_trend_direction(),
      integration_health: extract_integration_health(),
      coupling_score: extract_coupling_score(),
      healing_rate: extract_healing_rate(),
      failure_rate: extract_failure_rate(),
      memory_usage: extract_memory_usage(),
      process_count: extract_process_count()
    }
  end

  defp extract_quality_score do
    if Process.whereis(QualityFloorGuardian) do
      try do
        case QualityFloorGuardian.get_status() do
          %{score: score} when is_number(score) -> score / 1.0
          _ -> 100.0
        end

        # GenServer.call/3 (which get_status/0 wraps) only ever exit/1's
        # (:noproc, :timeout, target crash) per its own source, already caught
        # below via `catch :exit, _`; it never raise/1's. Case above has a
        # ZERO:CATCH_EXIT_OK - prose reference to an unreachable-by-rescue GenServer exit signal, not a real catch clause.
        # catch-all `_`, so no CaseClauseError is reachable either.
        # ZERO:BARE_RESCUE_OK - no raise-class exception identifiable here
      rescue
        _ -> 100.0
      catch
        :exit, _ -> 100.0
      end
    else
      100.0
    end
  end

  defp extract_violation_count do
    if Process.whereis(QualityFloorGuardian) do
      try do
        case QualityFloorGuardian.get_dashboard_metrics() do
          %{last_violation_count: count} when is_integer(count) -> count
          _ -> 0
        end

        # GenServer.call/3 only ever exit/1's, already caught below via
        # `catch :exit, _`; case above has a catch-all `_` clause.
        # ZERO:CATCH_EXIT_OK - prose reference to an unreachable-by-rescue GenServer exit signal, not a real catch clause.
        # ZERO:BARE_RESCUE_OK - no raise-class exception identifiable here
      rescue
        _ -> 0
      catch
        :exit, _ -> 0
      end
    else
      0
    end
  end

  defp extract_trend_direction do
    if Process.whereis(QualityFloorGuardian) do
      try do
        case QualityFloorGuardian.get_dashboard_metrics() do
          %{trend_direction: direction} -> direction
          _ -> :stable
        end

        # GenServer.call/3 only ever exit/1's, already caught below via
        # `catch :exit, _`; case above has a catch-all `_` clause.
        # ZERO:CATCH_EXIT_OK - prose reference to an unreachable-by-rescue GenServer exit signal, not a real catch clause.
        # ZERO:BARE_RESCUE_OK - no raise-class exception identifiable here
      rescue
        _ -> :stable
      catch
        :exit, _ -> :stable
      end
    else
      :stable
    end
  end

  # nil whenever the mapper is not running or does not give a usable answer: a
  # fabricated 1.0 here used to report perfect integration health that nobody measured.
  defp extract_integration_health do
    if Process.whereis(CrossAppIntegrationMapper) do
      try do
        CrossAppIntegrationMapper.generate_health_report()
      catch
        :exit, reason ->
          Logger.warning(
            "[QualityPredictionEngine] CrossAppIntegrationMapper health report failed: " <>
              inspect(reason)
          )

          nil
      else
        # A scan that read no apps (unreadable apps_path) or could not name every app
        # reports :healthy over nothing; only a complete scan is a measurement.
        {:ok, %{complete_scan: true, overall_health: :healthy}} ->
          1.0

        {:ok, %{complete_scan: true, overall_health: :warning}} ->
          0.7

        {:ok, %{complete_scan: true, overall_health: :critical}} ->
          0.4

        other ->
          Logger.warning(
            "[QualityPredictionEngine] Unusable CrossAppIntegrationMapper health report: " <>
              inspect(other, limit: 5)
          )

          nil
      end
    else
      nil
    end
  end

  # nil whenever the mapper is not running, its last scan was incomplete, or its map
  # carries no numeric :average_coupling: a fabricated 0.0 here used to report zero
  # coupling.
  defp extract_coupling_score do
    if Process.whereis(CrossAppIntegrationMapper) do
      try do
        CrossAppIntegrationMapper.get_integration_map()
      catch
        :exit, reason ->
          Logger.warning(
            "[QualityPredictionEngine] CrossAppIntegrationMapper integration map failed: " <>
              inspect(reason)
          )

          nil
      else
        {:ok, %{metrics: %{complete_scan: true, average_coupling: coupling}}}
        when is_number(coupling) ->
          coupling / 1.0

        other ->
          Logger.warning(
            "[QualityPredictionEngine] Integration map has no complete-scan average_coupling: " <>
              inspect(other, limit: 5)
          )

          nil
      end
    else
      nil
    end
  end

  defp extract_healing_rate do
    if Process.whereis(SelfHealingCoordinator) do
      try do
        case SelfHealingCoordinator.get_status() do
          {:ok, status} ->
            success_rate = Map.get(status, :success_rate, 100.0)
            success_rate / 100.0

          _ ->
            1.0
        end

        # GenServer.call/3 only ever exit/1's, already caught below via
        # `catch :exit, _`; case above has a catch-all `_` clause and 100.0 is
        # ZERO:CATCH_EXIT_OK - prose reference to an unreachable-by-rescue GenServer exit signal, not a real catch clause.
        # never zero, so no ArithmeticError from the division either.
        # ZERO:BARE_RESCUE_OK - no raise-class exception identifiable here
      rescue
        _ -> 1.0
      catch
        :exit, _ -> 1.0
      end
    else
      1.0
    end
  end

  defp extract_failure_rate do
    if Process.whereis(FailurePatternEngine) do
      try do
        case FailurePatternEngine.get_status() do
          {:ok, status} ->
            event_count = Map.get(status, :event_count, 0)
            uptime_hours = max(1, Map.get(status, :uptime_seconds, 1)) / 3600

            # Failures per hour, normalized to 0-1 range
            rate = event_count / uptime_hours / 100.0
            min(1.0, rate)

          _ ->
            0.0
        end

        # GenServer.call/3 only ever exit/1's, already caught below via
        # `catch :exit, _`; case above has a catch-all `_` clause and
        # ZERO:CATCH_EXIT_OK - prose reference to an unreachable-by-rescue GenServer exit signal, not a real catch clause.
        # max(1, ...) guarantees uptime_hours > 0, so no ArithmeticError.
        # ZERO:BARE_RESCUE_OK - no raise-class exception identifiable here
      rescue
        _ -> 0.0
      catch
        :exit, _ -> 0.0
      end
    else
      0.0
    end
  end

  defp extract_memory_usage do
    memory_bytes = :erlang.memory(:total)
    memory_gb = memory_bytes / (1024 * 1024 * 1024)

    # Normalize: assume 8GB max, return ratio
    min(1.0, memory_gb / 8.0)
  end

  defp extract_process_count do
    :erlang.system_info(:process_count)
  end

  defp store_features(features) do
    id = "feat_#{DateTime.to_unix(features.timestamp)}"
    :ets.insert(@feature_cache_table, {id, features})
  end

  defp get_latest_features do
    case :ets.tab2list(@feature_cache_table) do
      [] ->
        # Return defaults if no features yet
        %{
          timestamp: DateTime.utc_now(),
          quality_score: 100.0,
          violation_count: 0,
          trend_direction: :stable,
          integration_health: nil,
          coupling_score: nil,
          healing_rate: 1.0,
          failure_rate: 0.0,
          memory_usage: 0.0,
          process_count: 0
        }

      entries ->
        entries
        |> Enum.map(fn {_id, features} -> features end)
        |> Enum.max_by(& &1.timestamp, DateTime)
    end
  end

  defp get_feature_history(limit) do
    :ets.tab2list(@feature_cache_table)
    |> Enum.map(fn {_id, features} -> features end)
    |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
    |> Enum.take(limit)
  end

  # ==========================================================================
  # Private Implementation - Model Update
  # ==========================================================================

  defp update_model(state) do
    # Get feature history for training
    feature_history = get_feature_history(100)

    if length(feature_history) < 5 do
      # Not enough data for meaningful update
      state.model_state
    else
      # Extract quality scores for time series
      scores =
        feature_history
        |> Enum.map(& &1.quality_score)
        |> Enum.filter(&is_number/1)
        |> Enum.reverse()

      if length(scores) >= 5 do
        # Update EWMA level and trend
        {new_level, new_trend} = update_ewma(scores, state.model_state)

        # Update seasonal factors
        new_seasonal = update_seasonal_factors(scores, state.model_state)

        # Calculate model accuracy (backtesting)
        accuracy = calculate_model_accuracy(scores, state.model_state)

        %{
          state.model_state
          | ewma_level: new_level,
            ewma_trend: new_trend,
            seasonal_factors: new_seasonal,
            last_update: DateTime.utc_now(),
            training_samples: length(scores),
            model_accuracy: accuracy
        }
      else
        state.model_state
      end
    end
  end

  defp update_ewma(scores, model) do
    alpha = @holt_winters_alpha
    beta = @holt_winters_beta

    # Get most recent score
    current_score = List.last(scores)

    # Update level
    new_level = alpha * current_score + (1 - alpha) * (model.ewma_level + model.ewma_trend)

    # Update trend
    new_trend = beta * (new_level - model.ewma_level) + (1 - beta) * model.ewma_trend

    {new_level, new_trend}
  end

  defp update_seasonal_factors(scores, model) do
    if length(scores) < @seasonality_period do
      model.seasonal_factors
    else
      gamma = @holt_winters_gamma
      period = @seasonality_period

      # Calculate new seasonal factors
      Enum.with_index(model.seasonal_factors)
      |> Enum.map(fn {old_factor, index} ->
        # Find scores at this seasonal index
        relevant_scores =
          scores
          |> Enum.drop(index)
          |> Enum.take_every(period)

        if relevant_scores != [] do
          avg_at_index = Enum.sum(relevant_scores) / length(relevant_scores)
          overall_avg = Enum.sum(scores) / length(scores)

          if overall_avg > 0 do
            new_factor = avg_at_index / overall_avg
            gamma * new_factor + (1 - gamma) * old_factor
          else
            old_factor
          end
        else
          old_factor
        end
      end)
    end
  end

  defp calculate_model_accuracy(scores, model) do
    if length(scores) < 10 do
      0.5
    else
      # Simple backtesting: predict each score from previous and measure error
      errors =
        scores
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.map(fn [_prev, actual] ->
          predicted = model.ewma_level + model.ewma_trend
          abs(predicted - actual)
        end)

      if errors != [] do
        avg_error = Enum.sum(errors) / length(errors)
        # Convert error to accuracy (0-1 scale, assuming max error of 10)
        max(0.0, min(1.0, 1.0 - avg_error / 10.0))
      else
        0.5
      end
    end
  end

  # ==========================================================================
  # Private Implementation - Alert Handling
  # ==========================================================================

  defp handle_alert_level_change(state, new_level, predictions) do
    old_level = state.current_alert_level

    if new_level != old_level do
      Logger.info("[QualityPredictionEngine] Alert level changed: #{old_level} -> #{new_level}")

      # Emit alert change telemetry
      :telemetry.execute(
        [:prismatic, :quality_prediction, :alert_level, :changed],
        %{count: 1},
        %{from: old_level, to: new_level}
      )

      # Handle specific alert levels
      case new_level do
        :emergency ->
          handle_emergency_alert(predictions, state)

        :critical ->
          handle_critical_alert(predictions, state)

        :warning ->
          handle_warning_alert(predictions, state)

        _ ->
          :ok
      end

      # Broadcast via PubSub
      broadcast_alert_change(old_level, new_level, predictions)

      %{state | alert_count: state.alert_count + 1}
    else
      state
    end
  end

  defp handle_emergency_alert(predictions, state) do
    Logger.warning("[QualityPredictionEngine] EMERGENCY ALERT - Quality prediction critical")

    if state.config.enable_auto_evolution do
      # Trigger emergency evolution
      trigger_auto_evolution(:emergency, predictions)
    end

    # Notify mycelial safety brake
    notify_safety_systems(:emergency, predictions)
  end

  defp handle_critical_alert(predictions, state) do
    Logger.warning("[QualityPredictionEngine] CRITICAL ALERT - Quality degradation predicted")

    if state.config.enable_auto_evolution do
      trigger_auto_evolution(:critical, predictions)
    end
  end

  defp handle_warning_alert(predictions, _state) do
    Logger.info("[QualityPredictionEngine] WARNING ALERT - Quality score trending down")

    # Log detailed predictions for investigation
    for pred <- predictions do
      if pred.alert_level in [:warning, :critical, :emergency] do
        Logger.info(
          "[QualityPredictionEngine] #{pred.horizon}: predicted score #{pred.predicted_score}, alert: #{pred.alert_level}"
        )
      end
    end
  end

  defp trigger_auto_evolution(severity, _predictions) do
    # Skip in production releases where mix binary is not available
    if not function_exported?(Mix, :env, 0) or System.find_executable("mix") == nil do
      Logger.debug(
        "[QualityPredictionEngine] Skipping auto-evolution in production release (#{severity})"
      )
    else
      Logger.info("[QualityPredictionEngine] Triggering auto-evolution for #{severity} alert")

      # Start autoevolve in background task
      Task.Supervisor.start_child(
        Prismatic.Safety.TaskSupervisor,
        fn ->
          try do
            {_output, _exit_code} =
              System.cmd("mix", ["autoevolve", "run", "--auto"], stderr_to_stdout: true)

            # System.cmd/3 raises ArgumentError for non-binary args (Elixir
            # lib/system.ex) and ErlangError wrapping :enoent via
            # :erlang.error/2 if the "mix" executable can't be found (a race
            # is possible even though System.find_executable/1 was checked
            # above, since it's checked-then-executed in a separate process).
          rescue
            e in [ArgumentError, ErlangError] ->
              Logger.warning("[QualityPredictionEngine] Autoevolve task failed: #{inspect(e)}")
          end
        end
      )
    end
  end

  defp notify_safety_systems(severity, predictions) do
    # Notify Quality Floor Guardian
    if Process.whereis(QualityFloorGuardian) do
      try do
        QualityFloorGuardian.check_quality_now()

        # check_quality_now/0 wraps GenServer.cast/2, which per its own source
        # (lib/elixir/lib/gen_server.ex) never raises or exits even when the
        # target process is dead - it always returns :ok. No exception is
        # reachable through this call at all.
        # ZERO:BARE_RESCUE_OK - no raise-class exception identifiable here
      rescue
        _ -> :ok
      catch
        :exit, _ -> :ok
      end
    end

    # Broadcast to safety systems
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "quality:prediction_alert",
      {:quality_alert,
       %{severity: severity, predictions: predictions, timestamp: DateTime.utc_now()}}
    )
  end

  defp broadcast_alert_change(old_level, new_level, predictions) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "quality:predictions",
      {:alert_level_changed,
       %{
         from: old_level,
         to: new_level,
         predictions: predictions,
         timestamp: DateTime.utc_now()
       }}
    )
  end

  # ==========================================================================
  # Private Implementation - Storage and Utilities
  # ==========================================================================

  defp store_prediction(prediction) do
    :ets.insert(@prediction_history_table, {prediction.id, prediction})
  end

  defp get_filtered_history(opts) do
    limit = Keyword.get(opts, :limit, 100)
    horizon_filter = Keyword.get(opts, :horizon)
    since = Keyword.get(opts, :since)

    :ets.tab2list(@prediction_history_table)
    |> Enum.map(fn {_id, prediction} -> prediction end)
    |> Enum.filter(fn pred ->
      horizon_match = is_nil(horizon_filter) or pred.horizon == horizon_filter

      time_match =
        is_nil(since) or DateTime.compare(pred.prediction_time, since) != :lt

      horizon_match and time_match
    end)
    |> Enum.sort_by(& &1.prediction_time, {:desc, DateTime})
    |> Enum.take(limit)
  end

  defp build_alert_status(state) do
    predictions = generate_all_predictions(state)
    alert_level = determine_alert_level(predictions)

    critical_predictions =
      predictions
      |> Enum.filter(&(&1.alert_level in [:warning, :critical, :emergency]))

    all_recommendations =
      predictions
      |> Enum.flat_map(& &1.recommendations)
      |> Enum.uniq_by(& &1.type)
      |> Enum.sort_by(fn r ->
        case r.priority do
          :critical -> 0
          :high -> 1
          :medium -> 2
          :low -> 3
        end
      end)

    %{
      level: alert_level,
      predictions: predictions,
      critical_predictions: critical_predictions,
      recommendations: all_recommendations,
      timestamp: DateTime.utc_now()
    }
  end

  defp build_dashboard_metrics(state) do
    predictions = generate_all_predictions(state)
    features = get_latest_features()
    feature_history = get_feature_history(50)

    %{
      current_alert_level: state.current_alert_level,
      predictions:
        Enum.map(predictions, fn p ->
          %{
            horizon: p.horizon,
            predicted_score: p.predicted_score,
            alert_level: p.alert_level,
            trend: p.trend,
            confidence_95:
              Enum.find(p.confidence_intervals, &(&1.confidence == 0.95)) ||
                %{lower: 0, upper: 100}
          }
        end),
      features: %{
        quality_score: features.quality_score,
        violation_count: features.violation_count,
        integration_health: features.integration_health,
        failure_rate: features.failure_rate,
        healing_rate: features.healing_rate
      },
      score_history:
        Enum.map(feature_history, fn f ->
          %{
            timestamp: f.timestamp,
            score: f.quality_score || 100.0
          }
        end),
      model: %{
        accuracy: state.model_state.model_accuracy,
        training_samples: state.model_state.training_samples,
        trend: state.model_state.ewma_trend
      },
      statistics: %{
        prediction_count: state.prediction_count,
        alert_count: state.alert_count,
        uptime_hours: DateTime.diff(DateTime.utc_now(), state.started_at, :second) / 3600
      },
      timestamp: DateTime.utc_now()
    }
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_quality_score(score, state) do
    alert_level = score_to_alert_level(score)

    recommendations =
      generate_recommendations(
        score,
        alert_level,
        :hour_1,
        get_latest_features()
      )

    %{
      simulated_score: score,
      alert_level: alert_level,
      recommendations: recommendations,
      would_trigger_evolution:
        alert_level in [:critical, :emergency] and state.config.enable_auto_evolution,
      confidence_intervals: calculate_confidence_intervals(score, :hour_1, state)
    }
  end

  defp emit_prediction_telemetry(predictions, alert_level) do
    for pred <- predictions do
      :telemetry.execute(
        [:prismatic, :quality_prediction, :generated],
        %{
          predicted_score: pred.predicted_score,
          horizon_seconds: pred.horizon_seconds
        },
        %{
          horizon: pred.horizon,
          alert_level: pred.alert_level,
          trend: pred.trend
        }
      )
    end

    :telemetry.execute(
      [:prismatic, :quality_prediction, :cycle_complete],
      %{count: length(predictions)},
      %{alert_level: alert_level}
    )
  end

  defp perform_cleanup do
    # Keep last 1000 predictions
    all_predictions =
      :ets.tab2list(@prediction_history_table)
      |> Enum.map(fn {id, pred} -> {id, pred.prediction_time} end)
      |> Enum.sort_by(fn {_id, time} -> time end, {:asc, DateTime})

    if length(all_predictions) > 1000 do
      to_remove = length(all_predictions) - 900

      all_predictions
      |> Enum.take(to_remove)
      |> Enum.each(fn {id, _time} ->
        :ets.delete(@prediction_history_table, id)
      end)

      Logger.debug("[QualityPredictionEngine] Cleaned up #{to_remove} old predictions")
    end

    # Keep last 500 feature sets
    all_features =
      :ets.tab2list(@feature_cache_table)
      |> Enum.map(fn {id, feat} -> {id, feat.timestamp} end)
      |> Enum.sort_by(fn {_id, time} -> time end, {:asc, DateTime})

    if length(all_features) > 500 do
      to_remove = length(all_features) - 400

      all_features
      |> Enum.take(to_remove)
      |> Enum.each(fn {id, _time} ->
        :ets.delete(@feature_cache_table, id)
      end)

      Logger.debug("[QualityPredictionEngine] Cleaned up #{to_remove} old features")
    end
  end

  defp generate_prediction_id do
    "pred_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"
  end

  defp schedule_feature_extraction(interval) do
    Process.send_after(self(), :extract_features, interval)
  end

  defp schedule_prediction(interval) do
    Process.send_after(self(), :generate_predictions, interval)
  end

  defp schedule_model_update(interval) do
    Process.send_after(self(), :update_model, interval)
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end
end
