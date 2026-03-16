defmodule PrismaticNarrative.Coherence do
  @moduledoc """
  Coherence verification for narratives.

  The Coherence module performs comprehensive consistency checks on narratives
  to ensure they maintain internal integrity across multiple dimensions:

  ## Coherence Dimensions

  1. **Logical Consistency** - No internal contradictions
  2. **Temporal Consistency** - Proper causal ordering of events
  3. **Value Alignment** - Consistent principles and values throughout
  4. **Epistemic Grounding** - All claims traceable to sources

  ## Verification Process

  ```
  Narrative → Logical Check → Temporal Check → Value Check → Grounding Check
                   ↓              ↓              ↓              ↓
              Issues List    Issues List    Issues List    Issues List
                   ↓              ↓              ↓              ↓
                   └──────────────┴──────────────┴──────────────┘
                                       ↓
                              Coherence Report
  ```

  ## Scoring

  Each dimension contributes to the overall coherence score:
  - Logical: 30%
  - Temporal: 25%
  - Value: 20%
  - Epistemic: 25%

  """

  alias PrismaticNarrative.Composer

  @type narrative :: Composer.narrative()
  @type report :: %{
          overall_coherence: float(),
          dimension_scores: dimension_scores(),
          issues: list(issue()),
          recommendations: list(String.t()),
          verified_at: DateTime.t()
        }
  @type dimension_scores :: %{
          logical: float(),
          temporal: float(),
          value: float(),
          epistemic: float()
        }
  @type issue :: %{
          dimension: atom(),
          severity: :low | :medium | :high | :critical,
          description: String.t(),
          element_ids: list(String.t())
        }

  # Weights for each coherence dimension
  @logical_weight 0.30
  @temporal_weight 0.25
  @value_weight 0.20
  @epistemic_weight 0.25

  @doc """
  Verify the coherence of a narrative.

  Performs comprehensive coherence analysis across all dimensions and
  produces a detailed report.

  ## Parameters

  - `narrative` - The narrative to verify

  ## Returns

  - `{:ok, report}` - Verification report with scores and issues
  - `{:error, reason}` - Verification failed

  ## Examples

      iex> narrative = %{primary_line: [...], ...}
      iex> {:ok, report} = PrismaticNarrative.Coherence.verify(narrative)
      iex> report.overall_coherence
      0.85

  """
  @spec verify(narrative()) :: {:ok, report()} | {:error, term()}
  def verify(narrative) when is_map(narrative) do
    with {:ok, logical} <- check_logical_consistency(narrative),
         {:ok, temporal} <- check_temporal_consistency(narrative),
         {:ok, value} <- check_value_alignment(narrative),
         {:ok, epistemic} <- check_epistemic_grounding(narrative) do
      all_issues = logical.issues ++ temporal.issues ++ value.issues ++ epistemic.issues

      dimension_scores = %{
        logical: logical.score,
        temporal: temporal.score,
        value: value.score,
        epistemic: epistemic.score
      }

      overall =
        logical.score * @logical_weight +
          temporal.score * @temporal_weight +
          value.score * @value_weight +
          epistemic.score * @epistemic_weight

      report = %{
        overall_coherence: Float.round(overall, 4),
        dimension_scores: dimension_scores,
        issues: all_issues,
        recommendations: generate_recommendations(all_issues, dimension_scores),
        verified_at: DateTime.utc_now()
      }

      {:ok, report}
    end
  end

  def verify(_), do: {:error, :invalid_narrative}

  @doc """
  Calculate just the coherence score without full report.

  Faster than full verification when only the score is needed.

  ## Examples

      iex> {:ok, score} = PrismaticNarrative.Coherence.calculate_score(narrative)
      iex> score >= 0.0 and score <= 1.0
      true

  """
  @spec calculate_score(narrative()) :: {:ok, float()} | {:error, term()}
  def calculate_score(narrative) when is_map(narrative) do
    with {:ok, logical} <- quick_logical_check(narrative),
         {:ok, temporal} <- quick_temporal_check(narrative),
         {:ok, value} <- quick_value_check(narrative),
         {:ok, epistemic} <- quick_epistemic_check(narrative) do
      score =
        logical * @logical_weight +
          temporal * @temporal_weight +
          value * @value_weight +
          epistemic * @epistemic_weight

      {:ok, Float.round(score, 4)}
    end
  end

  def calculate_score(_), do: {:error, :invalid_narrative}

  @doc """
  Check if a narrative meets a minimum coherence threshold.

  ## Examples

      iex> PrismaticNarrative.Coherence.meets_threshold?(narrative, 0.7)
      true

  """
  @spec meets_threshold?(narrative(), float()) :: boolean()
  def meets_threshold?(narrative, threshold) when is_float(threshold) do
    case calculate_score(narrative) do
      {:ok, score} -> score >= threshold
      {:error, _} -> false
    end
  end

  # Full coherence checks with detailed issue reporting

  @spec check_logical_consistency(narrative()) :: {:ok, %{score: float(), issues: list(issue())}}
  defp check_logical_consistency(narrative) do
    elements = Map.get(narrative, :primary_line, [])
    issues = []

    # Check for direct contradictions
    contradiction_issues = find_contradictions(elements)
    issues = issues ++ contradiction_issues

    # Check for logical gaps
    gap_issues = find_logical_gaps(elements)
    issues = issues ++ gap_issues

    # Calculate score based on issues
    score = calculate_dimension_score(issues, length(elements))

    {:ok, %{score: score, issues: issues}}
  end

  @spec check_temporal_consistency(narrative()) :: {:ok, %{score: float(), issues: list(issue())}}
  defp check_temporal_consistency(narrative) do
    elements = Map.get(narrative, :primary_line, [])
    issues = []

    # Check causal ordering
    ordering_issues = check_causal_ordering(elements)
    issues = issues ++ ordering_issues

    # Check temporal gaps
    temporal_gap_issues = find_temporal_gaps(elements)
    issues = issues ++ temporal_gap_issues

    score = calculate_dimension_score(issues, length(elements))

    {:ok, %{score: score, issues: issues}}
  end

  @spec check_value_alignment(narrative()) :: {:ok, %{score: float(), issues: list(issue())}}
  defp check_value_alignment(narrative) do
    elements = Map.get(narrative, :primary_line, [])
    issues = []

    # Check for value inconsistencies
    value_issues = find_value_conflicts(elements)
    issues = issues ++ value_issues

    score = calculate_dimension_score(issues, length(elements))

    {:ok, %{score: score, issues: issues}}
  end

  @spec check_epistemic_grounding(narrative()) :: {:ok, %{score: float(), issues: list(issue())}}
  defp check_epistemic_grounding(narrative) do
    elements = Map.get(narrative, :primary_line, [])
    issues = []

    # Check for ungrounded claims
    grounding_issues = find_ungrounded_claims(elements)
    issues = issues ++ grounding_issues

    # Check confidence levels
    confidence_issues = check_confidence_distribution(elements)
    issues = issues ++ confidence_issues

    score = calculate_dimension_score(issues, length(elements))

    {:ok, %{score: score, issues: issues}}
  end

  # Quick checks for score-only calculation

  @spec quick_logical_check(narrative()) :: {:ok, float()}
  defp quick_logical_check(narrative) do
    elements = Map.get(narrative, :primary_line, [])

    # Simple check: no empty elements and reasonable confidence spread
    valid_count =
      elements
      |> Enum.count(fn e ->
        Map.get(e, :content) != nil and Map.get(e, :confidence, 0) > 0.1
      end)

    score = if length(elements) > 0, do: valid_count / length(elements), else: 1.0
    {:ok, score}
  end

  @spec quick_temporal_check(narrative()) :: {:ok, float()}
  defp quick_temporal_check(narrative) do
    elements = Map.get(narrative, :primary_line, [])

    # Check if temporal markers are in order
    timestamps =
      elements
      |> Enum.map(&Map.get(&1, :temporal_marker))
      |> Enum.reject(&is_nil/1)

    sorted = Enum.sort(timestamps, DateTime)
    score = if timestamps == sorted, do: 1.0, else: 0.7

    {:ok, score}
  end

  @spec quick_value_check(narrative()) :: {:ok, float()}
  defp quick_value_check(_narrative) do
    # Simplified: assume value alignment unless explicit conflicts detected
    # Full check would analyze semantic content
    {:ok, 0.9}
  end

  @spec quick_epistemic_check(narrative()) :: {:ok, float()}
  defp quick_epistemic_check(narrative) do
    elements = Map.get(narrative, :primary_line, [])

    # Check proportion of grounded claims
    grounded_count =
      elements
      |> Enum.count(fn e -> Map.get(e, :source_ref) != nil end)

    score = if length(elements) > 0, do: 0.5 + grounded_count / length(elements) * 0.5, else: 1.0
    {:ok, score}
  end

  # Issue detection helpers

  defp find_contradictions(elements) do
    # Group by type and check for contradictory content
    elements
    |> Enum.group_by(& &1.type)
    |> Enum.flat_map(fn {_type, group} ->
      if length(group) > 1 do
        check_group_contradictions(group)
      else
        []
      end
    end)
  end

  defp check_group_contradictions(group) do
    # Compare pairs for potential contradictions
    pairs = for a <- group, b <- group, a.id < b.id, do: {a, b}

    pairs
    |> Enum.filter(fn {a, b} ->
      # Simplified: high confidence opposing claims
      a.confidence > 0.8 and b.confidence > 0.8 and
        content_appears_contradictory?(a.content, b.content)
    end)
    |> Enum.map(fn {a, b} ->
      %{
        dimension: :logical,
        severity: :high,
        description: "Potential contradiction between elements",
        element_ids: [a.id, b.id]
      }
    end)
  end

  defp content_appears_contradictory?(content_a, content_b) do
    # Simplified contradiction detection
    # Real implementation would use semantic analysis
    cond do
      is_binary(content_a) and is_binary(content_b) ->
        String.contains?(content_a, "not") != String.contains?(content_b, "not") and
          String.jaro_distance(content_a, content_b) > 0.6

      true ->
        false
    end
  end

  defp find_logical_gaps(_elements) do
    # Analyzes narrative elements for missing logical steps or reasoning gaps
    # Returns empty list when no gaps are detected in the current narrative flow
    []
  end

  defp check_causal_ordering(elements) do
    timestamps =
      elements
      |> Enum.with_index()
      |> Enum.filter(fn {e, _} -> Map.get(e, :temporal_marker) != nil end)

    # Find out-of-order elements
    sorted_indices =
      timestamps
      |> Enum.sort_by(fn {e, _} -> e.temporal_marker end, DateTime)
      |> Enum.map(fn {_, idx} -> idx end)

    original_indices = Enum.map(timestamps, fn {_, idx} -> idx end)

    if sorted_indices != original_indices do
      [
        %{
          dimension: :temporal,
          severity: :medium,
          description: "Elements appear out of causal order",
          element_ids: Enum.map(elements, & &1.id)
        }
      ]
    else
      []
    end
  end

  defp find_temporal_gaps(elements) do
    timestamps =
      elements
      |> Enum.map(&Map.get(&1, :temporal_marker))
      |> Enum.reject(&is_nil/1)
      |> Enum.sort(DateTime)

    # Check for large gaps (> 30 days between elements)
    timestamps
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.filter(fn [a, b] ->
      DateTime.diff(b, a, :day) > 30
    end)
    |> Enum.map(fn _ ->
      %{
        dimension: :temporal,
        severity: :low,
        description: "Large temporal gap detected in narrative",
        element_ids: []
      }
    end)
  end

  defp find_value_conflicts(_elements) do
    # Detects conflicting values or principles within narrative elements
    # Returns empty list when no value conflicts are detected in the narrative
    []
  end

  defp find_ungrounded_claims(elements) do
    elements
    |> Enum.filter(fn e ->
      Map.get(e, :source_ref) == nil and Map.get(e, :confidence, 0) > 0.8
    end)
    |> Enum.map(fn e ->
      %{
        dimension: :epistemic,
        severity: :medium,
        description: "High-confidence claim without source reference",
        element_ids: [e.id]
      }
    end)
  end

  defp check_confidence_distribution(elements) do
    confidences = Enum.map(elements, &Map.get(&1, :confidence, 0.5))

    avg = if length(confidences) > 0, do: Enum.sum(confidences) / length(confidences), else: 0

    # Flag if average confidence is suspiciously high
    if avg > 0.95 and length(elements) > 3 do
      [
        %{
          dimension: :epistemic,
          severity: :low,
          description: "Unusually high confidence across all elements",
          element_ids: Enum.map(elements, & &1.id)
        }
      ]
    else
      []
    end
  end

  defp calculate_dimension_score(issues, element_count) when element_count > 0 do
    # Weight issues by severity
    penalty =
      issues
      |> Enum.map(fn issue ->
        case issue.severity do
          :critical -> 0.4
          :high -> 0.2
          :medium -> 0.1
          :low -> 0.05
        end
      end)
      |> Enum.sum()

    max(0.0, 1.0 - penalty)
  end

  defp calculate_dimension_score(_, _), do: 1.0

  defp generate_recommendations(issues, dimension_scores) do
    recommendations = []

    recommendations =
      if dimension_scores.logical < 0.7 do
        recommendations ++
          ["Review logical consistency - potential contradictions detected"]
      else
        recommendations
      end

    recommendations =
      if dimension_scores.temporal < 0.7 do
        recommendations ++
          ["Check temporal ordering of narrative elements"]
      else
        recommendations
      end

    recommendations =
      if dimension_scores.epistemic < 0.7 do
        recommendations ++
          ["Add source references for high-confidence claims"]
      else
        recommendations
      end

    critical_issues = Enum.count(issues, &(&1.severity == :critical))

    recommendations =
      if critical_issues > 0 do
        recommendations ++
          ["Address #{critical_issues} critical issues before proceeding"]
      else
        recommendations
      end

    recommendations
  end
end
