defmodule PrismaticIssueIntel.IssueGenerators do
  @moduledoc """
  StreamData generators for Issue Intelligence schema property-based tests.

  All generators are shrinkable. Required-field generators target the
  contract surface that `Validator`/`Scorer`/`Renderer.Default` consume.

  Phase 3.F — TACH pillar expansion.

  ## Conventions

    * `issue_*` generators produce fully-typed `Issue.t()` structs (never
      raw maps), enabling round-trip property assertions.
    * `*_input/0` generators produce *input* maps suitable for
      `PrismaticIssueIntel.create/2` (minimal required + optional fields).
    * Shrinking targets the minimal failing case (small ints, short strings,
      empty lists).
  """

  import StreamData

  alias PrismaticIssueIntel.Issue

  alias PrismaticIssueIntel.Issue.{
    BlastRadius,
    Confidence,
    Coordination,
    Pattern,
    Recovery,
    RuntimeState
  }

  @severities [:p0, :p1, :p2, :p3]
  @issue_types [:bug, :feature, :refactor, :doctrine_drift, :incident, :infrastructure]
  @statuses [:draft, :open, :in_progress, :review, :closed]
  @confidence_levels [:high, :medium, :low, :unknown]
  @external_impacts [:none, :degraded, :outage]
  @risk_levels [:low, :medium, :high]
  @isolation_modes [:strict, :relaxed, :exclusive]

  # ── Atom generators ─────────────────────────────────────────────────

  @doc "Generator: one of the four canonical severities."
  @spec severity() :: StreamData.t(Issue.severity_t())
  def severity, do: member_of(@severities)

  @doc "Generator: one of the six canonical issue_types."
  @spec issue_type() :: StreamData.t(Issue.issue_type_t())
  def issue_type, do: member_of(@issue_types)

  @doc "Generator: one of the five canonical statuses."
  @spec status() :: StreamData.t(Issue.status_t())
  def status, do: member_of(@statuses)

  @doc "Generator: one of the canonical confidence levels."
  @spec confidence_level() :: StreamData.t(Issue.confidence_level_t())
  def confidence_level, do: member_of(@confidence_levels)

  # ── String generators ───────────────────────────────────────────────

  @doc "Generator: a title string that satisfies the ≥10-char invariant."
  @spec valid_title() :: StreamData.t(String.t())
  def valid_title do
    string(:alphanumeric, min_length: 12, max_length: 80)
  end

  @doc "Generator: a short title that violates the ≥10-char invariant."
  @spec invalid_title() :: StreamData.t(String.t())
  def invalid_title do
    string(:alphanumeric, min_length: 1, max_length: 9)
  end

  @doc "Generator: a description triplet where each field is ≥10 chars."
  @spec valid_description() :: StreamData.t(Issue.description_t())
  def valid_description do
    fixed_map(%{
      what: string(:alphanumeric, min_length: 15, max_length: 200),
      why: string(:alphanumeric, min_length: 15, max_length: 200),
      current_behavior: string(:alphanumeric, min_length: 15, max_length: 200)
    })
  end

  @doc "Generator: an unknowns string ≥10 chars and not in the vague-stub blocklist."
  @spec valid_unknown() :: StreamData.t(String.t())
  def valid_unknown do
    string(:alphanumeric, min_length: 12, max_length: 80)
  end

  # ── Sub-schema struct generators ────────────────────────────────────

  @doc "Generator: a fully-populated Confidence struct passing validate/1."
  @spec confidence() :: StreamData.t(Confidence.t())
  def confidence do
    bind(
      {confidence_level(), confidence_level(), confidence_level(), confidence_level(),
       list_of(valid_unknown(), min_length: 0, max_length: 4)},
      fn {rc, au, rb, rr, unknowns} ->
        constant(%Confidence{
          root_cause: rc,
          architectural_understanding: au,
          runtime_behavior: rb,
          regression_risk: rr,
          unknowns: unknowns
        })
      end
    )
  end

  @doc "Generator: a BlastRadius struct with worst_case_scenario ≥40 chars."
  @spec blast_radius() :: StreamData.t(BlastRadius.t())
  def blast_radius do
    bind(
      {list_of(string(:alphanumeric, min_length: 5, max_length: 40),
         min_length: 1,
         max_length: 5
       ), string(:alphanumeric, min_length: 45, max_length: 200), integer(0..200),
       member_of(@external_impacts),
       list_of(string(:alphanumeric, min_length: 3, max_length: 20),
         min_length: 0,
         max_length: 5
       )},
      fn {systems, worst_case, count, impact, risk_data} ->
        constant(%BlastRadius{
          potentially_affected_systems: systems,
          worst_case_scenario: worst_case,
          transitive_module_count: count,
          external_consumer_impact: impact,
          data_at_risk: risk_data
        })
      end
    )
  end

  @doc "Generator: a RuntimeState struct with all four risk dimensions populated."
  @spec runtime_state() :: StreamData.t(RuntimeState.t())
  def runtime_state do
    risk_map_gen =
      fixed_map(%{
        expected: string(:alphanumeric, min_length: 10, max_length: 60),
        risk: member_of(@risk_levels)
      })

    bind(
      {risk_map_gen, risk_map_gen, risk_map_gen, risk_map_gen,
       list_of(string(:alphanumeric, min_length: 5, max_length: 30),
         min_length: 0,
         max_length: 4
       ), string(:alphanumeric, min_length: 10, max_length: 80)},
      fn {cs, hr, mc, pd, sti, dnb} ->
        constant(%RuntimeState{
          cold_startup: cs,
          hot_reload: hr,
          missing_config: mc,
          partial_dependency_outage: pd,
          supervision_tree_impact: sti,
          distributed_node_behavior: dnb
        })
      end
    )
  end

  @doc "Generator: a Recovery struct with revert_steps and verification_commands."
  @spec recovery() :: StreamData.t(Recovery.t())
  def recovery do
    bind(
      {string(:alphanumeric, min_length: 20, max_length: 100),
       list_of(string(:alphanumeric, min_length: 5, max_length: 60),
         min_length: 1,
         max_length: 6
       ),
       list_of(string(:alphanumeric, min_length: 5, max_length: 60),
         min_length: 0,
         max_length: 4
       ), integer(1..120), boolean()},
      fn {failure_mode, revert, verify, eta, manual} ->
        constant(%Recovery{
          failure_mode: failure_mode,
          revert_steps: revert,
          verification_commands: verify,
          estimated_recovery_minutes: eta,
          requires_manual_intervention: manual
        })
      end
    )
  end

  @doc "Generator: a Coordination struct with claimed paths + risk score."
  @spec coordination() :: StreamData.t(Coordination.t())
  def coordination do
    bind(
      {list_of(string(:alphanumeric, min_length: 5, max_length: 40),
         min_length: 0,
         max_length: 4
       ),
       list_of(string(:alphanumeric, min_length: 5, max_length: 40),
         min_length: 0,
         max_length: 4
       ), integer(0..100),
       list_of(string(:alphanumeric, min_length: 5, max_length: 30),
         min_length: 0,
         max_length: 3
       ), member_of(@isolation_modes)},
      fn {claimed, conflict, score, overlapping, isolation} ->
        constant(%Coordination{
          recommended_claimed_paths: claimed,
          high_conflict_files: conflict,
          wt_risk_score: score,
          overlapping_worktrees: overlapping,
          recommended_isolation: isolation
        })
      end
    )
  end

  @doc "Generator: a valid Pattern struct using canonical taxonomy atoms."
  @spec pattern() :: StreamData.t(Pattern.t())
  def pattern do
    primaries = Pattern.canonical_primary_patterns()
    categories = Pattern.canonical_categories()

    bind(
      {member_of(primaries), list_of(member_of(primaries), min_length: 0, max_length: 3),
       member_of(categories)},
      fn {primary, secondary, category} ->
        constant(%Pattern{
          primary: primary,
          secondary: Enum.reject(secondary, &(&1 == primary)),
          category: category,
          similarity_to_prior: []
        })
      end
    )
  end

  @doc "Generator: an affected_module map (Source Cognition shape)."
  @spec affected_module() :: StreamData.t(Issue.affected_module_t())
  def affected_module do
    bind(
      {string(:alphanumeric, min_length: 5, max_length: 40),
       string(:alphanumeric, min_length: 5, max_length: 60), confidence_level()},
      fn {mod, file, conf} ->
        constant(%{
          module: "Prismatic." <> mod,
          file: "apps/example/lib/example/" <> String.downcase(file) <> ".ex:42",
          confidence: conf
        })
      end
    )
  end

  @doc "Generator: a linked_artifact entry."
  @spec linked_artifact() :: StreamData.t(Issue.linked_artifact_t())
  def linked_artifact do
    types = [:adr, :doc, :commit, :test, :incident, :telemetry_event, :issue]
    relations = [:references, :fixes, :derived_from, :affects, :regresses, :blocks, :duplicates]

    bind(
      {member_of(types), string(:alphanumeric, min_length: 3, max_length: 30),
       float(min: 0.0, max: 1.0), member_of(relations)},
      fn {type, id, relevance, relation} ->
        constant(%{type: type, id: id, relevance: relevance, relation: relation})
      end
    )
  end

  # ── Issue assembly generators ───────────────────────────────────────

  @doc """
  Generator: a minimal-but-valid Issue struct.

  Has only the required fields (title, severity, issue_type, description)
  plus timestamps. Other fields are nil/empty.
  """
  @spec minimal_issue() :: StreamData.t(Issue.t())
  def minimal_issue do
    bind(
      {valid_title(), severity(), issue_type(), valid_description()},
      fn {title, sev, type, desc} ->
        constant(%Issue{
          title: title,
          severity: sev,
          issue_type: type,
          description: desc,
          created_at: ~U[2026-01-01 00:00:00Z],
          updated_at: ~U[2026-01-01 00:00:00Z]
        })
      end
    )
  end

  @doc """
  Generator: an Issue that passes Validator.validate/1 (no error violations).

  Bug issues get test_plan + regression_guarantee. Severities ≥ p2 get
  recovery_playbook. P0/P1 get linked_artifacts.
  """
  @spec valid_issue() :: StreamData.t(Issue.t())
  def valid_issue do
    bind(
      {minimal_issue(), confidence(), blast_radius(), runtime_state(), recovery(), pattern(),
       list_of(linked_artifact(), min_length: 1, max_length: 5),
       list_of(affected_module(), min_length: 1, max_length: 3),
       list_of(valid_unknown(), min_length: 1, max_length: 4),
       list_of(string(:alphanumeric, min_length: 5, max_length: 60),
         min_length: 1,
         max_length: 4
       )},
      fn {%Issue{} = issue, conf, br, rs, rec, pat, links, modules, _unknowns, non_goals} ->
        # Bug issues need test_plan.regression_guarantee ≥20 chars
        test_plan = %{
          tests_to_add: ["test/example/regression_test.exs"],
          regression_guarantee:
            "Regression test asserts the failing case fails before fix and passes after; tagged @tag :regression."
        }

        constant(%{
          issue
          | confidence: conf,
            blast_radius: br,
            runtime_state: rs,
            recovery_playbook: rec,
            patterns: [pat],
            linked_artifacts: links,
            affected_modules: modules,
            explicit_non_goals: non_goals,
            test_plan: test_plan,
            autonomous_execution: %{
              safe_for_autonomous_implementation: false,
              requires_human_review: true,
              requires_production_validation: true,
              requires_migration_supervision: false
            }
        })
      end
    )
  end

  @doc """
  Generator: an Issue with all dimensions favorable for high Scorer scores.

  Used by score-upper-bound property assertions.
  """
  @spec gold_quality_issue() :: StreamData.t(Issue.t())
  def gold_quality_issue do
    bind(
      {valid_issue(), list_of(affected_module(), min_length: 2, max_length: 4),
       list_of(linked_artifact(), min_length: 8, max_length: 10)},
      fn {%Issue{} = issue, modules, links} ->
        constant(%{
          issue
          | affected_modules: modules,
            linked_artifacts: links,
            causal_graph: %{
              upstream: ["Phoenix.Router"],
              downstream: ["DownstreamPlug"],
              shared_deps: ["config/runtime.exs"],
              mermaid: "graph LR\n    A --> B\n    B --> C"
            },
            architecture_drift: ["Deterministic doctrine boundary violated"],
            expected_telemetry: [":auth_decision rejection rate normalizes"],
            validation_commands: ["mix test --only regression"],
            coordination: %Coordination{
              recommended_claimed_paths: ["apps/example/"],
              high_conflict_files: [],
              wt_risk_score: 25,
              overlapping_worktrees: [],
              recommended_isolation: :relaxed
            }
        })
      end
    )
  end

  @doc """
  Generator: an input *map* (not struct) suitable for `create/2`.

  Used to test that `create/2` accepts a wide range of input shapes.
  """
  @spec create_input() :: StreamData.t(map())
  def create_input do
    bind(
      {valid_title(), severity(), issue_type(), valid_description()},
      fn {title, sev, type, desc} ->
        constant(%{
          title: title,
          severity: sev,
          issue_type: type,
          description: desc
        })
      end
    )
  end

  @doc """
  Generator: an input map missing one or more required fields.

  Used to test that `create/2` returns `{:error, [{:missing_required_field, _}]}`.
  """
  @spec invalid_create_input() :: StreamData.t(map())
  def invalid_create_input do
    fields = [:title, :severity, :issue_type, :description]

    bind(
      {valid_title(), severity(), issue_type(), valid_description(),
       list_of(member_of(fields), min_length: 1, max_length: 3)},
      fn {title, sev, type, desc, fields_to_drop} ->
        base = %{title: title, severity: sev, issue_type: type, description: desc}
        constant(Map.drop(base, Enum.uniq(fields_to_drop)))
      end
    )
  end
end
