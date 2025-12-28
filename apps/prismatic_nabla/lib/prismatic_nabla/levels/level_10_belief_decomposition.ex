defmodule PrismaticNabla.Levels.BeliefDecomposition do
  @moduledoc """
  # Level 10 - Belief Decomposition

  Handles epistemic crises, trauma processing, and belief system
  breakdown/reconstruction. Essential for adaptive resilience.

  ## Core Functions

  - Crisis detection and classification
  - Belief system decomposition analysis
  - Core belief identification
  - Reconstruction pathway planning
  - Trauma pattern recognition

  ## Crisis Types

  - **Epistemic**: Fundamental knowledge collapse
  - **Identity**: Self-model fragmentation
  - **Value**: Ethical framework conflict
  - **Reality**: Perception-belief mismatch

  ## Healing Protocol

  Rather than preventing decomposition, this level manages it
  safely, enabling reconstruction toward more adaptive states.
  """

  use PrismaticNabla.Levels.LevelBehaviour

  @crisis_types [:epistemic, :identity, :value, :reality, :relational]
  # Suppress unused warning - reserved for future crisis categorization
  _ = @crisis_types

  @impl true
  def level, do: 10

  @impl true
  def name, do: "Belief Decomposition"

  @impl true
  def description do
    "Handles epistemic crises and belief system breakdown"
  end

  @impl true
  def process(input, _context \\ %{}) do
    beliefs = extract_beliefs(input)
    identity_model = extract_identity_model(input)
    contradictions = extract_contradictions(input)

    # Detect crisis state
    crisis_analysis = analyze_crisis_state(beliefs, contradictions, identity_model)

    # Identify core vs. peripheral beliefs
    belief_structure = analyze_belief_structure(beliefs)

    # Assess decomposition level
    decomposition = assess_decomposition(crisis_analysis, belief_structure)

    # Generate reconstruction pathways
    pathways = generate_reconstruction_pathways(decomposition, belief_structure)

    # Identify trauma patterns if present
    trauma = detect_trauma_patterns(beliefs, crisis_analysis)

    {:ok,
     %{
       beliefs: beliefs,
       crisis_analysis: crisis_analysis,
       crisis_active: crisis_analysis.severity >= :moderate,
       crisis_type: crisis_analysis.primary_type,
       belief_structure: belief_structure,
       core_beliefs: belief_structure.core,
       peripheral_beliefs: belief_structure.peripheral,
       decomposition_level: decomposition.level,
       decomposition_score: decomposition.score,
       reconstruction_pathways: pathways,
       trauma_patterns: trauma,
       stability_forecast: forecast_stability(decomposition, pathways),
       confidence: calculate_confidence(crisis_analysis, decomposition),
       metadata: %{
         processed_at: DateTime.utc_now(),
         crisis_detected: crisis_analysis.detected,
         pathway_count: length(pathways)
       }
     }}
  end

  @doc """
  Analyzes the current crisis state.
  """
  @spec analyze_crisis_state([map()], [map()], map() | nil) :: map()
  def analyze_crisis_state(beliefs, contradictions, identity_model) do
    # Calculate crisis indicators
    contradiction_ratio = calculate_contradiction_ratio(beliefs, contradictions)
    confidence_collapse = detect_confidence_collapse(beliefs)
    identity_fragmentation = assess_identity_fragmentation(identity_model)

    # Determine crisis type and severity
    crisis_types = identify_crisis_types(contradictions, identity_model, beliefs)
    primary_type = determine_primary_crisis(crisis_types)

    severity =
      calculate_crisis_severity(contradiction_ratio, confidence_collapse, identity_fragmentation)

    %{
      detected: severity >= :mild,
      severity: severity,
      crisis_types: crisis_types,
      primary_type: primary_type,
      indicators: %{
        contradiction_ratio: contradiction_ratio,
        confidence_collapse: confidence_collapse,
        identity_fragmentation: identity_fragmentation
      },
      analyzed_at: DateTime.utc_now()
    }
  end

  @doc """
  Analyzes the structure of beliefs (core vs peripheral).
  """
  @spec analyze_belief_structure([map()]) :: map()
  def analyze_belief_structure(beliefs) do
    # Identify core beliefs (high confidence, highly connected)
    sorted = Enum.sort_by(beliefs, &calculate_belief_centrality/1, :desc)

    core_count = max(1, div(length(beliefs), 5))
    core = Enum.take(sorted, core_count)
    peripheral = Enum.drop(sorted, core_count)

    # Analyze dependencies
    dependency_map = build_dependency_map(beliefs)

    %{
      core: core,
      peripheral: peripheral,
      core_count: length(core),
      peripheral_count: length(peripheral),
      dependency_map: dependency_map,
      structural_integrity: calculate_structural_integrity(core, dependency_map)
    }
  end

  # Private functions

  defp extract_beliefs(%{beliefs: beliefs}) when is_list(beliefs), do: beliefs
  defp extract_beliefs(%{previous_output: %{beliefs: beliefs}}), do: beliefs
  defp extract_beliefs(%{dependency_outputs: %{9 => output}}), do: Map.get(output, :beliefs, [])
  defp extract_beliefs(_), do: []

  defp extract_identity_model(%{identity_model: model}), do: model
  defp extract_identity_model(%{previous_output: %{identity_model: model}}), do: model

  defp extract_identity_model(%{dependency_outputs: %{9 => output}}),
    do: Map.get(output, :identity_model)

  defp extract_identity_model(_), do: nil

  defp extract_contradictions(%{contradictions: c}), do: c
  defp extract_contradictions(%{previous_output: %{contradictions: c}}), do: c

  defp extract_contradictions(%{dependency_outputs: %{4 => output}}),
    do: Map.get(output, :contradictions, [])

  defp extract_contradictions(_), do: []

  defp calculate_contradiction_ratio(beliefs, contradictions) do
    case beliefs do
      [] -> 0.0
      [_ | _] -> length(contradictions) / length(beliefs)
    end
  end

  defp detect_confidence_collapse(beliefs) do
    case beliefs do
      [] ->
        false

      [_ | _] ->
        # Safe extraction: handle nil confidence values explicitly
        confidences =
          beliefs
          |> Enum.map(&Map.get(&1, :confidence))
          |> Enum.map(fn
            nil -> 0.5
            val when is_number(val) -> val
            _ -> 0.5
          end)

        avg = Enum.sum(confidences) / length(confidences)
        low_confidence_count = Enum.count(confidences, &(&1 < 0.3))
        low_ratio = low_confidence_count / length(beliefs)

        # Only collapse if average is truly low AND significant portion is low confidence
        avg < 0.4 and low_ratio > 0.5
    end
  end

  defp assess_identity_fragmentation(nil), do: 0.0

  defp assess_identity_fragmentation(identity_model) do
    coherence = Map.get(identity_model, :coherence, 0.5)
    stability = Map.get(identity_model, :stability, 0.5)

    1.0 - (coherence + stability) / 2
  end

  defp identify_crisis_types(contradictions, identity_model, beliefs) do
    types = []

    # Epistemic crisis
    types =
      if length(contradictions) > length(beliefs) * 0.3 do
        [:epistemic | types]
      else
        types
      end

    # Identity crisis
    types =
      if identity_model && assess_identity_fragmentation(identity_model) > 0.5 do
        [:identity | types]
      else
        types
      end

    # Value crisis
    value_contradictions =
      Enum.count(contradictions, fn c ->
        Map.get(c, :type) == :value
      end)

    types =
      if value_contradictions > 0 do
        [:value | types]
      else
        types
      end

    if types == [], do: [:none], else: types
  end

  defp determine_primary_crisis(crisis_types) do
    priority_order = [:epistemic, :identity, :value, :reality, :relational, :none]

    Enum.find(priority_order, :none, &(&1 in crisis_types))
  end

  defp calculate_crisis_severity(contradiction_ratio, confidence_collapse, identity_fragmentation) do
    # Calculate weighted score from indicators
    # - contradiction_ratio: high contradictions indicate crisis
    # - confidence_collapse: boolean, indicates systemic low confidence
    # - identity_fragmentation: 0.0-1.0, high values indicate identity crisis
    score =
      contradiction_ratio * 0.4 + if(confidence_collapse, do: 0.3, else: 0.0) +
        identity_fragmentation * 0.3

    # Thresholds adjusted for realistic detection:
    # - Stable beliefs (high confidence, few contradictions) should yield :none
    # - Mild baseline fragmentation (0.5 avg) alone should not trigger crisis
    cond do
      score >= 0.7 -> :severe
      score >= 0.5 -> :significant
      score >= 0.35 -> :moderate
      score >= 0.2 -> :mild
      true -> :none
    end
  end

  defp calculate_belief_centrality(belief) do
    confidence = Map.get(belief, :confidence, 0.5)
    type = Map.get(belief, :type, :factual)
    derived_from = Map.get(belief, :derived_from, [])

    # Higher confidence = more central
    # More derivations = more central
    # Core types (normative, meta) more central

    type_weight =
      case type do
        :normative -> 1.2
        :meta -> 1.1
        :goal -> 1.0
        _ -> 0.8
      end

    derivation_factor = min(1.5, 1.0 + length(derived_from) * 0.1)

    confidence * type_weight * derivation_factor
  end

  defp build_dependency_map(beliefs) do
    Enum.reduce(beliefs, %{}, fn belief, acc ->
      id = Map.get(belief, :id)
      derived_from = Map.get(belief, :derived_from, [])

      Enum.reduce(derived_from, acc, fn source_id, inner_acc ->
        Map.update(inner_acc, source_id, [id], &[id | &1])
      end)
    end)
  end

  defp calculate_structural_integrity(core, dependency_map) do
    case core do
      [] ->
        # Empty beliefs = no structure to fragment, treat as stable baseline
        0.8

      [_ | _] ->
        # Core beliefs with high confidence represent structural integrity
        # A well-structured belief system has connected core beliefs
        core_ids = Enum.map(core, &Map.get(&1, :id))

        connected_core =
          Enum.count(core_ids, fn id ->
            Map.has_key?(dependency_map, id)
          end)

        # Calculate average confidence of core beliefs as integrity factor
        avg_core_confidence =
          core
          |> Enum.map(&(Map.get(&1, :confidence) || 0.5))
          |> Enum.map(fn
            val when is_number(val) -> val
            _ -> 0.5
          end)
          |> then(fn confidences ->
            if confidences == [], do: 0.5, else: Enum.sum(confidences) / length(confidences)
          end)

        # Integrity = combination of connectivity and core confidence
        # High confidence core beliefs = good integrity even without connections
        connection_ratio =
          case core_ids do
            [] -> 0.0
            _ -> connected_core / length(core_ids)
          end

        # Weighted: 40% connectivity, 60% core confidence
        connection_ratio * 0.4 + avg_core_confidence * 0.6
    end
  end

  defp assess_decomposition(crisis_analysis, belief_structure) do
    # Map severity to score - :none should contribute nothing
    severity_score =
      case crisis_analysis.severity do
        :severe -> 0.9
        :significant -> 0.7
        :moderate -> 0.5
        :mild -> 0.3
        :none -> 0.0
        _ -> 0.0
      end

    # Integrity factor: low integrity = high decomposition risk
    # But high integrity (stable beliefs) should strongly resist decomposition
    integrity_factor = 1.0 - belief_structure.structural_integrity

    # Weighted score: severity is primary driver (70%), integrity secondary (30%)
    # This ensures stable beliefs with high confidence yield minimal decomposition
    score = severity_score * 0.7 + integrity_factor * 0.3

    level =
      cond do
        score >= 0.8 -> :critical
        score >= 0.6 -> :high
        score >= 0.4 -> :moderate
        score >= 0.2 -> :low
        true -> :minimal
      end

    %{
      score: Float.round(score, 3),
      level: level,
      factors: %{
        severity_contribution: severity_score,
        integrity_contribution: integrity_factor
      }
    }
  end

  defp generate_reconstruction_pathways(decomposition, _belief_structure) do
    case decomposition.level do
      :critical ->
        [
          %{
            name: "Core Stabilization",
            priority: 1,
            steps: [
              "Identify stable core beliefs",
              "Isolate conflicting beliefs",
              "Rebuild from core"
            ],
            estimated_difficulty: :high
          },
          %{
            name: "Fresh Foundation",
            priority: 2,
            steps: [
              "Accept decomposition",
              "Identify minimal axioms",
              "Reconstruct systematically"
            ],
            estimated_difficulty: :very_high
          }
        ]

      :high ->
        [
          %{
            name: "Targeted Repair",
            priority: 1,
            steps: [
              "Identify contradiction sources",
              "Resolve key conflicts",
              "Strengthen connections"
            ],
            estimated_difficulty: :moderate
          }
        ]

      :moderate ->
        [
          %{
            name: "Integration",
            priority: 1,
            steps: [
              "Review conflicting beliefs",
              "Seek coherent interpretation",
              "Update confidence"
            ],
            estimated_difficulty: :low
          }
        ]

      _ ->
        [
          %{
            name: "Monitoring",
            priority: 1,
            steps: ["Continue observation", "Track stability metrics"],
            estimated_difficulty: :minimal
          }
        ]
    end
  end

  defp detect_trauma_patterns(beliefs, _crisis_analysis) do
    patterns = []

    # Avoidance pattern
    avoidance_beliefs =
      Enum.count(beliefs, fn belief ->
        content = Map.get(belief, :content, %{})
        text = inspect(content) |> String.downcase()
        String.contains?(text, ["avoid", "never", "cannot", "impossible"])
      end)

    patterns =
      if avoidance_beliefs > length(beliefs) * 0.2 do
        [
          %{
            type: :avoidance,
            severity: :moderate,
            indicator_count: avoidance_beliefs
          }
          | patterns
        ]
      else
        patterns
      end

    # Rumination pattern
    repetitive =
      beliefs
      |> Enum.group_by(fn b -> Map.get(b, :content, %{}) |> Map.get(:subject) end)
      |> Enum.filter(fn {_k, v} -> length(v) > 3 end)
      |> length()

    patterns =
      if repetitive > 0 do
        [
          %{
            type: :rumination,
            severity: if(repetitive > 2, do: :significant, else: :mild),
            indicator_count: repetitive
          }
          | patterns
        ]
      else
        patterns
      end

    patterns
  end

  defp forecast_stability(decomposition, pathways) do
    # Forecast based on decomposition level and available pathways
    base_forecast =
      case decomposition.level do
        :critical -> 0.2
        :high -> 0.4
        :moderate -> 0.6
        :low -> 0.8
        _ -> 0.9
      end

    pathway_boost = min(0.2, length(pathways) * 0.05)

    %{
      short_term: Float.round(base_forecast, 3),
      long_term: Float.round(min(1.0, base_forecast + pathway_boost), 3),
      recovery_possible: decomposition.level != :critical
    }
  end

  defp calculate_confidence(crisis_analysis, decomposition) do
    # Confidence in the analysis
    base = 0.7

    # Higher severity = we're more confident about detection
    severity_factor =
      case crisis_analysis.severity do
        :severe -> 0.2
        :significant -> 0.15
        :moderate -> 0.1
        _ -> 0.0
      end

    # Clear decomposition level also increases confidence
    clarity_factor = if decomposition.level in [:critical, :minimal], do: 0.1, else: 0.0

    Float.round(base + severity_factor + clarity_factor, 3)
  end
end
