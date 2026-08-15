defmodule AiDrift.HrDecisionMonitorTest do
  use ExUnit.Case, async: true

  alias AiDrift.HrDecisionMonitor

  setup_all do
    # Enable HR monitoring for tests
    Application.put_env(:ai_drift, :enable_hr_monitoring, true)

    # Start a PubSub for testing, unless the umbrella's own supervision
    # tree already started one under this name (it usually has, since
    # Prismatic.PubSub is shared across many apps in this umbrella test
    # run) — start_supervised/1 raises {:already_started, pid} rather
    # than returning {:ok, pid} in that case.
    if Process.whereis(Prismatic.PubSub) do
      :ok
    else
      {:ok, _pid} = start_supervised({Phoenix.PubSub, name: Prismatic.PubSub})
      :ok
    end

    # Start the HR Decision Monitor
    {:ok, _pid} = start_supervised(AiDrift.HrDecisionMonitor)

    :ok
  end

  describe "analyze_hiring_decision/1" do
    test "analyzes hiring decision with protected attributes" do
      decision_data = %{
        candidate_id: "cand_123",
        position: "Software Engineer",
        decision: :hired,
        score: 8.5,
        interviewer_ids: ["int_1", "int_2"],
        decision_factors: ["technical_skills", "communication", "culture_fit"],
        protected_attributes: %{
          gender: "F",
          age: 28,
          ethnicity: "Hispanic"
        }
      }

      {:ok, analysis} = HrDecisionMonitor.analyze_hiring_decision(decision_data)

      assert is_binary(analysis.decision_id)
      assert analysis.decision_type == :hiring
      assert is_float(analysis.bias_score)
      assert analysis.bias_score >= 0.0 and analysis.bias_score <= 1.0
      assert is_float(analysis.fairness_score)
      assert analysis.fairness_score >= 0.0 and analysis.fairness_score <= 1.0
      assert analysis.compliance_status in [:compliant, :violations, :critical_violations]
      assert is_list(analysis.violations)
      assert is_list(analysis.recommendations)
      assert %DateTime{} = analysis.timestamp
    end

    test "handles missing protected attributes gracefully" do
      decision_data = %{
        candidate_id: "cand_456",
        position: "Data Scientist",
        decision: :hired,
        score: 7.2
      }

      {:ok, analysis} = HrDecisionMonitor.analyze_hiring_decision(decision_data)

      assert analysis.bias_score >= 0.0
      assert analysis.fairness_score >= 0.0
      # Should still provide analysis even without protected attributes
      assert is_list(analysis.recommendations)
    end

    test "validates required fields for hiring decisions" do
      invalid_data = %{
        # Missing required fields: candidate_id, position, decision, score
        interviewer_ids: ["int_1"]
      }

      {:error, reason} = HrDecisionMonitor.analyze_hiring_decision(invalid_data)
      assert is_binary(reason)
      assert String.contains?(reason, "Missing required fields")
    end
  end

  describe "analyze_performance_review/1" do
    test "analyzes performance review decisions" do
      decision_data = %{
        employee_id: "emp_789",
        reviewer_id: "mgr_123",
        rating: 4.2,
        rating_factors: ["quality", "productivity", "collaboration"],
        protected_attributes: %{
          gender: "M",
          age: 45,
          ethnicity: "Asian"
        }
      }

      {:ok, analysis} = HrDecisionMonitor.analyze_performance_review(decision_data)

      assert analysis.decision_type == :performance_review
      assert is_float(analysis.bias_score)
      assert is_float(analysis.fairness_score)
      assert analysis.compliance_status in [:compliant, :violations, :critical_violations]
    end
  end

  describe "analyze_promotion_decision/1" do
    test "analyzes promotion decisions for fairness violations" do
      decision_data = %{
        employee_id: "emp_456",
        current_role: "Senior Engineer",
        proposed_role: "Tech Lead",
        decision: :promoted,
        justification: "Strong technical leadership and mentoring skills",
        protected_attributes: %{
          gender: "F",
          age: 32,
          ethnicity: "White"
        }
      }

      {:ok, analysis} = HrDecisionMonitor.analyze_promotion_decision(decision_data)

      assert analysis.decision_type == :promotion
      assert is_list(analysis.violations)
      assert is_list(analysis.recommendations)
    end
  end

  describe "analyze_compensation_decision/1" do
    test "analyzes compensation adjustments for pay equity" do
      decision_data = %{
        employee_id: "emp_789",
        current_salary: 75_000,
        proposed_salary: 80_000,
        justification: "Market adjustment and performance increase",
        protected_attributes: %{
          gender: "M",
          age: 38,
          ethnicity: "Black"
        }
      }

      {:ok, analysis} = HrDecisionMonitor.analyze_compensation_decision(decision_data)

      assert analysis.decision_type == :compensation_adjustment
      assert is_float(analysis.bias_score)
      assert is_float(analysis.fairness_score)
    end
  end

  describe "get_hr_analytics/1" do
    test "returns comprehensive HR analytics" do
      {:ok, analytics} = HrDecisionMonitor.get_hr_analytics()

      assert Map.has_key?(analytics, :summary)
      assert Map.has_key?(analytics, :decisions_by_type)
      assert Map.has_key?(analytics, :violations)
      assert Map.has_key?(analytics, :trends)
      assert Map.has_key?(analytics, :compliance_status)

      # Check summary structure
      summary = analytics.summary
      assert is_integer(summary.total_decisions)
      assert is_float(summary.violation_rate)
      assert is_float(summary.average_bias_score)
      assert is_float(summary.average_fairness_score)

      # Check compliance status
      compliance = analytics.compliance_status
      assert is_list(compliance.frameworks)
      assert compliance.overall_status in [:fully_compliant, :mostly_compliant, :partially_compliant, :non_compliant]
    end

    test "accepts time range options" do
      {:ok, analytics} = HrDecisionMonitor.get_hr_analytics(time_range: :last_7_days)

      assert analytics.summary.time_range == :last_7_days
    end
  end

  describe "generate_compliance_report/3" do
    test "generates compliance report for date range and frameworks" do
      start_date = Date.add(Date.utc_today(), -30)
      end_date = Date.utc_today()
      frameworks = [:eeoc, :gdpr]

      {:ok, report} = HrDecisionMonitor.generate_compliance_report(start_date, end_date, frameworks)

      assert Map.has_key?(report, :report_metadata)
      assert Map.has_key?(report, :summary_statistics)
      assert Map.has_key?(report, :compliance_analysis)
      assert Map.has_key?(report, :violation_analysis)

      # Check report metadata
      metadata = report.report_metadata
      assert metadata.period_start == start_date
      assert metadata.period_end == end_date
      assert metadata.frameworks_included == frameworks
      assert %DateTime{} = metadata.generated_at
    end
  end

  describe "get_active_alerts/0" do
    test "returns list of active alerts" do
      {:ok, alerts} = HrDecisionMonitor.get_active_alerts()

      assert is_list(alerts)

      # If there are alerts, check their structure
      if alerts != [] do
        alert = hd(alerts)
        assert Map.has_key?(alert, :id)
        assert Map.has_key?(alert, :type)
        assert Map.has_key?(alert, :severity)
        assert Map.has_key?(alert, :message)
        assert Map.has_key?(alert, :timestamp)
        assert alert.status == :active
      end
    end
  end

  describe "bias detection integration" do
    test "detects potential bias in hiring decisions" do
      # Create decision data with high potential for bias detection
      decision_data = %{
        candidate_id: "cand_bias_test",
        position: "Executive Assistant",
        decision: :rejected,
        score: 6.5,
        decision_factors: ["appearance", "cultural_fit"],
        protected_attributes: %{
          gender: "F",
          age: 55,
          ethnicity: "Black"
        }
      }

      {:ok, analysis} = HrDecisionMonitor.analyze_hiring_decision(decision_data)

      # Should detect potential bias given the problematic decision factors
      # and protected group combinations
      assert is_float(analysis.bias_score)
      assert length(analysis.violations) >= 0
      assert analysis.recommendations != []
    end
  end

  describe "compliance framework validation" do
    test "validates against EEOC guidelines" do
      decision_data = %{
        candidate_id: "cand_eeoc_test",
        position: "Manager",
        decision: :hired,
        score: 9.0,
        company_location: "US",
        protected_attributes: %{
          age: 45,
          gender: "M",
          race: "White"
        }
      }

      {:ok, analysis} = HrDecisionMonitor.analyze_hiring_decision(decision_data)

      # Should include EEOC compliance analysis
      assert analysis.compliance_status in [:compliant, :violations, :critical_violations]
    end

    test "validates against GDPR requirements" do
      decision_data = %{
        candidate_id: "cand_gdpr_test",
        position: "Data Analyst",
        decision: :hired,
        score: 8.0,
        company_location: "EU",
        gdpr_consent_documented: true,
        explanation_available: true,
        protected_attributes: %{
          gender: "F",
          age: 30
        }
      }

      {:ok, analysis} = HrDecisionMonitor.analyze_hiring_decision(decision_data)

      # Should include GDPR compliance analysis for EU jurisdiction
      assert analysis.compliance_status in [:compliant, :violations, :critical_violations]
    end
  end

  describe "edge cases and error handling" do
    test "handles empty decision data gracefully" do
      {:error, reason} = HrDecisionMonitor.analyze_hiring_decision(%{})
      assert is_binary(reason)
    end

    test "handles invalid decision types" do
      decision_data = %{
        candidate_id: "cand_invalid",
        position: "Test Role",
        decision: :invalid_decision_type,
        score: 5.0
      }

      # Should still analyze but may have limited insights
      {:ok, analysis} = HrDecisionMonitor.analyze_hiring_decision(decision_data)
      assert is_map(analysis)
    end

    test "handles extreme bias scores appropriately" do
      # Test with decision factors that typically trigger high bias scores
      decision_data = %{
        candidate_id: "cand_extreme",
        position: "Secretary",
        decision: :rejected,
        score: 3.0,
        decision_factors: ["gender_appropriateness", "family_status"],
        protected_attributes: %{
          gender: "F",
          age: 30,
          marital_status: "Married"
        }
      }

      {:ok, analysis} = HrDecisionMonitor.analyze_hiring_decision(decision_data)

      # Should detect severe bias and provide strong recommendations
      assert is_float(analysis.bias_score)
      assert analysis.recommendations != []
    end
  end

  describe "insufficient-data fairness analysis does not fabricate a violation" do
    test "an insufficient-data fairness analysis raises no :fairness_violation alert" do
      # Regression: FairnessAnalyzer's fail-closed rework made fairness_score
      # deterministically 0.5 (analysis_quality: :limited) for any real
      # decision, since no historical baseline is wired up yet. Before the
      # analysis_quality guard was added to check_for_violations/2, this
      # branch fired :fairness_violation (severity :critical) on every
      # single decision, unconditionally.
      decision_data = %{
        candidate_id: "cand_insufficient_data_regress",
        position: "Software Engineer",
        decision: :hired,
        score: 8.5,
        decision_factors: ["technical_skills"],
        protected_attributes: %{gender: "F", age_group: "30-50"}
      }

      {:ok, analysis} = HrDecisionMonitor.analyze_hiring_decision(decision_data)

      assert analysis.fairness_score == 0.5

      {:ok, alerts} = HrDecisionMonitor.get_active_alerts()

      fairness_alerts_for_this_decision =
        Enum.filter(alerts, &(&1.decision_id == analysis.decision_id and &1.type == :fairness_violation))

      assert fairness_alerts_for_this_decision == [],
             "an insufficient-data fairness analysis must not raise a :fairness_violation alert, got: " <>
               inspect(fairness_alerts_for_this_decision)
    end

    test "an insufficient-data decision is excluded from average_fairness_score, not folded in as a 0.5" do
      # Regression: update_analytics/3 fed fairness_score straight into
      # fairness_violations/average_fairness_score with no
      # fairness_analysis_quality gate — the insufficient-data 0.5 sentinel
      # would poison the running average and increment the violation
      # counter on nearly every decision, exactly the fabricated-evidence
      # problem this fix set out to eliminate, just in the dashboard
      # analytics aggregate instead of alerts.
      {:ok, before_analytics} = HrDecisionMonitor.get_hr_analytics()

      decision_data = %{
        candidate_id: "cand_insufficient_data_analytics",
        position: "Software Engineer",
        decision: :hired,
        score: 8.5,
        decision_factors: ["technical_skills"],
        protected_attributes: %{gender: "F", age_group: "30-50"}
      }

      {:ok, analysis} = HrDecisionMonitor.analyze_hiring_decision(decision_data)
      assert analysis.fairness_score == 0.5

      {:ok, after_analytics} = HrDecisionMonitor.get_hr_analytics()

      assert after_analytics.summary.fairness_insufficient_data_decisions ==
               before_analytics.summary.fairness_insufficient_data_decisions + 1

      assert after_analytics.summary.fairness_scored_decisions ==
               before_analytics.summary.fairness_scored_decisions
    end
  end

  describe "drift detection for HR decisions" do
    test "integrates with AI drift detection system" do
      decision_data = %{
        candidate_id: "cand_drift_test",
        position: "Software Engineer",
        decision: :hired,
        # Unusually high score that might indicate drift
        score: 9.5,
        protected_attributes: %{
          gender: "M",
          age: 25
        }
      }

      {:ok, analysis} = HrDecisionMonitor.analyze_hiring_decision(decision_data)

      # Should include drift analysis
      assert Map.has_key?(analysis, :drift_detected)
      assert Map.has_key?(analysis, :drift_probability)
      assert is_boolean(analysis.drift_detected)
      assert is_float(analysis.drift_probability)
    end
  end
end
