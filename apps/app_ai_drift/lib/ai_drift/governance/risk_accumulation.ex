defmodule AppAiDrift.Governance.RiskAccumulation do
  @moduledoc """
  Cumulative Risk Accumulation Engine for AI Drift Governance.

  Tracks and accumulates risk over time windows with decay functions, providing
  governance-grade risk assessment for regulatory compliance and audit trails.

  ## Risk Accumulation Features

  - Multi-window tracking (1h, 24h, 7d, 30d)
  - Exponential decay functions
  - Risk velocity calculation
  - Threshold breach detection
  - Compound risk assessment

  ## Governance Application

  This module enables:
  - Early warning for cumulative drift
  - Risk trending for executive reporting
  - Regulatory compliance evidence
  - Audit trail for risk decisions
  """

  use GenServer
  require Logger

  @type risk_window :: :window_1h | :window_24h | :window_7d | :window_30d

  @type accumulated_risk :: %{
          window_1h: risk_window_data(),
          window_24h: risk_window_data(),
          window_7d: risk_window_data(),
          window_30d: risk_window_data(),
          velocity: float(),
          acceleration: float(),
          compound_score: float(),
          trend: :increasing | :stable | :decreasing
        }

  @type risk_window_data :: %{
          events: list(risk_event()),
          cumulative_score: float(),
          decayed_score: float(),
          peak_score: float(),
          event_count: integer(),
          last_update: DateTime.t() | nil
        }

  @type risk_event :: %{
          id: String.t(),
          score: float(),
          timestamp: DateTime.t(),
          decay_weight: float(),
          metadata: map()
        }

  @type state :: %{
          accumulators: %{String.t() => accumulated_risk()},
          thresholds: map(),
          decay_rates: map(),
          history: list(map()),
          config: map()
        }

  # Time windows in milliseconds
  @window_1h 3_600_000
  @window_24h 86_400_000
  @window_7d 604_800_000
  @window_30d 2_592_000_000

  # Client API

  @doc """
  Starts the Risk Accumulation Engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Adds a risk event to accumulation windows.

  ## Examples

      iex> accumulate_risk("sys_001", %{
      ...>   score: 0.75,
      ...>   event_id: "evt_123",
      ...>   metadata: %{severity: :high}
      ...> })
      {:ok, %{compound_score: 0.68, trend: :increasing}}
  """
  @spec accumulate_risk(String.t(), map()) :: {:ok, accumulated_risk()} | {:error, term()}
  def accumulate_risk(system_id, risk_data) do
    GenServer.call(__MODULE__, {:accumulate_risk, system_id, risk_data})
  end

  @doc """
  Retrieves current accumulated risk for a system.
  """
  @spec get_accumulated_risk(String.t()) :: {:ok, accumulated_risk()} | {:error, :not_found}
  def get_accumulated_risk(system_id) do
    GenServer.call(__MODULE__, {:get_accumulated_risk, system_id})
  end

  @doc """
  Checks if any risk thresholds are breached.
  """
  @spec check_thresholds(String.t()) :: {:ok, map()}
  def check_thresholds(system_id) do
    GenServer.call(__MODULE__, {:check_thresholds, system_id})
  end

  @doc """
  Generates risk accumulation report.
  """
  @spec generate_risk_report(String.t(), DateTime.t(), DateTime.t()) :: {:ok, map()}
  def generate_risk_report(system_id, from_date, to_date) do
    GenServer.call(__MODULE__, {:generate_risk_report, system_id, from_date, to_date})
  end

  @doc """
  Updates risk thresholds for a system.
  """
  @spec update_thresholds(String.t(), map()) :: :ok
  def update_thresholds(system_id, thresholds) do
    GenServer.cast(__MODULE__, {:update_thresholds, system_id, thresholds})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %{
      accumulators: %{},
      thresholds: load_default_thresholds(),
      decay_rates: configure_decay_rates(),
      history: [],
      config: %{
        max_events_per_window: 1000,
        max_history_size: 10_000,
        # Apply decay every minute
        decay_interval_ms: 60_000,
        # 1 hour for velocity calculation
        velocity_window_ms: 3_600_000
      }
    }

    # Schedule periodic decay application
    schedule_decay()

    {:ok, state}
  end

  @impl true
  def handle_call({:accumulate_risk, system_id, risk_data}, _from, state) do
    timestamp = DateTime.utc_now()

    risk_event = %{
      id: risk_data[:event_id] || generate_event_id(),
      score: risk_data[:score] || 0.5,
      timestamp: timestamp,
      # Initial weight before decay
      decay_weight: 1.0,
      metadata: risk_data[:metadata] || %{}
    }

    # Get or create accumulator for system
    current_accumulator = Map.get(state.accumulators, system_id, new_accumulator())

    # Add event to all windows
    updated_accumulator = add_event_to_windows(current_accumulator, risk_event, state)

    # Calculate velocity and acceleration
    updated_accumulator = calculate_dynamics(updated_accumulator)

    # Calculate compound score
    updated_accumulator_with_score =
      calculate_compound_score(updated_accumulator, state.decay_rates)

    # Determine trend
    updated_accumulator = determine_trend(updated_accumulator_with_score)

    # Update state
    new_accumulators = Map.put(state.accumulators, system_id, updated_accumulator)

    # Add to history
    history_entry = %{
      system_id: system_id,
      timestamp: timestamp,
      risk_event: risk_event,
      compound_score: updated_accumulator.compound_score,
      trend: updated_accumulator.trend
    }

    new_history = [history_entry | Enum.take(state.history, state.config.max_history_size - 1)]

    new_state = %{
      state
      | accumulators: new_accumulators,
        history: new_history
    }

    Logger.info(
      "[RiskAccumulation] Added risk event for #{system_id}: score=#{risk_event.score}, compound=#{Float.round(updated_accumulator.compound_score, 3)}"
    )

    {:reply, {:ok, updated_accumulator}, new_state}
  end

  @impl true
  def handle_call({:get_accumulated_risk, system_id}, _from, state) do
    case Map.get(state.accumulators, system_id) do
      nil -> {:reply, {:error, :not_found}, state}
      accumulator -> {:reply, {:ok, accumulator}, state}
    end
  end

  @impl true
  def handle_call({:check_thresholds, system_id}, _from, state) do
    case Map.get(state.accumulators, system_id) do
      nil ->
        {:reply, {:ok, %{breached: false, thresholds: []}}, state}

      accumulator ->
        thresholds = Map.get(state.thresholds, system_id, state.thresholds[:default])
        breaches = check_threshold_breaches(accumulator, thresholds)

        result = %{
          breached: not Enum.empty?(breaches),
          breaches: breaches,
          current_values: %{
            compound: accumulator.compound_score,
            window_1h: accumulator.window_1h.decayed_score,
            window_24h: accumulator.window_24h.decayed_score,
            velocity: accumulator.velocity
          }
        }

        {:reply, {:ok, result}, state}
    end
  end

  @impl true
  def handle_call({:generate_risk_report, system_id, from_date, to_date}, _from, state) do
    accumulator = Map.get(state.accumulators, system_id)

    relevant_history =
      state.history
      |> Enum.filter(fn entry ->
        entry.system_id == system_id &&
          DateTime.compare(entry.timestamp, from_date) != :lt &&
          DateTime.compare(entry.timestamp, to_date) != :gt
      end)

    report = %{
      system_id: system_id,
      period: %{from: from_date, to: to_date},
      current_risk: format_accumulator(accumulator),
      events_in_period: length(relevant_history),
      peak_risk: calculate_peak_risk(relevant_history),
      average_risk: calculate_average_risk(relevant_history),
      risk_trend: analyze_risk_trend(relevant_history),
      threshold_breaches: count_threshold_breaches(relevant_history, state.thresholds),
      generated_at: DateTime.utc_now()
    }

    {:reply, {:ok, report}, state}
  end

  @impl true
  def handle_cast({:update_thresholds, system_id, thresholds}, state) do
    new_thresholds = Map.put(state.thresholds, system_id, thresholds)
    {:noreply, %{state | thresholds: new_thresholds}}
  end

  @impl true
  def handle_info(:apply_decay, state) do
    # Apply decay to all accumulators
    new_accumulators =
      state.accumulators
      |> Enum.map(fn {system_id, accumulator} ->
        {system_id, apply_decay_to_accumulator(accumulator, state.decay_rates)}
      end)
      |> Map.new()

    schedule_decay()
    {:noreply, %{state | accumulators: new_accumulators}}
  end

  # Private Functions

  defp new_accumulator do
    %{
      window_1h: new_window_data(),
      window_24h: new_window_data(),
      window_7d: new_window_data(),
      window_30d: new_window_data(),
      velocity: 0.0,
      acceleration: 0.0,
      compound_score: 0.0,
      trend: :stable
    }
  end

  defp new_window_data do
    %{
      events: [],
      cumulative_score: 0.0,
      decayed_score: 0.0,
      peak_score: 0.0,
      event_count: 0,
      last_update: nil
    }
  end

  defp add_event_to_windows(accumulator, risk_event, state) do
    now = System.monotonic_time(:millisecond)

    %{
      accumulator
      | window_1h: add_to_window(accumulator.window_1h, risk_event, now, @window_1h, state),
        window_24h: add_to_window(accumulator.window_24h, risk_event, now, @window_24h, state),
        window_7d: add_to_window(accumulator.window_7d, risk_event, now, @window_7d, state),
        window_30d: add_to_window(accumulator.window_30d, risk_event, now, @window_30d, state)
    }
  end

  defp add_to_window(window_data, risk_event, _now, max_age_ms, state) do
    # Add new event
    updated_events = [risk_event | window_data.events]

    # Remove expired events
    filtered_events =
      updated_events
      |> Enum.filter(fn event ->
        age_ms = DateTime.diff(DateTime.utc_now(), event.timestamp, :millisecond)
        age_ms <= max_age_ms
      end)
      |> Enum.take(state.config.max_events_per_window)

    # Calculate scores
    cumulative = Enum.sum(Enum.map(filtered_events, & &1.score))
    decayed = calculate_decayed_score(filtered_events)
    peak = max(window_data.peak_score, risk_event.score)

    %{
      events: filtered_events,
      cumulative_score: cumulative,
      decayed_score: decayed,
      peak_score: peak,
      event_count: length(filtered_events),
      last_update: DateTime.utc_now()
    }
  end

  defp calculate_decayed_score(events) do
    now = DateTime.utc_now()

    events
    |> Enum.map(fn event ->
      age_hours = DateTime.diff(now, event.timestamp, :hour)
      # Exponential decay
      decay_factor = :math.exp(-0.1 * age_hours)
      event.score * event.decay_weight * decay_factor
    end)
    |> Enum.sum()
    |> Float.round(4)
  end

  defp calculate_dynamics(accumulator) do
    # Calculate velocity (rate of change)
    velocity = calculate_velocity(accumulator)

    # Calculate acceleration (rate of velocity change)
    acceleration = calculate_acceleration(accumulator, velocity)

    %{
      accumulator
      | velocity: velocity,
        acceleration: acceleration
    }
  end

  defp calculate_velocity(accumulator) do
    # Simple velocity: change in 1h score
    if accumulator.window_1h.event_count >= 2 do
      recent_events = Enum.take(accumulator.window_1h.events, 2)

      if length(recent_events) == 2 do
        [latest, previous] = recent_events
        time_diff_hours = max(DateTime.diff(latest.timestamp, previous.timestamp, :hour), 1)
        (latest.score - previous.score) / time_diff_hours
      else
        0.0
      end
    else
      0.0
    end
  end

  defp calculate_acceleration(accumulator, current_velocity) do
    # Acceleration calculation would require velocity history
    # For MVP, using simplified calculation
    if accumulator.window_1h.event_count >= 3 do
      # Simplified
      current_velocity * 0.1
    else
      0.0
    end
  end

  defp calculate_compound_score(accumulator, _decay_rates) do
    # Weighted combination of all windows
    weights = %{
      window_1h: 0.4,
      window_24h: 0.3,
      window_7d: 0.2,
      window_30d: 0.1
    }

    compound =
      weights
      |> Enum.map(fn {window, weight} ->
        window_data = Map.get(accumulator, window)
        normalized_score = min(window_data.decayed_score / max(window_data.event_count, 1), 1.0)
        normalized_score * weight
      end)
      |> Enum.sum()

    # Apply velocity modifier
    velocity_modifier =
      cond do
        accumulator.velocity > 0.5 -> 1.2
        accumulator.velocity > 0.2 -> 1.1
        accumulator.velocity < -0.2 -> 0.9
        true -> 1.0
      end

    compound_score = Float.round(min(compound * velocity_modifier, 1.0), 4)
    %{accumulator | compound_score: compound_score}
  end

  defp determine_trend(accumulator) do
    trend =
      cond do
        accumulator.velocity > 0.1 and accumulator.acceleration > 0 -> :increasing
        accumulator.velocity < -0.1 and accumulator.acceleration < 0 -> :decreasing
        true -> :stable
      end

    %{accumulator | trend: trend}
  end

  defp apply_decay_to_accumulator(accumulator, decay_rates) do
    %{
      accumulator
      | window_1h: apply_window_decay(accumulator.window_1h, decay_rates.window_1h),
        window_24h: apply_window_decay(accumulator.window_24h, decay_rates.window_24h),
        window_7d: apply_window_decay(accumulator.window_7d, decay_rates.window_7d),
        window_30d: apply_window_decay(accumulator.window_30d, decay_rates.window_30d)
    }
    |> calculate_dynamics()
    |> calculate_compound_score(decay_rates)
    |> determine_trend()
  end

  defp apply_window_decay(window_data, decay_rate) do
    decayed_events =
      window_data.events
      |> Enum.map(fn event ->
        %{event | decay_weight: event.decay_weight * decay_rate}
      end)

    %{
      window_data
      | events: decayed_events,
        decayed_score: calculate_decayed_score(decayed_events)
    }
  end

  defp check_threshold_breaches(accumulator, thresholds) do
    breaches = []

    breaches =
      if accumulator.compound_score > Map.get(thresholds, :compound_critical, 0.9) do
        [{:compound_critical, accumulator.compound_score} | breaches]
      else
        breaches
      end

    breaches =
      if accumulator.window_1h.decayed_score > Map.get(thresholds, :window_1h_high, 0.8) do
        [{:window_1h_high, accumulator.window_1h.decayed_score} | breaches]
      else
        breaches
      end

    breaches =
      if accumulator.velocity > Map.get(thresholds, :velocity_warning, 0.5) do
        [{:velocity_warning, accumulator.velocity} | breaches]
      else
        breaches
      end

    breaches
  end

  defp load_default_thresholds do
    %{
      default: %{
        compound_critical: 0.9,
        compound_high: 0.7,
        compound_medium: 0.5,
        window_1h_high: 0.8,
        window_24h_high: 0.75,
        velocity_warning: 0.5,
        acceleration_warning: 0.3
      }
    }
  end

  defp configure_decay_rates do
    %{
      # 1% decay per interval
      window_1h: 0.99,
      # 2% decay per interval
      window_24h: 0.98,
      # 3% decay per interval
      window_7d: 0.97,
      # 5% decay per interval
      window_30d: 0.95
    }
  end

  defp schedule_decay do
    # Apply decay every minute
    Process.send_after(self(), :apply_decay, 60_000)
  end

  defp generate_event_id do
    "evt_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"
  end

  defp format_accumulator(nil), do: %{status: "No data"}

  defp format_accumulator(accumulator) do
    %{
      compound_score: accumulator.compound_score,
      trend: accumulator.trend,
      velocity: Float.round(accumulator.velocity, 4),
      windows: %{
        "1h": %{
          score: accumulator.window_1h.decayed_score,
          events: accumulator.window_1h.event_count
        },
        "24h": %{
          score: accumulator.window_24h.decayed_score,
          events: accumulator.window_24h.event_count
        },
        "7d": %{
          score: accumulator.window_7d.decayed_score,
          events: accumulator.window_7d.event_count
        },
        "30d": %{
          score: accumulator.window_30d.decayed_score,
          events: accumulator.window_30d.event_count
        }
      }
    }
  end

  defp calculate_peak_risk([]), do: 0.0

  defp calculate_peak_risk(history) do
    history
    |> Enum.map(& &1.compound_score)
    |> Enum.max()
  end

  defp calculate_average_risk([]), do: 0.0

  defp calculate_average_risk(history) do
    scores = Enum.map(history, & &1.compound_score)
    Float.round(Enum.sum(scores) / length(scores), 3)
  end

  defp analyze_risk_trend(history) do
    if length(history) < 2 do
      :insufficient_data
    else
      recent = Enum.take(history, div(length(history), 2))
      older = Enum.drop(history, div(length(history), 2))

      recent_avg = calculate_average_risk(recent)
      older_avg = calculate_average_risk(older)

      cond do
        recent_avg > older_avg * 1.1 -> :increasing
        recent_avg < older_avg * 0.9 -> :decreasing
        true -> :stable
      end
    end
  end

  defp count_threshold_breaches(_history, _thresholds) do
    # Simplified for MVP - would count historical breaches
    0
  end
end
