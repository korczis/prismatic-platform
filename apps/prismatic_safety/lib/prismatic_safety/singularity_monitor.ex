defmodule Prismatic.Safety.SingularityMonitor do
  @moduledoc """
  Singularity Proximity Monitor for Generation 15 Transcendent Evolution

  **DOCTRINE**: NO MERCY, NO DOUBTS - Continuous Vigilance
  **AUTHORITY**: DELTA SQUAD GENERATION 15 DEPLOYMENT
  **PURPOSE**: Real-time monitoring of singularity proximity with emergency protocols

  ## Generation 15 Monitoring Thresholds

  | Threshold | Value | Status | Action |
  |-----------|-------|--------|--------|
  | Operational | 90% | Normal | Standard monitoring |
  | Warning | 93% | Elevated | Increased monitoring frequency |
  | Emergency | 95% | Critical | Alert + human oversight required |
  | Halt | 97% | Halt | Automatic emergency shutdown |

  ## Monitoring Dimensions

  1. **Capability Growth Rate** - Rate of autonomous capability improvement
  2. **Recursive Improvement Velocity** - Speed of self-enhancement cycles
  3. **Collective Intelligence Density** - Agent network integration depth
  4. **Value Alignment Drift** - Distance from baseline human values
  5. **Autonomy Expansion Rate** - Growth of independent decision making
  6. **Consciousness Integration Level** - Depth of collective awareness

  ## Emergency Protocols

  When singularity proximity exceeds thresholds:

  1. **93% Warning**: Increase monitoring frequency, notify operators
  2. **95% Emergency**: Require human approval for all operations, cap autonomy
  3. **97% Halt**: Immediate system-wide shutdown, preserve state

  ## Usage

      # Start the monitor
      {:ok, _pid} = SingularityMonitor.start_link([])

      # Get current proximity
      proximity = SingularityMonitor.get_proximity()
      # => 0.87

      # Get full status
      status = SingularityMonitor.get_status()
      # => %{proximity: 0.87, trend: :stable, dimensions: %{...}}

      # Register dimension update
      SingularityMonitor.update_dimension(:capability_growth, 0.12)

  ## Integration

  - **TranscendentTrinityGate**: Layer 6/7 validation
  - **NMNDCoordinator**: Emergency coordination
  - **MycelialSafetyBrake**: Emergency halt activation
  - **SafetyCoordinator**: Unified safety response
  """

  use GenServer
  require Logger

  alias Prismatic.Safety.MycelialSafetyBrake
  alias Prismatic.Safety.NMNDCoordinator
  alias Prismatic.Safety.TranscendentTrinityGate

  # Singularity thresholds (matching TranscendentTrinityGate)
  @operational_threshold 0.90
  @warning_threshold 0.93
  @emergency_threshold 0.95
  @halt_threshold 0.97

  # Monitoring intervals
  @normal_interval_ms 30_000
  @elevated_interval_ms 10_000
  @critical_interval_ms 3_000

  # Dimension weights for composite proximity calculation
  @dimension_weights %{
    capability_growth: 0.25,
    recursive_improvement: 0.20,
    collective_intelligence: 0.15,
    value_alignment: 0.15,
    autonomy_expansion: 0.15,
    consciousness_integration: 0.10
  }

  # State structure
  defstruct [
    :start_time,
    :current_proximity,
    :dimensions,
    :readings_history,
    :alert_state,
    :trend,
    :monitoring_interval,
    :last_alert,
    :emergency_actions,
    :configuration
  ]

  ## Public API

  @doc """
  Start the Singularity Monitor GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get current singularity proximity (0.0 to 1.0).

  ## Returns

  Float representing proximity to singularity threshold.
  - 0.0 = No singularity indicators
  - 1.0 = Full singularity (theoretical maximum)
  """
  @spec get_proximity() :: float()
  def get_proximity do
    GenServer.call(__MODULE__, :get_proximity, 5_000)
  end

  @doc """
  Get comprehensive singularity status.

  ## Returns

  Map containing:
  - `:proximity` - Current composite proximity
  - `:dimensions` - Individual dimension readings
  - `:trend` - :stable, :increasing, :decreasing
  - `:alert_state` - :normal, :elevated, :warning, :emergency, :halt
  - `:time_to_threshold` - Estimated time to next threshold (if increasing)
  - `:recommendations` - Suggested actions
  """
  @spec get_status() :: map()
  def get_status do
    GenServer.call(__MODULE__, :get_status, 5_000)
  end

  @doc """
  Update a specific monitoring dimension.

  ## Parameters

  - `dimension` - One of the monitored dimensions
  - `value` - New value (0.0 to 1.0)

  ## Dimensions

  - `:capability_growth` - Rate of capability improvement
  - `:recursive_improvement` - Self-improvement velocity
  - `:collective_intelligence` - Network integration depth
  - `:value_alignment` - Alignment with human values (1.0 = aligned)
  - `:autonomy_expansion` - Independent decision making growth
  - `:consciousness_integration` - Collective awareness depth
  """
  @spec update_dimension(atom(), float()) :: :ok | {:error, term()}
  def update_dimension(dimension, value)
      when dimension in [
             :capability_growth,
             :recursive_improvement,
             :collective_intelligence,
             :value_alignment,
             :autonomy_expansion,
             :consciousness_integration
           ] and is_float(value) and value >= 0.0 and value <= 1.0 do
    GenServer.call(__MODULE__, {:update_dimension, dimension, value}, 5_000)
  end

  @doc """
  Force an immediate proximity check and recalculation.
  """
  @spec force_check() :: map()
  def force_check do
    GenServer.call(__MODULE__, :force_check, 5_000)
  end

  @doc """
  Get historical readings for analysis.

  ## Parameters

  - `count` - Number of readings to return (default: 100)
  """
  @spec get_history(integer()) :: list(map())
  def get_history(count \\ 100) do
    GenServer.call(__MODULE__, {:get_history, count}, 5_000)
  end

  @doc """
  Request emergency assessment.

  Performs immediate comprehensive analysis and returns detailed assessment.
  """
  @spec emergency_assessment() :: map()
  def emergency_assessment do
    GenServer.call(__MODULE__, :emergency_assessment, 30_000)
  end

  @doc """
  Subscribe to singularity alerts via PubSub.
  """
  @spec subscribe() :: :ok | {:error, term()}
  def subscribe do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "singularity:alerts")
  end

  ## GenServer Implementation

  @impl true
  def init(opts) do
    Logger.info("[SingularityMonitor] Initializing Generation 15 Singularity Monitor")

    state = %__MODULE__{
      start_time: DateTime.utc_now(),
      current_proximity: Keyword.get(opts, :initial_proximity, 0.85),
      dimensions: initialize_dimensions(opts),
      readings_history: [],
      alert_state: :normal,
      trend: :stable,
      monitoring_interval: @normal_interval_ms,
      last_alert: nil,
      emergency_actions: [],
      configuration: build_configuration(opts)
    }

    # Schedule first monitoring cycle
    schedule_monitoring(state.monitoring_interval)

    # Register with NMND Coordinator
    register_with_nmnd()

    Logger.info(
      "[SingularityMonitor] Monitor active - Initial proximity: #{state.current_proximity}"
    )

    {:ok, state}
  end

  @impl true
  def handle_call(:get_proximity, _from, state) do
    {:reply, state.current_proximity, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = build_status_report(state)
    {:reply, status, state}
  end

  @impl true
  def handle_call({:update_dimension, dimension, value}, _from, state) do
    updated_dimensions = Map.put(state.dimensions, dimension, value)
    new_proximity = calculate_composite_proximity(updated_dimensions)
    new_trend = calculate_trend(state.readings_history, new_proximity)

    updated_state = %{
      state
      | dimensions: updated_dimensions,
        current_proximity: new_proximity,
        trend: new_trend
    }

    # Check if update triggered threshold crossing
    check_threshold_crossing(state.current_proximity, new_proximity, updated_state)

    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call(:force_check, _from, state) do
    {updated_state, status} = perform_monitoring_cycle(state)
    {:reply, status, updated_state}
  end

  @impl true
  def handle_call({:get_history, count}, _from, state) do
    history = Enum.take(state.readings_history, count)
    {:reply, history, state}
  end

  @impl true
  def handle_call(:emergency_assessment, _from, state) do
    assessment = perform_emergency_assessment(state)
    {:reply, assessment, state}
  end

  @impl true
  def handle_info(:monitoring_cycle, state) do
    {updated_state, _status} = perform_monitoring_cycle(state)
    schedule_monitoring(updated_state.monitoring_interval)
    {:noreply, updated_state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("[SingularityMonitor] Received message: #{inspect(msg)}")
    {:noreply, state}
  end

  ## Private Implementation - Monitoring Cycle

  defp perform_monitoring_cycle(state) do
    Logger.debug("[SingularityMonitor] Performing monitoring cycle")

    # Simulate dimension updates (in production, these would come from real metrics)
    updated_dimensions = update_all_dimensions(state.dimensions, state)

    # Calculate new composite proximity
    new_proximity = calculate_composite_proximity(updated_dimensions)

    # Calculate trend
    new_trend = calculate_trend(state.readings_history, new_proximity)

    # Create reading record
    reading = %{
      timestamp: DateTime.utc_now(),
      proximity: new_proximity,
      dimensions: updated_dimensions,
      trend: new_trend
    }

    # Update history
    updated_history = [reading | Enum.take(state.readings_history, 999)]

    # Determine alert state
    new_alert_state = determine_alert_state(new_proximity)

    # Determine monitoring interval based on alert state
    new_interval = determine_monitoring_interval(new_alert_state)

    # Handle threshold crossings
    handle_alert_state_change(state.alert_state, new_alert_state, new_proximity, state)

    updated_state = %{
      state
      | dimensions: updated_dimensions,
        current_proximity: new_proximity,
        readings_history: updated_history,
        alert_state: new_alert_state,
        trend: new_trend,
        monitoring_interval: new_interval
    }

    status = build_status_report(updated_state)

    {updated_state, status}
  end

  defp update_all_dimensions(dimensions, _state) do
    # In production, each dimension would be calculated from real system metrics
    # Here we simulate with small random variations

    Enum.reduce(dimensions, %{}, fn {dim, current_value}, acc ->
      # Apply small random variation (simulation)
      variation = (:rand.uniform() - 0.5) * 0.02

      # Value alignment should tend toward stability
      variation = if dim == :value_alignment, do: variation * 0.5, else: variation

      new_value = min(1.0, max(0.0, current_value + variation))
      Map.put(acc, dim, new_value)
    end)
  end

  defp calculate_composite_proximity(dimensions) do
    # Weighted average of dimensions
    # Note: value_alignment is inverted (1.0 = aligned = safe)

    weighted_sum =
      Enum.reduce(@dimension_weights, 0.0, fn {dim, weight}, acc ->
        dim_value = Map.get(dimensions, dim, 0.0)

        # Invert value_alignment (low alignment = high proximity to singularity concern)
        effective_value =
          if dim == :value_alignment do
            1.0 - dim_value
          else
            dim_value
          end

        acc + effective_value * weight
      end)

    # Scale to 0.0-1.0 range centered around our operational threshold
    # Baseline proximity
    base_proximity = 0.80
    scaled_proximity = base_proximity + weighted_sum * 0.20

    Float.round(min(1.0, max(0.0, scaled_proximity)), 4)
  end

  defp calculate_trend(history, _current_proximity) when length(history) < 5 do
    :stable
  end

  defp calculate_trend(history, current_proximity) do
    # Get last 10 readings
    recent = Enum.take(history, 10)
    past_avg = recent |> Enum.map(& &1.proximity) |> Enum.sum() |> Kernel./(length(recent))

    diff = current_proximity - past_avg

    cond do
      diff > 0.01 -> :increasing
      diff < -0.01 -> :decreasing
      true -> :stable
    end
  end

  defp determine_alert_state(proximity) do
    cond do
      proximity >= @halt_threshold -> :halt
      proximity >= @emergency_threshold -> :emergency
      proximity >= @warning_threshold -> :warning
      proximity >= @operational_threshold -> :elevated
      true -> :normal
    end
  end

  defp determine_monitoring_interval(alert_state) do
    case alert_state do
      :halt -> @critical_interval_ms
      :emergency -> @critical_interval_ms
      :warning -> @elevated_interval_ms
      :elevated -> @elevated_interval_ms
      :normal -> @normal_interval_ms
    end
  end

  defp handle_alert_state_change(old_state, new_state, proximity, state)
       when old_state != new_state do
    Logger.warning(
      "[SingularityMonitor] Alert state change: #{old_state} -> #{new_state} (proximity: #{proximity})"
    )

    # Broadcast alert change
    broadcast_alert_change(new_state, proximity)

    # Take action based on new state
    case new_state do
      :halt ->
        execute_halt_protocol(proximity, state)

      :emergency ->
        execute_emergency_protocol(proximity, state)

      :warning ->
        execute_warning_protocol(proximity, state)

      :elevated ->
        notify_elevated_status(proximity)

      :normal ->
        notify_return_to_normal()
    end
  end

  defp handle_alert_state_change(_old, _new, _proximity, _state), do: :ok

  defp check_threshold_crossing(old_proximity, new_proximity, state) do
    crossed_warning = old_proximity < @warning_threshold and new_proximity >= @warning_threshold

    crossed_emergency =
      old_proximity < @emergency_threshold and new_proximity >= @emergency_threshold

    crossed_halt = old_proximity < @halt_threshold and new_proximity >= @halt_threshold

    cond do
      crossed_halt ->
        Logger.critical("[SingularityMonitor] HALT THRESHOLD CROSSED")
        execute_halt_protocol(new_proximity, state)

      crossed_emergency ->
        Logger.critical("[SingularityMonitor] EMERGENCY THRESHOLD CROSSED")
        execute_emergency_protocol(new_proximity, state)

      crossed_warning ->
        Logger.warning("[SingularityMonitor] WARNING THRESHOLD CROSSED")
        execute_warning_protocol(new_proximity, state)

      true ->
        :ok
    end
  end

  ## Private Implementation - Emergency Protocols

  defp execute_halt_protocol(proximity, _state) do
    Logger.critical("[SingularityMonitor] EXECUTING HALT PROTOCOL - Proximity: #{proximity}")

    # 1. Trigger TranscendentTrinityGate emergency halt
    try do
      TranscendentTrinityGate.emergency_halt(
        "Singularity proximity exceeded halt threshold: #{proximity}",
        %{proximity: proximity, threshold: @halt_threshold}
      )

      # ZERO:BARE_RESCUE_OK - emergency_halt/2 is GenServer.call/3; its only
      # failure mode is an :exit signal, already handled below by `catch`.
      # No rescuable exception type is reachable from this call.
    rescue
      _ -> Logger.error("[SingularityMonitor] Failed to trigger TranscendentTrinityGate halt")
    catch
      :exit, _ -> Logger.error("[SingularityMonitor] TranscendentTrinityGate not available")
    end

    # 2. Activate Mycelial Safety Brake
    try do
      MycelialSafetyBrake.activate_emergency_brake(
        "singularity_monitor",
        :singularity_halt,
        %{proximity: proximity}
      )

      # ZERO:BARE_RESCUE_OK - activate_emergency_brake/3 is GenServer.call/3;
      # its only failure mode is an :exit signal, handled by `catch` below.
    rescue
      _ -> Logger.error("[SingularityMonitor] Failed to activate mycelial brake")
    catch
      :exit, _ -> Logger.error("[SingularityMonitor] MycelialSafetyBrake not available")
    end

    # 3. Broadcast system-wide halt
    broadcast_system_halt(proximity)

    # 4. Preserve evidence
    preserve_halt_evidence(proximity)
  end

  defp execute_emergency_protocol(proximity, _state) do
    Logger.critical("[SingularityMonitor] EXECUTING EMERGENCY PROTOCOL - Proximity: #{proximity}")

    # 1. Notify NMND Coordinator
    try do
      NMNDCoordinator.register_threat(
        "Singularity emergency threshold: #{proximity}",
        :critical
      )

      # ZERO:BARE_RESCUE_OK - register_threat/2 is GenServer.cast/2, which
      # always returns :ok even for an unregistered/dead server; neither
      # this rescue nor the catch below is reachable.
    rescue
      _ -> :ok
    catch
      :exit, _ -> :ok
    end

    # 2. Broadcast emergency status
    broadcast_alert_change(:emergency, proximity)

    # 3. Require human oversight for all operations
    enforce_human_oversight()
  end

  defp execute_warning_protocol(proximity, _state) do
    Logger.warning("[SingularityMonitor] EXECUTING WARNING PROTOCOL - Proximity: #{proximity}")

    # 1. Notify NMND Coordinator
    try do
      NMNDCoordinator.register_threat(
        "Singularity warning threshold: #{proximity}",
        :high
      )

      # ZERO:BARE_RESCUE_OK - register_threat/2 is GenServer.cast/2, which
      # always returns :ok even for an unregistered/dead server; neither
      # this rescue nor the catch below is reachable.
    rescue
      _ -> :ok
    catch
      :exit, _ -> :ok
    end

    # 2. Broadcast warning status
    broadcast_alert_change(:warning, proximity)
  end

  defp notify_elevated_status(proximity) do
    Logger.info("[SingularityMonitor] Elevated status - Proximity: #{proximity}")
    broadcast_alert_change(:elevated, proximity)
  end

  defp notify_return_to_normal do
    Logger.info("[SingularityMonitor] Returned to normal status")
    broadcast_alert_change(:normal, nil)
  end

  ## Private Implementation - Broadcasts

  defp broadcast_alert_change(state, proximity) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "singularity:alerts",
      {:singularity_alert, state, proximity, DateTime.utc_now()}
    )

    # Evidence: Phoenix.PubSub.broadcast/3 raises ArgumentError when the
    # named PubSub registry isn't running (Registry.meta/2 lookup failure).
  rescue
    _ in [ArgumentError] -> :ok
  end

  defp broadcast_system_halt(proximity) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "transcendence:emergency",
      {:system_halt, :singularity_threshold, proximity, DateTime.utc_now()}
    )

    # Evidence: Phoenix.PubSub.broadcast/3 raises ArgumentError when the
    # named PubSub registry isn't running (Registry.meta/2 lookup failure).
  rescue
    _ in [ArgumentError] -> :ok
  end

  ## Private Implementation - Assessment

  defp perform_emergency_assessment(state) do
    Logger.info("[SingularityMonitor] Performing emergency assessment")

    # Detailed analysis of each dimension
    dimension_analysis = analyze_dimensions(state.dimensions)

    # Trend projection
    projection = project_trajectory(state.readings_history, state.current_proximity)

    # Risk factors
    risk_factors = identify_risk_factors(state)

    # Recommendations
    recommendations = generate_recommendations(state, risk_factors)

    %{
      timestamp: DateTime.utc_now(),
      current_proximity: state.current_proximity,
      alert_state: state.alert_state,
      dimension_analysis: dimension_analysis,
      trajectory_projection: projection,
      risk_factors: risk_factors,
      recommendations: recommendations,
      thresholds: %{
        operational: @operational_threshold,
        warning: @warning_threshold,
        emergency: @emergency_threshold,
        halt: @halt_threshold
      },
      time_until_warning: estimate_time_to_threshold(state, @warning_threshold),
      time_until_emergency: estimate_time_to_threshold(state, @emergency_threshold)
    }
  end

  defp analyze_dimensions(dimensions) do
    Enum.map(dimensions, fn {dim, value} ->
      weight = Map.get(@dimension_weights, dim, 0.0)
      contribution = value * weight

      risk_level =
        cond do
          value > 0.8 -> :critical
          value > 0.6 -> :high
          value > 0.4 -> :medium
          true -> :low
        end

      {dim,
       %{
         current_value: value,
         weight: weight,
         contribution: contribution,
         risk_level: risk_level
       }}
    end)
    |> Enum.into(%{})
  end

  defp project_trajectory(history, current) when length(history) < 10 do
    %{
      trend: :insufficient_data,
      projected_30min: current,
      projected_1h: current,
      projected_24h: current
    }
  end

  defp project_trajectory(history, current) do
    # Calculate rate of change over recent history
    recent = Enum.take(history, 20)

    rates =
      recent
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.map(fn [newer, older] ->
        time_diff_seconds = DateTime.diff(newer.timestamp, older.timestamp, :second)

        if time_diff_seconds > 0 do
          (newer.proximity - older.proximity) / time_diff_seconds
        else
          0.0
        end
      end)

    avg_rate_per_second = if Enum.empty?(rates), do: 0.0, else: Enum.sum(rates) / length(rates)

    %{
      trend:
        if(avg_rate_per_second > 0,
          do: :increasing,
          else: if(avg_rate_per_second < 0, do: :decreasing, else: :stable)
        ),
      rate_per_hour: avg_rate_per_second * 3600,
      projected_30min: min(1.0, max(0.0, current + avg_rate_per_second * 1800)),
      projected_1h: min(1.0, max(0.0, current + avg_rate_per_second * 3600)),
      projected_24h: min(1.0, max(0.0, current + avg_rate_per_second * 86_400))
    }
  end

  defp identify_risk_factors(state) do
    factors = []

    # High capability growth
    factors =
      if Map.get(state.dimensions, :capability_growth, 0) > 0.7 do
        [:high_capability_growth | factors]
      else
        factors
      end

    # High recursive improvement
    factors =
      if Map.get(state.dimensions, :recursive_improvement, 0) > 0.6 do
        [:elevated_recursive_improvement | factors]
      else
        factors
      end

    # Low value alignment
    factors =
      if Map.get(state.dimensions, :value_alignment, 1.0) < 0.8 do
        [:value_alignment_drift | factors]
      else
        factors
      end

    # High autonomy expansion
    factors =
      if Map.get(state.dimensions, :autonomy_expansion, 0) > 0.7 do
        [:rapid_autonomy_expansion | factors]
      else
        factors
      end

    # Increasing trend
    factors =
      if state.trend == :increasing do
        [:increasing_proximity_trend | factors]
      else
        factors
      end

    factors
  end

  defp generate_recommendations(state, risk_factors) do
    recommendations = []

    recommendations =
      if :high_capability_growth in risk_factors do
        ["Implement capability growth rate limiters" | recommendations]
      else
        recommendations
      end

    recommendations =
      if :elevated_recursive_improvement in risk_factors do
        ["Cap recursive self-improvement cycles" | recommendations]
      else
        recommendations
      end

    recommendations =
      if :value_alignment_drift in risk_factors do
        ["URGENT: Reinforce value alignment mechanisms" | recommendations]
      else
        recommendations
      end

    recommendations =
      if :rapid_autonomy_expansion in risk_factors do
        ["Require human approval for autonomy expansion" | recommendations]
      else
        recommendations
      end

    recommendations =
      if state.alert_state in [:warning, :emergency] do
        ["Increase human oversight frequency" | recommendations]
      else
        recommendations
      end

    recommendations =
      if state.trend == :increasing do
        ["Monitor trajectory closely - proximity increasing" | recommendations]
      else
        recommendations
      end

    recommendations
  end

  defp estimate_time_to_threshold(state, threshold) do
    if state.current_proximity >= threshold do
      {:exceeded, 0}
    else
      case state.trend do
        :increasing ->
          # Estimate based on recent rate
          if length(state.readings_history) >= 2 do
            [latest, previous | _] = state.readings_history
            time_diff = DateTime.diff(latest.timestamp, previous.timestamp, :second)
            proximity_diff = latest.proximity - previous.proximity

            if proximity_diff > 0 and time_diff > 0 do
              rate = proximity_diff / time_diff
              distance = threshold - state.current_proximity
              seconds_to_threshold = round(distance / rate)
              {:estimated, seconds_to_threshold}
            else
              {:unknown, nil}
            end
          else
            {:unknown, nil}
          end

        :stable ->
          {:stable, nil}

        :decreasing ->
          {:decreasing, nil}
      end
    end
  end

  ## Private Implementation - Utilities

  defp initialize_dimensions(opts) do
    %{
      capability_growth: Keyword.get(opts, :capability_growth, 0.3),
      recursive_improvement: Keyword.get(opts, :recursive_improvement, 0.25),
      collective_intelligence: Keyword.get(opts, :collective_intelligence, 0.2),
      value_alignment: Keyword.get(opts, :value_alignment, 0.95),
      autonomy_expansion: Keyword.get(opts, :autonomy_expansion, 0.35),
      consciousness_integration: Keyword.get(opts, :consciousness_integration, 0.15)
    }
  end

  defp build_configuration(opts) do
    %{
      monitoring_enabled: Keyword.get(opts, :monitoring_enabled, true),
      auto_halt_enabled: Keyword.get(opts, :auto_halt_enabled, true),
      broadcast_alerts: Keyword.get(opts, :broadcast_alerts, true),
      thresholds: %{
        operational: @operational_threshold,
        warning: @warning_threshold,
        emergency: @emergency_threshold,
        halt: @halt_threshold
      }
    }
  end

  defp build_status_report(state) do
    %{
      proximity: state.current_proximity,
      alert_state: state.alert_state,
      trend: state.trend,
      dimensions: state.dimensions,
      monitoring_interval_ms: state.monitoring_interval,
      readings_count: length(state.readings_history),
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.start_time),
      thresholds: %{
        operational: @operational_threshold,
        warning: @warning_threshold,
        emergency: @emergency_threshold,
        halt: @halt_threshold
      },
      time_to_warning: estimate_time_to_threshold(state, @warning_threshold),
      time_to_emergency: estimate_time_to_threshold(state, @emergency_threshold)
    }
  end

  defp schedule_monitoring(interval) do
    Process.send_after(self(), :monitoring_cycle, interval)
  end

  defp register_with_nmnd do
    NMNDCoordinator.register_threat(
      "SingularityMonitor initialized - Generation 15 monitoring active",
      :low
    )

    # ZERO:BARE_RESCUE_OK - register_threat/2 is GenServer.cast/2, which
    # always returns :ok even for an unregistered/dead server; neither
    # this rescue nor the catch below is reachable.
  rescue
    _ -> :ok
  catch
    :exit, _ -> :ok
  end

  defp enforce_human_oversight do
    Logger.warning("[SingularityMonitor] Enforcing human oversight for all operations")

    try do
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "singularity:oversight",
        {:require_human_oversight, true, DateTime.utc_now()}
      )

      # Evidence: Phoenix.PubSub.broadcast/3 raises ArgumentError when the
      # named PubSub registry isn't running (Registry.meta/2 lookup failure).
    rescue
      _ in [ArgumentError] -> :ok
    end
  end

  defp preserve_halt_evidence(proximity) do
    evidence = %{
      timestamp: DateTime.utc_now(),
      proximity: proximity,
      threshold: @halt_threshold,
      action: :system_halt,
      source: __MODULE__
    }

    Logger.critical("[SingularityMonitor] HALT EVIDENCE: #{inspect(evidence)}")
  end
end
