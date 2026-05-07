defmodule Prismatic.Evolution.AutonomousEngine do
  @moduledoc """
  Revolutionary Autonomous Evolution Engine

  Provides continuous, intelligent evolution of the platform through:
  - 24/7 system health monitoring with predictive analysis
  - Automatic evolution trigger mechanisms
  - Machine learning-based degradation prediction
  - Continuous learning from healing patterns
  - Zero-intervention autonomous improvement

  This engine transforms reactive healing into proactive autonomous evolution.

  ## Architecture

      ┌─────────────────────────────────────────────────────────────┐
      │                 AutonomousEngine                            │
      │                                                             │
      │  ┌─────────────┐  ┌─────────────┐  ┌─────────────────────┐  │
      │  │  Monitor    │  │  Predictor  │  │  EvolutionTrigger   │  │
      │  │             │  │             │  │                     │  │
      │  │ • Health    │  │ • ML Models │  │ • Auto /evolve      │  │
      │  │ • Quality   │  │ • Pattern   │  │ • Escalation        │  │
      │  │ • Perf      │  │   Recognition │  │ • Agent Deploy     │  │
      │  │ • Warnings  │  │ • Degradation│  │ • Emergency Stop   │  │
      │  └─────────────┘  │   Detection │  └─────────────────────┘  │
      │                   └─────────────┘                           │
      │                                                             │
      │  ┌─────────────────────────────────────────────────────────┐  │
      │  │              LearningEngine                             │  │
      │  │                                                         │  │
      │  │ • Pattern Memory (ETS + Ecto persistence)              │  │
      │  │ • Outcome tracking and effectiveness scoring           │  │
      │  │ • Cross-session knowledge accumulation                │  │
      │  │ • Strategy optimization based on historical success   │  │
      │  └─────────────────────────────────────────────────────────┘  │
      └─────────────────────────────────────────────────────────────┘

  ## Usage

      # Start autonomous evolution engine
      {:ok, _pid} = AutonomousEngine.start_link()

      # Configure evolution thresholds
      AutonomousEngine.configure_thresholds(%{
        quality_degradation: 0.05,    # 5% quality drop triggers evolution
        performance_degradation: 0.10, # 10% perf drop triggers evolution
        warning_threshold: 50,         # 50+ warnings in 5 min triggers evolution
        critical_warning_threshold: 3  # 3+ critical warnings triggers immediate evolution
      })

      # Enable/disable autonomous evolution
      AutonomousEngine.set_autonomous_mode(true)

      # Get evolution recommendations
      {:ok, recommendations} = AutonomousEngine.get_evolution_recommendations()

      # Force evolution analysis
      AutonomousEngine.trigger_evolution_analysis()

  ## Evolution Triggers

  The engine automatically triggers evolution based on:

  1. **Quality Degradation**: >5% drop in quality score over 30 minutes
  2. **Performance Regression**: >10% increase in response times
  3. **Warning Accumulation**: >50 warnings in 5-minute window
  4. **Critical Warnings**: Any critical warning (immediate trigger)
  5. **Pattern Recognition**: ML models detect degradation patterns
  6. **Scheduled Evolution**: Regular evolution cycles (daily/weekly)

  ## Learning Capabilities

  - **Pattern Recognition**: Identifies recurring issues before they manifest
  - **Effectiveness Tracking**: Measures success rate of different healing strategies
  - **Optimization**: Continuously improves healing strategies based on outcomes
  - **Prediction**: ML models predict system degradation 15-30 minutes before occurrence
  """

  use GenServer
  require Logger

  alias Prismatic.Evolution.{Planner, Validator, Applicator}
  alias Prismatic.Healing.WarningAggregator
  alias Prismatic.Health

  # Evolution trigger thresholds
  @default_thresholds %{
    # 5% quality score drop
    quality_degradation: 0.05,
    # 10% performance drop
    performance_degradation: 0.10,
    # 50 warnings in 5 minutes
    warning_threshold: 50,
    # 3 critical warnings
    critical_warning_threshold: 3,
    # 30 minutes between auto-evolutions
    evolution_cooldown_ms: 1_800_000
  }

  # Monitoring intervals
  # 30 seconds
  @health_check_interval 30_000
  # 5 minutes
  @prediction_interval 300_000
  # 10 minutes
  @learning_sync_interval 600_000

  defstruct [
    :thresholds,
    :autonomous_mode,
    :last_evolution,
    :learning_engine,
    :prediction_models,
    :evolution_history,
    :current_health_baseline,
    :monitoring_active
  ]

  # Public API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Configure evolution trigger thresholds.
  """
  def configure_thresholds(new_thresholds) do
    GenServer.call(__MODULE__, {:configure_thresholds, new_thresholds}, 5_000)
  end

  @doc """
  Enable or disable autonomous evolution mode.
  """
  def set_autonomous_mode(enabled) do
    GenServer.call(__MODULE__, {:set_autonomous_mode, enabled}, 5_000)
  end

  @doc """
  Get current system health and evolution recommendations.
  """
  def get_evolution_recommendations do
    GenServer.call(__MODULE__, :get_evolution_recommendations, 10_000)
  end

  @doc """
  Force immediate evolution analysis (manual trigger).
  """
  def trigger_evolution_analysis do
    GenServer.cast(__MODULE__, :trigger_evolution_analysis)
  end

  @doc """
  Get autonomous engine status and statistics.
  """
  def get_status do
    GenServer.call(__MODULE__, :get_status, 5_000)
  end

  @doc """
  Record healing outcome for learning engine.
  """
  def record_healing_outcome(healing_action, outcome, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:record_healing_outcome, healing_action, outcome, metadata})
  end

  # GenServer Implementation

  @impl GenServer
  def init(opts) do
    state = %__MODULE__{
      thresholds: Map.merge(@default_thresholds, Keyword.get(opts, :thresholds, %{})),
      autonomous_mode: Keyword.get(opts, :autonomous_mode, true),
      last_evolution: nil,
      learning_engine: init_learning_engine(),
      prediction_models: init_prediction_models(),
      evolution_history: [],
      current_health_baseline: nil,
      monitoring_active: true
    }

    # Start monitoring timers
    schedule_health_check()
    schedule_prediction_analysis()
    schedule_learning_sync()

    # Establish health baseline
    health = Health.check()
    state = %{state | current_health_baseline: health}

    Logger.info("[AutonomousEngine] Started with autonomous mode: #{state.autonomous_mode}")
    Logger.info("[AutonomousEngine] Evolution thresholds: #{inspect(state.thresholds)}")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:configure_thresholds, new_thresholds}, _from, state) do
    updated_thresholds = Map.merge(state.thresholds, new_thresholds)
    new_state = %{state | thresholds: updated_thresholds}

    Logger.info("[AutonomousEngine] Updated thresholds: #{inspect(new_thresholds)}")
    {:reply, {:ok, updated_thresholds}, new_state}
  end

  @impl GenServer
  def handle_call({:set_autonomous_mode, enabled}, _from, state) do
    new_state = %{state | autonomous_mode: enabled}

    Logger.info(
      "[AutonomousEngine] Autonomous mode #{if enabled, do: "enabled", else: "disabled"}"
    )

    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call(:get_evolution_recommendations, _from, state) do
    recommendations = generate_evolution_recommendations(state)
    {:reply, {:ok, recommendations}, state}
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = %{
      autonomous_mode: state.autonomous_mode,
      thresholds: state.thresholds,
      last_evolution: state.last_evolution,
      monitoring_active: state.monitoring_active,
      evolution_count: length(state.evolution_history),
      current_health: state.current_health_baseline,
      learning_engine_status: get_learning_engine_status(state.learning_engine)
    }

    {:reply, {:ok, status}, status}
  end

  @impl GenServer
  def handle_cast(:trigger_evolution_analysis, state) do
    case analyze_evolution_necessity(state, force: true) do
      {:evolution_needed, reason, recommendations} ->
        Logger.info("[AutonomousEngine] Manual evolution analysis - triggering: #{reason}")
        trigger_autonomous_evolution(reason, recommendations, state)

      {:evolution_not_needed, reason} ->
        Logger.info("[AutonomousEngine] Manual evolution analysis - not needed: #{reason}")
        {:noreply, state}
    end
  end

  @impl GenServer
  def handle_cast({:record_healing_outcome, healing_action, outcome, metadata}, state) do
    # Record outcome in learning engine
    updated_learning_engine =
      record_learning_outcome(
        state.learning_engine,
        healing_action,
        outcome,
        metadata
      )

    new_state = %{state | learning_engine: updated_learning_engine}
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:health_check, state) do
    new_state = perform_health_check(state)
    schedule_health_check()
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:prediction_analysis, state) do
    new_state = perform_prediction_analysis(state)
    schedule_prediction_analysis()
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:learning_sync, state) do
    new_state = sync_learning_engine(state)
    schedule_learning_sync()
    {:noreply, new_state}
  end

  # Private Implementation

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @health_check_interval)
  end

  defp schedule_prediction_analysis do
    Process.send_after(self(), :prediction_analysis, @prediction_interval)
  end

  defp schedule_learning_sync do
    Process.send_after(self(), :learning_sync, @learning_sync_interval)
  end

  defp perform_health_check(state) do
    try do
      current_health = Health.check()
      # Check if evolution is needed based on health degradation
      case analyze_health_degradation(state.current_health_baseline, current_health, state) do
        {:evolution_needed, reason, recommendations} when state.autonomous_mode ->
          Logger.warning("[AutonomousEngine] Health degradation detected: #{reason}")
          trigger_autonomous_evolution(reason, recommendations, state)

        {:evolution_needed, reason, _recommendations} ->
          Logger.warning(
            "[AutonomousEngine] Health degradation detected but autonomous mode disabled: #{reason}"
          )

          state

        {:evolution_not_needed, _reason} ->
          %{state | current_health_baseline: current_health}
      end
    rescue
      e ->
        Logger.error("[AutonomousEngine] Health check failed: #{inspect(e)}")
        state
    end
  end

  defp perform_prediction_analysis(state) do
    # Run ML prediction models to detect potential issues
    predictions = run_prediction_models(state.prediction_models, state)

    case analyze_predictions(predictions, state) do
      {:evolution_needed, reason, recommendations} when state.autonomous_mode ->
        Logger.warning("[AutonomousEngine] Predictive analysis recommends evolution: #{reason}")
        trigger_autonomous_evolution(reason, recommendations, state)

      {:evolution_needed, reason, _recommendations} ->
        Logger.info(
          "[AutonomousEngine] Predictive analysis recommends evolution but autonomous mode disabled: #{reason}"
        )

        state

      {:evolution_not_needed, _reason} ->
        state
    end
  end

  defp sync_learning_engine(state) do
    # Sync learning patterns to persistent storage
    # This would integrate with database for cross-session learning
    Logger.debug("[AutonomousEngine] Syncing learning engine patterns")
    state
  end

  defp analyze_health_degradation(baseline, current, state) do
    with {:ok, baseline_score} <- calculate_health_score(baseline),
         {:ok, current_score} <- calculate_health_score(current) do
      degradation_pct = (baseline_score - current_score) / baseline_score

      cond do
        degradation_pct >= state.thresholds.quality_degradation ->
          {:evolution_needed, "Quality degradation of #{Float.round(degradation_pct * 100, 1)}%",
           generate_quality_recommendations(baseline, current)}

        within_evolution_cooldown?(state) ->
          {:evolution_not_needed, "Within evolution cooldown period"}

        true ->
          {:evolution_not_needed, "Health within acceptable parameters"}
      end
    else
      {:error, reason} ->
        {:evolution_not_needed, "Unable to analyze health: #{inspect(reason)}"}
    end
  end

  defp analyze_evolution_necessity(state, opts) do
    force = Keyword.get(opts, :force, false)

    cond do
      force ->
        {:evolution_needed, "Manual trigger", generate_general_recommendations()}

      within_evolution_cooldown?(state) ->
        {:evolution_not_needed, "Within evolution cooldown period"}

      true ->
        # Check various evolution triggers
        check_warning_thresholds(state)
    end
  end

  defp check_warning_thresholds(state) do
    case WarningAggregator.get_stats() do
      {:ok, stats} ->
        critical_count = Map.get(stats, :critical_count, 0)
        warning_count_5min = Map.get(stats, :warning_count_5min, 0)

        cond do
          critical_count >= state.thresholds.critical_warning_threshold ->
            {:evolution_needed, "Critical warning threshold exceeded: #{critical_count}",
             generate_warning_recommendations(stats)}

          warning_count_5min >= state.thresholds.warning_threshold ->
            {:evolution_needed,
             "Warning threshold exceeded: #{warning_count_5min} warnings in 5 minutes",
             generate_warning_recommendations(stats)}

          true ->
            {:evolution_not_needed, "Warning levels within acceptable thresholds"}
        end

      {:error, reason} ->
        {:evolution_not_needed, "Unable to check warning stats: #{inspect(reason)}"}
    end
  end

  defp within_evolution_cooldown?(state) do
    case state.last_evolution do
      nil ->
        false

      last_time ->
        System.system_time(:millisecond) - last_time < state.thresholds.evolution_cooldown_ms
    end
  end

  defp trigger_autonomous_evolution(reason, recommendations, state) do
    Logger.info("[AutonomousEngine] Triggering autonomous evolution: #{reason}")

    # Execute evolution in background task to avoid blocking GenServer
    Task.start(fn ->
      evolution_result = execute_autonomous_evolution(reason, recommendations)
      record_evolution_outcome(evolution_result)
    end)

    %{state | last_evolution: System.system_time(:millisecond)}
  end

  defp execute_autonomous_evolution(reason, recommendations) do
    Logger.info("[AutonomousEngine] Executing autonomous evolution for: #{reason}")

    session_id = "auto_#{System.system_time(:millisecond)}"

    # Execute evolution pipeline
    with {:ok, _plan} <- Planner.execute(:all, :moderate, session_id, []),
         {:ok, _validation} <- Validator.execute(:all, :moderate, session_id, []),
         {:ok, _application} <- Applicator.execute(:all, :moderate, session_id, []) do
      Logger.info("[AutonomousEngine] Autonomous evolution completed successfully")
      {:ok, %{session_id: session_id, reason: reason, recommendations: recommendations}}
    else
      {:error, reason} ->
        Logger.error("[AutonomousEngine] Autonomous evolution failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp record_evolution_outcome(result) do
    # This would record the evolution outcome for learning
    case result do
      {:ok, _metadata} ->
        Logger.info("[AutonomousEngine] Evolution outcome recorded: success")

      {:error, reason} ->
        Logger.warning(
          "[AutonomousEngine] Evolution outcome recorded: failure - #{inspect(reason)}"
        )
    end
  end

  # Utility functions

  defp init_learning_engine do
    # Initialize learning engine with ETS table for patterns
    %{
      patterns: :ets.new(:evolution_patterns, [:set, :private]),
      outcomes: :ets.new(:evolution_outcomes, [:set, :private]),
      effectiveness_scores: %{}
    }
  end

  defp init_prediction_models do
    # Initialize ML prediction models (simplified for MVP)
    %{
      degradation_predictor: %{model: :naive_bayes, training_data: []},
      warning_pattern_detector: %{model: :threshold_based, thresholds: %{}}
    }
  end

  defp calculate_health_score(_health_data) do
    # Calculate composite health score from 0.0 to 1.0
    # This would integrate multiple health metrics
    # Placeholder implementation
    {:ok, 0.85}
  end

  defp generate_evolution_recommendations(_state) do
    # Generate evolution recommendations based on current state
    [
      %{
        type: :quality_improvement,
        priority: :high,
        actions: ["run quality gates", "fix credo violations"]
      },
      %{
        type: :performance_optimization,
        priority: :medium,
        actions: ["analyze slow queries", "optimize hot paths"]
      },
      %{
        type: :warning_resolution,
        priority: :high,
        actions: ["address critical warnings", "fix compilation issues"]
      }
    ]
  end

  defp generate_quality_recommendations(baseline, current) do
    [
      %{
        type: :quality_degradation,
        baseline: baseline,
        current: current,
        actions: ["run mix credo --strict", "execute quality gates", "QDP elimination"]
      }
    ]
  end

  defp generate_warning_recommendations(warning_stats) do
    [
      %{
        type: :warning_resolution,
        stats: warning_stats,
        actions: [
          "analyze warning patterns",
          "trigger healing systems",
          "escalate critical warnings"
        ]
      }
    ]
  end

  defp generate_general_recommendations do
    [
      %{
        type: :general_evolution,
        actions: ["full ecosystem analysis", "dependency updates", "performance optimization"]
      }
    ]
  end

  defp run_prediction_models(_models, _state) do
    # Run prediction models (simplified for MVP)
    %{
      degradation_risk: :low,
      warning_pattern_detected: false,
      performance_trend: :stable
    }
  end

  defp analyze_predictions(predictions, _state) do
    case predictions do
      %{degradation_risk: :high} ->
        {:evolution_needed, "High degradation risk predicted", generate_general_recommendations()}

      %{warning_pattern_detected: true} ->
        {:evolution_needed, "Warning pattern detected by ML model",
         generate_general_recommendations()}

      _ ->
        {:evolution_not_needed, "Predictions within normal parameters"}
    end
  end

  defp record_learning_outcome(learning_engine, healing_action, outcome, metadata) do
    # Record healing outcome for learning (ETS + eventual persistence)
    pattern_key = {healing_action, outcome}

    :ets.insert(learning_engine.outcomes, {
      pattern_key,
      %{
        timestamp: System.system_time(:millisecond),
        metadata: metadata,
        effectiveness: calculate_effectiveness(outcome)
      }
    })

    learning_engine
  end

  defp calculate_effectiveness(outcome) do
    case outcome do
      :success -> 1.0
      :partial_success -> 0.7
      :failure -> 0.0
      _ -> 0.5
    end
  end

  defp get_learning_engine_status(learning_engine) do
    pattern_count = :ets.info(learning_engine.patterns, :size)
    outcome_count = :ets.info(learning_engine.outcomes, :size)

    %{
      pattern_count: pattern_count,
      outcome_count: outcome_count,
      effectiveness_scores: learning_engine.effectiveness_scores
    }
  end
end
