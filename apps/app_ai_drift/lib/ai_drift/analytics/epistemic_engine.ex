defmodule AppAiDrift.Analytics.EpistemicEngine do
  @moduledoc """
  Deterministic Epistemic State Machine for AI Drift Platform.

  Provides a GenServer-based state machine that tracks epistemic confidence
  states with hysteresis, persistence windows, and structured evidence generation.

  ## State Transitions

  The engine maintains four epistemic states:
  - `:stable` - System operating within expected parameters
  - `:watch` - Early warning signs detected
  - `:unstable` - Significant drift or risk detected
  - `:unknown` - Insufficient data or contradictory signals

  ## Features

  - Deterministic transition rules based on multiple metrics
  - Hysteresis to prevent state flapping
  - Persistence tracking (N consecutive intervals)
  - Structured evidence generation (top 3 reasons)
  - Optional epistemic confidence calculation
  - Telemetry integration for observability

  ## Integration

  Works with existing Analytics pipeline to provide epistemic layer
  over drift detection and risk assessment.
  """

  use GenServer
  require Logger

  # Future integration aliases reserved
  # alias AppAiDrift.Analytics.Engine
  # alias AppAiDrift.Governance.RiskAccumulation

  @type epistemic_state :: :stable | :watch | :unstable | :unknown

  @type state_data :: %{
          current_state: epistemic_state(),
          previous_state: epistemic_state() | nil,
          persistence_counter: integer(),
          last_transition: DateTime.t() | nil,
          evidence_buffer: list(evidence_entry()),
          metrics_history: list(metrics_snapshot()),
          epistemic_confidence: float() | nil,
          transition_history: list(transition_record())
        }

  @type evidence_entry :: %{
          timestamp: DateTime.t(),
          metric: String.t(),
          value: any(),
          weight: float(),
          reason: String.t()
        }

  @type metrics_snapshot :: %{
          timestamp: DateTime.t(),
          drift_magnitude: float(),
          confidence_trend: float() | nil,
          baseline_stability: float(),
          cumulative_risk: float(),
          human_timing_context: map() | nil
        }

  @type transition_record :: %{
          from: epistemic_state(),
          to: epistemic_state(),
          timestamp: DateTime.t(),
          trigger_metrics: map(),
          evidence: list(String.t())
        }

  @type transition_rules :: %{
          stable: %{
            to_watch: transition_conditions(),
            to_unstable: transition_conditions(),
            to_unknown: transition_conditions()
          },
          watch: %{
            to_stable: transition_conditions(),
            to_unstable: transition_conditions(),
            to_unknown: transition_conditions()
          },
          unstable: %{
            to_watch: transition_conditions(),
            to_stable: transition_conditions(),
            to_unknown: transition_conditions()
          },
          unknown: %{
            to_stable: transition_conditions(),
            to_watch: transition_conditions(),
            to_unstable: transition_conditions()
          }
        }

  @type transition_conditions :: %{
          required_metrics: list(metric_condition()),
          persistence_required: integer(),
          confidence_threshold: float()
        }

  @type metric_condition ::
          {String.t(), :gt | :lt | :eq | :between, number() | {number(), number()}}

  # Configuration
  @default_persistence_window 3
  @max_evidence_buffer 100
  @max_history_size 1000
  @telemetry_prefix [:ai_drift, :epistemic_engine]

  # Transition thresholds (deterministic)
  @drift_threshold_watch 0.3
  @drift_threshold_unstable 0.6
  @risk_threshold_watch 0.4
  @risk_threshold_unstable 0.7
  @baseline_stability_threshold 0.7
  @unknown_data_threshold 0.2

  # Client API

  @doc """
  Starts the Epistemic Engine GenServer.

  ## Options

  - `:name` - GenServer name (default: `__MODULE__`)
  - `:persistence_window` - Number of intervals for persistence (default: 3)
  - `:initial_state` - Starting epistemic state (default: `:unknown`)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Updates the engine with new metrics and returns the epistemic state.

  ## Examples

      iex> update_metrics("system_001", %{
      ...>   drift_magnitude: 0.45,
      ...>   baseline_stability: 0.8,
      ...>   cumulative_risk: 0.35
      ...> })
      {:ok, %{
        state: :watch,
        confidence: 0.82,
        evidence: ["Drift magnitude above watch threshold (0.45 > 0.3)", ...],
        persistence: 2
      }}
  """
  @spec update_metrics(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def update_metrics(system_id, metrics) do
    GenServer.call(__MODULE__, {:update_metrics, system_id, metrics})
  end

  @doc """
  Gets the current epistemic state for a system.
  """
  @spec get_state(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_state(system_id) do
    GenServer.call(__MODULE__, {:get_state, system_id})
  end

  @doc """
  Gets the full state history for analysis.
  """
  @spec get_history(String.t(), keyword()) :: {:ok, list()} | {:error, term()}
  def get_history(system_id, opts \\ []) do
    GenServer.call(__MODULE__, {:get_history, system_id, opts})
  end

  @doc """
  Forces a state transition (for manual override).
  Should be used sparingly and with proper authorization.
  """
  @spec force_transition(String.t(), epistemic_state(), String.t()) :: :ok
  def force_transition(system_id, new_state, reason) do
    GenServer.cast(__MODULE__, {:force_transition, system_id, new_state, reason})
  end

  @doc """
  Resets the engine state for a system.
  """
  @spec reset_state(String.t()) :: :ok
  def reset_state(system_id) do
    GenServer.cast(__MODULE__, {:reset_state, system_id})
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    persistence_window = Keyword.get(opts, :persistence_window, @default_persistence_window)
    initial_state = Keyword.get(opts, :initial_state, :unknown)

    state = %{
      systems: %{},
      persistence_window: persistence_window,
      initial_state: initial_state,
      transition_rules: build_transition_rules(),
      started_at: DateTime.utc_now()
    }

    # Schedule periodic state evaluation
    schedule_evaluation()

    {:ok, state}
  end

  @impl true
  def handle_call({:update_metrics, system_id, metrics}, _from, state) do
    start_time = System.monotonic_time()

    # Get or create system state
    system_state = Map.get(state.systems, system_id, new_system_state(state.initial_state))

    # Create metrics snapshot
    snapshot = build_metrics_snapshot(metrics)

    # Evaluate state transition
    {new_system_state, transition_occurred} =
      evaluate_transition(
        system_state,
        snapshot,
        state.transition_rules,
        state.persistence_window
      )

    # Update epistemic confidence if applicable
    new_system_state = calculate_epistemic_confidence(new_system_state)

    # Emit telemetry
    emit_telemetry(:update, %{
      system_id: system_id,
      duration: System.monotonic_time() - start_time,
      transition: transition_occurred,
      state: new_system_state.current_state
    })

    # Build response
    response = build_response(new_system_state)

    # Update global state
    new_state = put_in(state, [:systems, system_id], new_system_state)

    Logger.debug(
      "[EpistemicEngine] Updated #{system_id}: state=#{new_system_state.current_state}, confidence=#{format_confidence(new_system_state.epistemic_confidence)}"
    )

    {:reply, {:ok, response}, new_state}
  end

  @impl true
  def handle_call({:get_state, system_id}, _from, state) do
    case Map.get(state.systems, system_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      system_state ->
        response = build_response(system_state)
        {:reply, {:ok, response}, state}
    end
  end

  @impl true
  def handle_call({:get_history, system_id, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 100)

    case Map.get(state.systems, system_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      system_state ->
        history = %{
          transitions: Enum.take(system_state.transition_history, limit),
          metrics: Enum.take(system_state.metrics_history, limit),
          evidence: Enum.take(system_state.evidence_buffer, limit)
        }

        {:reply, {:ok, history}, state}
    end
  end

  @impl true
  def handle_cast({:force_transition, system_id, new_state, reason}, state) do
    system_state = Map.get(state.systems, system_id, new_system_state(state.initial_state))

    transition_record = %{
      from: system_state.current_state,
      to: new_state,
      timestamp: DateTime.utc_now(),
      trigger_metrics: %{forced: true},
      evidence: ["Manual override: #{reason}"]
    }

    new_system_state = %{
      system_state
      | current_state: new_state,
        previous_state: system_state.current_state,
        persistence_counter: 0,
        last_transition: DateTime.utc_now(),
        transition_history: [
          transition_record | Enum.take(system_state.transition_history, @max_history_size - 1)
        ]
    }

    new_global_state = put_in(state, [:systems, system_id], new_system_state)

    Logger.info(
      "[EpistemicEngine] Forced transition for #{system_id}: #{system_state.current_state} -> #{new_state} (#{reason})"
    )

    {:noreply, new_global_state}
  end

  @impl true
  def handle_cast({:reset_state, system_id}, state) do
    new_state = Map.delete(state.systems, system_id)

    Logger.info("[EpistemicEngine] Reset state for #{system_id}")

    {:noreply, %{state | systems: new_state}}
  end

  @impl true
  def handle_info(:evaluate_all_systems, state) do
    # Periodic evaluation of all systems
    # This could trigger additional checks or cleanup

    schedule_evaluation()
    {:noreply, state}
  end

  # Private Functions

  defp new_system_state(initial_state) do
    %{
      current_state: initial_state,
      previous_state: nil,
      persistence_counter: 0,
      last_transition: nil,
      evidence_buffer: [],
      metrics_history: [],
      epistemic_confidence: nil,
      transition_history: []
    }
  end

  defp build_metrics_snapshot(metrics) do
    %{
      timestamp: DateTime.utc_now(),
      drift_magnitude: Map.get(metrics, :drift_magnitude, 0.0),
      confidence_trend: Map.get(metrics, :confidence_trend),
      baseline_stability: Map.get(metrics, :baseline_stability, 1.0),
      cumulative_risk: Map.get(metrics, :cumulative_risk, 0.0),
      human_timing_context: Map.get(metrics, :human_timing_context)
    }
  end

  defp build_transition_rules do
    %{
      stable: %{
        to_watch: %{
          required_metrics: [
            {"drift_magnitude", :gt, @drift_threshold_watch},
            {"cumulative_risk", :gt, @risk_threshold_watch}
          ],
          persistence_required: 2,
          confidence_threshold: 0.7
        },
        to_unstable: %{
          required_metrics: [
            {"drift_magnitude", :gt, @drift_threshold_unstable},
            {"cumulative_risk", :gt, @risk_threshold_unstable}
          ],
          persistence_required: 1,
          confidence_threshold: 0.8
        },
        to_unknown: %{
          required_metrics: [
            {"baseline_stability", :lt, @unknown_data_threshold}
          ],
          persistence_required: 3,
          confidence_threshold: 0.0
        }
      },
      watch: %{
        to_stable: %{
          required_metrics: [
            {"drift_magnitude", :lt, @drift_threshold_watch * 0.8},
            {"cumulative_risk", :lt, @risk_threshold_watch * 0.8}
          ],
          persistence_required: 3,
          confidence_threshold: 0.6
        },
        to_unstable: %{
          required_metrics: [
            {"drift_magnitude", :gt, @drift_threshold_unstable},
            {"cumulative_risk", :gt, @risk_threshold_unstable}
          ],
          persistence_required: 2,
          confidence_threshold: 0.75
        },
        to_unknown: %{
          required_metrics: [
            {"baseline_stability", :lt, @unknown_data_threshold}
          ],
          persistence_required: 2,
          confidence_threshold: 0.0
        }
      },
      unstable: %{
        to_watch: %{
          required_metrics: [
            {"drift_magnitude", :between, {@drift_threshold_watch, @drift_threshold_unstable}},
            {"cumulative_risk", :lt, @risk_threshold_unstable}
          ],
          persistence_required: 3,
          confidence_threshold: 0.65
        },
        to_stable: %{
          required_metrics: [
            {"drift_magnitude", :lt, @drift_threshold_watch * 0.7},
            {"cumulative_risk", :lt, @risk_threshold_watch * 0.7},
            {"baseline_stability", :gt, 0.8}
          ],
          persistence_required: 5,
          confidence_threshold: 0.8
        },
        to_unknown: %{
          required_metrics: [
            {"baseline_stability", :lt, @unknown_data_threshold}
          ],
          persistence_required: 1,
          confidence_threshold: 0.0
        }
      },
      unknown: %{
        to_stable: %{
          required_metrics: [
            {"baseline_stability", :gt, @baseline_stability_threshold},
            {"drift_magnitude", :lt, @drift_threshold_watch},
            {"cumulative_risk", :lt, @risk_threshold_watch}
          ],
          persistence_required: 3,
          confidence_threshold: 0.7
        },
        to_watch: %{
          required_metrics: [
            {"baseline_stability", :gt, 0.5},
            {"drift_magnitude", :gt, @drift_threshold_watch}
          ],
          persistence_required: 2,
          confidence_threshold: 0.6
        },
        to_unstable: %{
          required_metrics: [
            {"drift_magnitude", :gt, @drift_threshold_unstable},
            {"cumulative_risk", :gt, @risk_threshold_unstable}
          ],
          persistence_required: 1,
          confidence_threshold: 0.5
        }
      }
    }
  end

  defp evaluate_transition(system_state, metrics, rules, persistence_window) do
    current_state = system_state.current_state
    possible_transitions = Map.get(rules, current_state, %{})

    # Update metrics history
    updated_history = [metrics | Enum.take(system_state.metrics_history, @max_history_size - 1)]

    # Check each possible transition
    transition_result =
      Enum.find_value(possible_transitions, fn {target_state, conditions} ->
        if check_transition_conditions(
             updated_history,
             conditions,
             system_state.persistence_counter
           ) do
          {target_state, conditions}
        end
      end)

    case transition_result do
      {new_state, conditions} when new_state != current_state ->
        # State transition occurs
        evidence = generate_evidence(metrics, conditions)

        transition_record = %{
          from: current_state,
          to: new_state,
          timestamp: DateTime.utc_now(),
          trigger_metrics: Map.from_struct(metrics),
          evidence: evidence
        }

        new_system_state = %{
          system_state
          | current_state: new_state,
            previous_state: current_state,
            persistence_counter: 0,
            last_transition: DateTime.utc_now(),
            metrics_history: updated_history,
            evidence_buffer:
              update_evidence_buffer(system_state.evidence_buffer, evidence, metrics),
            transition_history: [
              transition_record
              | Enum.take(system_state.transition_history, @max_history_size - 1)
            ]
        }

        {new_system_state, true}

      _ ->
        # No transition - increment persistence counter
        new_system_state = %{
          system_state
          | persistence_counter:
              min(system_state.persistence_counter + 1, persistence_window * 2),
            metrics_history: updated_history
        }

        {new_system_state, false}
    end
  end

  defp check_transition_conditions(metrics_history, conditions, _current_persistence) do
    required_persistence = Map.get(conditions, :persistence_required, 1)

    # Need enough history
    if length(metrics_history) < required_persistence do
      false
    else
      # Check if conditions are met for required persistence
      recent_metrics = Enum.take(metrics_history, required_persistence)

      Enum.all?(recent_metrics, fn metrics ->
        check_metric_conditions(metrics, conditions.required_metrics)
      end)
    end
  end

  defp check_metric_conditions(metrics, required_conditions) do
    Enum.all?(required_conditions, fn {metric_name, operator, threshold} ->
      value = get_metric_value(metrics, metric_name)
      evaluate_condition(value, operator, threshold)
    end)
  end

  defp get_metric_value(metrics, "drift_magnitude"), do: metrics.drift_magnitude
  defp get_metric_value(metrics, "confidence_trend"), do: metrics.confidence_trend
  defp get_metric_value(metrics, "baseline_stability"), do: metrics.baseline_stability
  defp get_metric_value(metrics, "cumulative_risk"), do: metrics.cumulative_risk
  defp get_metric_value(_metrics, _), do: nil

  defp evaluate_condition(nil, _, _), do: false
  defp evaluate_condition(value, :gt, threshold), do: value > threshold
  defp evaluate_condition(value, :lt, threshold), do: value < threshold
  defp evaluate_condition(value, :eq, threshold), do: value == threshold
  defp evaluate_condition(value, :between, {min, max}), do: value >= min and value <= max

  defp generate_evidence(metrics, conditions) do
    conditions.required_metrics
    |> Enum.map(fn {metric_name, operator, threshold} ->
      value = get_metric_value(metrics, metric_name)
      format_evidence(metric_name, value, operator, threshold)
    end)
    |> Enum.filter(&(&1 != nil))
    # Top 3 evidence reasons
    |> Enum.take(3)
  end

  defp format_evidence(metric_name, value, operator, threshold) when is_number(value) do
    case operator do
      :gt ->
        "#{humanize_metric(metric_name)} above threshold (#{format_value(value)} > #{format_value(threshold)})"

      :lt ->
        "#{humanize_metric(metric_name)} below threshold (#{format_value(value)} < #{format_value(threshold)})"

      :eq ->
        "#{humanize_metric(metric_name)} equals #{format_value(threshold)}"

      :between ->
        {min, max} = threshold

        "#{humanize_metric(metric_name)} in range (#{format_value(min)} <= #{format_value(value)} <= #{format_value(max)})"
    end
  end

  defp format_evidence(_metric_name, _value, _operator, _threshold), do: nil

  defp humanize_metric("drift_magnitude"), do: "Drift magnitude"
  defp humanize_metric("confidence_trend"), do: "Confidence trend"
  defp humanize_metric("baseline_stability"), do: "Baseline stability"
  defp humanize_metric("cumulative_risk"), do: "Cumulative risk"
  defp humanize_metric(name), do: name

  defp format_value(value) when is_float(value), do: Float.round(value, 3)
  defp format_value(value), do: value

  defp update_evidence_buffer(buffer, new_evidence, metrics) do
    new_entries =
      Enum.map(new_evidence, fn evidence ->
        %{
          timestamp: metrics.timestamp,
          evidence: evidence,
          metrics: %{
            drift: metrics.drift_magnitude,
            risk: metrics.cumulative_risk,
            stability: metrics.baseline_stability
          }
        }
      end)

    (new_entries ++ buffer)
    |> Enum.take(@max_evidence_buffer)
  end

  defp calculate_epistemic_confidence(system_state) do
    # Calculate epistemic confidence based on:
    # 1. State persistence (how long in current state)
    # 2. Evidence consistency
    # 3. Metrics stability

    persistence_factor = min(system_state.persistence_counter / 10, 1.0) * 0.3

    # Check evidence consistency
    evidence_factor =
      if length(system_state.evidence_buffer) >= 3 do
        0.4
      else
        0.2
      end

    # Check metrics stability (low variance)
    stability_factor = calculate_metrics_stability(system_state.metrics_history) * 0.3

    confidence = persistence_factor + evidence_factor + stability_factor

    %{system_state | epistemic_confidence: Float.round(confidence, 3)}
  end

  defp calculate_metrics_stability([]), do: 0.0
  defp calculate_metrics_stability([_]), do: 0.5

  defp calculate_metrics_stability(metrics_history) do
    recent = Enum.take(metrics_history, 5)

    if length(recent) < 2 do
      0.5
    else
      # Calculate coefficient of variation for drift magnitude
      values = Enum.map(recent, & &1.drift_magnitude)
      mean = Enum.sum(values) / length(values)

      if mean == 0 do
        1.0
      else
        variance = Enum.map(values, fn v -> :math.pow(v - mean, 2) end) |> Enum.sum()
        std_dev = :math.sqrt(variance / length(values))
        cv = std_dev / mean

        # Lower CV means more stable
        max(0, min(1, 1 - cv))
      end
    end
  end

  defp build_response(system_state) do
    # Get top 3 evidence entries
    top_evidence =
      case system_state.transition_history do
        [latest | _] -> latest.evidence
        [] -> []
      end

    %{
      state: system_state.current_state,
      confidence: system_state.epistemic_confidence,
      evidence: top_evidence,
      persistence: system_state.persistence_counter,
      last_transition: system_state.last_transition,
      previous_state: system_state.previous_state
    }
  end

  defp format_confidence(nil), do: "N/A"
  defp format_confidence(conf), do: Float.round(conf, 3)

  defp schedule_evaluation do
    # Evaluate all systems every 30 seconds
    Process.send_after(self(), :evaluate_all_systems, 30_000)
  end

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      @telemetry_prefix ++ [event],
      %{count: 1},
      metadata
    )
  end
end
