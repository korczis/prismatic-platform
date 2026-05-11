defmodule PrismaticIssueIntel.Renderer.Default do
  @moduledoc """
  Default reference implementation of `PrismaticIssueIntel.Renderer`.

  Renders the canonical 22-section markdown body per
  `docs/architecture/issue-intelligence/canonical-schema.md` §5.

  ## Phase 3.A scope

    * `to_markdown/2` — full markdown rendering with mandatory + conditional sections
    * `to_json/2` — struct serialization via `Jason`-friendly map
    * `to_kg_node/2` — skeleton (full graph persistence lands in Phase 3.B)

  ## Section ordering

  Matches §5.1 of canonical-schema.md exactly. Conditional sections are
  emitted only when their data is present (per §5.3 mandatory/conditional
  decision logic).

  ## CZE compliance

  CZ Shrnutí section is emitted for `severity in [:p0, :p1]` per CZE Level 3
  STRICT for P0 paths. Lower-severity issues skip CZ section per advisory
  CZE policy.
  """

  @behaviour PrismaticIssueIntel.Renderer

  alias PrismaticIssueIntel.Issue
  alias PrismaticIssueIntel.Telemetry

  alias PrismaticIssueIntel.Issue.{
    BlastRadius,
    Confidence,
    Coordination,
    Pattern,
    Recovery,
    RuntimeState
  }

  @doc """
  Render an Issue to markdown, emitting a `:rendered` telemetry event.

  Wraps `to_markdown/2` with `:timer.tc/1` and emits duration + output size.
  Use `to_markdown/2` directly when telemetry is undesired (e.g., tests
  for pure rendering).
  """
  @spec render(Issue.t(), keyword()) :: String.t()
  def render(%Issue{} = issue, opts \\ []) do
    {duration_us, output} = :timer.tc(fn -> to_markdown(issue, opts) end)

    if Keyword.get(opts, :emit_telemetry?, true) do
      Telemetry.emit_rendered(issue, duration_us, output, renderer: :default)
    end

    output
  end

  @impl true
  @spec to_markdown(Issue.t(), keyword()) :: String.t()
  def to_markdown(%Issue{} = issue, _opts) do
    sections = [
      render_title(issue),
      render_cz_summary(issue),
      render_description(issue),
      render_affected_modules(issue),
      render_confidence(issue),
      render_blast_radius(issue),
      render_runtime_state(issue),
      render_causal_graph(issue),
      render_test_plan(issue),
      render_validation_commands(issue),
      render_recovery_playbook(issue),
      render_explicit_non_goals(issue),
      render_autonomous_execution(issue),
      render_pattern_classification(issue),
      render_coordination(issue),
      render_historical_context(issue),
      render_architecture_drift(issue),
      render_change_surface(issue),
      render_expected_telemetry(issue),
      render_user_journeys(issue),
      render_lifecycle(issue),
      render_linked_artifacts(issue),
      render_machine_payload_marker()
    ]

    sections
    |> Enum.reject(&(&1 == "" or is_nil(&1)))
    |> Enum.join("\n\n")
    |> Kernel.<>("\n")
  end

  @impl true
  @spec to_json(Issue.t(), keyword()) :: map()
  def to_json(%Issue{} = issue, _opts) do
    %{
      "schema_version" => issue.schema_version,
      "id" => issue.id,
      "title" => issue.title,
      "severity" => atom_to_str(issue.severity),
      "issue_type" => atom_to_str(issue.issue_type),
      "status" => atom_to_str(issue.status),
      "created_at" => datetime_to_iso(issue.created_at),
      "updated_at" => datetime_to_iso(issue.updated_at),
      "ownership" => render_ownership(issue.ownership),
      "description" => issue.description,
      "affected_modules" => Enum.map(issue.affected_modules || [], &render_affected_module/1),
      "confidence" => render_confidence_json(issue.confidence),
      "blast_radius" => render_blast_radius_json(issue.blast_radius),
      "runtime_state" => render_runtime_state_json(issue.runtime_state),
      "recovery_playbook" => render_recovery_json(issue.recovery_playbook),
      "explicit_non_goals" => issue.explicit_non_goals || [],
      "autonomous_execution" => issue.autonomous_execution,
      "test_plan" => issue.test_plan,
      "causal_graph" => issue.causal_graph,
      "validation_commands" => issue.validation_commands || [],
      "coordination" => render_coordination_json(issue.coordination),
      "historical_context" => issue.historical_context,
      "patterns" => Enum.map(issue.patterns || [], &render_pattern_json/1),
      "architecture_drift" => issue.architecture_drift || [],
      "change_surface" => issue.change_surface,
      "expected_telemetry" => issue.expected_telemetry || [],
      "user_journeys" => issue.user_journeys || [],
      "lifecycle" => atom_to_str(issue.lifecycle),
      "recurrence_probability" => issue.recurrence_probability,
      "keywords" => issue.keywords || [],
      "linked_artifacts" =>
        Enum.map(issue.linked_artifacts || [], &render_linked_artifact_json/1),
      "kg_node_id" => issue.kg_node_id,
      "quality_score" => issue.quality_score,
      "pillars_applicable" => Enum.map(issue.pillars_applicable || [], &atom_to_str/1),
      "doctrine_compliance" => render_doctrine_compliance_json(issue.doctrine_compliance)
    }
  end

  @impl true
  @spec to_kg_node(Issue.t(), keyword()) :: %{node: map(), edges: [map()]}
  def to_kg_node(%Issue{} = issue, _opts) do
    # Phase 3.A skeleton — full KG node + edge derivation lands in Phase 3.B
    # alongside KuzuDB integration.
    node = %{
      "type" => "Issue",
      "id" => issue.id || "draft-#{:erlang.unique_integer([:positive])}",
      "schema_version" => issue.schema_version,
      "title" => issue.title,
      "severity" => atom_to_str(issue.severity),
      "issue_type" => atom_to_str(issue.issue_type),
      "status" => atom_to_str(issue.status),
      "lifecycle" => atom_to_str(issue.lifecycle)
    }

    edges =
      Enum.map(issue.linked_artifacts || [], fn la ->
        %{
          "from" => node["id"],
          "to" => la.id,
          "type" => atom_to_str(la.relation),
          "target_type" => atom_to_str(la.type),
          "confidence" => la.relevance
        }
      end)

    %{node: node, edges: edges}
  end

  # ── Markdown section renderers ────────────────────────────────────

  defp render_title(%Issue{title: title}) when is_binary(title), do: "# " <> title
  defp render_title(_), do: "# (untitled)"

  defp render_cz_summary(%Issue{severity: severity}) when severity in [:p0, :p1] do
    """
    ## 🇨🇿 Shrnutí (CZ)

    _CZ Shrnutí section — populated by author for P0/P1 issues per CZE Level 3 STRICT._
    """
    |> String.trim_trailing()
  end

  defp render_cz_summary(_), do: ""

  defp render_description(%Issue{description: %{what: what, why: why, current_behavior: cb}}) do
    """
    ## Description

    ### What

    #{what}

    ### Why

    #{why}

    ### Current Behavior

    #{cb}
    """
    |> String.trim_trailing()
  end

  defp render_description(_), do: ""

  defp render_affected_modules(%Issue{affected_modules: []}), do: ""
  defp render_affected_modules(%Issue{affected_modules: nil}), do: ""

  defp render_affected_modules(%Issue{affected_modules: modules}) do
    rows =
      modules
      |> Enum.map(fn m -> "| `#{m.module}` | `#{m.file}` | #{m.confidence} |" end)
      |> Enum.join("\n")

    """
    ## Affected Modules

    | Module | File | Confidence |
    |--------|------|:----------:|
    #{rows}
    """
    |> String.trim_trailing()
  end

  defp render_confidence(%Issue{confidence: nil}), do: ""

  defp render_confidence(%Issue{confidence: %Confidence{} = c}) do
    unknowns =
      c.unknowns
      |> Enum.map(&"- #{&1}")
      |> Enum.join("\n")

    """
    ## Confidence Analysis

    ### Confidence Levels

    - **Root cause**: #{c.root_cause}
    - **Architectural understanding**: #{c.architectural_understanding}
    - **Runtime behavior**: #{c.runtime_behavior}
    - **Regression risk**: #{c.regression_risk}

    ### Unknowns

    #{unknowns}
    """
    |> String.trim_trailing()
  end

  defp render_blast_radius(%Issue{blast_radius: nil}), do: ""

  defp render_blast_radius(%Issue{blast_radius: %BlastRadius{} = b}) do
    systems = Enum.map(b.potentially_affected_systems, &"- #{&1}") |> Enum.join("\n")
    data = Enum.map(b.data_at_risk, &"- #{&1}") |> Enum.join("\n")

    """
    ## Blast Radius Assessment

    **Potentially affected systems**:
    #{systems}

    **Worst case scenario**: #{b.worst_case_scenario}

    **Transitive module count**: #{b.transitive_module_count}
    **External consumer impact**: #{b.external_consumer_impact}
    **Data at risk**:
    #{data}
    """
    |> String.trim_trailing()
  end

  defp render_runtime_state(%Issue{severity: sev}) when sev in [:p3], do: ""
  defp render_runtime_state(%Issue{runtime_state: nil}), do: ""

  defp render_runtime_state(%Issue{runtime_state: %RuntimeState{} = rs}) do
    """
    ## Runtime State Matrix

    | Runtime State | Expected Behavior | Risk |
    |---------------|-------------------|:----:|
    | Cold startup | #{rs.cold_startup.expected} | #{rs.cold_startup.risk} |
    | Hot reload | #{rs.hot_reload.expected} | #{rs.hot_reload.risk} |
    | Missing config | #{rs.missing_config.expected} | #{rs.missing_config.risk} |
    | Partial dependency outage | #{rs.partial_dependency_outage.expected} | #{rs.partial_dependency_outage.risk} |

    **Supervision tree impact**: #{Enum.join(rs.supervision_tree_impact, ", ")}
    """
    |> String.trim_trailing()
    |> append_distributed_node(rs.distributed_node_behavior)
  end

  defp append_distributed_node(text, nil), do: text
  defp append_distributed_node(text, ""), do: text

  defp append_distributed_node(text, behavior),
    do: text <> "\n**Distributed-node behavior**: " <> behavior

  defp render_causal_graph(%Issue{causal_graph: nil}), do: ""

  defp render_causal_graph(%Issue{causal_graph: cg}) do
    upstream = Enum.map(cg.upstream || [], &"- #{&1}") |> Enum.join("\n")
    downstream = Enum.map(cg.downstream || [], &"- #{&1}") |> Enum.join("\n")
    shared = Enum.map(cg.shared_deps || [], &"- #{&1}") |> Enum.join("\n")

    base =
      """
      ## Causal / Dependency Graph

      **Upstream**:
      #{upstream}

      **Downstream**:
      #{downstream}

      **Shared dependencies**:
      #{shared}
      """
      |> String.trim_trailing()

    case cg do
      %{mermaid: m} when is_binary(m) and m != "" ->
        base <> "\n\n```mermaid\n" <> m <> "\n```"

      _ ->
        base
    end
  end

  defp render_test_plan(%Issue{test_plan: nil}), do: ""

  defp render_test_plan(%Issue{test_plan: tp}) do
    tests = Enum.map(tp.tests_to_add || [], &"- #{&1}") |> Enum.join("\n")

    """
    ## Test Plan

    ### Tests to Add

    #{tests}

    ### Regression Guarantee

    #{tp.regression_guarantee}
    """
    |> String.trim_trailing()
  end

  defp render_validation_commands(%Issue{validation_commands: []}), do: ""
  defp render_validation_commands(%Issue{validation_commands: nil}), do: ""

  defp render_validation_commands(%Issue{validation_commands: commands}) do
    """
    ## Validation Commands

    ```bash
    #{Enum.join(commands, "\n")}
    ```
    """
    |> String.trim_trailing()
  end

  defp render_recovery_playbook(%Issue{severity: :p3}), do: ""
  defp render_recovery_playbook(%Issue{recovery_playbook: nil}), do: ""

  defp render_recovery_playbook(%Issue{recovery_playbook: %Recovery{} = r}) do
    steps =
      r.revert_steps
      |> Enum.with_index(1)
      |> Enum.map(fn {step, idx} -> "#{idx}. #{step}" end)
      |> Enum.join("\n")

    verify = Enum.map(r.verification_commands, &"- `#{&1}`") |> Enum.join("\n")

    """
    ## Recovery Playbook

    **Failure mode**: #{r.failure_mode}

    **Revert steps**:
    #{steps}

    **Verification commands**:
    #{verify}

    **Estimated recovery minutes**: #{r.estimated_recovery_minutes}
    **Requires manual intervention**: #{r.requires_manual_intervention}
    """
    |> String.trim_trailing()
  end

  defp render_explicit_non_goals(%Issue{explicit_non_goals: []}), do: ""
  defp render_explicit_non_goals(%Issue{explicit_non_goals: nil}), do: ""

  defp render_explicit_non_goals(%Issue{explicit_non_goals: goals}) do
    items = goals |> Enum.map(&"- #{&1}") |> Enum.join("\n")

    """
    ## Explicit Non-Goals

    DO NOT (this issue scope):
    #{items}
    """
    |> String.trim_trailing()
  end

  defp render_autonomous_execution(%Issue{autonomous_execution: nil}), do: ""

  defp render_autonomous_execution(%Issue{autonomous_execution: ae}) do
    """
    ## Autonomous Execution Constraints

    - **Safe for autonomous implementation**: #{ae.safe_for_autonomous_implementation}
    - **Requires human review**: #{ae.requires_human_review}
    - **Requires production validation**: #{ae.requires_production_validation}
    - **Requires migration supervision**: #{ae.requires_migration_supervision}
    """
    |> String.trim_trailing()
  end

  defp render_pattern_classification(%Issue{patterns: []}), do: ""
  defp render_pattern_classification(%Issue{patterns: nil}), do: ""

  defp render_pattern_classification(%Issue{patterns: [p | _]} = _issue) do
    secondary = p.secondary |> Enum.map(&inspect/1) |> Enum.join(", ")

    similarity =
      p.similarity_to_prior
      |> Enum.map(fn s -> "  - issue `##{s.issue_id}` (similarity #{s.similarity})" end)
      |> Enum.join("\n")

    similarity_block =
      if similarity == "", do: "", else: "\n- **Similarity to prior**:\n#{similarity}"

    """
    ## Pattern Classification

    - **Primary**: `:#{p.primary}`
    - **Secondary**: #{secondary}
    - **Category**: `:#{p.category}`#{similarity_block}
    """
    |> String.trim_trailing()
  end

  defp render_coordination(%Issue{coordination: nil}), do: ""

  defp render_coordination(%Issue{coordination: %Coordination{} = c}) do
    paths = Enum.map(c.recommended_claimed_paths, &"- `#{&1}`") |> Enum.join("\n")
    conflicts = Enum.map(c.high_conflict_files, &"- `#{&1}`") |> Enum.join("\n")
    overlaps = Enum.map(c.overlapping_worktrees, &"- `#{&1}`") |> Enum.join("\n")

    """
    ## Coordination Metadata

    **Recommended claimed paths**:
    #{paths}

    **High conflict files**:
    #{conflicts}

    **wt_risk_score**: #{c.wt_risk_score}/100
    **Overlapping worktrees**:
    #{overlaps}

    **Recommended isolation**: #{c.recommended_isolation}
    """
    |> String.trim_trailing()
  end

  defp render_historical_context(%Issue{historical_context: nil}), do: ""

  defp render_historical_context(%Issue{historical_context: hc}) do
    origin = Enum.map(hc.possible_origin_commits || [], &"- `#{&1}`") |> Enum.join("\n")
    related = Enum.map(hc.related_fixes || [], &"- `#{&1}`") |> Enum.join("\n")
    similar = Enum.map(hc.similar_patterns_in || [], &"- #{&1}") |> Enum.join("\n")

    """
    ## Historical Context

    **Possible origin commits**:
    #{origin}

    **Related fixes**:
    #{related}

    **Similar patterns in**:
    #{similar}
    """
    |> String.trim_trailing()
  end

  defp render_architecture_drift(%Issue{architecture_drift: []}), do: ""
  defp render_architecture_drift(%Issue{architecture_drift: nil}), do: ""

  defp render_architecture_drift(%Issue{architecture_drift: drifts}) do
    items = drifts |> Enum.map(&"- #{&1}") |> Enum.join("\n")

    """
    ## Architecture Drift Detection

    Current implementation diverges from:
    #{items}
    """
    |> String.trim_trailing()
  end

  defp render_change_surface(%Issue{change_surface: nil}), do: ""

  defp render_change_surface(%Issue{change_surface: cs}) do
    domains = cs.expected_domains |> Enum.map(&inspect/1) |> Enum.join(", ")

    """
    ## Change Surface Estimation

    **Estimated files**: #{cs.estimated_files}
    **Expected domains**: #{domains}
    **Review complexity**: #{cs.review_complexity}
    **Merge conflict probability**: #{cs.merge_conflict_probability}
    """
    |> String.trim_trailing()
  end

  defp render_expected_telemetry(%Issue{expected_telemetry: []}), do: ""
  defp render_expected_telemetry(%Issue{expected_telemetry: nil}), do: ""

  defp render_expected_telemetry(%Issue{expected_telemetry: signals}) do
    items = signals |> Enum.map(&"- #{&1}") |> Enum.join("\n")

    """
    ## Expected Observability Signals After Fix

    #{items}
    """
    |> String.trim_trailing()
  end

  defp render_user_journeys(%Issue{user_journeys: []}), do: ""
  defp render_user_journeys(%Issue{user_journeys: nil}), do: ""

  defp render_user_journeys(%Issue{user_journeys: journeys}) do
    items = journeys |> Enum.map(&"- #{&1}") |> Enum.join("\n")

    """
    ## User Journey Impact

    Affected:
    #{items}
    """
    |> String.trim_trailing()
  end

  defp render_lifecycle(%Issue{lifecycle: nil}), do: ""

  defp render_lifecycle(%Issue{lifecycle: lifecycle, recurrence_probability: rp}) do
    rp_block =
      case rp do
        nil ->
          ""

        %{likelihood: l, reason: r} ->
          "\n\n**Recurrence likelihood**: #{l}\n**Reason**: #{r}"
      end

    """
    ## Lifecycle Classification

    **Status**: `:#{lifecycle}`#{rp_block}
    """
    |> String.trim_trailing()
  end

  defp render_linked_artifacts(%Issue{linked_artifacts: []}), do: ""
  defp render_linked_artifacts(%Issue{linked_artifacts: nil}), do: ""

  defp render_linked_artifacts(%Issue{linked_artifacts: links}) do
    grouped = Enum.group_by(links, & &1.type)

    sections =
      [:adr, :doc, :issue, :commit, :test, :telemetry_event, :incident]
      |> Enum.map(fn type ->
        case Map.get(grouped, type, []) do
          [] ->
            nil

          entries ->
            header = "### #{linked_artifact_section_header(type)}"

            items =
              Enum.map_join(entries, "\n", fn la ->
                "- `#{la.id}` — `#{la.relation}`, relevance #{la.relevance}"
              end)

            "#{header}\n\n#{items}"
        end
      end)
      |> Enum.reject(&is_nil/1)
      |> Enum.join("\n\n")

    "## Linked Artifacts\n\n" <> sections
  end

  defp linked_artifact_section_header(:adr), do: "ADRs"
  defp linked_artifact_section_header(:doc), do: "Documentation"
  defp linked_artifact_section_header(:issue), do: "Related Issues"
  defp linked_artifact_section_header(:commit), do: "Commits"
  defp linked_artifact_section_header(:test), do: "Tests"
  defp linked_artifact_section_header(:telemetry_event), do: "Telemetry Events"
  defp linked_artifact_section_header(:incident), do: "Incidents"

  defp render_machine_payload_marker do
    "<!--\n{\n  \"schema_version\": \"1.0.0\",\n  \"machine_payload\": \"see priv/issue-intel/<id>-payload.json\"\n}\n-->"
  end

  # ── JSON helpers ──────────────────────────────────────────────────

  defp atom_to_str(nil), do: nil
  defp atom_to_str(atom) when is_atom(atom), do: Atom.to_string(atom)

  defp datetime_to_iso(nil), do: nil
  defp datetime_to_iso(%DateTime{} = dt), do: DateTime.to_iso8601(dt)

  defp render_ownership(nil), do: nil

  defp render_ownership(%{team: team, individual: individual}) do
    %{"team" => atom_to_str(team), "individual" => individual}
  end

  defp render_affected_module(%{module: m, file: f, confidence: c}) do
    %{"module" => m, "file" => f, "confidence" => atom_to_str(c)}
  end

  defp render_confidence_json(nil), do: nil

  defp render_confidence_json(%Confidence{} = c) do
    %{
      "root_cause" => atom_to_str(c.root_cause),
      "architectural_understanding" => atom_to_str(c.architectural_understanding),
      "runtime_behavior" => atom_to_str(c.runtime_behavior),
      "regression_risk" => atom_to_str(c.regression_risk),
      "unknowns" => c.unknowns
    }
  end

  defp render_blast_radius_json(nil), do: nil

  defp render_blast_radius_json(%BlastRadius{} = b) do
    %{
      "potentially_affected_systems" => b.potentially_affected_systems,
      "worst_case_scenario" => b.worst_case_scenario,
      "transitive_module_count" => b.transitive_module_count,
      "external_consumer_impact" => atom_to_str(b.external_consumer_impact),
      "data_at_risk" => b.data_at_risk
    }
  end

  defp render_runtime_state_json(nil), do: nil

  defp render_runtime_state_json(%RuntimeState{} = rs) do
    %{
      "cold_startup" => render_state_entry(rs.cold_startup),
      "hot_reload" => render_state_entry(rs.hot_reload),
      "missing_config" => render_state_entry(rs.missing_config),
      "partial_dependency_outage" => render_state_entry(rs.partial_dependency_outage),
      "supervision_tree_impact" => rs.supervision_tree_impact,
      "distributed_node_behavior" => rs.distributed_node_behavior
    }
  end

  defp render_state_entry(%{expected: e, risk: r}) do
    %{"expected" => e, "risk" => atom_to_str(r)}
  end

  defp render_recovery_json(nil), do: nil

  defp render_recovery_json(%Recovery{} = r) do
    %{
      "failure_mode" => r.failure_mode,
      "revert_steps" => r.revert_steps,
      "verification_commands" => r.verification_commands,
      "estimated_recovery_minutes" => r.estimated_recovery_minutes,
      "requires_manual_intervention" => r.requires_manual_intervention
    }
  end

  defp render_pattern_json(%Pattern{} = p) do
    %{
      "primary" => atom_to_str(p.primary),
      "secondary" => Enum.map(p.secondary, &atom_to_str/1),
      "category" => atom_to_str(p.category),
      "similarity_to_prior" => p.similarity_to_prior
    }
  end

  defp render_coordination_json(nil), do: nil

  defp render_coordination_json(%Coordination{} = c) do
    %{
      "recommended_claimed_paths" => c.recommended_claimed_paths,
      "high_conflict_files" => c.high_conflict_files,
      "wt_risk_score" => c.wt_risk_score,
      "overlapping_worktrees" => c.overlapping_worktrees,
      "recommended_isolation" => atom_to_str(c.recommended_isolation)
    }
  end

  defp render_linked_artifact_json(la) do
    %{
      "type" => atom_to_str(la.type),
      "id" => la.id,
      "relevance" => la.relevance,
      "relation" => atom_to_str(la.relation)
    }
  end

  defp render_doctrine_compliance_json(nil), do: %{}

  defp render_doctrine_compliance_json(map) when is_map(map) do
    Map.new(map, fn {k, v} -> {atom_to_str(k), atom_to_str(v)} end)
  end
end
