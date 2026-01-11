defmodule PrismaticNabla.DarkOpsMode do
  @moduledoc """
  Dark Ops Mode Manager - Orchestrates structural crisis detection and response.

  Dark Ops is an operational mode (not a feature) that activates when the
  system detects ∇∞ (nabla-infinity) states where conventional optimization
  fails. This module manages mode activation, monitoring, and intervention
  coordination.

  ## Operating Regimes

  | Regime | Symbol | Characteristics | Mode |
  |--------|--------|-----------------|------|
  | Optimizable | ∇f | Local causes, predictable impact | Normal |
  | Singular | ∇∞ | Structural causes, chaotic response | Dark Ops |

  ## Mode States

  - **:inactive** - Normal operation, monitoring only
  - **:monitoring** - Elevated alertness, pre-crisis indicators detected
  - **:active** - Full Dark Ops mode, ∇∞ confirmed
  - **:intervention** - Active crisis intervention in progress
  - **:recovery** - Post-crisis stabilization

  ## Usage

      # Start monitoring
      {:ok, state} = DarkOpsMode.start()

      # Analyze and potentially activate
      {:ok, state} = DarkOpsMode.analyze_and_update(input, context)

      # Check current mode
      :active = DarkOpsMode.current_mode(state)

      # Manual activation for known crisis
      {:ok, state} = DarkOpsMode.activate(state, :critical)

  """

  alias PrismaticNabla.Connectors.DarkOpsConnector
  alias PrismaticNabla.Core.ConvergenceDetector

  require Logger

  @type mode :: :inactive | :monitoring | :active | :intervention | :recovery
  @type attractor_class :: :stable | :chaotic | :critical | :unknown

  @type state :: %{
          mode: mode(),
          attractor_class: attractor_class(),
          activation_time: DateTime.t() | nil,
          analysis_history: [analysis_snapshot()],
          intervention_count: non_neg_integer(),
          recovery_progress: float(),
          config: config()
        }

  @type analysis_snapshot :: %{
          timestamp: DateTime.t(),
          attractor_class: attractor_class(),
          nabla_infinity: boolean(),
          confidence: float(),
          indicators: map()
        }

  @type config :: %{
          auto_activate: boolean(),
          monitoring_interval: non_neg_integer(),
          history_limit: non_neg_integer(),
          recovery_threshold: float()
        }

  @default_config %{
    auto_activate: true,
    monitoring_interval: 60_000,
    history_limit: 100,
    recovery_threshold: 0.85
  }

  # ===========================================================================
  # Public API - State Management
  # ===========================================================================

  @doc """
  Initializes Dark Ops Mode in inactive state.
  """
  @spec start(keyword()) :: {:ok, state()}
  def start(opts \\ []) do
    config = build_config(opts)

    state = %{
      mode: :inactive,
      attractor_class: :unknown,
      activation_time: nil,
      analysis_history: [],
      intervention_count: 0,
      recovery_progress: 0.0,
      config: config
    }

    {:ok, state}
  end

  @doc """
  Returns the current operational mode.
  """
  @spec current_mode(state()) :: mode()
  def current_mode(%{mode: mode}), do: mode

  @doc """
  Checks if Dark Ops mode is active.
  """
  @spec active?(state()) :: boolean()
  def active?(%{mode: mode}) when mode in [:active, :intervention], do: true
  def active?(_), do: false

  @doc """
  Checks if system is in ∇∞ state based on current analysis.
  """
  @spec nabla_infinity?(state()) :: boolean()
  def nabla_infinity?(%{attractor_class: class}) when class in [:chaotic, :critical], do: true
  def nabla_infinity?(_), do: false

  # ===========================================================================
  # Public API - Analysis and Updates
  # ===========================================================================

  @doc """
  Analyzes input and updates mode state based on results.

  This is the primary entry point for Dark Ops monitoring. It:
  1. Runs full Dark Ops analysis via connectors
  2. Updates attractor class
  3. Records analysis in history
  4. Potentially triggers mode transition
  """
  @spec analyze_and_update(state(), term(), map()) :: {:ok, state()} | {:error, term()}
  def analyze_and_update(state, input, context \\ %{}) do
    with {:ok, analysis} <- DarkOpsConnector.analyze(input, context) do
      snapshot = create_snapshot(analysis)
      updated_history = [snapshot | Enum.take(state.analysis_history, state.config.history_limit - 1)]

      new_state = %{state |
        attractor_class: analysis.attractor_class,
        analysis_history: updated_history
      }

      # Determine mode transition
      new_state = maybe_transition_mode(new_state, analysis)

      {:ok, new_state}
    end
  end

  @doc """
  Manually activates Dark Ops mode.

  Use when external signals indicate crisis but analysis hasn't detected it,
  or when immediate intervention is required.
  """
  @spec activate(state(), attractor_class()) :: {:ok, state()}
  def activate(state, attractor_class \\ :critical) do
    Logger.warning("[DarkOps] Manual activation with attractor class: #{attractor_class}")

    new_state = %{state |
      mode: :active,
      attractor_class: attractor_class,
      activation_time: DateTime.utc_now()
    }

    {:ok, new_state}
  end

  @doc """
  Transitions to intervention mode when active intervention begins.
  """
  @spec begin_intervention(state()) :: {:ok, state()}
  def begin_intervention(%{mode: :active} = state) do
    Logger.warning("[DarkOps] Beginning intervention")

    new_state = %{state |
      mode: :intervention,
      intervention_count: state.intervention_count + 1
    }

    {:ok, new_state}
  end

  def begin_intervention(state) do
    Logger.warning("[DarkOps] Cannot begin intervention - mode is #{state.mode}, not :active")
    {:ok, state}
  end

  @doc """
  Transitions to recovery mode after intervention.
  """
  @spec begin_recovery(state()) :: {:ok, state()}
  def begin_recovery(%{mode: :intervention} = state) do
    Logger.info("[DarkOps] Beginning recovery phase")

    new_state = %{state |
      mode: :recovery,
      recovery_progress: 0.0
    }

    {:ok, new_state}
  end

  def begin_recovery(state), do: {:ok, state}

  @doc """
  Updates recovery progress. When threshold reached, transitions to inactive.
  """
  @spec update_recovery(state(), float()) :: {:ok, state()}
  def update_recovery(%{mode: :recovery} = state, progress) when progress >= 0.0 and progress <= 1.0 do
    new_state = %{state | recovery_progress: progress}

    if progress >= state.config.recovery_threshold do
      Logger.info("[DarkOps] Recovery complete, returning to inactive mode")
      {:ok, %{new_state | mode: :inactive, activation_time: nil}}
    else
      {:ok, new_state}
    end
  end

  def update_recovery(state, _), do: {:ok, state}

  @doc """
  Deactivates Dark Ops mode and returns to inactive state.

  Only use when confident crisis has passed.
  """
  @spec deactivate(state()) :: {:ok, state()}
  def deactivate(state) do
    Logger.info("[DarkOps] Manual deactivation")

    new_state = %{state |
      mode: :inactive,
      activation_time: nil,
      recovery_progress: 0.0
    }

    {:ok, new_state}
  end

  # ===========================================================================
  # Public API - Analysis Queries
  # ===========================================================================

  @doc """
  Returns the most recent analysis snapshot.
  """
  @spec latest_analysis(state()) :: analysis_snapshot() | nil
  def latest_analysis(%{analysis_history: [latest | _]}), do: latest
  def latest_analysis(_), do: nil

  @doc """
  Returns trend analysis over recent history.
  """
  @spec trend_analysis(state()) :: map()
  def trend_analysis(%{analysis_history: history}) when length(history) < 3 do
    %{trend: :insufficient_data, samples: length(history)}
  end

  def trend_analysis(%{analysis_history: history}) do
    recent = Enum.take(history, 10)

    nabla_infinity_count = Enum.count(recent, & &1.nabla_infinity)
    avg_confidence = Enum.sum(Enum.map(recent, & &1.confidence)) / length(recent)

    attractor_distribution =
      recent
      |> Enum.map(& &1.attractor_class)
      |> Enum.frequencies()

    trend =
      cond do
        nabla_infinity_count >= 7 -> :deteriorating
        nabla_infinity_count >= 4 -> :unstable
        nabla_infinity_count >= 2 -> :concerning
        true -> :stable
      end

    %{
      trend: trend,
      samples: length(recent),
      nabla_infinity_ratio: nabla_infinity_count / length(recent),
      average_confidence: Float.round(avg_confidence, 4),
      attractor_distribution: attractor_distribution
    }
  end

  @doc """
  Returns duration in current mode.
  """
  @spec mode_duration(state()) :: non_neg_integer() | nil
  def mode_duration(%{activation_time: nil}), do: nil

  def mode_duration(%{activation_time: activation_time}) do
    DateTime.diff(DateTime.utc_now(), activation_time, :second)
  end

  @doc """
  Generates a status report for the current state.
  """
  @spec status_report(state()) :: map()
  def status_report(state) do
    %{
      mode: state.mode,
      active: active?(state),
      attractor_class: state.attractor_class,
      nabla_infinity: nabla_infinity?(state),
      mode_duration_seconds: mode_duration(state),
      intervention_count: state.intervention_count,
      recovery_progress: state.recovery_progress,
      trend: trend_analysis(state),
      latest_analysis: latest_analysis(state),
      history_size: length(state.analysis_history)
    }
  end

  # ===========================================================================
  # Private
  # ===========================================================================

  defp build_config(opts) do
    %{
      auto_activate: Keyword.get(opts, :auto_activate, @default_config.auto_activate),
      monitoring_interval: Keyword.get(opts, :monitoring_interval, @default_config.monitoring_interval),
      history_limit: Keyword.get(opts, :history_limit, @default_config.history_limit),
      recovery_threshold: Keyword.get(opts, :recovery_threshold, @default_config.recovery_threshold)
    }
  end

  defp create_snapshot(analysis) do
    %{
      timestamp: DateTime.utc_now(),
      attractor_class: analysis.attractor_class,
      nabla_infinity: analysis.nabla_infinity_detected,
      confidence: analysis.confidence,
      indicators: %{
        contradiction_density: analysis.contradiction_density,
        paradox_count: analysis.paradox_count,
        crisis_pattern_count: length(analysis.crisis_patterns)
      }
    }
  end

  defp maybe_transition_mode(state, analysis) do
    case {state.mode, DarkOpsConnector.should_activate?(analysis)} do
      # From inactive
      {:inactive, {:activate, class}} when state.config.auto_activate ->
        Logger.warning("[DarkOps] Auto-activating: attractor class #{class}")
        %{state | mode: :active, activation_time: DateTime.utc_now()}

      {:inactive, {:monitor, _class}} ->
        %{state | mode: :monitoring}

      # From monitoring
      {:monitoring, {:activate, class}} when state.config.auto_activate ->
        Logger.warning("[DarkOps] Escalating from monitoring to active: #{class}")
        %{state | mode: :active, activation_time: DateTime.utc_now()}

      {:monitoring, :stable} ->
        %{state | mode: :inactive}

      # From active - don't auto-deactivate, require manual recovery
      {:active, :stable} ->
        Logger.info("[DarkOps] Stable state detected but remaining active - manual recovery required")
        state

      # From recovery - check if stable enough to complete
      {:recovery, :stable} ->
        current_progress = state.recovery_progress
        new_progress = min(1.0, current_progress + 0.1)
        %{state | recovery_progress: new_progress}

      {:recovery, {:monitor, _}} ->
        # Slight regression during recovery
        %{state | recovery_progress: max(0.0, state.recovery_progress - 0.05)}

      {:recovery, {:activate, _}} ->
        # Crisis returning during recovery
        Logger.warning("[DarkOps] Crisis returning during recovery - re-activating")
        %{state | mode: :active, recovery_progress: 0.0}

      # Default - no transition
      _ ->
        state
    end
  end
end
