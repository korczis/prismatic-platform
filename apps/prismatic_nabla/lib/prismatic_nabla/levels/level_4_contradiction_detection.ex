defmodule PrismaticNabla.Levels.ContradictionDetection do
  @moduledoc """
  # Level 4 - Contradiction Detection

  Identifies and tracks inconsistencies in the belief system.
  Critical: Contradictions are preserved as evidence (Axiom 2),
  not hidden or averaged away.

  ## Overview

  Contradiction Detection is where NABLA's epistemic discipline becomes most
  visible. Unlike systems that average away conflicts, NABLA treats every
  contradiction as valuable information about the complexity of the world.

  ## CRITICAL DESIGN PRINCIPLE (AXIOM 2)

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │  CONTRADICTION IS EVIDENCE.                                     │
  │                                                                 │
  │  When beliefs conflict:                                         │
  │  - DO NOT average them                                          │
  │  - DO NOT hide the weaker one                                   │
  │  - DO NOT force resolution                                      │
  │                                                                 │
  │  Instead: PRESERVE the contradiction as valuable data.          │
  │  Contradictions reveal complexity we must not ignore.           │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Core Functions

  | Function | Description | Output |
  |----------|-------------|--------|
  | **Logical Detection** | P and NOT P | :logical contradiction |
  | **Semantic Detection** | Incompatible predicates | :semantic contradiction |
  | **Temporal Detection** | Same subject, different values over time | :temporal contradiction |
  | **Value Detection** | Conflicting normative claims | :value contradiction |
  | **Severity Assessment** | Weight by confidence product | :critical/:high/:medium/:low |

  ## Contradiction Types

  | Type | Detection Pattern | Example | Severity Weight |
  |------|-------------------|---------|-----------------|
  | **Logical** | Same subject/predicate, opposite value | "X is true" vs "X is false" | 1.0 |
  | **Semantic** | Incompatible predicates (alive/dead) | "X is alive" vs "X is dead" | 0.8 |
  | **Temporal** | Same subject, different values, time gap | "X was A at t1" vs "X was B at t2" | 0.6 |
  | **Value** | Opposing normative claims | "X should Y" vs "X should not Y" | 0.7 |

  ## Severity Calculation

  ```
  confidence_product = confidence_a * confidence_b
  severity_score = confidence_product * type_weight

  | Score Range | Severity |
  |-------------|----------|
  | > 0.7       | :critical |
  | > 0.5       | :high     |
  | > 0.3       | :medium   |
  | <= 0.3      | :low      |
  ```

  ## Usage Example

      # Detect contradictions in beliefs
      iex> beliefs = [belief_a, belief_b]
      iex> {:ok, result} = ContradictionDetection.process(%{beliefs: beliefs}, %{})
      iex> result.contradiction_count
      1
      iex> hd(result.contradictions).type
      :logical

      # Check consistency score
      iex> result.consistency_score
      0.85

  ## Cross-References

  - `PrismaticNabla.Levels.EmotionalModulation` - Level 3, provides beliefs
  - `PrismaticNabla.Levels.SocialInference` - Level 5, uses contradiction data
  - `PrismaticNabla.Axioms` - Axiom 2 implemented here
  - `PrismaticNabla.TrinityGate` - Uses contradiction density in Layer 2
  - `PrismaticNabla.Confidence` - Contradiction density factor

  ## Output Schema

  ```elixir
  {:ok, %{
    beliefs: [...],                    # Annotated with contradictions
    contradictions: [%{
      belief_a_id: "bel-...",
      belief_b_id: "bel-...",
      type: :logical,
      severity: :high,
      confidence_a: 0.8,
      confidence_b: 0.7,
      detected_at: ~U[...]
    }, ...],
    contradiction_count: 3,
    consistency_score: 0.75,           # 1.0 = no contradictions
    contradiction_types: %{logical: 2, semantic: 1}
  }}
  ```

  See: NABLA-Infinity Architecture Specification, Section 1.4 (Contradiction Detection)
  """

  @behaviour PrismaticNabla.Levels.LevelBehaviour

  @impl true
  def level, do: 4

  @impl true
  def name, do: "Contradiction Detection"

  @impl true
  def description do
    "Identifies and preserves contradictions as valuable evidence"
  end

  @impl true
  def process(input, _context \\ %{}) do
    beliefs = extract_beliefs(input)

    if length(beliefs) < 2 do
      {:ok,
       %{
         beliefs: beliefs,
         contradictions: [],
         contradiction_count: 0,
         consistency_score: 1.0,
         confidence: 0.5,
         metadata: %{warning: :insufficient_beliefs_for_contradiction_check}
       }}
    else
      # Detect all contradictions
      contradictions = detect_all_contradictions(beliefs)

      # Assess severity of each contradiction
      assessed_contradictions = assess_contradictions(contradictions, beliefs)

      # Update beliefs with contradiction information (preserve, don't hide)
      updated_beliefs = annotate_beliefs_with_contradictions(beliefs, assessed_contradictions)

      # Calculate consistency metrics
      consistency_score = calculate_consistency_score(beliefs, assessed_contradictions)

      {:ok,
       %{
         beliefs: updated_beliefs,
         contradictions: assessed_contradictions,
         contradiction_count: length(assessed_contradictions),
         consistency_score: consistency_score,
         contradiction_types: categorize_contradictions(assessed_contradictions),
         confidence: consistency_score * 0.5 + 0.5,
         metadata: %{
           processed_at: DateTime.utc_now(),
           total_belief_pairs_checked: div(length(beliefs) * (length(beliefs) - 1), 2),
           preservation_mode: :full
         }
       }}
    end
  end

  @doc """
  Detects all contradictions between beliefs.
  """
  @spec detect_all_contradictions([map()]) :: [map()]
  def detect_all_contradictions(beliefs) do
    # Check all pairs for contradictions
    beliefs
    |> Enum.with_index()
    |> Enum.flat_map(fn {belief_a, idx_a} ->
      beliefs
      |> Enum.with_index()
      |> Enum.filter(fn {_b, idx_b} -> idx_b > idx_a end)
      |> Enum.flat_map(fn {belief_b, _idx_b} ->
        detect_contradiction(belief_a, belief_b)
      end)
    end)
  end

  @doc """
  Detects contradiction between two beliefs.
  """
  @spec detect_contradiction(map(), map()) :: [map()]
  def detect_contradiction(belief_a, belief_b) do
    contradictions = []

    # Check logical contradiction
    contradictions =
      if logical_contradiction?(belief_a, belief_b) do
        [
          %{
            belief_a_id: Map.get(belief_a, :id),
            belief_b_id: Map.get(belief_b, :id),
            type: :logical,
            description: "Direct logical contradiction"
          }
          | contradictions
        ]
      else
        contradictions
      end

    # Check semantic contradiction
    contradictions =
      if semantic_contradiction?(belief_a, belief_b) do
        [
          %{
            belief_a_id: Map.get(belief_a, :id),
            belief_b_id: Map.get(belief_b, :id),
            type: :semantic,
            description: "Semantically incompatible claims"
          }
          | contradictions
        ]
      else
        contradictions
      end

    # Check temporal contradiction
    contradictions =
      if temporal_contradiction?(belief_a, belief_b) do
        [
          %{
            belief_a_id: Map.get(belief_a, :id),
            belief_b_id: Map.get(belief_b, :id),
            type: :temporal,
            description: "Temporally inconsistent claims"
          }
          | contradictions
        ]
      else
        contradictions
      end

    # Check value contradiction
    contradictions =
      if value_contradiction?(belief_a, belief_b) do
        [
          %{
            belief_a_id: Map.get(belief_a, :id),
            belief_b_id: Map.get(belief_b, :id),
            type: :value,
            description: "Conflicting normative values"
          }
          | contradictions
        ]
      else
        contradictions
      end

    contradictions
  end

  # Private functions

  defp extract_beliefs(%{beliefs: beliefs}) when is_list(beliefs), do: beliefs
  defp extract_beliefs(%{previous_output: %{beliefs: beliefs}}), do: beliefs
  defp extract_beliefs(%{dependency_outputs: %{3 => output}}), do: Map.get(output, :beliefs, [])
  defp extract_beliefs(_), do: []

  defp logical_contradiction?(belief_a, belief_b) do
    content_a = Map.get(belief_a, :content, %{})
    content_a = if is_map(content_a), do: content_a, else: %{}
    content_b = Map.get(belief_b, :content, %{})
    content_b = if is_map(content_b), do: content_b, else: %{}

    subject_a = Map.get(content_a, :subject)
    subject_b = Map.get(content_b, :subject)
    predicate_a = Map.get(content_a, :predicate)
    predicate_b = Map.get(content_b, :predicate)
    value_a = Map.get(content_a, :value)
    value_b = Map.get(content_b, :value)

    # Same subject, same predicate, opposite values
    same_subject = subject_a != nil and subject_a == subject_b
    same_predicate = predicate_a != nil and predicate_a == predicate_b

    opposite_values =
      cond do
        value_a == true and value_b == false -> true
        value_a == false and value_b == true -> true
        is_binary(value_a) and is_binary(value_b) and negated_text?(value_a, value_b) -> true
        true -> false
      end

    same_subject and same_predicate and opposite_values
  end

  defp negated_text?(text_a, text_b) do
    a = String.downcase(text_a)
    b = String.downcase(text_b)

    (String.starts_with?(a, "not ") and String.replace_prefix(a, "not ", "") == b) or
      (String.starts_with?(b, "not ") and String.replace_prefix(b, "not ", "") == a)
  end

  defp semantic_contradiction?(belief_a, belief_b) do
    content_a = Map.get(belief_a, :content, %{})
    content_a = if is_map(content_a), do: content_a, else: %{}
    content_b = Map.get(belief_b, :content, %{})
    content_b = if is_map(content_b), do: content_b, else: %{}

    subject_a = Map.get(content_a, :subject)
    subject_b = Map.get(content_b, :subject)
    predicate_a = Map.get(content_a, :predicate) |> to_string()
    predicate_b = Map.get(content_b, :predicate) |> to_string()

    # Same subject with incompatible predicates
    incompatible_predicates = [
      {"alive", "dead"},
      {"present", "absent"},
      {"exists", "nonexistent"},
      {"true", "false"},
      {"good", "bad"},
      {"increasing", "decreasing"}
    ]

    same_subject = subject_a != nil and subject_a == subject_b

    predicates_incompatible =
      Enum.any?(incompatible_predicates, fn {p1, p2} ->
        (String.contains?(predicate_a, p1) and String.contains?(predicate_b, p2)) or
          (String.contains?(predicate_a, p2) and String.contains?(predicate_b, p1))
      end)

    same_subject and predicates_incompatible
  end

  defp temporal_contradiction?(belief_a, belief_b) do
    content_a = Map.get(belief_a, :content, %{})
    content_a = if is_map(content_a), do: content_a, else: %{}
    content_b = Map.get(belief_b, :content, %{})
    content_b = if is_map(content_b), do: content_b, else: %{}
    timestamp_a = Map.get(belief_a, :timestamp)
    timestamp_b = Map.get(belief_b, :timestamp)

    subject_a = Map.get(content_a, :subject)
    subject_b = Map.get(content_b, :subject)
    value_a = Map.get(content_a, :value)
    value_b = Map.get(content_b, :value)

    same_subject = subject_a != nil and subject_a == subject_b
    different_values = value_a != nil and value_b != nil and value_a != value_b

    significant_time_diff =
      if timestamp_a && timestamp_b do
        abs(DateTime.diff(timestamp_a, timestamp_b, :second)) > 0
      else
        false
      end

    same_subject and different_values and significant_time_diff
  end

  defp value_contradiction?(belief_a, belief_b) do
    type_a = Map.get(belief_a, :type)
    type_b = Map.get(belief_b, :type)

    # Both must be normative beliefs
    both_normative = type_a == :normative and type_b == :normative

    if both_normative do
      content_a = Map.get(belief_a, :content, %{})
      content_a = if is_map(content_a), do: content_a, else: %{}
      content_b = Map.get(belief_b, :content, %{})
      content_b = if is_map(content_b), do: content_b, else: %{}

      predicate_a = Map.get(content_a, :predicate) |> to_string()
      predicate_b = Map.get(content_b, :predicate) |> to_string()

      # Check for opposing normative claims
      (String.contains?(predicate_a, "should") and String.contains?(predicate_b, "should not")) or
        (String.contains?(predicate_a, "must") and String.contains?(predicate_b, "must not")) or
        (String.contains?(predicate_a, "good") and String.contains?(predicate_b, "bad"))
    else
      false
    end
  end

  defp assess_contradictions(contradictions, beliefs) do
    belief_map = Map.new(beliefs, fn b -> {Map.get(b, :id), b} end)

    Enum.map(contradictions, fn contradiction ->
      belief_a = Map.get(belief_map, contradiction.belief_a_id, %{})
      belief_b = Map.get(belief_map, contradiction.belief_b_id, %{})

      confidence_a = Map.get(belief_a, :confidence, 0.5)
      confidence_b = Map.get(belief_b, :confidence, 0.5)

      severity = calculate_severity(contradiction.type, confidence_a, confidence_b)

      contradiction
      |> Map.put(:severity, severity)
      |> Map.put(:confidence_a, confidence_a)
      |> Map.put(:confidence_b, confidence_b)
      |> Map.put(:detected_at, DateTime.utc_now())
    end)
  end

  defp calculate_severity(type, confidence_a, confidence_b) do
    # Higher confidence in both = more severe contradiction
    confidence_product = confidence_a * confidence_b

    type_weight =
      case type do
        :logical -> 1.0
        :semantic -> 0.8
        :temporal -> 0.6
        :value -> 0.7
        _ -> 0.5
      end

    severity_score = confidence_product * type_weight

    cond do
      severity_score > 0.7 -> :critical
      severity_score > 0.5 -> :high
      severity_score > 0.3 -> :medium
      true -> :low
    end
  end

  defp annotate_beliefs_with_contradictions(beliefs, contradictions) do
    contradiction_map =
      Enum.reduce(contradictions, %{}, fn c, acc ->
        acc
        |> Map.update(c.belief_a_id, [c], &[c | &1])
        |> Map.update(c.belief_b_id, [c], &[c | &1])
      end)

    Enum.map(beliefs, fn belief ->
      belief_id = Map.get(belief, :id)
      related_contradictions = Map.get(contradiction_map, belief_id, [])

      Map.put(belief, :contradictions, related_contradictions)
    end)
  end

  defp calculate_consistency_score(beliefs, contradictions) do
    if Enum.empty?(beliefs) do
      1.0
    else
      total_pairs = max(1, div(length(beliefs) * (length(beliefs) - 1), 2))
      _contradiction_count = length(contradictions)

      # Weight by severity
      severity_weight =
        Enum.reduce(contradictions, 0.0, fn c, acc ->
          weight =
            case c.severity do
              :critical -> 1.0
              :high -> 0.7
              :medium -> 0.4
              :low -> 0.2
            end

          acc + weight
        end)

      effective_contradictions = min(severity_weight, total_pairs)
      consistency = 1.0 - effective_contradictions / total_pairs

      Float.round(max(0.0, consistency), 3)
    end
  end

  defp categorize_contradictions(contradictions) do
    contradictions
    |> Enum.group_by(& &1.type)
    |> Map.new(fn {type, items} -> {type, length(items)} end)
  end
end
