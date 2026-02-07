defmodule AppAiDrift.Risk.RiskScorer do
  @moduledoc """
  Risk scoring engine for AI drift events.

  Computes multi-dimensional risk scores based on drift severity,
  business impact, and cumulative exposure.
  """

  use GenServer
  require Logger

  @type risk_score :: %{
          score: float(),
          severity: atom(),
          components: map(),
          recommendations: list(String.t()),
          timestamp: DateTime.t()
        }

  @type state :: %{
          accumulators: map(),
          thresholds: map(),
          history: list(),
          config: map()
        }

  # Client API

  @doc """
  Starts the risk scoring engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Calculates risk score for a drift event.

  ## Examples

      iex> RiskScorer.calculate_risk(drift_event, "model_v1", "tenant_123")
      {:ok, %{score: 0.72, severity: :high, recommendations: [...]}}
  """
  @spec calculate_risk(map(), String.t(), String.t()) :: {:ok, risk_score()} | {:error, term()}
  def calculate_risk(drift_event, system_id, tenant_id) do
    GenServer.call(__MODULE__, {:calculate_risk, drift_event, system_id, tenant_id})
  end

  @doc """
  Gets cumulative risk for a system.
  """
  @spec get_cumulative_risk(String.t(), String.t()) :: {:ok, map()} | {:error, term()}
  def get_cumulative_risk(system_id, tenant_id) do
    GenServer.call(__MODULE__, {:get_cumulative_risk, system_id, tenant_id})
  end

  @doc """
  Updates risk thresholds.
  """
  @spec update_thresholds(String.t(), map()) :: :ok
  def update_thresholds(system_id, thresholds) do
    GenServer.cast(__MODULE__, {:update_thresholds, system_id, thresholds})
  end

  @doc """
  Generates risk report.
  """
  @spec generate_report(String.t(), String.t()) :: {:ok, map()}
  def generate_report(system_id, tenant_id) do
    GenServer.call(__MODULE__, {:generate_report, system_id, tenant_id})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %{
      accumulators: %{},
      thresholds: load_default_thresholds(),
      history: [],
      config: %{
        # 1 hour in ms
        accumulation_window: 3600_000,
        max_history_size: 1000,
        decay_factor: 0.95
      }
    }

    # Schedule periodic decay
    schedule_decay()

    {:ok, state}
  end

  @impl true
  def handle_call({:calculate_risk, drift_event, system_id, tenant_id}, _from, state) do
    key = {system_id, tenant_id}

    # Calculate component scores
    components = calculate_risk_components(drift_event, state)

    # Calculate overall score
    overall_score = aggregate_risk_scores(components)

    # Determine severity
    thresholds = Map.get(state.thresholds, system_id) || Map.get(state.thresholds, :default)
    severity = determine_severity(overall_score, thresholds)

    # Generate recommendations
    recommendations = generate_recommendations(components, severity)

    risk_score = %{
      score: overall_score,
      severity: severity,
      components: components,
      recommendations: recommendations,
      timestamp: DateTime.utc_now()
    }

    # Update accumulator
    new_state = update_accumulator(state, key, risk_score)

    # Broadcast risk score update via PubSub
    broadcast_risk_update(risk_score, system_id, tenant_id)

    {:reply, {:ok, risk_score}, new_state}
  end

  @impl true
  def handle_call({:get_cumulative_risk, system_id, tenant_id}, _from, state) do
    key = {system_id, tenant_id}

    case Map.get(state.accumulators, key) do
      nil ->
        {:reply, {:ok, %{cumulative_score: 0.0, event_count: 0}}, state}

      accumulator ->
        {:reply, {:ok, accumulator}, state}
    end
  end

  @impl true
  def handle_call({:generate_report, system_id, tenant_id}, _from, state) do
    key = {system_id, tenant_id}

    report = %{
      system_id: system_id,
      tenant_id: tenant_id,
      current_risk: Map.get(state.accumulators, key, %{cumulative_score: 0.0}),
      history: get_system_history(state.history, key),
      thresholds: Map.get(state.thresholds, system_id, state.thresholds[:default]),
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
  def handle_info(:decay_risks, state) do
    # Apply decay to all accumulators
    new_accumulators =
      Enum.map(state.accumulators, fn {key, acc} ->
        {key, apply_decay(acc, state.config.decay_factor)}
      end)
      |> Map.new()

    schedule_decay()
    {:noreply, %{state | accumulators: new_accumulators}}
  end

  # Private Functions

  defp calculate_risk_components(drift_event, _state) do
    %{
      drift_magnitude: calculate_drift_magnitude(drift_event),
      confidence_impact: calculate_confidence_impact(drift_event),
      temporal_risk: calculate_temporal_risk(drift_event),
      business_impact: estimate_business_impact(drift_event),
      data_quality: assess_data_quality(drift_event)
    }
  end

  defp calculate_drift_magnitude(drift_event) do
    base_score = Map.get(drift_event, :confidence, 0.5)

    multiplier =
      case Map.get(drift_event, :drift_type) do
        :ensemble -> 1.5
        :ks_test -> 1.2
        :psi -> 1.3
        :js_divergence -> 1.1
        _ -> 1.0
      end

    min(base_score * multiplier, 1.0)
  end

  defp calculate_confidence_impact(drift_event) do
    confidence_delta = Map.get(drift_event, :confidence_delta, 0.0)
    abs(confidence_delta) * 2.0
  end

  defp calculate_temporal_risk(drift_event) do
    # Higher risk for sudden changes
    case Map.get(drift_event, :temporal_pattern) do
      :sudden -> 0.9
      :gradual -> 0.3
      :cyclic -> 0.2
      _ -> 0.5
    end
  end

  defp estimate_business_impact(drift_event) do
    # Placeholder for business impact estimation
    # In production, this would consider system criticality
    Map.get(drift_event, :business_impact, 0.5)
  end

  defp assess_data_quality(drift_event) do
    sample_size = Map.get(drift_event, :sample_size, 0)

    cond do
      sample_size < 10 -> 0.2
      sample_size < 100 -> 0.5
      sample_size < 1000 -> 0.8
      true -> 1.0
    end
  end

  defp aggregate_risk_scores(components) do
    weights = %{
      drift_magnitude: 0.30,
      confidence_impact: 0.25,
      temporal_risk: 0.20,
      business_impact: 0.15,
      data_quality: 0.10
    }

    components
    |> Enum.map(fn {key, value} ->
      weight = Map.get(weights, key, 0.0)
      value * weight
    end)
    |> Enum.sum()
    |> min(1.0)
  end

  defp determine_severity(score, thresholds) do
    cond do
      score >= Map.get(thresholds, :critical, 0.9) -> :critical
      score >= Map.get(thresholds, :high, 0.7) -> :high
      score >= Map.get(thresholds, :medium, 0.5) -> :medium
      score >= Map.get(thresholds, :low, 0.3) -> :low
      true -> :negligible
    end
  end

  defp generate_recommendations(components, severity) do
    base_recommendations =
      case severity do
        :critical ->
          [
            "Immediate investigation required",
            "Consider rolling back recent changes",
            "Alert stakeholders immediately"
          ]

        :high ->
          [
            "Schedule urgent review",
            "Increase monitoring frequency",
            "Prepare rollback plan"
          ]

        :medium ->
          [
            "Monitor closely for further drift",
            "Review recent model changes",
            "Update baseline if intentional"
          ]

        :low ->
          [
            "Continue standard monitoring",
            "Document for trend analysis"
          ]

        :negligible ->
          [
            "No action required"
          ]
      end

    # Add component-specific recommendations
    component_recommendations =
      components
      |> Enum.filter(fn {_k, v} -> v > 0.7 end)
      |> Enum.map(fn {component, _} ->
        case component do
          :drift_magnitude -> "Significant distribution shift detected"
          :confidence_impact -> "Model confidence significantly affected"
          :temporal_risk -> "Sudden change pattern detected"
          :business_impact -> "High business impact expected"
          :data_quality -> "Data quality concerns identified"
          _ -> nil
        end
      end)
      |> Enum.filter(& &1)

    base_recommendations ++ component_recommendations
  end

  defp update_accumulator(state, key, risk_score) do
    current =
      Map.get(state.accumulators, key, %{
        cumulative_score: 0.0,
        event_count: 0,
        last_update: nil
      })

    updated = %{
      cumulative_score: current.cumulative_score * 0.9 + risk_score.score * 0.1,
      event_count: current.event_count + 1,
      last_update: DateTime.utc_now(),
      peak_score: max(current[:peak_score] || 0, risk_score.score)
    }

    new_accumulators = Map.put(state.accumulators, key, updated)

    # Add to history
    history_entry = Map.put(risk_score, :key, key)

    new_history =
      [history_entry | state.history]
      |> Enum.take(state.config.max_history_size)

    %{state | accumulators: new_accumulators, history: new_history}
  end

  defp apply_decay(accumulator, decay_factor) do
    %{accumulator | cumulative_score: accumulator.cumulative_score * decay_factor}
  end

  defp get_system_history(history, key) do
    history
    |> Enum.filter(fn entry -> entry[:key] == key end)
    |> Enum.map(fn entry -> Map.delete(entry, :key) end)
    |> Enum.take(100)
  end

  defp load_default_thresholds do
    %{
      default: %{
        critical: 0.9,
        high: 0.7,
        medium: 0.5,
        low: 0.3
      }
    }
  end

  defp schedule_decay do
    # Every minute
    Process.send_after(self(), :decay_risks, 60_000)
  end

  defp broadcast_risk_update(risk_score, system_id, tenant_id) do
    risk_data = Map.put(risk_score, :system_id, system_id)

    # Broadcast to tenant-specific risk channel
    Phoenix.PubSub.broadcast(
      AppAiDrift.PubSub,
      "risk:#{tenant_id}",
      {:risk_updated, risk_data}
    )

    # Also broadcast critical risks to the main drift channel
    if risk_score.severity in [:critical, :high] do
      Phoenix.PubSub.broadcast(
        AppAiDrift.PubSub,
        "drift:#{tenant_id}",
        {:risk_updated, risk_data}
      )
    end

    Logger.info("Broadcast risk update: #{risk_score.severity} for system #{system_id}")
  end
end

defmodule AppAiDrift.Risk.ImpactAnalyzer do
  @moduledoc """
  Analyzes business impact of drift events.
  """

  def analyze_impact(drift_event, context) do
    %{
      financial_impact: estimate_financial_impact(drift_event, context),
      operational_impact: estimate_operational_impact(drift_event, context),
      compliance_impact: estimate_compliance_impact(drift_event, context),
      reputation_impact: estimate_reputation_impact(drift_event, context)
    }
  end

  defp estimate_financial_impact(_event, _context), do: 0.5
  defp estimate_operational_impact(_event, _context), do: 0.4
  defp estimate_compliance_impact(_event, _context), do: 0.3
  defp estimate_reputation_impact(_event, _context), do: 0.2
end

defmodule AppAiDrift.Risk.RiskAccumulator do
  @moduledoc """
  Accumulates risk over time windows.
  """

  def new do
    %{
      window_1h: [],
      window_24h: [],
      window_7d: []
    }
  end

  def add_event(accumulator, event) do
    now = System.monotonic_time(:millisecond)

    accumulator
    |> Map.update!(:window_1h, &add_to_window(&1, event, now, 3600_000))
    |> Map.update!(:window_24h, &add_to_window(&1, event, now, 86400_000))
    |> Map.update!(:window_7d, &add_to_window(&1, event, now, 604800_000))
  end

  defp add_to_window(window, event, now, max_age) do
    [{now, event} | window]
    |> Enum.filter(fn {timestamp, _} -> now - timestamp <= max_age end)
  end
end

defmodule AppAiDrift.Risk.ThresholdManager do
  @moduledoc """
  Manages dynamic risk thresholds.
  """

  def adjust_thresholds(current_thresholds, _historical_data) do
    # Adaptive threshold adjustment based on historical patterns
    current_thresholds
  end
end
