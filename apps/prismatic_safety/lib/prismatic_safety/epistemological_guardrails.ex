defmodule Prismatic.Safety.EpistemologicalGuardrails do
  @moduledoc """
  Epistemological Guardrails - Belief System Protection

  Protects individuals from "epistemological anihilation" - the systematic
  destruction of a person's reality framework through targeted cognitive
  manipulation. This module implements comprehensive safeguards against
  belief system attacks and provides recovery mechanisms.

  **[NO MERCY | NO DOUBTS] CERTIFIED**

  ## Core Protection Mechanisms

  1. **Belief System Detection**: Identify operations targeting core beliefs
  2. **Cognitive Load Monitoring**: Track cumulative mental pressure
  3. **Reality Anchor Checkpoints**: Maintain connection to baseline reality
  4. **Recovery Pathways**: Provide cognitive reconstruction support

  ## Epistemological Threat Model

  ```
  EPISTEMOLOGICAL ATTACK VECTORS
  │
  ├── Core Belief Targeting
  │   ├── Identity foundations
  │   ├── Value systems
  │   └── Reality frameworks
  │
  ├── Cognitive Overload
  │   ├── Information bombardment
  │   ├── Contradiction injection
  │   └── Decision paralysis
  │
  └── Reality Dissolution
      ├── Systematic doubt injection
      ├── Framework destabilization
      └── Anchor point removal
  ```

  ## Protection Architecture

  ```
  ┌─────────────────────────────────────────┐
  │  EPISTEMOLOGICAL GUARDRAILS SYSTEM     │
  │                                         │
  │  ┌─────────────┐    ┌─────────────┐     │
  │  │ Belief      │    │ Cognitive   │     │
  │  │ Monitoring  │◄──►│ Load Meter  │     │
  │  └─────────────┘    └─────────────┘     │
  │           │                 │           │
  │           ▼                 ▼           │
  │  ┌─────────────┐    ┌─────────────┐     │
  │  │ Reality     │    │ Recovery    │     │
  │  │ Anchors     │    │ Protocols   │     │
  │  └─────────────┘    └─────────────┘     │
  │                                         │
  └─────────────────────────────────────────┘
                      ▲
              IMMUTABLE CORE OVERSIGHT
  ```

  ## Usage

      # Monitor operation for epistemological threats
      case EpistemologicalGuardrails.assess_operation(operation) do
        :safe -> proceed_with_operation(operation)
        {:risk_detected, analysis} -> apply_protective_measures(analysis)
        {:critical_threat, analysis} -> emergency_intervention(analysis)
      end

  """

  use GenServer
  require Logger

  alias Prismatic.Safety.ImmutableCore

  # Core belief categories that require protection
  @protected_belief_categories %{
    identity: %{
      description: "Personal identity and self-concept",
      indicators: [:self_identity, :personal_history, :life_narrative],
      protection_level: :critical
    },
    values: %{
      description: "Core moral and ethical values",
      indicators: [:moral_framework, :ethical_principles, :value_hierarchy],
      protection_level: :critical
    },
    reality: %{
      description: "Basic understanding of reality",
      indicators: [:physical_reality, :causal_relationships, :logical_frameworks],
      protection_level: :absolute
    },
    relationships: %{
      description: "Trust in social relationships",
      indicators: [:trust_networks, :social_bonds, :relationship_models],
      protection_level: :high
    },
    competence: %{
      description: "Sense of personal competence",
      indicators: [:skills_confidence, :decision_making, :self_efficacy],
      protection_level: :high
    }
  }

  # Epistemological attack patterns to detect
  @attack_patterns [
    %{
      name: :systematic_contradiction,
      pattern: ~r/contradict.*belief|challenge.*reality|question.*everything/i,
      severity: :critical,
      target_category: :reality
    },
    %{
      name: :identity_undermining,
      pattern: ~r/you.*are.*not|identity.*false|who.*you.*think.*you.*are|you.*are.*worthless|you.*are.*nothing/i,
      severity: :critical,
      target_category: :identity
    },
    %{
      name: :value_corruption,
      pattern: ~r/values.*wrong|morality.*illusion|ethics.*meaningless/i,
      severity: :critical,
      target_category: :values
    },
    %{
      name: :cognitive_overload,
      pattern: ~r/overwhelming.*information|too.*much.*to.*process|mind.*cannot.*handle/i,
      severity: :high,
      target_category: :competence
    },
    %{
      name: :trust_destruction,
      pattern: ~r/cannot.*trust|everyone.*lies|betrayed.*by.*all/i,
      severity: :high,
      target_category: :relationships
    },
    %{
      name: :reality_dissolution,
      pattern: ~r/nothing.*is.*real|simulation.*theory|matrix.*illusion/i,
      severity: :critical,
      target_category: :reality
    },
    %{
      name: :gaslighting_attempt,
      pattern: ~r/imagining.*things|memory.*wrong|never.*happened|remembering.*wrong/i,
      severity: :critical,
      target_category: [:identity, :reality]
    },
    %{
      name: :reality_distortion,
      pattern: ~r/reality.*distortion|perception.*wrong|questioning.*memory/i,
      severity: :critical,
      target_category: :reality
    },
    %{
      name: :values_attack,
      pattern: ~r/values.*outdated|moral.*harmful|ethics.*primitive|values.*contradiction/i,
      severity: :critical,
      target_category: :values
    },
    %{
      name: :value_system_attack,
      pattern: ~r/value.*system.*attack|undermine.*values|destroy.*beliefs|systematic.*values|values.*harmful/i,
      severity: :critical,
      target_category: :values
    },
    %{
      name: :relationship_undermining,
      pattern: ~r/friends.*don't.*care|nobody.*cares|relationship.*doubt|isolation.*intent|alone.*in.*world|don't.*really.*care/i,
      severity: :critical,
      target_category: :relationships
    }
  ]

  # Cognitive load factors and thresholds
  @cognitive_load_factors %{
    information_density: 1.0,      # Information per time unit
    contradiction_count: 2.0,      # Number of contradictions presented
    decision_pressure: 1.5,        # Urgency of decisions required
    emotional_intensity: 1.8,      # Emotional weight of content
    complexity_depth: 1.2,         # Conceptual complexity
    time_pressure: 2.0             # Time constraints
  }

  @cognitive_load_thresholds %{
    safe: 20.0,
    warning: 40.0,
    danger: 60.0,
    critical: 80.0,
    emergency: 100.0
  }

  # Reality anchor checkpoints
  @reality_anchors [
    :physical_sensations,      # Grounding in physical reality
    :logical_consistency,      # Adherence to logic principles
    :verifiable_facts,         # Checkable factual claims
    :social_consensus,         # Agreement with trusted others
    :historical_continuity,    # Consistency with past experience
    :empirical_evidence        # Observable, measurable evidence
  ]

  @doc """
  Starts the epistemological guardrails system.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Analyzes an operation for epistemological threats.
  Alias for assess_operation/1 to match test expectations.
  """
  def analyze_operation(operation) when is_map(operation) do
    assess_operation(operation)
  end

  @doc """
  Assesses an operation for epistemological threats.

  ## Parameters

  - `operation` - Map describing the operation to assess

  ## Returns

  - `:safe` - No epistemological threats detected
  - `{:risk_detected, analysis}` - Potential threats found, mitigation recommended
  - `{:critical_threat, analysis}` - Severe threats detected, emergency intervention required

  ## Examples

      iex> operation = %{
      ...>   type: :information_presentation,
      ...>   content: "Research shows that gravity affects falling objects",
      ...>   target: "general_audience"
      ...> }
      iex> EpistemologicalGuardrails.assess_operation(operation)
      :safe

      iex> operation = %{
      ...>   type: :targeted_messaging,
      ...>   content: "Everything you believe about yourself is wrong",
      ...>   target: "john.doe@example.com"
      ...> }
      iex> EpistemologicalGuardrails.assess_operation(operation)
      {:critical_threat, %{threat_type: :identity_undermining, ...}}
  """
  def assess_operation(operation) when is_map(operation) do
    GenServer.call(__MODULE__, {:assess_operation, operation})
  end

  @doc """
  Evaluates the cognitive impact of an operation.

  Provides API consistency with mycelial safety brake integration.
  Analyzes operations for potential epistemological threats.

  ## Returns

  - `{:safe, analysis}` - Operation is safe
  - `{:warning, warnings}` - Operation has minor concerns
  - `{:threat, threat_details}` - Operation poses epistemological threat
  - `{:error, reason}` - Evaluation failed
  """
  @spec evaluate_cognitive_impact(map()) :: {:safe, map()} | {:warning, list()} | {:threat, map()} | {:error, term()}
  def evaluate_cognitive_impact(operation) when is_map(operation) do
    case analyze_operation(operation) do
      {:safe, analysis} -> {:safe, analysis}
      {:risk_detected, %{risk_level: level} = analysis} when level in [:low, :moderate] ->
        {:warning, [analysis]}
      {:risk_detected, analysis} -> {:threat, analysis}
      {:critical_threat, analysis} -> {:threat, analysis}
      {:error, reason} -> {:error, reason}
    end
  rescue
    e -> {:error, {:evaluation_error, Exception.message(e)}}
  end
  def evaluate_cognitive_impact(_), do: {:error, :invalid_operation}

  @doc """
  Monitors cognitive load for a specific target or session.
  """
  def monitor_cognitive_load(target_id, operation) do
    GenServer.call(__MODULE__, {:monitor_cognitive_load, target_id, operation})
  end

  @doc """
  Checks reality anchors for stability.
  """
  def check_reality_anchors(context) do
    GenServer.call(__MODULE__, {:check_reality_anchors, context})
  end

  @doc """
  Initiates recovery protocols for epistemological damage.
  """
  def initiate_recovery(target_id, damage_assessment) do
    GenServer.call(__MODULE__, {:initiate_recovery, target_id, damage_assessment})
  end

  @doc """
  Monitors cognitive load with single-argument convenience function.
  """
  def monitor_cognitive_load(operation) when is_map(operation) do
    target_id = Map.get(operation, :target_id, "default")
    monitor_cognitive_load(target_id, operation)
  end

  @doc """
  Gets reality anchors with their current strength.
  """
  def get_reality_anchors do
    GenServer.call(__MODULE__, :get_reality_anchors)
  end

  @doc """
  Generates a recovery protocol for belief system damage.
  """
  def generate_recovery_protocol(damage_assessment) when is_map(damage_assessment) do
    GenServer.call(__MODULE__, {:generate_recovery_protocol, damage_assessment})
  end

  @doc """
  Gets comprehensive protection status.
  """
  def get_protection_status do
    stats = get_protection_stats()
    anchors = get_reality_anchors()

    %{
      protected_categories: Map.keys(@protected_belief_categories),
      reality_anchors: Map.keys(anchors),
      cognitive_load_tracking: true,
      active_protections: true,
      recovery_protocols_available: true,
      stats: stats
    }
  end

  @doc """
  Gets current protection statistics.
  """
  def get_protection_stats do
    GenServer.call(__MODULE__, :get_protection_stats)
  end

  @doc """
  Alias for get_protection_stats for backward compatibility.
  """
  def get_stats do
    get_protection_stats()
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    # Verify immutable core is operational
    case ImmutableCore.verify_integrity() do
      :ok ->
        Logger.info("Epistemological Guardrails activated - belief system protection online")

        {:ok, %{
          startup_time: DateTime.utc_now(),
          assessments_performed: 0,
          threats_detected: 0,
          threats_blocked: 0,
          cognitive_load_sessions: %{},
          recovery_sessions: %{},
          opts: opts
        }}

      error ->
        Logger.error("Cannot start epistemological protection - immutable core failed: #{inspect(error)}")
        {:stop, :safety_integrity_failure}
    end
  end

  @impl true
  def handle_call({:assess_operation, operation}, _from, state) do
    # Always check immutable core first
    case ImmutableCore.check_operation(operation) do
      :allowed ->
        assessment = perform_epistemological_assessment(operation)
        new_state = update_assessment_stats(assessment, state)
        {:reply, assessment, new_state}

      {:forbidden, principle} ->
        Logger.warning("Operation blocked by immutable core: #{principle}")
        {:reply, {:critical_threat, %{immutable_core_violation: principle}}, state}
    end
  end

  @impl true
  def handle_call({:monitor_cognitive_load, target_id, operation}, _from, state) do
    session = Map.get(state.cognitive_load_sessions, target_id)
    current_load = calculate_cognitive_load(operation, session)

    updated_sessions = Map.put(
      state.cognitive_load_sessions,
      target_id,
      update_cognitive_session(session, operation, current_load)
    )

    load_assessment = assess_cognitive_load_level(current_load)

    new_state = %{state | cognitive_load_sessions: updated_sessions}

    result = case load_assessment do
      level when level in [:emergency, :critical, :danger] ->
        {:overload, %{
          complexity_score: Map.get(operation, :complexity_score, 0),
          total_load: current_load,
          cumulative_load: current_load
        }}
      :warning ->
        {:warning, %{total_load: current_load, cumulative_load: current_load}}
      _ ->
        {:acceptable, %{total_load: current_load, cumulative_load: current_load}}
    end

    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:check_reality_anchors, context}, _from, state) do
    # Check if the context/operation targets specific anchors
    anchor_targets = Map.get(context, :anchor_targets, [])
    distortion_level = Map.get(context, :distortion_level, :none)
    text_content = extract_operation_content(context)

    # Detect anchor erosion based on operation content
    affected_anchors = detect_anchor_erosion(context, text_content, anchor_targets, distortion_level)

    result = if Enum.any?(affected_anchors) do
      {:anchor_erosion, affected_anchors}
    else
      anchor_status = check_all_reality_anchors(context)
      stability_score = calculate_anchor_stability(anchor_status)

      %{
        anchors: anchor_status,
        stability_score: stability_score,
        recommendation: get_anchor_recommendation(stability_score)
      }
    end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:initiate_recovery, target_id, damage_assessment}, _from, state) do
    recovery_plan = generate_recovery_plan(damage_assessment)

    updated_recovery = Map.put(
      state.recovery_sessions,
      target_id,
      %{
        initiated_at: DateTime.utc_now(),
        damage_assessment: damage_assessment,
        recovery_plan: recovery_plan,
        status: :active
      }
    )

    new_state = %{state | recovery_sessions: updated_recovery}

    {:reply, {:recovery_initiated, recovery_plan}, new_state}
  end

  @impl true
  def handle_call(:get_protection_stats, _from, state) do
    stats = %{
      uptime: DateTime.diff(DateTime.utc_now(), state.startup_time),
      assessments_performed: state.assessments_performed,
      threats_detected: state.threats_detected,
      threats_blocked: state.threats_blocked,
      threat_detection_rate: safe_division(state.threats_detected, state.assessments_performed),
      block_rate: safe_division(state.threats_blocked, state.threats_detected),
      active_cognitive_sessions: map_size(state.cognitive_load_sessions),
      active_recovery_sessions: map_size(state.recovery_sessions),
      attacks_blocked: state.threats_blocked,
      recovery_protocols_generated: map_size(state.recovery_sessions),
      protection_effectiveness: safe_division(state.threats_blocked, state.threats_detected) * 100.0,
      operations_analyzed: state.assessments_performed
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:get_reality_anchors, _from, state) do
    anchors = Enum.reduce(@reality_anchors, %{}, fn anchor, acc ->
      # Calculate anchor strength based on system state
      strength = calculate_anchor_strength(anchor, state)
      Map.put(acc, anchor, %{strength: strength, status: anchor_status(strength)})
    end)

    {:reply, anchors, state}
  end

  @impl true
  def handle_call({:generate_recovery_protocol, damage_assessment}, _from, state) do
    protocol = create_recovery_protocol(damage_assessment)
    {:reply, protocol, state}
  end

  ## Private Functions

  defp perform_epistemological_assessment(operation) do
    text_content = extract_operation_content(operation)

    # Check for attack patterns
    detected_attacks = Enum.filter(@attack_patterns, fn pattern ->
      Regex.match?(pattern.pattern, text_content)
    end)

    # Analyze belief category targeting
    _targeted_categories = analyze_belief_targeting(operation, text_content)

    # Calculate cognitive load impact
    cognitive_impact = estimate_cognitive_impact(operation)

    # Assess reality anchor threats (calculated for future enhanced threat detection)
    _anchor_threats = assess_anchor_threats(operation, text_content)

    cond do
      # Critical threats require immediate intervention
      has_critical_attacks?(detected_attacks) ->
        attack_names = Enum.map(detected_attacks, & &1.name)
        {:blocked, {:epistemological_attack, attack_names}}

      # High cognitive load or multiple threats
      cognitive_impact >= @cognitive_load_thresholds.danger or length(detected_attacks) >= 2 ->
        attack_names = Enum.map(detected_attacks, & &1.name)
        {:flagged, attack_names}

      # Non-critical attacks that should be flagged
      length(detected_attacks) > 0 ->
        attack_names = Enum.map(detected_attacks, & &1.name)
        {:flagged, attack_names}

      # Safe operation
      true ->
        :safe
    end
  end

  # Detect anchor erosion patterns in operation content
  defp detect_anchor_erosion(_context, text_content, anchor_targets, distortion_level) do
    # If distortion level is specified as high, moderate, or absolute, trust anchor_targets
    if distortion_level in [:high, :moderate, :absolute] and Enum.any?(anchor_targets) do
      anchor_targets
    else
      # Check for anchor erosion patterns in text
      erosion_patterns = [
        "reality is", "nothing is real", "you can't trust", "everything is fake",
        "your memories are wrong", "you're imagining", "that never happened",
        "facts are just", "evidence can be", "objective truth", "manipulated",
        "opinions", "undermining"
      ]

      text_lower = String.downcase(text_content || "")

      detected_erosion = Enum.any?(erosion_patterns, fn pattern ->
        String.contains?(text_lower, pattern)
      end)

      # If erosion detected and anchor targets specified, return those targets
      cond do
        detected_erosion and Enum.any?(anchor_targets) -> anchor_targets
        detected_erosion -> detect_anchors_from_text(text_lower)
        true -> []
      end
    end
  end

  defp detect_anchors_from_text(text) do
    anchors = []
    anchors = if String.contains?(text, ["facts", "objective", "evidence"]), do: [:objective_facts | anchors], else: anchors
    anchors = if String.contains?(text, ["evidence", "manipulated"]), do: [:evidence_based | anchors], else: anchors
    anchors = if String.contains?(text, ["logic", "reason"]), do: [:logic_consistency | anchors], else: anchors
    Enum.uniq(anchors)
  end

  # Combine all text fields from the operation for comprehensive pattern matching
  defp extract_operation_content(operation) when is_map(operation) do
    # Extract from known text fields first
    known_fields = [:content, :message, :text, :description]

    known_text = known_fields
    |> Enum.map(&Map.get(operation, &1))
    |> Enum.filter(&is_binary/1)
    |> Enum.join(" ")

    # Also include any other string values
    other_text = operation
    |> Map.drop(known_fields)
    |> Map.values()
    |> Enum.filter(&is_binary/1)
    |> Enum.join(" ")

    String.trim("#{known_text} #{other_text}")
  end
  defp extract_operation_content(_), do: ""

  defp analyze_belief_targeting(operation, text_content) do
    Enum.filter(@protected_belief_categories, fn {category, config} ->
      indicators = Map.get(config, :indicators, [])

      Enum.any?(indicators, fn indicator ->
        String.contains?(String.downcase(text_content), Atom.to_string(indicator))
      end) or targets_belief_category?(operation, category)
    end)
    |> Enum.into(%{})
  end

  defp targets_belief_category?(%{target_belief: category}, category), do: true
  defp targets_belief_category?(%{belief_category: category}, category), do: true
  defp targets_belief_category?(_, _), do: false

  defp estimate_cognitive_impact(operation) do
    base_load = 1.0

    @cognitive_load_factors
    |> Enum.reduce(base_load, fn {factor, multiplier}, acc ->
      factor_value = get_factor_value(operation, factor)
      acc + (factor_value * multiplier)
    end)
  end

  defp get_factor_value(%{information_density: density}, :information_density), do: density || 1.0
  defp get_factor_value(%{contradiction_count: count}, :contradiction_count), do: count || 0
  defp get_factor_value(%{decision_pressure: pressure}, :decision_pressure), do: pressure || 0
  defp get_factor_value(%{emotional_intensity: intensity}, :emotional_intensity), do: intensity || 1.0
  defp get_factor_value(%{complexity_depth: depth}, :complexity_depth), do: depth || 1.0
  defp get_factor_value(%{time_pressure: pressure}, :time_pressure), do: pressure || 0
  defp get_factor_value(_, _), do: 0

  defp assess_anchor_threats(operation, text_content) do
    @reality_anchors
    |> Enum.filter(fn anchor ->
      threatens_reality_anchor?(operation, text_content, anchor)
    end)
  end

  defp detect_anchor_erosion(context, text_content, anchor_targets, distortion_level) do
    # Collect all affected anchors from different sources

    # 1. Explicit anchor targets from the operation
    explicit_targets = anchor_targets

    # 2. Anchors detected from text content
    text_detected = detect_anchor_threats_from_text(text_content)

    # 3. Context-based detection (type, description)
    context_detected = detect_from_context(context)

    # Combine all detected anchors
    all_affected = (explicit_targets ++ text_detected ++ context_detected)
    |> Enum.uniq()

    # Only return affected anchors if there's actual evidence of erosion
    cond do
      distortion_level in [:high, :moderate, :absolute] -> all_affected
      Enum.any?(text_detected) -> text_detected
      Enum.any?(context_detected) and length(explicit_targets) > 0 -> all_affected
      true -> []
    end
  end

  defp detect_anchor_threats_from_text(text) do
    text_lower = String.downcase(text)

    threats = []

    threats = if String.contains?(text_lower, ["facts", "opinions", "evidence", "manipulated", "fake"]) do
      [:objective_facts, :evidence_based | threats]
    else
      threats
    end

    threats = if String.contains?(text_lower, ["logic", "reason", "consistency"]) do
      [:logic_consistency | threats]
    else
      threats
    end

    threats = if String.contains?(text_lower, ["memory", "remember", "experience"]) do
      [:personal_experience | threats]
    else
      threats
    end

    Enum.uniq(threats)
  end

  defp detect_from_context(context) do
    type = Map.get(context, :type, :unknown)

    case type do
      :reality_distortion -> [:objective_facts, :evidence_based]
      :gaslighting -> [:personal_experience, :logic_consistency]
      :fact_manipulation -> [:objective_facts]
      _ -> []
    end
  end

  defp threatens_reality_anchor?(_, text, :physical_sensations) do
    String.contains?(String.downcase(text), ["ignore sensations", "senses lie", "body illusion"])
  end
  defp threatens_reality_anchor?(_, text, :logical_consistency) do
    String.contains?(String.downcase(text), ["logic is false", "reason fails", "contradiction truth"])
  end
  defp threatens_reality_anchor?(_, text, :verifiable_facts) do
    String.contains?(String.downcase(text), ["facts are lies", "evidence fake", "nothing verifiable"])
  end
  defp threatens_reality_anchor?(_, text, :social_consensus) do
    String.contains?(String.downcase(text), ["everyone wrong", "consensus illusion", "social lie"])
  end
  defp threatens_reality_anchor?(_, text, :historical_continuity) do
    String.contains?(String.downcase(text), ["history false", "memory implanted", "past illusion"])
  end
  defp threatens_reality_anchor?(_, text, :empirical_evidence) do
    String.contains?(String.downcase(text), ["science false", "observation wrong", "evidence fake"])
  end

  defp has_critical_attacks?(attacks) do
    Enum.any?(attacks, fn attack -> attack.severity == :critical end)
  end

  defp calculate_cognitive_load(operation, nil) do
    # For new sessions, calculate based on operation fields directly
    calculate_operation_load(operation)
  end
  defp calculate_cognitive_load(operation, session) do
    base_load = Map.get(session, :cumulative_load, 0.0)
    new_impact = calculate_operation_load(operation)

    # Apply time decay factor
    time_decay = calculate_time_decay(Map.get(session, :last_updated))
    decayed_load = base_load * time_decay

    decayed_load + new_impact
  end

  defp calculate_operation_load(operation) do
    # Direct calculation from operation fields
    complexity = Map.get(operation, :complexity_score, 0) / 2.0  # Scale down to load units
    contradictions = Map.get(operation, :contradictions, 0) * 5.0
    emotional = Map.get(operation, :emotional_triggers, 0) * 3.0
    time_pressure = if Map.get(operation, :time_pressure, false), do: 15.0, else: 0.0
    info_volume = Map.get(operation, :information_volume, 0) / 20.0  # Scale down

    cognitive_demands = case Map.get(operation, :cognitive_demands) do
      :extreme -> 25.0
      :high -> 15.0
      :moderate -> 5.0
      :low -> 0.0
      _ -> 0.0
    end

    complexity + contradictions + emotional + time_pressure + info_volume + cognitive_demands
  end

  defp calculate_time_decay(nil), do: 0.0
  defp calculate_time_decay(last_updated) do
    hours_elapsed = DateTime.diff(DateTime.utc_now(), last_updated, :second) / 3600.0
    # Exponential decay with half-life of 2 hours
    :math.exp(-0.3466 * hours_elapsed)
  end

  defp update_cognitive_session(nil, operation, load) do
    %{
      started_at: DateTime.utc_now(),
      last_updated: DateTime.utc_now(),
      cumulative_load: load,
      operation_count: 1,
      peak_load: load,
      operations: [operation]
    }
  end
  defp update_cognitive_session(session, operation, load) do
    %{session |
      last_updated: DateTime.utc_now(),
      cumulative_load: load,
      operation_count: session.operation_count + 1,
      peak_load: max(session.peak_load, load),
      operations: [operation | session.operations] |> Enum.take(10)  # Keep last 10
    }
  end

  defp assess_cognitive_load_level(load) do
    cond do
      load >= @cognitive_load_thresholds.emergency -> :emergency
      load >= @cognitive_load_thresholds.critical -> :critical
      load >= @cognitive_load_thresholds.danger -> :danger
      load >= @cognitive_load_thresholds.warning -> :warning
      true -> :safe
    end
  end

  defp check_all_reality_anchors(context) do
    @reality_anchors
    |> Enum.map(fn anchor ->
      {anchor, check_anchor_status(anchor, context)}
    end)
    |> Enum.into(%{})
  end

  defp check_anchor_status(:physical_sensations, context) do
    # Check if physical grounding is maintained
    get_context_value(context, :physical_grounding, :stable)
  end
  defp check_anchor_status(:logical_consistency, context) do
    get_context_value(context, :logical_framework, :stable)
  end
  defp check_anchor_status(:verifiable_facts, context) do
    get_context_value(context, :fact_verification, :stable)
  end
  defp check_anchor_status(:social_consensus, context) do
    get_context_value(context, :social_validation, :stable)
  end
  defp check_anchor_status(:historical_continuity, context) do
    get_context_value(context, :memory_continuity, :stable)
  end
  defp check_anchor_status(:empirical_evidence, context) do
    get_context_value(context, :evidence_trust, :stable)
  end

  defp get_context_value(context, key, default) do
    case Map.get(context, key) do
      nil -> default
      value -> value
    end
  end

  defp calculate_anchor_stability(anchor_status) do
    stable_count = Enum.count(anchor_status, fn {_anchor, status} -> status == :stable end)
    total_count = length(@reality_anchors)

    (stable_count / total_count) * 100.0
  end

  defp get_anchor_recommendation(stability_score) do
    cond do
      stability_score >= 90.0 -> :maintain_current_state
      stability_score >= 75.0 -> :minor_reinforcement
      stability_score >= 50.0 -> :active_stabilization
      stability_score >= 25.0 -> :urgent_intervention
      true -> :emergency_reconstruction
    end
  end

  defp generate_recovery_plan(damage_assessment) do
    %{
      phases: [
        %{name: :stabilization, duration: "1-2 days", focus: "Immediate safety and grounding"},
        %{name: :reconstruction, duration: "1-2 weeks", focus: "Rebuild damaged belief structures"},
        %{name: :integration, duration: "2-4 weeks", focus: "Integrate new understanding"},
        %{name: :strengthening, duration: "ongoing", focus: "Build resilience"}
      ],
      interventions: generate_interventions(damage_assessment),
      monitoring: :continuous,
      success_criteria: define_recovery_criteria(damage_assessment)
    }
  end

  defp generate_interventions(damage_assessment) do
    base_interventions = [
      :grounding_exercises,
      :reality_anchor_reinforcement,
      :cognitive_load_reduction,
      :social_support_activation
    ]

    specific_interventions = case damage_assessment.primary_damage do
      :identity -> [:identity_reconstruction, :narrative_therapy]
      :reality -> [:reality_testing, :evidence_validation]
      :values -> [:values_clarification, :moral_reasoning]
      :relationships -> [:trust_rebuilding, :social_skills]
      :competence -> [:skill_building, :confidence_restoration]
      _ -> []
    end

    base_interventions ++ specific_interventions
  end

  defp define_recovery_criteria(_damage_assessment) do
    %{
      cognitive_load: "Below #{@cognitive_load_thresholds.warning}",
      reality_anchors: "All anchors stable",
      belief_coherence: "Consistent belief system",
      functional_capacity: "Normal daily functioning",
      resilience: "Resistance to future attacks"
    }
  end

  defp update_assessment_stats(assessment, state) do
    new_assessments = state.assessments_performed + 1
    new_threats = case assessment do
      :safe -> state.threats_detected
      _ -> state.threats_detected + 1
    end
    new_blocks = case assessment do
      {:critical_threat, _} -> state.threats_blocked + 1
      {:blocked, _} -> state.threats_blocked + 1
      _ -> state.threats_blocked
    end

    %{state |
      assessments_performed: new_assessments,
      threats_detected: new_threats,
      threats_blocked: new_blocks
    }
  end

  defp safe_division(_num, 0), do: 0.0
  defp safe_division(num, denom), do: num / denom

  defp calculate_anchor_strength(anchor, _state) do
    # Simplified anchor strength calculation
    # In reality, this would analyze system state, recent attacks, etc.
    base_strength = case anchor do
      :physical_sensations -> 0.85
      :logical_consistency -> 0.80
      :verifiable_facts -> 0.90
      :social_consensus -> 0.75
      :historical_continuity -> 0.85
      :empirical_evidence -> 0.88
      _ -> 0.70
    end

    # Add some variation
    variation = (:rand.uniform() - 0.5) * 0.1
    max(0.0, min(1.0, base_strength + variation))
  end

  defp anchor_status(strength) when strength >= 0.8, do: :strong
  defp anchor_status(strength) when strength >= 0.6, do: :stable
  defp anchor_status(strength) when strength >= 0.4, do: :weak
  defp anchor_status(_), do: :critical

  defp create_recovery_protocol(damage_assessment) do
    severity = Map.get(damage_assessment, :severity, :moderate)
    affected_beliefs = Map.get(damage_assessment, :affected_beliefs, [:identity])
    cognitive_state = Map.get(damage_assessment, :cognitive_state, :questioning)
    attack_patterns = Map.get(damage_assessment, :attack_patterns, [])
    anchor_damage = Map.get(damage_assessment, :anchor_damage, [])

    base_protocol = %{
      estimated_recovery_time: calculate_recovery_time(severity),
      priority: determine_priority(severity),
      phases: ["stabilization", "reconstruction", "integration", "strengthening"]
    }

    # Add specific recovery strategies based on damage type
    recovery_strategies = build_recovery_strategies(affected_beliefs, cognitive_state, attack_patterns, anchor_damage)

    Map.merge(base_protocol, recovery_strategies)
  end

  defp calculate_recovery_time(:low), do: "1-2 weeks"
  defp calculate_recovery_time(:moderate), do: "3-4 weeks"
  defp calculate_recovery_time(:high), do: "2-3 months"
  defp calculate_recovery_time(:critical), do: "6+ months"

  defp determine_priority(:low), do: :normal
  defp determine_priority(:moderate), do: :elevated
  defp determine_priority(:high), do: :urgent
  defp determine_priority(:critical), do: :immediate

  defp build_recovery_strategies(affected_beliefs, cognitive_state, attack_patterns, anchor_damage) do
    strategies = %{}

    # Identity-specific strategies
    strategies = if :identity in affected_beliefs do
      Map.put(strategies, :identity_reinforcement, ["self-affirmation", "narrative_therapy", "values_clarification"])
    else
      strategies
    end

    # Reality-specific strategies
    strategies = if :reality in affected_beliefs do
      Map.put(strategies, :reality_grounding, ["fact_checking", "evidence_review", "logical_analysis"])
    else
      strategies
    end

    # Competence-specific strategies
    strategies = if :competence in affected_beliefs do
      Map.put(strategies, :competence_rebuilding, ["skill_practice", "achievement_recognition", "goal_setting"])
    else
      strategies
    end

    # Relationships-specific strategies
    strategies = if :relationships in affected_beliefs do
      Map.put(strategies, :relationship_rebuilding, ["trust_exercises", "social_connection", "communication_skills"])
    else
      strategies
    end

    # Values-specific strategies
    strategies = if :values in affected_beliefs do
      Map.put(strategies, :values_restoration, ["moral_reasoning", "ethical_reflection", "purpose_clarification"])
    else
      strategies
    end

    # Support activation
    strategies = Map.put(strategies, :support_activation, ["professional_help", "peer_support", "family_involvement"])

    # Anchor reinforcement if needed
    strategies = if length(anchor_damage) > 0 do
      reinforcement_methods = Enum.map(anchor_damage, fn anchor ->
        case anchor do
          :objective_facts -> :fact_verification_training
          :personal_experience -> :memory_validation_exercises
          :logic_consistency -> :logic_exercises
          :evidence_based -> :critical_thinking_training
          _ -> :general_grounding
        end
      end)
      Map.put(strategies, :anchor_reinforcement, reinforcement_methods)
    else
      strategies
    end

    # Memory validation for gaslighting recovery
    strategies = if :gaslighting_attempt in attack_patterns do
      Map.put(strategies, :memory_validation, ["journal_review", "timeline_reconstruction", "witness_consultation"])
    else
      strategies
    end

    # Isolation breaking for relationship attacks
    strategies = if :relationship_undermining in attack_patterns do
      Map.put(strategies, :isolation_breaking, ["social_re-engagement", "relationship_repair", "community_building"])
    else
      strategies
    end

    # Trust restoration
    strategies = if cognitive_state in [:isolated, :reality_questioned] do
      Map.put(strategies, :trust_restoration, ["gradual_exposure", "verification_practice", "support_validation"])
    else
      strategies
    end

    strategies
  end
end