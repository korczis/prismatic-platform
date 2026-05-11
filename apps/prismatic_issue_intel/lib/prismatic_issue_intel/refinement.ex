defmodule PrismaticIssueIntel.Refinement do
  @moduledoc """
  Concrete improvement suggestion engine for sub-quality issues (Phase 5).

  ## 🇨🇿 Shrnutí

  Generuje konkrétní návrhy na zlepšení pro issue s nízkým skóre kvality
  (< 70). Analyzuje která ze 10 dimenzí má nejnižší skóre, identifikuje
  chybějící povinná pole (test_plan, blast_radius, regression tests) a
  vrátí seznam doporučení seřazený podle priority s odhadem náročnosti.

  ## English (technical body)

  Pure-function engine. Input: `PrismaticIssueIntel.Issue.t()`. Output:
  `t:refinement_result/0` map with prioritized suggestions, potential
  score uplift, and effort estimation. Heuristic rules over Scorer
  dimensions + Feedback aggregate.

  ## Rule sets

  Rules examine:

    * Per-dimension scores (Scorer output) — lowest dimensions get
      highest-priority suggestions
    * Pattern classification gaps — if no `patterns`, suggest
      classification
    * Blast radius — if missing, suggest analysis
    * Test plan — if `regression_guarantee` missing for `:bug` or
      `:feature`, suggest tests
    * Feedback aggregate — critical-severity feedback triggers doctrine
      remediation recommendations

  ## Effort estimation

    * `:trivial` — 1-2 suggestions, all metadata fixes
    * `:small` — 3-5 suggestions, no structural changes
    * `:medium` — 6+ suggestions OR requires blast_radius/runtime_state
      analysis
    * `:large` — requires architectural rework (e.g., test_plan rewrite)
  """

  alias PrismaticIssueIntel.{Feedback, Issue, Scorer}

  @low_score_threshold 70
  @gold_threshold 90

  @typedoc "Priority of a suggestion."
  @type priority :: :high | :medium | :low

  @typedoc "Effort estimate for applying all suggestions."
  @type effort :: :trivial | :small | :medium | :large

  @typedoc "Single refinement suggestion."
  @type suggestion :: %{
          priority: priority(),
          dimension: atom(),
          suggestion: String.t(),
          evidence: map()
        }

  @typedoc "Refinement engine output."
  @type refinement_result :: %{
          current_score: 0..100,
          potential_score: 0..100,
          suggestions: [suggestion()],
          estimated_effort: effort()
        }

  @doc """
  Analyze an issue and return prioritized refinement suggestions.

  Always returns a `t:refinement_result/0` map (even for gold-tier
  issues, where `suggestions` may be empty).
  """
  @spec suggest_refinements(Issue.t()) :: refinement_result()
  def suggest_refinements(%Issue{} = issue) do
    score_result = score_or_use_cached(issue)
    suggestions = collect_suggestions(issue, score_result)
    potential = estimate_potential_score(score_result.total, suggestions)

    %{
      current_score: score_result.total,
      potential_score: potential,
      suggestions: prioritize(suggestions),
      estimated_effort: estimate_effort(suggestions)
    }
  end

  @doc "Returns the configured low-score threshold (issues below this trigger refinement)."
  @spec low_score_threshold() :: 0..100
  def low_score_threshold, do: @low_score_threshold

  # ── Suggestion collectors ─────────────────────────────────────────

  @spec collect_suggestions(Issue.t(), Scorer.result()) :: [suggestion()]
  defp collect_suggestions(%Issue{} = issue, %{dimensions: dims, total: total}) do
    []
    |> add_dimension_suggestions(dims)
    |> add_structural_suggestions(issue)
    |> add_pattern_suggestions(issue)
    |> add_test_plan_suggestions(issue)
    |> add_feedback_driven_suggestions(issue)
    |> filter_for_threshold(total)
  end

  @spec add_dimension_suggestions([suggestion()], map()) :: [suggestion()]
  defp add_dimension_suggestions(acc, dims) do
    weak_dims = Enum.filter(dims, fn {_dim, score} -> score < 5 end)

    Enum.reduce(weak_dims, acc, fn {dim, score}, inner ->
      [
        %{
          priority: priority_for_dim_score(score),
          dimension: dim,
          suggestion: dimension_suggestion_text(dim),
          evidence: %{current_dim_score: score, target: 8}
        }
        | inner
      ]
    end)
  end

  @spec add_structural_suggestions([suggestion()], Issue.t()) :: [suggestion()]
  defp add_structural_suggestions(acc, %Issue{} = issue) do
    acc
    |> maybe_add(issue.blast_radius == nil, %{
      priority: :high,
      dimension: :blast_radius,
      suggestion:
        "blast_radius missing — run BlastRadiusAnalyzer.analyze/1 over affected_modules",
      evidence: %{affected_modules_count: length(issue.affected_modules || [])}
    })
    |> maybe_add(issue.runtime_state == nil and issue.severity in [:p0, :p1, :p2], %{
      priority: :high,
      dimension: :runtime_state,
      suggestion:
        "runtime_state missing for severity #{issue.severity} — auto-derive via RuntimeStateAnalyzer",
      evidence: %{severity: issue.severity}
    })
    |> maybe_add(issue.recovery_playbook == nil and issue.severity in [:p0, :p1, :p2], %{
      priority: :high,
      dimension: :recovery_playbook,
      suggestion: "recovery_playbook mandatory for severity #{issue.severity}",
      evidence: %{severity: issue.severity}
    })
    |> maybe_add(issue.causal_graph == nil, %{
      priority: :medium,
      dimension: :causal_graph,
      suggestion:
        "causal_graph absent — document upstream/downstream/shared_deps + Mermaid diagram",
      evidence: %{}
    })
    |> maybe_add(empty?(issue.linked_artifacts), %{
      priority: :medium,
      dimension: :linked_artifacts,
      suggestion:
        "linked_artifacts empty — LinkResolver should auto-resolve from affected_modules",
      evidence: %{affected_modules_count: length(issue.affected_modules || [])}
    })
    |> maybe_add(empty?(issue.explicit_non_goals), %{
      priority: :low,
      dimension: :explicit_non_goals,
      suggestion: "explicit_non_goals empty — list out-of-scope items (use [\"none\"] if N/A)",
      evidence: %{}
    })
  end

  @spec add_pattern_suggestions([suggestion()], Issue.t()) :: [suggestion()]
  defp add_pattern_suggestions(acc, %Issue{patterns: patterns}) when patterns in [nil, []] do
    [
      %{
        priority: :medium,
        dimension: :patterns,
        suggestion:
          "no Pattern entries — classify with primary + secondary + category (drives KG queries)",
        evidence: %{}
      }
      | acc
    ]
  end

  defp add_pattern_suggestions(acc, _issue), do: acc

  @spec add_test_plan_suggestions([suggestion()], Issue.t()) :: [suggestion()]
  defp add_test_plan_suggestions(acc, %Issue{
         issue_type: type,
         test_plan: nil
       })
       when type in [:bug, :feature] do
    [
      %{
        priority: :high,
        dimension: :test_plan,
        suggestion:
          "#{type} requires test_plan with tests_to_add + regression_guarantee (TACH NON-BYPASSABLE)",
        evidence: %{issue_type: type}
      }
      | acc
    ]
  end

  defp add_test_plan_suggestions(acc, %Issue{
         issue_type: :bug,
         test_plan: %{regression_guarantee: r}
       })
       when not is_binary(r) or byte_size(r) < 20 do
    [
      %{
        priority: :high,
        dimension: :test_plan,
        suggestion: "regression_guarantee too short — must be ≥20 chars (TACH pillar)",
        evidence: %{current_length: if(is_binary(r), do: byte_size(r), else: 0)}
      }
      | acc
    ]
  end

  defp add_test_plan_suggestions(acc, _), do: acc

  @spec add_feedback_driven_suggestions([suggestion()], Issue.t()) :: [suggestion()]
  defp add_feedback_driven_suggestions(acc, %Issue{id: nil}), do: acc

  defp add_feedback_driven_suggestions(acc, %Issue{id: id}) when is_binary(id) do
    agg = Feedback.aggregate(id)

    if agg.highest_severity in [:critical, :high] do
      [
        %{
          priority: :high,
          dimension: :doctrine_compliance,
          suggestion:
            "feedback contains #{agg.highest_severity}-severity entries — remediate before re-publishing",
          evidence: agg
        }
        | acc
      ]
    else
      acc
    end
  end

  defp add_feedback_driven_suggestions(acc, _), do: acc

  # ── Prioritization / scoring ──────────────────────────────────────

  @spec filter_for_threshold([suggestion()], 0..100) :: [suggestion()]
  defp filter_for_threshold(suggestions, total) when total >= @gold_threshold do
    # Gold-tier issues only see :high-priority suggestions
    Enum.filter(suggestions, &(&1.priority == :high))
  end

  defp filter_for_threshold(suggestions, _total), do: suggestions

  @spec prioritize([suggestion()]) :: [suggestion()]
  defp prioritize(suggestions) do
    priority_rank = %{high: 1, medium: 2, low: 3}

    suggestions
    |> Enum.sort_by(fn s -> Map.fetch!(priority_rank, s.priority) end)
    |> Enum.uniq_by(fn s -> {s.dimension, s.suggestion} end)
  end

  @spec estimate_potential_score(0..100, [suggestion()]) :: 0..100
  defp estimate_potential_score(current, suggestions) do
    # Each high-priority gives potential +5, medium +3, low +1.
    # Cap at 100; floor at current.
    uplift =
      Enum.reduce(suggestions, 0, fn s, acc ->
        acc +
          case s.priority do
            :high -> 5
            :medium -> 3
            :low -> 1
          end
      end)

    min(current + uplift, 100)
  end

  @spec estimate_effort([suggestion()]) :: effort()
  defp estimate_effort([]), do: :trivial

  defp estimate_effort(suggestions) do
    count = length(suggestions)
    has_structural = Enum.any?(suggestions, fn s -> s.dimension in structural_dimensions() end)
    has_test_plan = Enum.any?(suggestions, fn s -> s.dimension == :test_plan end)

    cond do
      has_test_plan and has_structural -> :large
      has_structural -> :medium
      count >= 6 -> :medium
      count >= 3 -> :small
      true -> :trivial
    end
  end

  @spec structural_dimensions() :: [atom()]
  defp structural_dimensions,
    do: [:blast_radius, :runtime_state, :recovery_playbook, :causal_graph]

  # ── Misc helpers ──────────────────────────────────────────────────

  @spec score_or_use_cached(Issue.t()) :: Scorer.result()
  defp score_or_use_cached(%Issue{quality_score: %{total: total, dimensions: dims}}) do
    %{total: total, dimensions: dims, verdict: Scorer.verdict_for(total)}
  end

  defp score_or_use_cached(%Issue{} = issue), do: Scorer.score(issue, [])

  @spec maybe_add([suggestion()], boolean(), suggestion()) :: [suggestion()]
  defp maybe_add(acc, true, suggestion), do: [suggestion | acc]
  defp maybe_add(acc, false, _suggestion), do: acc

  @spec empty?(list() | nil) :: boolean()
  defp empty?(nil), do: true
  defp empty?([]), do: true
  defp empty?(_), do: false

  @spec priority_for_dim_score(0..10) :: priority()
  defp priority_for_dim_score(score) when score <= 2, do: :high
  defp priority_for_dim_score(score) when score <= 4, do: :medium
  defp priority_for_dim_score(_), do: :low

  @spec dimension_suggestion_text(atom()) :: String.t()
  defp dimension_suggestion_text(:specificity),
    do: "increase description detail (target ≥400 chars across what/why/current_behavior)"

  defp dimension_suggestion_text(:evidence_density),
    do: "add linked_artifacts, affected_modules, and causal_graph.mermaid"

  defp dimension_suggestion_text(:architecture_awareness),
    do: "add ≥2 affected_modules, blast_radius with transitive_module_count, causal_graph"

  defp dimension_suggestion_text(:operational_awareness),
    do: "add recovery_playbook, runtime_state, expected_telemetry, coordination"

  defp dimension_suggestion_text(:implementation_precision),
    do: "complete test_plan, validation_commands, autonomous_execution, explicit_non_goals"

  defp dimension_suggestion_text(:rollback_clarity),
    do: "recovery_playbook needs ≥3 revert_steps + ≥2 verification_commands"

  defp dimension_suggestion_text(:runtime_intelligence),
    do: "runtime_state matrix needs cold_startup + hot_reload + missing_config + outage entries"

  defp dimension_suggestion_text(:traceability_richness),
    do: "add ≥8 linked_artifacts across diverse types (ADR, doc, commit, test, incident)"

  defp dimension_suggestion_text(:linked_context_density),
    do: "diversify linked_artifacts to cover ≥5 distinct types"

  defp dimension_suggestion_text(:ai_agent_execution_readiness),
    do: "add autonomous_execution + validation_commands + explicit_non_goals + confidence"

  defp dimension_suggestion_text(other),
    do: "improve dimension #{inspect(other)}"
end
