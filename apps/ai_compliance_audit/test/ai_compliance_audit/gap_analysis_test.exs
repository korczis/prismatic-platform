defmodule AiComplianceAudit.GapAnalysisTest do
  use ExUnit.Case, async: false

  alias AiComplianceAudit.GapAnalysis

  @moduletag :gap_analysis

  describe "analyze_gaps/3" do
    test "identifies gaps from framework assessments with mixed scores" do
      framework_assessments = build_mixed_assessments()

      audit_config = %{
        client: "Test Enterprise Corp",
        frameworks: [:ai_act, :nis2],
        ai_systems: [%{name: "Test AI", type: :high_risk}]
      }

      {:ok, result} = GapAnalysis.analyze_gaps(framework_assessments, audit_config, [])

      assert is_list(result.gaps)
      assert result.summary.total_gaps > 0
      assert is_float(result.overall_gap_score)
      assert result.overall_gap_score >= 0.0 and result.overall_gap_score <= 1.0
      assert is_integer(result.total_penalty_exposure_eur)
      assert is_integer(result.total_remediation_effort_days)
      assert %DateTime{} = result.analysis_timestamp
    end

    test "classifies critical gaps correctly (score < 0.4)" do
      assessments = build_assessments_with_score(0.3)
      config = %{client: "Test", frameworks: [:ai_act]}

      {:ok, result} = GapAnalysis.analyze_gaps(assessments, config, [])

      critical_gaps = Enum.filter(result.gaps, &(&1.severity == :critical))
      assert length(critical_gaps) > 0

      Enum.each(critical_gaps, fn gap ->
        assert gap.current_score < 0.4
        assert gap.severity == :critical
      end)
    end

    test "classifies major gaps correctly (0.4 <= score < 0.6)" do
      assessments = build_assessments_with_score(0.5)
      config = %{client: "Test", frameworks: [:ai_act]}

      {:ok, result} = GapAnalysis.analyze_gaps(assessments, config, [])

      major_gaps = Enum.filter(result.gaps, &(&1.severity == :major))
      assert length(major_gaps) > 0

      Enum.each(major_gaps, fn gap ->
        assert gap.current_score >= 0.4 and gap.current_score < 0.6
        assert gap.severity == :major
      end)
    end

    test "classifies minor gaps correctly (0.6 <= score < 0.8)" do
      assessments = build_assessments_with_score(0.7)
      config = %{client: "Test", frameworks: [:ai_act]}

      {:ok, result} = GapAnalysis.analyze_gaps(assessments, config, [])

      minor_gaps = Enum.filter(result.gaps, &(&1.severity == :minor))
      assert length(minor_gaps) > 0

      Enum.each(minor_gaps, fn gap ->
        assert gap.current_score >= 0.6 and gap.current_score < 0.8
        assert gap.severity == :minor
      end)
    end

    test "reports no gaps when all scores are above target" do
      assessments = build_assessments_with_score(0.95)
      config = %{client: "Compliant Corp", frameworks: [:ai_act]}

      {:ok, result} = GapAnalysis.analyze_gaps(assessments, config, [])

      assert result.summary.total_gaps == 0
      assert result.gaps == []
      assert result.overall_gap_score == 1.0
    end

    test "gap summary counts match gap list" do
      assessments = build_mixed_assessments()
      config = %{client: "Test", frameworks: [:ai_act, :nis2, :gdpr]}

      {:ok, result} = GapAnalysis.analyze_gaps(assessments, config, [])

      total =
        result.summary.critical + result.summary.major +
          result.summary.minor + result.summary.observations

      assert total == result.summary.total_gaps
      assert total == length(result.gaps)
    end

    test "gaps are sorted by magnitude descending" do
      assessments = build_mixed_assessments()
      config = %{client: "Test", frameworks: [:ai_act, :nis2]}

      {:ok, result} = GapAnalysis.analyze_gaps(assessments, config, [])

      if length(result.gaps) >= 2 do
        magnitudes = Enum.map(result.gaps, & &1.gap_magnitude)
        assert magnitudes == Enum.sort(magnitudes, :desc)
      end
    end

    test "each gap has required structure" do
      assessments = build_mixed_assessments()
      config = %{client: "Test", frameworks: [:ai_act]}

      {:ok, result} = GapAnalysis.analyze_gaps(assessments, config, [])

      Enum.each(result.gaps, fn gap ->
        assert is_binary(gap.id)
        assert is_atom(gap.framework)
        assert is_atom(gap.requirement)
        assert is_binary(gap.requirement_label)
        assert is_float(gap.current_score)
        assert is_float(gap.target_score)
        assert is_float(gap.gap_magnitude)
        assert gap.severity in [:critical, :major, :minor, :observation]
        assert is_binary(gap.regulatory_reference)
        assert is_binary(gap.description)
        assert is_list(gap.evidence)
        assert is_atom(gap.remediation_category)
        assert is_integer(gap.estimated_effort_days)
        assert is_integer(gap.penalty_exposure_eur)
        assert is_list(gap.cross_framework_links)
      end)
    end

    test "penalty exposure varies by framework and severity" do
      assessments_critical = build_assessments_with_score(0.2)
      assessments_minor = build_assessments_with_score(0.7)
      config = %{client: "Test", frameworks: [:ai_act]}

      {:ok, critical_result} = GapAnalysis.analyze_gaps(assessments_critical, config, [])
      {:ok, minor_result} = GapAnalysis.analyze_gaps(assessments_minor, config, [])

      critical_exposure = critical_result.total_penalty_exposure_eur
      minor_exposure = minor_result.total_penalty_exposure_eur

      assert critical_exposure > minor_exposure
    end

    test "identifies cross-framework patterns" do
      assessments = build_cross_framework_assessments()
      config = %{client: "Test", frameworks: [:ai_act, :nis2, :zkb, :gdpr]}

      {:ok, result} = GapAnalysis.analyze_gaps(assessments, config, [])

      # Cross-framework findings require gaps in same category across 2+ frameworks
      assert is_list(result.cross_framework_findings)

      Enum.each(result.cross_framework_findings, fn finding ->
        assert finding.pattern == :cross_framework_weakness
        assert is_atom(finding.category)
        assert is_list(finding.affected_frameworks)
        assert length(finding.affected_frameworks) >= 2
      end)
    end
  end

  describe "analyze_framework_gaps/4" do
    test "returns gaps only for scores below target" do
      assessments = build_mixed_assessments()
      config = %{client: "Test"}

      gaps = GapAnalysis.analyze_framework_gaps(:ai_act, assessments, config, [])

      Enum.each(gaps, fn gap ->
        assert gap.current_score < gap.target_score
        assert gap.gap_magnitude > 0
      end)
    end
  end

  # --- Test Helpers ---

  defp build_mixed_assessments do
    %{
      ai_act: 0.65,
      ai_act_detailed: %{
        framework: :ai_act,
        overall_score: 0.65,
        detailed_scores: %{
          risk_classification: %{score: 0.4, classification: :high_risk},
          conformity_assessment: %{score: 0.7, assessment_type: :self},
          quality_management: %{score: 0.8, maturity: :managed},
          risk_management: %{score: 0.3, coverage: :partial},
          data_governance: %{score: 0.6, data_quality: :moderate},
          transparency: %{score: 0.9, documentation: :comprehensive},
          human_oversight: %{score: 0.5, mechanism: :limited},
          technical_robustness: %{score: 0.7, testing: :standard}
        }
      },
      nis2: 0.70,
      nis2_detailed: %{
        framework: :nis2,
        overall_score: 0.70,
        detailed_scores: %{
          security_measures: %{score: 0.6, posture: :developing},
          incident_reporting: %{score: 0.5, readiness: :limited},
          supply_chain_security: %{score: 0.7, assessment: :basic},
          governance_risk_management: %{score: 0.8, maturity: :managed},
          business_continuity: %{score: 0.75, plan: :documented},
          vulnerability_management: %{score: 0.65, scanning: :periodic},
          awareness_training: %{score: 0.9, program: :established}
        }
      },
      gdpr: 0.60,
      gdpr_detailed: %{
        framework: :gdpr,
        overall_score: 0.60,
        detailed_scores: %{
          automated_decision_making: %{score: 0.5, safeguards: :partial},
          legal_basis: %{score: 0.7, documented: true},
          transparency_information: %{score: 0.4, completeness: :limited},
          data_subject_rights: %{score: 0.6, implementation: :basic},
          human_intervention: %{score: 0.5, mechanism: :ad_hoc},
          logic_explanation: %{score: 0.3, documentation: :minimal},
          profiling_safeguards: %{score: 0.7, controls: :standard},
          data_protection_impact_assessment: %{score: 0.55, conducted: :partial}
        }
      }
    }
  end

  defp build_assessments_with_score(score) do
    %{
      ai_act: score,
      ai_act_detailed: %{
        framework: :ai_act,
        overall_score: score,
        detailed_scores: %{
          risk_classification: %{score: score},
          conformity_assessment: %{score: score},
          quality_management: %{score: score},
          risk_management: %{score: score},
          data_governance: %{score: score},
          transparency: %{score: score},
          human_oversight: %{score: score},
          technical_robustness: %{score: score}
        }
      }
    }
  end

  defp build_cross_framework_assessments do
    # Build assessments where risk_management is weak across all frameworks
    %{
      ai_act: 0.5,
      ai_act_detailed: %{
        framework: :ai_act,
        detailed_scores: %{
          risk_management: %{score: 0.3},
          transparency: %{score: 0.4},
          data_governance: %{score: 0.5}
        }
      },
      nis2: 0.5,
      nis2_detailed: %{
        framework: :nis2,
        detailed_scores: %{
          governance_risk_management: %{score: 0.3},
          security_measures: %{score: 0.4}
        }
      },
      zkb: 0.5,
      zkb_detailed: %{
        framework: :zkb,
        detailed_scores: %{
          risk_assessment: %{score: 0.3},
          cybersecurity_measures: %{score: 0.4}
        }
      },
      gdpr: 0.5,
      gdpr_detailed: %{
        framework: :gdpr,
        detailed_scores: %{
          data_protection_impact_assessment: %{score: 0.3},
          transparency_information: %{score: 0.4}
        }
      }
    }
  end
end
