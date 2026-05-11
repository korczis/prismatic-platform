defmodule PrismaticIssueIntel.RefinementTest do
  use ExUnit.Case, async: false

  alias PrismaticIssueIntel.{Feedback, Issue, Refinement}
  alias PrismaticIssueIntel.Issue.Pattern

  setup do
    Feedback.reset_all()
    :ok
  end

  describe "suggest_refinements/1 — basic shape" do
    test "always returns the canonical result shape" do
      issue = build_minimal_issue()
      result = Refinement.suggest_refinements(issue)

      assert is_integer(result.current_score)
      assert is_integer(result.potential_score)
      assert is_list(result.suggestions)
      assert result.estimated_effort in [:trivial, :small, :medium, :large]
    end

    test "potential_score is >= current_score" do
      issue = build_minimal_issue()
      result = Refinement.suggest_refinements(issue)

      assert result.potential_score >= result.current_score
    end

    test "potential_score caps at 100" do
      issue = build_minimal_issue()
      result = Refinement.suggest_refinements(issue)

      assert result.potential_score <= 100
    end
  end

  describe "structural suggestions" do
    test "suggests blast_radius analysis when missing" do
      issue = build_minimal_issue(blast_radius: nil)
      result = Refinement.suggest_refinements(issue)

      assert Enum.any?(result.suggestions, fn s ->
               s.dimension == :blast_radius and s.priority == :high
             end)
    end

    test "suggests runtime_state for p1 severity when missing" do
      issue = build_minimal_issue(severity: :p1, runtime_state: nil)
      result = Refinement.suggest_refinements(issue)

      assert Enum.any?(result.suggestions, fn s -> s.dimension == :runtime_state end)
    end

    test "suggests recovery_playbook for p0 severity when missing" do
      issue = build_minimal_issue(severity: :p0, recovery_playbook: nil)
      result = Refinement.suggest_refinements(issue)

      assert Enum.any?(result.suggestions, fn s ->
               s.dimension == :recovery_playbook and s.priority == :high
             end)
    end

    test "does NOT suggest runtime_state for p3 severity" do
      issue = build_minimal_issue(severity: :p3, runtime_state: nil)
      result = Refinement.suggest_refinements(issue)

      refute Enum.any?(result.suggestions, fn s -> s.dimension == :runtime_state end)
    end
  end

  describe "pattern + test_plan suggestions" do
    test "suggests pattern classification when patterns empty" do
      issue = build_minimal_issue(patterns: [])
      result = Refinement.suggest_refinements(issue)

      assert Enum.any?(result.suggestions, fn s -> s.dimension == :patterns end)
    end

    test "does NOT suggest pattern when classified" do
      pattern = %Pattern{
        primary: :unsafe_fallback,
        secondary: [],
        category: :determinism_violation
      }

      issue = build_minimal_issue(patterns: [pattern])
      result = Refinement.suggest_refinements(issue)

      refute Enum.any?(result.suggestions, fn s -> s.dimension == :patterns end)
    end

    test "suggests test_plan for :bug issue when missing" do
      issue = build_minimal_issue(issue_type: :bug, test_plan: nil)
      result = Refinement.suggest_refinements(issue)

      assert Enum.any?(result.suggestions, fn s ->
               s.dimension == :test_plan and s.priority == :high
             end)
    end

    test "suggests test_plan for short regression_guarantee" do
      issue =
        build_minimal_issue(
          issue_type: :bug,
          test_plan: %{tests_to_add: ["x"], regression_guarantee: "tiny"}
        )

      result = Refinement.suggest_refinements(issue)

      assert Enum.any?(result.suggestions, fn s ->
               s.dimension == :test_plan and String.contains?(s.suggestion, "≥20 chars")
             end)
    end
  end

  describe "feedback-driven suggestions" do
    test "feedback with critical severity triggers doctrine_compliance suggestion" do
      issue = build_minimal_issue(id: "iss-critical")
      Feedback.record(Feedback.new("iss-critical", :rollback, severity: :critical))

      result = Refinement.suggest_refinements(issue)

      assert Enum.any?(result.suggestions, fn s ->
               s.dimension == :doctrine_compliance and s.priority == :high
             end)
    end

    test "no feedback yields no doctrine_compliance suggestion" do
      issue = build_minimal_issue(id: "iss-clean")
      result = Refinement.suggest_refinements(issue)

      refute Enum.any?(result.suggestions, fn s -> s.dimension == :doctrine_compliance end)
    end
  end

  describe "effort estimation" do
    test "trivial when no suggestions or only low-priority metadata" do
      # Build a near-perfect gold issue
      issue = build_gold_issue()
      result = Refinement.suggest_refinements(issue)

      assert result.estimated_effort in [:trivial, :small]
    end

    test "large when both structural + test_plan are missing" do
      issue =
        build_minimal_issue(
          issue_type: :bug,
          severity: :p0,
          blast_radius: nil,
          recovery_playbook: nil,
          test_plan: nil
        )

      result = Refinement.suggest_refinements(issue)
      assert result.estimated_effort == :large
    end
  end

  describe "prioritization" do
    test "suggestions are sorted with :high first" do
      issue = build_minimal_issue(severity: :p0)
      result = Refinement.suggest_refinements(issue)

      priorities = Enum.map(result.suggestions, & &1.priority)
      rank = %{high: 1, medium: 2, low: 3}

      sorted_priorities = Enum.sort_by(priorities, fn p -> Map.fetch!(rank, p) end)
      assert priorities == sorted_priorities
    end
  end

  # ── Helpers ──────────────────────────────────────────────────────

  defp build_minimal_issue(overrides \\ []) do
    base = %Issue{
      schema_version: "1.0.0",
      title: "Test issue with sufficient length",
      severity: :p2,
      issue_type: :bug,
      status: :draft,
      description: %{
        what: "what description",
        why: "why description",
        current_behavior: "current behavior"
      },
      affected_modules: [
        %{module: "M", file: "lib/m.ex:10", confidence: :high}
      ],
      patterns: [],
      linked_artifacts: [],
      explicit_non_goals: [],
      validation_commands: []
    }

    Enum.reduce(overrides, base, fn {k, v}, acc -> Map.put(acc, k, v) end)
  end

  defp build_gold_issue do
    pattern = %Pattern{
      primary: :unsafe_fallback,
      secondary: [],
      category: :determinism_violation
    }

    blast_radius = %PrismaticIssueIntel.Issue.BlastRadius{
      potentially_affected_systems: ["api", "auth"],
      worst_case_scenario: "Auth fails open and downstream services accept unverified requests",
      transitive_module_count: 5,
      external_consumer_impact: :high,
      data_at_risk: ["pii"]
    }

    runtime_state = %PrismaticIssueIntel.Issue.RuntimeState{
      cold_startup: %{expected: "ok", risk: :low},
      hot_reload: %{expected: "ok", risk: :low},
      missing_config: %{expected: "fail closed", risk: :low},
      partial_dependency_outage: %{expected: "graceful", risk: :medium},
      supervision_tree_impact: ["AuthSup"],
      distributed_node_behavior: "consistent across nodes"
    }

    recovery = %PrismaticIssueIntel.Issue.Recovery{
      failure_mode: "auth fail-open regression",
      revert_steps: ["git revert", "deploy previous", "verify"],
      verification_commands: ["mix test", "curl /health"],
      estimated_recovery_minutes: 10,
      requires_manual_intervention: false
    }

    causal_graph = %{
      upstream: ["Plug.AuthN"],
      downstream: ["Api.Controller"],
      shared_deps: ["JwtVerifier"],
      mermaid: "graph TD; AuthN-->Controller"
    }

    %Issue{
      schema_version: "1.0.0",
      title: "Test gold issue with very long descriptive title here",
      severity: :p1,
      issue_type: :feature,
      status: :draft,
      description: %{
        what: String.duplicate("what ", 50),
        why: String.duplicate("why ", 50),
        current_behavior: String.duplicate("now ", 50)
      },
      affected_modules: [
        %{module: "M1", file: "lib/m1.ex:10", confidence: :high},
        %{module: "M2", file: "lib/m2.ex:20", confidence: :high}
      ],
      patterns: [pattern],
      explicit_non_goals: ["nope"],
      validation_commands: ["mix test"],
      blast_radius: blast_radius,
      runtime_state: runtime_state,
      recovery_playbook: recovery,
      causal_graph: causal_graph,
      autonomous_execution: %{
        safe_for_autonomous_implementation: true,
        requires_human_review: false,
        requires_production_validation: true,
        requires_migration_supervision: false
      },
      test_plan: %{
        tests_to_add: ["a", "b"],
        regression_guarantee: "Test guarantees the broken case stays fixed forever"
      },
      linked_artifacts:
        Enum.map(1..8, fn n ->
          %{type: :commit, id: "abc#{n}", relevance: 0.9, relation: :references}
        end),
      quality_score: %{total: 92, dimensions: %{specificity: 9}}
    }
  end
end
