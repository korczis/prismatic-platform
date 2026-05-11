defmodule PrismaticIssueIntel.Fixtures.GoldIssue do
  @moduledoc """
  Gold-standard issue fixture (score 92 from canonical-architecture examples.md §1).

  Topic: Authorization middleware silently accepts malformed headers —
  deterministic-rejection regression introduced during credo strict
  remediation wave.

  Use this fixture as the reference snapshot in renderer tests and as
  documentation for what a gold-standard issue looks like in struct form.
  """

  alias PrismaticIssueIntel.Issue

  alias PrismaticIssueIntel.Issue.{
    BlastRadius,
    Confidence,
    Coordination,
    Pattern,
    Recovery,
    RuntimeState
  }

  @doc "Returns the gold-standard issue struct."
  @spec build() :: Issue.t()
  def build do
    %Issue{
      schema_version: "1.0.0",
      id: "1894",
      title:
        "Authorization middleware silently accepts malformed headers — deterministic-rejection regression",
      severity: :p1,
      issue_type: :bug,
      status: :open,
      created_at: ~U[2026-05-10 09:23:14Z],
      updated_at: ~U[2026-05-10 09:23:14Z],
      ownership: %{team: :api_security, individual: "korczis"},
      description: %{
        what:
          "PrismaticApi.Security.AuthorizationGuard.authorize/2 previously returned " <>
            "{:halt, conn} for any malformed Authorization header. Since commit 13c627e4cc " <>
            "the function returns nil for the same inputs.",
        why:
          "The credo-strict change replaced an `unless` clause with a pattern-matched " <>
            "`case` that lacks a fallback for {:error, _} tuples from " <>
            "AuthHeaderParser.parse/1.",
        current_behavior:
          "Production telemetry shows ~2.3% authorization-decision events with " <>
            "outcome :unknown (was 0% pre-regression). Audit logs missing entries."
      },
      affected_modules: [
        %{
          module: "PrismaticApi.Security.AuthorizationGuard",
          file: "apps/prismatic_api/lib/prismatic_api/security/authorization_guard.ex:42",
          confidence: :high
        },
        %{
          module: "PrismaticApi.Security.AuthHeaderParser",
          file: "apps/prismatic_api/lib/prismatic_api/security/auth_header_parser.ex:18",
          confidence: :high
        }
      ],
      confidence: %Confidence{
        root_cause: :high,
        architectural_understanding: :high,
        runtime_behavior: :medium,
        regression_risk: :medium,
        unknowns: [
          "Whether the same anti-pattern exists in ApiPolicyResolver and RuntimeAuthContext",
          "Whether cold_startup runtime state masks the regression",
          "Whether distributed-node scenario produces split-brain authorization"
        ]
      },
      blast_radius: %BlastRadius{
        potentially_affected_systems: [
          "API request lifecycle",
          "Authorization middleware pipeline",
          "Audit logging"
        ],
        worst_case_scenario:
          "Malformed authorization requests bypass deterministic rejection and reach " <>
            "downstream routes that assume the guard halted.",
        transitive_module_count: 11,
        external_consumer_impact: :degraded,
        data_at_risk: ["audit_trails", "session_tokens"]
      },
      runtime_state: %RuntimeState{
        cold_startup: %{expected: "Deterministic rejection on malformed", risk: :low},
        hot_reload: %{expected: "State consistency preserved", risk: :medium},
        missing_config: %{expected: "Fail closed — current regression FAILS OPEN", risk: :high},
        partial_dependency_outage: %{expected: "Degraded deterministic behavior", risk: :high},
        supervision_tree_impact: ["PrismaticApi.Supervisor"],
        distributed_node_behavior:
          "Split-brain possible (node A has fresh config, node B does not)"
      },
      recovery_playbook: %Recovery{
        failure_mode:
          "Deploying the fix causes new authorization rejections that were previously " <>
            "silently accepted.",
        revert_steps: [
          "git revert <fix_commit>",
          "git push origin main",
          "Verify production via curl -H 'Authorization: malformed' https://api.prismatic.io/v1/health"
        ],
        verification_commands: [
          "flyctl status -a prismatic-api",
          "mix telemetry.tail :auth_decision --last 5m"
        ],
        estimated_recovery_minutes: 8,
        requires_manual_intervention: false
      },
      explicit_non_goals: [
        "Refactor AuthHeaderParser.parse/1 (working as designed)",
        "Rewrite the entire authorization plug pipeline",
        "Update other guards (ApiPolicyResolver, RuntimeAuthContext) in this PR"
      ],
      autonomous_execution: %{
        safe_for_autonomous_implementation: true,
        requires_human_review: true,
        requires_production_validation: false,
        requires_migration_supervision: false
      },
      test_plan: %{
        tests_to_add: [
          "test/prismatic_api/security/authorization_guard_test.exs (property-based malformed headers)",
          "test/prismatic_api/security/authorization_guard_regression_test.exs (@tag :regression)",
          "test/integration/api_request_lifecycle_test.exs"
        ],
        regression_guarantee:
          "The new authorization_guard_regression_test.exs includes the EXACT failing case " <>
            "and asserts 401 with halted conn. Tagged @tag :regression."
      },
      causal_graph: %{
        upstream: [
          "PrismaticApi.Endpoint",
          "Phoenix.Router",
          "PrismaticApi.Configuration.RuntimeLoader"
        ],
        downstream: ["PrismaticApi.Plugs.RequireAuth", "PrismaticApi.Plugs.AuditLog"],
        shared_deps: ["config/runtime.exs", "PrismaticApi.Security.AuthHeaderParser"],
        mermaid:
          "graph LR\n    Endpoint --> AG[AuthorizationGuard]\n    AG -->|expected: halt| RA[RequireAuth]\n    AG -.->|REGRESSION: nil| RA"
      },
      validation_commands: [
        "mix git_trees find \"AuthorizationGuard\"",
        "mix git_forensics --module PrismaticApi.Security.AuthorizationGuard --since 30d",
        "rg \"AuthHeaderParser.parse\" apps/prismatic_api --type elixir",
        "mix test apps/prismatic_api/test/security/",
        "mix test --only regression apps/prismatic_api/"
      ],
      coordination: %Coordination{
        recommended_claimed_paths: [
          "apps/prismatic_api/lib/prismatic_api/security/authorization_guard.ex",
          "apps/prismatic_api/test/prismatic_api/security/"
        ],
        high_conflict_files: [
          "apps/prismatic_api/lib/prismatic_api/endpoint.ex",
          "config/runtime.exs"
        ],
        wt_risk_score: 35,
        overlapping_worktrees: ["claude-perf-optim-20260509-180000"],
        recommended_isolation: :relaxed
      },
      historical_context: %{
        possible_origin_commits: ["13c627e4cc"],
        related_fixes: ["9e88a72c1f", "c82b419da4"],
        similar_patterns_in: [
          "ApiGatewayGuard (FIXED 2025-11-18)",
          "RuntimePolicyResolver (FIXED 2025-08-04)"
        ]
      },
      patterns: [
        %Pattern{
          primary: :unsafe_fallback,
          secondary: [:silent_failure, :hidden_runtime_branching, :doctrine_drift],
          category: :determinism_violation,
          similarity_to_prior: [
            %{issue_id: "1247", similarity: 0.87},
            %{issue_id: "1102", similarity: 0.74}
          ]
        }
      ],
      architecture_drift: [
        "Deterministic authorization doctrine — security plugs MUST return terminal {:halt, conn}",
        "Fail-closed API boundary policy — boundary modules under degraded conditions MUST fail closed",
        "NMND pillar — silent failure mode is exactly what NMND forbids"
      ],
      change_surface: %{
        estimated_files: "3-5",
        expected_domains: [:api_security, :runtime_guards, :tests, :observability],
        review_complexity: :medium,
        merge_conflict_probability: :low
      },
      expected_telemetry: [
        ":auth_decision rejection metrics increase temporarily (~2-5% above baseline)",
        "Malformed authorization warning logs normalize to pre-regression baseline",
        ":request_lifecycle span duration unchanged (fix is O(1))"
      ],
      lifecycle: :recurring,
      recurrence_probability: %{
        likelihood: :medium,
        reason: "Pattern exists in fixed form in ApiGatewayGuard + RuntimePolicyResolver",
        neighbor_modules: ["ApiPolicyResolver", "RuntimeAuthContext"]
      },
      keywords: [
        "deterministic_rejection",
        "fail_closed",
        "authorization",
        "startup_safety",
        "doctrine_remediation"
      ],
      linked_artifacts: [
        %{
          type: :adr,
          id: "045-deterministic-authorization-doctrine",
          relevance: 0.95,
          relation: :references
        },
        %{
          type: :adr,
          id: "038-fail-closed-api-boundaries",
          relevance: 0.88,
          relation: :references
        },
        %{type: :issue, id: "1247", relevance: 0.87, relation: :duplicates},
        %{
          type: :test,
          id: "apps/prismatic_api/test/prismatic_api/security/authorization_guard_test.exs",
          relevance: 0.95,
          relation: :fixes
        },
        %{type: :telemetry_event, id: "auth_decision", relevance: 1.0, relation: :affects}
      ],
      kg_node_id: nil,
      quality_score: %{
        total: 92,
        dimensions: %{
          specificity: 9,
          evidence_density: 9,
          architecture_awareness: 10,
          operational_awareness: 10,
          implementation_precision: 9,
          rollback_clarity: 10,
          runtime_intelligence: 10,
          traceability_richness: 9,
          linked_context_density: 8,
          ai_agent_execution_readiness: 8
        }
      },
      pillars_applicable: [:nmnd, :tach, :seal, :zero, :perf, :gitl, :nclb, :cze, :iintel],
      doctrine_compliance: %{
        nmnd: :compliant,
        tach: :compliant,
        seal: :compliant,
        cze: :compliant,
        iintel: :compliant
      }
    }
  end
end
