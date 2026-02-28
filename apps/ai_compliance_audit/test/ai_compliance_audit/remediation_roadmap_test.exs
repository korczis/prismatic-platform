defmodule AiComplianceAudit.RemediationRoadmapTest do
  use ExUnit.Case, async: false

  alias AiComplianceAudit.RemediationRoadmap

  @moduletag :remediation_roadmap

  describe "generate_roadmap/3" do
    test "generates roadmap with three horizons from gap analysis" do
      gap_analysis = build_gap_analysis()
      config = %{client: "Test Enterprise Corp", frameworks: [:ai_act, :nis2]}

      {:ok, roadmap} = RemediationRoadmap.generate_roadmap(gap_analysis, config, [])

      assert roadmap.client == "Test Enterprise Corp"
      assert %DateTime{} = roadmap.generated_at
      assert is_list(roadmap.immediate_actions)
      assert is_list(roadmap.medium_term_actions)
      assert is_list(roadmap.long_term_actions)
      assert is_integer(roadmap.total_estimated_cost_eur)
      assert roadmap.total_estimated_cost_eur > 0
      assert is_integer(roadmap.total_estimated_effort_days)
      assert roadmap.total_estimated_effort_days > 0
      assert is_float(roadmap.expected_compliance_improvement)
      assert is_integer(roadmap.total_penalty_risk_reduction_eur)
    end

    test "critical gaps produce immediate actions" do
      gap_analysis = build_gap_analysis_with_severity(:critical)
      config = %{client: "Test", frameworks: [:ai_act]}

      {:ok, roadmap} = RemediationRoadmap.generate_roadmap(gap_analysis, config, [])

      assert length(roadmap.immediate_actions) > 0

      Enum.each(roadmap.immediate_actions, fn action ->
        assert action.horizon == :immediate
        assert action.priority in [:p0_immediate, :p1_high]
      end)
    end

    test "minor gaps produce medium-term actions" do
      gap_analysis = build_gap_analysis_with_severity(:minor)
      config = %{client: "Test", frameworks: [:ai_act]}

      {:ok, roadmap} = RemediationRoadmap.generate_roadmap(gap_analysis, config, [])

      assert length(roadmap.medium_term_actions) > 0

      Enum.each(roadmap.medium_term_actions, fn action ->
        assert action.horizon == :medium_term
      end)
    end

    test "each action has complete structure" do
      gap_analysis = build_gap_analysis()
      config = %{client: "Test", frameworks: [:ai_act]}

      {:ok, roadmap} = RemediationRoadmap.generate_roadmap(gap_analysis, config, [])

      all_actions =
        roadmap.immediate_actions ++ roadmap.medium_term_actions ++ roadmap.long_term_actions

      Enum.each(all_actions, fn action ->
        assert is_binary(action.id)
        assert is_binary(action.gap_id)
        assert is_binary(action.title)
        assert is_binary(action.description)
        assert action.priority in [:p0_immediate, :p1_high, :p2_medium, :p3_low]
        assert action.horizon in [:immediate, :medium_term, :long_term]
        assert is_integer(action.estimated_cost_eur)
        assert action.estimated_cost_eur > 0
        assert is_integer(action.estimated_effort_days)
        assert is_binary(action.responsible_role)
        assert is_list(action.dependencies)
        assert is_float(action.expected_score_improvement)
        assert is_integer(action.penalty_risk_reduction_eur)
        assert is_float(action.roi_score)
        assert is_list(action.milestones)
        assert length(action.milestones) >= 3
        assert is_list(action.resources_required)
        assert is_list(action.verification_criteria)
      end)
    end

    test "implementation phases are structured correctly" do
      gap_analysis = build_gap_analysis()
      config = %{client: "Test", frameworks: [:ai_act, :nis2]}

      {:ok, roadmap} = RemediationRoadmap.generate_roadmap(gap_analysis, config, [])

      assert length(roadmap.implementation_phases) == 3

      phases = roadmap.implementation_phases
      assert Enum.at(phases, 0).phase == 1
      assert Enum.at(phases, 1).phase == 2
      assert Enum.at(phases, 2).phase == 3

      Enum.each(phases, fn phase ->
        assert is_binary(phase.name)
        assert is_binary(phase.description)
        assert is_integer(phase.actions_count)
        assert is_integer(phase.estimated_cost_eur)
        assert is_list(phase.key_deliverables)
        assert is_binary(phase.success_metric)
      end)
    end

    test "resource summary aggregates roles" do
      gap_analysis = build_gap_analysis()
      config = %{client: "Test", frameworks: [:ai_act]}

      {:ok, roadmap} = RemediationRoadmap.generate_roadmap(gap_analysis, config, [])

      resources = roadmap.resource_summary
      assert is_integer(resources.unique_roles_required)
      assert is_map(resources.role_allocation)
      assert is_integer(resources.total_person_days)
      assert is_float(resources.estimated_fte_equivalent)
    end

    test "success criteria are generated" do
      gap_analysis = build_gap_analysis()
      config = %{client: "Test", frameworks: [:ai_act]}

      {:ok, roadmap} = RemediationRoadmap.generate_roadmap(gap_analysis, config, [])

      assert is_list(roadmap.success_criteria)
      assert length(roadmap.success_criteria) >= 3
    end

    test "empty gap list produces empty roadmap" do
      gap_analysis = %{
        gaps: [],
        summary: %{total_gaps: 0, critical: 0, major: 0, minor: 0, observations: 0},
        cross_framework_findings: [],
        overall_gap_score: 1.0,
        total_penalty_exposure_eur: 0,
        total_remediation_effort_days: 0,
        analysis_timestamp: DateTime.utc_now()
      }

      config = %{client: "Compliant Corp", frameworks: [:ai_act]}

      {:ok, roadmap} = RemediationRoadmap.generate_roadmap(gap_analysis, config, [])

      assert roadmap.immediate_actions == []
      assert roadmap.medium_term_actions == []
      assert roadmap.long_term_actions == []
      assert roadmap.total_estimated_cost_eur == 0
    end
  end

  describe "cost_benefit_analysis/1" do
    test "computes ROI metrics" do
      gap_analysis = build_gap_analysis()
      config = %{client: "Test", frameworks: [:ai_act]}
      {:ok, roadmap} = RemediationRoadmap.generate_roadmap(gap_analysis, config, [])

      all_actions =
        roadmap.immediate_actions ++ roadmap.medium_term_actions ++ roadmap.long_term_actions

      {:ok, analysis} = RemediationRoadmap.cost_benefit_analysis(all_actions)

      assert is_integer(analysis.total_investment_eur)
      assert is_integer(analysis.total_risk_reduction_eur)
      assert is_float(analysis.roi_ratio)
      assert is_integer(analysis.breakeven_months)
      assert is_list(analysis.top_roi_actions)
      assert is_map(analysis.investment_by_horizon)
    end
  end

  # --- Test Helpers ---

  defp build_gap_analysis do
    %{
      gaps: [
        build_gap(:critical, :ai_act, :risk_management, 0.3),
        build_gap(:major, :ai_act, :human_oversight, 0.5),
        build_gap(:minor, :nis2, :security_measures, 0.7),
        build_gap(:observation, :nis2, :awareness_training, 0.82)
      ],
      summary: %{total_gaps: 4, critical: 1, major: 1, minor: 1, observations: 1},
      cross_framework_findings: [],
      overall_gap_score: 0.65,
      total_penalty_exposure_eur: 750_000,
      total_remediation_effort_days: 72,
      analysis_timestamp: DateTime.utc_now()
    }
  end

  defp build_gap_analysis_with_severity(severity) do
    %{
      gaps: [build_gap(severity, :ai_act, :risk_management, severity_score(severity))],
      summary: %{
        total_gaps: 1,
        critical: if(severity == :critical, do: 1, else: 0),
        major: if(severity == :major, do: 1, else: 0),
        minor: if(severity == :minor, do: 1, else: 0),
        observations: if(severity == :observation, do: 1, else: 0)
      },
      cross_framework_findings: [],
      overall_gap_score: 0.7,
      total_penalty_exposure_eur: 200_000,
      total_remediation_effort_days: 21,
      analysis_timestamp: DateTime.utc_now()
    }
  end

  defp build_gap(severity, framework, requirement, score) do
    %{
      id: "GAP-#{framework}-#{requirement}-test",
      framework: framework,
      requirement: requirement,
      requirement_label: "#{requirement} (#{framework})",
      current_score: score,
      target_score: 0.85,
      gap_magnitude: 0.85 - score,
      severity: severity,
      regulatory_reference: "Test Reference",
      description: "Test gap description",
      evidence: ["test evidence"],
      remediation_category: :risk_management,
      estimated_effort_days: effort_for_severity(severity),
      penalty_exposure_eur: penalty_for_severity(severity),
      cross_framework_links: []
    }
  end

  defp severity_score(:critical), do: 0.3
  defp severity_score(:major), do: 0.5
  defp severity_score(:minor), do: 0.7
  defp severity_score(:observation), do: 0.82

  defp effort_for_severity(:critical), do: 30
  defp effort_for_severity(:major), do: 21
  defp effort_for_severity(:minor), do: 14
  defp effort_for_severity(:observation), do: 7

  defp penalty_for_severity(:critical), do: 500_000
  defp penalty_for_severity(:major), do: 200_000
  defp penalty_for_severity(:minor), do: 50_000
  defp penalty_for_severity(:observation), do: 10_000
end
