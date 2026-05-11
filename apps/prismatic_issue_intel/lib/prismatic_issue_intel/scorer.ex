defmodule PrismaticIssueIntel.Scorer do
  @moduledoc """
  0-100 quality scoring across 10 dimensions per
  `docs/architecture/issue-intelligence/validation-and-scoring.md`.

  ## Dimensions + weights

  | Dimension                       | Weight |
  |---------------------------------|:------:|
  | architecture_awareness          | 15     |
  | specificity                     | 10     |
  | evidence_density                | 10     |
  | operational_awareness           | 10     |
  | implementation_precision        | 10     |
  | runtime_intelligence            | 10     |
  | traceability_richness           | 10     |
  | linked_context_density          | 10     |
  | ai_agent_execution_readiness    | 10     |
  | rollback_clarity                | 5      |
  | **Total**                       | **100**|

  Each dimension's per-issue score is in 0-10. Weighted sum yields 0-100.

  ## Thresholds (per validation-and-scoring.md Part 3)

    * **Gold**:       ≥ 90
    * **Acceptable**: 75-89
    * **Draft**:      60-74
    * **Rejected**:   < 60

  ## Phase 3.D scope

  Scorer runs ADVISORY by default; `--strict`/`--fail-under N` activated
  via Mix task flags. Phase 3.D + 2 mo: BLOCKING by default at < 60.
  """

  alias PrismaticIssueIntel.Issue
  alias PrismaticIssueIntel.Issue.{BlastRadius, Confidence, Recovery, RuntimeState}
  alias PrismaticIssueIntel.Telemetry

  @typedoc "Per-dimension score breakdown."
  @type dimensions :: %{
          specificity: 0..10,
          evidence_density: 0..10,
          architecture_awareness: 0..10,
          operational_awareness: 0..10,
          implementation_precision: 0..10,
          rollback_clarity: 0..10,
          runtime_intelligence: 0..10,
          traceability_richness: 0..10,
          linked_context_density: 0..10,
          ai_agent_execution_readiness: 0..10
        }

  @typedoc "Score result."
  @type result :: %{
          total: 0..100,
          dimensions: dimensions(),
          verdict: :gold | :acceptable | :draft | :rejected
        }

  @weights %{
    specificity: 10,
    evidence_density: 10,
    architecture_awareness: 15,
    operational_awareness: 10,
    implementation_precision: 10,
    rollback_clarity: 5,
    runtime_intelligence: 10,
    traceability_richness: 10,
    linked_context_density: 10,
    ai_agent_execution_readiness: 10
  }

  @doc "Returns the configured weight map (sums to 100)."
  @spec weights() :: %{atom() => non_neg_integer()}
  def weights, do: @weights

  @doc """
  Score an Issue across 10 dimensions.

  Returns `result()` with:

    * `:total` — weighted 0-100
    * `:dimensions` — per-dimension 0-10 breakdown
    * `:verdict` — `:gold | :acceptable | :draft | :rejected`
  """
  @spec score(Issue.t(), keyword()) :: result()
  def score(%Issue{} = issue, opts \\ []) do
    dims = %{
      specificity: score_specificity(issue),
      evidence_density: score_evidence_density(issue),
      architecture_awareness: score_architecture_awareness(issue),
      operational_awareness: score_operational_awareness(issue),
      implementation_precision: score_implementation_precision(issue),
      rollback_clarity: score_rollback_clarity(issue),
      runtime_intelligence: score_runtime_intelligence(issue),
      traceability_richness: score_traceability_richness(issue),
      linked_context_density: score_linked_context_density(issue),
      ai_agent_execution_readiness: score_ai_agent_execution_readiness(issue)
    }

    total =
      Enum.reduce(dims, 0, fn {dim, score}, acc ->
        acc + div(score * Map.fetch!(@weights, dim), 10)
      end)

    result = %{
      total: total,
      dimensions: dims,
      verdict: verdict_for(total)
    }

    if Keyword.get(opts, :emit_telemetry?, true) do
      Telemetry.emit_scored(issue, result)
    end

    result
  end

  @doc "Returns the verdict atom for a given total score."
  @spec verdict_for(0..100) :: :gold | :acceptable | :draft | :rejected
  def verdict_for(total) when total >= 90, do: :gold
  def verdict_for(total) when total >= 75, do: :acceptable
  def verdict_for(total) when total >= 60, do: :draft
  def verdict_for(_), do: :rejected

  @doc "Pretty-print the score breakdown for `--explain-score` output."
  @spec explain(result()) :: String.t()
  def explain(%{total: total, dimensions: dims, verdict: verdict}) do
    rows =
      dims
      |> Enum.sort_by(fn {dim, _score} -> Map.fetch!(@weights, dim) end, :desc)
      |> Enum.map(fn {dim, score} ->
        weight = Map.fetch!(@weights, dim)
        contribution = div(score * weight, 10)

        "  #{format_dim(dim)} #{format_score_bar(score)} #{score}/10 × #{weight} = #{contribution}"
      end)
      |> Enum.join("\n")

    """
    ─── Issue Intelligence Quality Score ───
    Total: #{total}/100  →  #{format_verdict(verdict)}

    Per-dimension:
    #{rows}

    Thresholds:
      Gold       ≥ 90
      Acceptable 75-89
      Draft      60-74
      Rejected   < 60
    """
  end

  # ── Dimension scorers (each returns 0-10) ─────────────────────────

  @spec score_specificity(Issue.t()) :: 0..10
  defp score_specificity(%Issue{description: desc} = issue) do
    desc_len =
      [desc[:what], desc[:why], desc[:current_behavior]]
      |> Enum.filter(&is_binary/1)
      |> Enum.map(&byte_size/1)
      |> Enum.sum()

    file_paths_with_lines =
      issue.affected_modules
      |> Enum.count(fn m -> is_binary(m.file) and String.contains?(m.file, ":") end)

    cond do
      desc_len >= 400 and file_paths_with_lines >= 2 -> 10
      desc_len >= 200 and file_paths_with_lines >= 1 -> 8
      desc_len >= 100 -> 6
      desc_len >= 50 -> 4
      true -> 2
    end
  end

  @spec score_evidence_density(Issue.t()) :: 0..10
  defp score_evidence_density(%Issue{} = issue) do
    sources = [
      length(issue.linked_artifacts || []),
      length(issue.affected_modules || []),
      if(is_binary((issue.causal_graph || %{}) |> Map.get(:mermaid)), do: 2, else: 0),
      length((issue.historical_context || %{}) |> Map.get(:possible_origin_commits, []))
    ]

    total = Enum.sum(sources)

    cond do
      total >= 12 -> 10
      total >= 8 -> 8
      total >= 5 -> 6
      total >= 3 -> 4
      total >= 1 -> 2
      true -> 0
    end
  end

  @spec score_architecture_awareness(Issue.t()) :: 0..10
  defp score_architecture_awareness(%Issue{} = issue) do
    points = [
      length(issue.affected_modules || []) >= 2,
      issue.blast_radius != nil,
      blast_radius_has_transitive?(issue.blast_radius),
      issue.causal_graph != nil,
      causal_graph_has_mermaid?(issue.causal_graph),
      issue.architecture_drift != [] and issue.architecture_drift != nil
    ]

    score = Enum.count(points, & &1)
    (score * 10) |> div(length(points))
  end

  @spec score_operational_awareness(Issue.t()) :: 0..10
  defp score_operational_awareness(%Issue{} = issue) do
    points = [
      issue.recovery_playbook != nil,
      issue.runtime_state != nil,
      issue.expected_telemetry != [] and issue.expected_telemetry != nil,
      issue.coordination != nil,
      blast_radius_complete?(issue.blast_radius)
    ]

    score = Enum.count(points, & &1)
    (score * 10) |> div(length(points))
  end

  @spec score_implementation_precision(Issue.t()) :: 0..10
  defp score_implementation_precision(%Issue{} = issue) do
    points = [
      test_plan_complete?(issue.test_plan),
      issue.validation_commands != [] and issue.validation_commands != nil,
      issue.autonomous_execution != nil,
      issue.explicit_non_goals != [] and issue.explicit_non_goals != nil
    ]

    score = Enum.count(points, & &1)
    (score * 10) |> div(length(points))
  end

  @spec score_rollback_clarity(Issue.t()) :: 0..10
  defp score_rollback_clarity(%Issue{recovery_playbook: nil}), do: 0

  defp score_rollback_clarity(%Issue{recovery_playbook: %Recovery{} = r}) do
    cond do
      length(r.revert_steps) >= 3 and length(r.verification_commands) >= 2 -> 10
      length(r.revert_steps) >= 2 and length(r.verification_commands) >= 1 -> 7
      length(r.revert_steps) >= 1 -> 5
      true -> 2
    end
  end

  @spec score_runtime_intelligence(Issue.t()) :: 0..10
  defp score_runtime_intelligence(%Issue{runtime_state: nil}), do: 0

  defp score_runtime_intelligence(%Issue{runtime_state: %RuntimeState{} = rs}) do
    points = [
      rs.cold_startup != nil,
      rs.hot_reload != nil,
      rs.missing_config != nil,
      rs.partial_dependency_outage != nil,
      rs.supervision_tree_impact != [] and rs.supervision_tree_impact != nil,
      rs.distributed_node_behavior != nil
    ]

    score = Enum.count(points, & &1)
    (score * 10) |> div(length(points))
  end

  @spec score_traceability_richness(Issue.t()) :: 0..10
  defp score_traceability_richness(%Issue{linked_artifacts: links}) when is_list(links) do
    cond do
      length(links) >= 8 -> 10
      length(links) >= 5 -> 8
      length(links) >= 3 -> 6
      length(links) >= 1 -> 4
      true -> 0
    end
  end

  defp score_traceability_richness(_), do: 0

  @spec score_linked_context_density(Issue.t()) :: 0..10
  defp score_linked_context_density(%Issue{linked_artifacts: links}) when is_list(links) do
    types =
      links
      |> Enum.map(& &1.type)
      |> Enum.uniq()
      |> length()

    cond do
      types >= 5 -> 10
      types >= 4 -> 8
      types >= 3 -> 6
      types >= 2 -> 4
      types >= 1 -> 2
      true -> 0
    end
  end

  defp score_linked_context_density(_), do: 0

  @spec score_ai_agent_execution_readiness(Issue.t()) :: 0..10
  defp score_ai_agent_execution_readiness(%Issue{} = issue) do
    points = [
      issue.autonomous_execution != nil,
      issue.validation_commands != [] and issue.validation_commands != nil,
      issue.explicit_non_goals != [] and issue.explicit_non_goals != nil,
      confidence_complete?(issue.confidence),
      issue.coordination != nil
    ]

    score = Enum.count(points, & &1)
    (score * 10) |> div(length(points))
  end

  # ── Helpers ───────────────────────────────────────────────────────

  defp blast_radius_has_transitive?(nil), do: false
  defp blast_radius_has_transitive?(%BlastRadius{transitive_module_count: n}) when n > 0, do: true
  defp blast_radius_has_transitive?(_), do: false

  defp blast_radius_complete?(nil), do: false

  defp blast_radius_complete?(%BlastRadius{} = br) do
    is_binary(br.worst_case_scenario) and byte_size(br.worst_case_scenario) >= 40 and
      length(br.potentially_affected_systems) >= 1
  end

  defp blast_radius_complete?(_), do: false

  defp causal_graph_has_mermaid?(nil), do: false

  defp causal_graph_has_mermaid?(cg) when is_map(cg) do
    case Map.get(cg, :mermaid) do
      m when is_binary(m) and m != "" -> true
      _ -> false
    end
  end

  defp causal_graph_has_mermaid?(_), do: false

  defp test_plan_complete?(nil), do: false

  defp test_plan_complete?(tp) when is_map(tp) do
    tests = Map.get(tp, :tests_to_add, [])
    guarantee = Map.get(tp, :regression_guarantee, "")
    is_list(tests) and length(tests) >= 1 and is_binary(guarantee) and byte_size(guarantee) >= 20
  end

  defp test_plan_complete?(_), do: false

  defp confidence_complete?(nil), do: false

  defp confidence_complete?(%Confidence{} = c) do
    Confidence.validate(c) == :ok
  end

  defp confidence_complete?(_), do: false

  defp format_dim(dim) do
    dim
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.pad_trailing(32)
  end

  defp format_score_bar(score) do
    filled = String.duplicate("█", score)
    empty = String.duplicate("░", 10 - score)
    "[#{filled}#{empty}]"
  end

  defp format_verdict(:gold), do: "🏆 GOLD"
  defp format_verdict(:acceptable), do: "✓ ACCEPTABLE"
  defp format_verdict(:draft), do: "⚠ DRAFT"
  defp format_verdict(:rejected), do: "✗ REJECTED"
end
