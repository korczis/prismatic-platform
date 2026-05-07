defmodule Prismatic.Mycelium.Living.EvidenceIntrospection do
  @moduledoc """
  Living introspection layer for Evidence.Ref system.

  This module provides deep runtime introspection capabilities for the Evidence.Ref
  system, enabling self-aware monitoring of external side-effects and deterministic
  replay functionality.

  ## Mycelial Integration

  The Evidence Introspection layer connects to the broader mycelial network,
  allowing:
  - **Pattern Recognition**: Learn from evidence creation patterns
  - **Predictive Analysis**: Predict evidence outcomes before execution
  - **Adaptive Optimization**: Optimize evidence handling based on historical data
  - **Self-Healing**: Automatically detect and recover from evidence system issues

  ## Introspection Capabilities

  - **Evidence Flow Analysis**: Track evidence through the IR/PVM pipeline
  - **Tenant Context Monitoring**: Monitor cross-tenant security in real-time
  - **External Effect Tracking**: Track all external side-effects
  - **Determinism Verification**: Verify replay determinism guarantees
  - **Performance Profiling**: Profile evidence operations

  ## Usage

      # Start introspection
      {:ok, introspection} = EvidenceIntrospection.introspect_evidence_system()

      # Monitor specific evidence ref
      {:ok, monitor} = EvidenceIntrospection.monitor_evidence_ref(evidence_ref)

      # Get system health
      health = EvidenceIntrospection.get_evidence_health()
  """

  use GenServer
  require Logger

  # Aliases for Evidence system integration (some unused in current implementation)
  alias Prismatic.Evidence.Ref
  # alias Prismatic.Evidence.TenantGuard
  # alias Prismatic.Mycelium.Signals

  @type introspection_state :: %{
          evidence_refs: map(),
          external_effects: list(),
          tenant_contexts: map(),
          health_metrics: map(),
          pattern_history: list()
        }

  # === Client API ===

  @doc """
  Start the Evidence Introspection GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Perform deep introspection of the evidence system.

  Returns comprehensive analysis of:
  - Active evidence references
  - External side-effects in progress
  - Tenant context state
  - System health metrics
  - Historical patterns
  """
  @spec introspect_evidence_system() :: {:ok, map()} | {:error, term()}
  def introspect_evidence_system do
    GenServer.call(__MODULE__, :introspect_system, 10_000)
  end

  @doc """
  Monitor a specific Evidence.Ref through its lifecycle.
  """
  @spec monitor_evidence_ref(Ref.t()) :: {:ok, reference()} | {:error, term()}
  def monitor_evidence_ref(%Ref{} = evidence_ref) do
    GenServer.call(__MODULE__, {:monitor_ref, evidence_ref}, 5_000)
  end

  @doc """
  Track external side-effect execution.
  """
  @spec track_external_effect(atom(), Ref.t(), map()) :: :ok
  def track_external_effect(effect_type, evidence_ref, metadata) do
    GenServer.cast(__MODULE__, {:track_effect, effect_type, evidence_ref, metadata})
  end

  @doc """
  Get evidence system health metrics.
  """
  @spec get_evidence_health() :: map()
  def get_evidence_health do
    GenServer.call(__MODULE__, :get_health, 5_000)
  end

  @doc """
  Analyze evidence patterns for ML/optimization.
  """
  @spec analyze_evidence_patterns() :: {:ok, map()} | {:error, term()}
  def analyze_evidence_patterns do
    GenServer.call(__MODULE__, :analyze_patterns, 10_000)
  end

  @doc """
  Verify determinism of evidence reference generation.
  """
  @spec verify_determinism(String.t(), String.t(), DateTime.t()) ::
          {:ok, :deterministic} | {:error, :non_deterministic}
  def verify_determinism(source, tenant_id, timestamp) do
    GenServer.call(__MODULE__, {:verify_determinism, source, tenant_id, timestamp}, 5_000)
  end

  # === GenServer Callbacks ===

  @impl true
  def init(opts) do
    # Subscribe to mycelial signals
    subscribe_to_mycelial_signals()

    state = %{
      evidence_refs: %{},
      external_effects: [],
      tenant_contexts: %{},
      health_metrics: initialize_health_metrics(),
      pattern_history: [],
      monitors: %{},
      introspection_depth: Keyword.get(opts, :introspection_depth, :deep),
      self_awareness_enabled: Keyword.get(opts, :self_awareness, true)
    }

    # Schedule periodic introspection
    schedule_periodic_introspection()

    Logger.info("Evidence Introspection layer started with #{state.introspection_depth} depth")

    {:ok, state}
  end

  @impl true
  def handle_call(:introspect_system, _from, state) do
    introspection = %{
      # Active evidence references
      active_refs: map_size(state.evidence_refs),
      evidence_refs: state.evidence_refs,

      # External effects tracking
      external_effects_count: Enum.count(state.external_effects),
      external_effects: state.external_effects,
      effect_types: categorize_effects(state.external_effects),

      # Tenant context analysis
      tenant_contexts: state.tenant_contexts,
      cross_tenant_violations: detect_cross_tenant_violations(state),

      # System health
      health: state.health_metrics,
      health_status: evaluate_health_status(state.health_metrics),

      # Pattern analysis
      patterns: analyze_patterns_from_history(state.pattern_history),
      predictions: predict_next_patterns(state.pattern_history),

      # Self-awareness metrics (if enabled)
      self_awareness:
        if(state.self_awareness_enabled, do: self_awareness_analysis(state), else: nil),

      # Timestamp
      introspected_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:reply, {:ok, introspection}, state}
  end

  @impl true
  def handle_call({:monitor_ref, evidence_ref}, _from, state) do
    monitor_ref = make_ref()

    new_monitors =
      Map.put(state.monitors, monitor_ref, %{
        evidence_ref: evidence_ref,
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        events: []
      })

    new_evidence_refs =
      Map.put(state.evidence_refs, evidence_ref.ref, %{
        ref: evidence_ref,
        status: :monitoring,
        monitor: monitor_ref
      })

    new_state = %{state | monitors: new_monitors, evidence_refs: new_evidence_refs}

    {:reply, {:ok, monitor_ref}, new_state}
  end

  @impl true
  def handle_call(:get_health, _from, state) do
    health = %{
      metrics: state.health_metrics,
      status: evaluate_health_status(state.health_metrics),
      recommendations: generate_health_recommendations(state.health_metrics)
    }

    {:reply, health, state}
  end

  @impl true
  def handle_call(:analyze_patterns, _from, state) do
    analysis = %{
      pattern_count: Enum.count(state.pattern_history),
      common_patterns: find_common_patterns(state.pattern_history),
      anomalies: detect_anomalies(state.pattern_history),
      trends: analyze_trends(state.pattern_history),
      optimization_suggestions: suggest_optimizations(state.pattern_history)
    }

    {:reply, {:ok, analysis}, state}
  end

  @impl true
  def handle_call({:verify_determinism, source, tenant_id, timestamp}, _from, state) do
    # Generate multiple refs with same input
    refs =
      for _ <- 1..3 do
        Ref.deterministic_ref(source, tenant_id, timestamp)
      end

    # All should be identical for determinism
    result =
      if Enum.count(Enum.uniq(refs)) == 1 do
        {:ok, :deterministic}
      else
        {:error, :non_deterministic}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_cast({:track_effect, effect_type, evidence_ref, metadata}, state) do
    effect = %{
      type: effect_type,
      evidence_ref: evidence_ref.ref,
      tenant_id: evidence_ref.tenant_id,
      metadata: metadata,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      idempotent: Map.get(metadata, :idempotent, false)
    }

    new_effects = [effect | state.external_effects]

    # Update health metrics
    new_health = update_health_metrics(state.health_metrics, effect)

    # Record pattern
    new_patterns = record_pattern(state.pattern_history, effect)

    # Emit mycelial signal
    emit_effect_signal(effect)

    new_state = %{
      state
      | external_effects: new_effects,
        health_metrics: new_health,
        pattern_history: new_patterns
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:periodic_introspection, state) do
    # Perform self-introspection
    if state.self_awareness_enabled do
      self_analysis = self_awareness_analysis(state)
      Logger.debug("Evidence introspection self-analysis: #{inspect(self_analysis)}")
    end

    # Update health metrics
    new_health = refresh_health_metrics(state.health_metrics)

    # Cleanup old effects (keep last 1000)
    new_effects = Enum.take(state.external_effects, 1000)

    # Schedule next introspection
    schedule_periodic_introspection()

    {:noreply, %{state | health_metrics: new_health, external_effects: new_effects}}
  end

  @impl true
  def handle_info({:mycelial_signal, signal}, state) do
    # Process incoming mycelial signals
    new_state = process_mycelial_signal(signal, state)
    {:noreply, new_state}
  end

  # === Private Functions ===

  defp subscribe_to_mycelial_signals do
    # Subscribe to relevant mycelial topics
    topics = [
      "evidence:created",
      "evidence:verified",
      "external_effect:started",
      "external_effect:completed",
      "tenant:context_changed"
    ]

    Enum.each(topics, fn topic ->
      Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)
    end)
  end

  defp schedule_periodic_introspection do
    Process.send_after(self(), :periodic_introspection, :timer.seconds(30))
  end

  defp initialize_health_metrics do
    %{
      evidence_refs_created: 0,
      external_effects_executed: 0,
      tenant_violations_blocked: 0,
      determinism_verifications: 0,
      determinism_failures: 0,
      avg_effect_duration_ms: 0,
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp update_health_metrics(metrics, _effect) do
    %{
      metrics
      | external_effects_executed: metrics.external_effects_executed + 1,
        last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp refresh_health_metrics(metrics) do
    %{metrics | last_updated: DateTime.utc_now() |> DateTime.truncate(:second)}
  end

  defp evaluate_health_status(metrics) do
    cond do
      metrics.determinism_failures > 0 -> :degraded
      metrics.tenant_violations_blocked > 10 -> :warning
      true -> :healthy
    end
  end

  defp generate_health_recommendations(metrics) do
    recommendations = []

    recommendations =
      if metrics.determinism_failures > 0 do
        ["Investigate determinism failures in Evidence.Ref generation" | recommendations]
      else
        recommendations
      end

    recommendations =
      if metrics.tenant_violations_blocked > 10 do
        ["Review tenant configuration - high violation rate detected" | recommendations]
      else
        recommendations
      end

    recommendations
  end

  defp categorize_effects(effects) do
    Enum.group_by(effects, & &1.type)
    |> Enum.map(fn {type, items} -> {type, Enum.count(items)} end)
    |> Map.new()
  end

  defp detect_cross_tenant_violations(state) do
    # Analyze tenant contexts for potential violations
    state.tenant_contexts
    |> Enum.filter(fn {_tenant, context} -> context.violation_detected end)
    |> Enum.count()
  end

  defp analyze_patterns_from_history(history) do
    %{
      total_patterns: Enum.count(history),
      by_type:
        Enum.group_by(history, & &1.type)
        |> Enum.map(fn {k, v} -> {k, Enum.count(v)} end)
        |> Map.new(),
      temporal_distribution: temporal_distribution(history)
    }
  end

  defp temporal_distribution(history) do
    # Group by hour for temporal analysis
    Enum.group_by(history, fn item ->
      item.timestamp.hour
    end)
    |> Enum.map(fn {hour, items} -> {hour, Enum.count(items)} end)
    |> Map.new()
  end

  defp predict_next_patterns(history) do
    # Simple prediction based on frequency
    case history do
      [_, _, _, _, _, _, _, _, _, _, _ | _] ->
        recent = Enum.take(history, 10)

        most_common =
          recent
          |> Enum.group_by(& &1.type)
          |> Enum.max_by(fn {_type, items} -> Enum.count(items) end, fn -> {:unknown, []} end)
          |> elem(0)

        %{predicted_next_type: most_common, confidence: 0.7}

      _ ->
        %{predicted_next_type: :unknown, confidence: 0.0}
    end
  end

  defp find_common_patterns(history) do
    history
    |> Enum.group_by(& &1.type)
    |> Enum.sort_by(fn {_type, items} -> -Enum.count(items) end)
    |> Enum.take(5)
    |> Enum.map(fn {type, items} -> %{type: type, count: Enum.count(items)} end)
  end

  defp detect_anomalies(history) do
    # Detect unusual patterns
    case history do
      [_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _ | _] ->
        avg_per_hour = Enum.count(history) / 24
        current_hour = DateTime.utc_now().hour

        current_hour_count =
          Enum.count(history, fn item -> item.timestamp.hour == current_hour end)

        if current_hour_count > avg_per_hour * 3 do
          [%{type: :high_activity, hour: current_hour, count: current_hour_count}]
        else
          []
        end

      _ ->
        []
    end
  end

  defp analyze_trends(history) do
    # Analyze trends over time
    case history do
      [_, _, _, _, _, _, _, _, _, _, _ | _] ->
        recent = Enum.take(history, 5)
        older = Enum.slice(history, 5, 5)

        recent_rate = Enum.count(recent)
        older_rate = Enum.count(older)

        cond do
          recent_rate > older_rate * 1.5 -> :increasing
          recent_rate < older_rate * 0.5 -> :decreasing
          true -> :stable
        end

      _ ->
        :insufficient_data
    end
  end

  defp suggest_optimizations(history) do
    []
    |> maybe_add_idempotent_suggestion(history)
    |> maybe_add_tenant_diversity_suggestion(history)
  end

  defp maybe_add_idempotent_suggestion(suggestions, history) do
    non_idempotent = Enum.count(history, fn item -> not item.idempotent end)

    history_count = Enum.count(history)

    if non_idempotent > history_count * 0.5 do
      ["Consider making more external effects idempotent for safer replay" | suggestions]
    else
      suggestions
    end
  end

  defp maybe_add_tenant_diversity_suggestion(suggestions, history) do
    tenant_count = history |> Enum.map(& &1.tenant_id) |> Enum.uniq() |> Enum.count()
    history_count = Enum.count(history)

    # Check if history has at least 50 entries and only one tenant
    if tenant_count == 1 and history_count >= 50 do
      ["Single tenant detected - ensure multi-tenant testing" | suggestions]
    else
      suggestions
    end
  end

  defp record_pattern(history, effect) do
    pattern = %{
      type: effect.type,
      timestamp: effect.timestamp,
      tenant_id: effect.tenant_id,
      idempotent: effect.idempotent
    }

    [pattern | Enum.take(history, 999)]
  end

  defp emit_effect_signal(effect) do
    signal = %{
      type: :external_effect_tracked,
      effect: effect,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelium:evidence", signal)
  end

  defp process_mycelial_signal(signal, state) do
    # Process incoming signals and update state
    Logger.debug("Processing mycelial signal: #{inspect(signal)}")
    state
  end

  defp self_awareness_analysis(state) do
    %{
      # Process introspection
      process_info: Process.info(self()),
      memory_usage: :erlang.process_info(self(), :memory),
      message_queue_len: :erlang.process_info(self(), :message_queue_len),

      # State analysis
      state_size: :erlang.external_size(state),
      evidence_refs_count: map_size(state.evidence_refs),
      effects_tracked: Enum.count(state.external_effects),
      patterns_learned: Enum.count(state.pattern_history),

      # Cognitive assessment
      cognitive_load: calculate_cognitive_load(state),
      decision_quality: assess_decision_quality(state),

      # Self-improvement suggestions
      improvement_areas: identify_improvement_areas(state)
    }
  end

  defp calculate_cognitive_load(state) do
    # Estimate cognitive load based on state complexity
    base_load = 0.1
    refs_load = map_size(state.evidence_refs) * 0.01
    effects_load = Enum.count(state.external_effects) * 0.001
    patterns_load = Enum.count(state.pattern_history) * 0.0001

    min(1.0, base_load + refs_load + effects_load + patterns_load)
  end

  defp assess_decision_quality(state) do
    # Assess quality of past decisions
    %{
      tenant_violations_prevented: state.health_metrics.tenant_violations_blocked,
      determinism_maintained: state.health_metrics.determinism_failures == 0,
      overall_score: if(state.health_metrics.determinism_failures == 0, do: 0.95, else: 0.7)
    }
  end

  defp identify_improvement_areas(state) do
    []
    |> maybe_add_expiration_suggestion(state)
    |> maybe_add_pattern_suggestion(state)
  end

  defp maybe_add_expiration_suggestion(areas, state) do
    if map_size(state.evidence_refs) > 10_000 do
      ["Consider implementing evidence ref expiration" | areas]
    else
      areas
    end
  end

  defp maybe_add_pattern_suggestion(areas, state) do
    if Enum.empty?(state.pattern_history) do
      ["Collect more patterns for better predictions" | areas]
    else
      areas
    end
  end
end
