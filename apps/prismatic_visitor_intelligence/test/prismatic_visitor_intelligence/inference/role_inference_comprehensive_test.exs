defmodule PrismaticVisitorIntelligence.Inference.RoleInferenceComprehensiveTest do
  @moduledoc """
  Comprehensive test suite for RoleInference module - 15 tests for 5 roles.
  Ensures 100% coverage and quality gate compliance for HAWKEYE v2.5.

  Roles Tested:
  1. Executive (CEO, CTO, CFO)
  2. Manager (Product, Engineering, Marketing)
  3. Developer (Frontend, Backend, DevOps)
  4. Analyst (Business, Data, QA)
  5. Decision Maker (Budget Authority, Influencer)
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticVisitorIntelligence.Inference.RoleEngine

  describe "executive_role_inference" do
    test "1. identifies CEO from strategic content consumption" do
      features = %{
        pages_visited: ["/enterprise", "/pricing", "/roi-calculator", "/case-studies"],
        time_on_pages: %{
          "/enterprise" => 180,
          "/pricing" => 120,
          "/roi-calculator" => 240,
          "/case-studies" => 90
        },
        search_queries: ["enterprise pricing", "ROI", "competitive analysis"],
        downloads: ["executive_summary.pdf", "board_deck.pptx"],
        company_size: "1000+",
        session_time: "business_hours",
        device: "desktop",
        referrer: "linkedin.com"
      }

      result = RoleEngine.infer(features)

      assert result.primary_role == :ceo
      assert result.confidence >= 0.7
      assert "strategic_focus" in result.evidence
      assert "enterprise_interest" in result.evidence
      assert result.seniority_level == :executive
      assert result.decision_authority == :final
    end

    test "2. identifies CTO from technical deep-dive behavior" do
      features = %{
        pages_visited: ["/api-docs", "/architecture", "/security", "/integrations", "/roadmap"],
        time_on_pages: %{
          "/api-docs" => 300,
          "/architecture" => 450,
          "/security" => 200,
          "/integrations" => 180
        },
        code_snippets_copied: 0,  # CTOs review but don't implement
        technical_depth: :architectural,
        downloads: ["technical_whitepaper.pdf", "security_audit.pdf"],
        company_size: "500+",
        department_hints: ["engineering", "technology"]
      }

      result = RoleEngine.infer(features)

      assert result.primary_role == :cto
      assert result.confidence >= 0.65
      assert "technical_leadership" in result.evidence
      assert "architectural_interest" in result.evidence
      assert result.technical_proficiency == :high
      assert result.implementation_focus == false
    end

    test "3. identifies CFO from financial analysis patterns" do
      features = %{
        pages_visited: ["/pricing", "/billing", "/compliance", "/sla", "/contract-terms"],
        calculator_usage: %{
          roi_calculator: true,
          tco_calculator: true,
          budget_planner: true
        },
        time_on_pages: %{
          "/pricing" => 360,
          "/billing" => 240,
          "/compliance" => 180
        },
        search_queries: ["payment terms", "volume discounts", "annual contracts"],
        downloads: ["pricing_sheet.xlsx", "soc2_report.pdf"],
        finance_focus: true
      }

      result = RoleEngine.infer(features)

      assert result.primary_role == :cfo
      assert result.confidence >= 0.6
      assert "financial_analysis" in result.evidence
      assert "compliance_interest" in result.evidence
      assert result.budget_authority == true
      assert result.procurement_involvement == :high
    end
  end

  describe "manager_role_inference" do
    test "4. identifies Product Manager from feature comparison behavior" do
      features = %{
        pages_visited: ["/features", "/roadmap", "/changelog", "/integrations", "/comparisons"],
        comparison_tools_used: true,
        feature_toggles: 12,
        time_on_pages: %{
          "/features" => 240,
          "/roadmap" => 180,
          "/comparisons" => 300
        },
        search_queries: ["feature comparison", "roadmap", "user stories"],
        demo_requested: true,
        trial_initiated: false,
        team_size_indicated: "5-20"
      }

      result = RoleEngine.infer(features)

      assert result.primary_role == :product_manager
      assert result.confidence >= 0.65
      assert "feature_evaluation" in result.evidence
      assert "roadmap_interest" in result.evidence
      assert result.evaluation_stage == :requirements_gathering
      assert result.influence_level == :high
    end

    test "5. identifies Engineering Manager from team scaling focus" do
      features = %{
        pages_visited: ["/docs", "/api", "/team-plans", "/support", "/training"],
        time_on_pages: %{
          "/team-plans" => 200,
          "/training" => 150,
          "/support" => 120
        },
        team_features_explored: ["permissions", "collaboration", "deployment"],
        license_calculator_used: true,
        seats_evaluated: "10-50",
        technical_depth: :moderate,
        management_focus: true
      }

      result = RoleEngine.infer(features)

      assert result.primary_role == :engineering_manager
      assert result.confidence >= 0.6
      assert "team_scaling" in result.evidence
      assert "training_interest" in result.evidence
      assert result.team_size == :medium
      assert result.procurement_role == :recommender
    end

    test "6. identifies Marketing Manager from campaign integration focus" do
      features = %{
        pages_visited: ["/integrations/hubspot", "/analytics", "/reporting", "/case-studies"],
        marketing_tools_checked: ["hubspot", "marketo", "segment"],
        time_on_pages: %{
          "/analytics" => 180,
          "/reporting" => 150,
          "/case-studies" => 200
        },
        search_queries: ["marketing automation", "lead tracking", "conversion metrics"],
        roi_focus: true,
        campaign_attribution: true
      }

      result = RoleEngine.infer(features)

      assert result.primary_role == :marketing_manager
      assert result.confidence >= 0.55
      assert "marketing_integration" in result.evidence
      assert "analytics_focus" in result.evidence
      assert result.tool_ecosystem == :marketing_ops
      assert result.metrics_orientation == :high
    end
  end

  describe "developer_role_inference" do
    test "7. identifies Frontend Developer from UI/UX focus" do
      features = %{
        pages_visited: ["/components", "/themes", "/playground", "/react-docs"],
        code_snippets_copied: 8,
        language_preferences: ["javascript", "typescript", "css"],
        time_on_pages: %{
          "/components" => 300,
          "/playground" => 450
        },
        browser_dev_tools: true,
        responsive_testing: true,
        framework_interest: ["react", "vue"]
      }

      result = RoleEngine.infer(features)

      assert result.primary_role == :frontend_developer
      assert result.confidence >= 0.7
      assert "ui_component_focus" in result.evidence
      assert "frontend_frameworks" in result.evidence
      assert result.implementation_ready == true
      assert result.technical_depth == :implementation
    end

    test "8. identifies Backend Developer from API deep-dive" do
      features = %{
        pages_visited: ["/api-reference", "/webhooks", "/rate-limits", "/authentication"],
        code_snippets_copied: 15,
        language_preferences: ["python", "ruby", "go"],
        time_on_pages: %{
          "/api-reference" => 600,
          "/webhooks" => 300
        },
        postman_collection_downloaded: true,
        curl_examples_viewed: true,
        database_interest: true
      }

      result = RoleEngine.infer(features)

      assert result.primary_role == :backend_developer
      assert result.confidence >= 0.75
      assert "api_deep_dive" in result.evidence
      assert "backend_implementation" in result.evidence
      assert result.integration_phase == :active
      assert result.technical_proficiency == :expert
    end

    test "9. identifies DevOps Engineer from infrastructure focus" do
      features = %{
        pages_visited: ["/deployment", "/docker", "/kubernetes", "/monitoring", "/scaling"],
        infrastructure_tools: ["terraform", "ansible", "helm"],
        time_on_pages: %{
          "/deployment" => 240,
          "/kubernetes" => 360,
          "/monitoring" => 180
        },
        cli_documentation_viewed: true,
        ci_cd_interest: true,
        self_hosted_evaluation: true
      }

      result = RoleEngine.infer(features)

      assert result.primary_role == :devops_engineer
      assert result.confidence >= 0.65
      assert "infrastructure_focus" in result.evidence
      assert "deployment_planning" in result.evidence
      assert result.deployment_preference == :self_hosted
      assert result.automation_focus == :high
    end
  end

  describe "analyst_role_inference" do
    test "10. identifies Business Analyst from process evaluation" do
      features = %{
        pages_visited: ["/workflows", "/automation", "/reporting", "/dashboards"],
        process_documentation_viewed: true,
        time_on_pages: %{
          "/workflows" => 300,
          "/reporting" => 240,
          "/dashboards" => 180
        },
        search_queries: ["workflow automation", "business rules", "custom reports"],
        excel_templates_downloaded: true,
        visualization_interest: true
      }

      result = RoleEngine.infer(features)

      assert result.primary_role == :business_analyst
      assert result.confidence >= 0.6
      assert "process_optimization" in result.evidence
      assert "reporting_focus" in result.evidence
      assert result.analytical_depth == :business_logic
      assert result.tool_preference == :low_code
    end

    test "11. identifies Data Analyst from metrics deep-dive" do
      features = %{
        pages_visited: ["/analytics-api", "/data-export", "/sql-queries", "/metrics"],
        sql_examples_copied: true,
        time_on_pages: %{
          "/analytics-api" => 400,
          "/data-export" => 200,
          "/metrics" => 300
        },
        search_queries: ["data pipeline", "ETL", "data warehouse"],
        notebook_integration_checked: true,
        statistical_functions_explored: true
      }

      result = RoleEngine.infer(features)

      assert result.primary_role == :data_analyst
      assert result.confidence >= 0.65
      assert "data_pipeline_interest" in result.evidence
      assert "analytical_tools" in result.evidence
      assert result.technical_sophistication == :high
      assert result.integration_focus == :data_infrastructure
    end

    test "12. identifies QA Analyst from testing focus" do
      features = %{
        pages_visited: ["/testing", "/sandbox", "/test-data", "/api-mocking", "/validation"],
        testing_tools_interest: ["postman", "cypress", "selenium"],
        time_on_pages: %{
          "/testing" => 250,
          "/sandbox" => 400,
          "/validation" => 180
        },
        error_documentation_viewed: true,
        test_account_created: true,
        edge_cases_explored: true
      }

      result = RoleEngine.infer(features)

      assert result.primary_role == :qa_analyst
      assert result.confidence >= 0.6
      assert "testing_focus" in result.evidence
      assert "quality_assurance" in result.evidence
      assert result.testing_phase == :evaluation
      assert result.thoroughness == :high
    end
  end

  describe "decision_maker_inference" do
    test "13. identifies Budget Authority from procurement patterns" do
      features = %{
        pages_visited: ["/pricing", "/enterprise", "/contract", "/security", "/compliance"],
        procurement_documents: ["vendor_assessment.xlsx", "security_questionnaire.docx"],
        time_on_pages: %{
          "/pricing" => 400,
          "/contract" => 300,
          "/security" => 250
        },
        budget_calculator_used: true,
        multi_year_pricing_viewed: true,
        legal_terms_reviewed: true,
        company_size: "1000+",
        seniority_signals: :high
      }

      result = RoleEngine.infer(features)

      assert result.primary_role == :budget_authority
      assert result.confidence >= 0.7
      assert "procurement_process" in result.evidence
      assert "contract_evaluation" in result.evidence
      assert result.purchase_timeline == :active
      assert result.deal_size == :enterprise
    end

    test "14. identifies Technical Influencer from evaluation depth" do
      features = %{
        pages_visited: ["/architecture", "/benchmarks", "/comparisons", "/reviews"],
        competitive_analysis: true,
        technical_deep_dives: 8,
        time_on_pages: %{
          "/architecture" => 500,
          "/benchmarks" => 350,
          "/comparisons" => 400
        },
        proof_of_concept: true,
        team_consultation_signals: true,
        recommendation_stage: :evaluation
      }

      result = RoleEngine.infer(features)

      assert result.primary_role == :technical_influencer
      assert result.confidence >= 0.65
      assert "technical_evaluation" in result.evidence
      assert "comparative_analysis" in result.evidence
      assert result.influence_scope == :technical_decision
      assert result.recommendation_weight == :high
    end

    test "15. identifies Stakeholder from broad overview pattern" do
      features = %{
        pages_visited: ["/overview", "/benefits", "/customers", "/about"],
        surface_level_browsing: true,
        time_on_pages: %{
          "/overview" => 60,
          "/benefits" => 45,
          "/customers" => 30
        },
        video_demo_watched: true,
        detailed_exploration: false,
        referral_source: "internal_forward"
      }

      result = RoleEngine.infer(features)

      assert result.primary_role == :stakeholder
      assert result.confidence >= 0.5
      assert "overview_focus" in result.evidence
      assert "surface_browsing" in result.evidence
      assert result.involvement_level == :peripheral
      assert result.decision_influence == :low
    end
  end

  describe "multi_role_detection" do
    test "detects hybrid roles with confidence distribution" do
      features = %{
        pages_visited: ["/api-docs", "/pricing", "/team-plans", "/architecture"],
        technical_depth: :high,
        budget_signals: true,
        team_management_signals: true,
        time_distribution: :mixed
      }

      result = RoleEngine.infer(features)

      assert result.primary_role in [:engineering_manager, :technical_lead]
      assert Map.has_key?(result, :secondary_roles)
      assert length(result.secondary_roles) > 0
      assert result.role_distribution |> Map.values() |> Enum.sum() == 1.0
    end
  end

  describe "confidence_calibration" do
    property "confidence scores stay within bounds" do
      check all features <- feature_generator() do
        result = RoleEngine.infer(features)

        assert result.confidence >= 0.0
        assert result.confidence <= 1.0
      end
    end

    test "low confidence triggers epistemic abstention" do
      features = %{
        pages_visited: ["/random"],
        time_on_pages: %{"/random" => 5},
        minimal_signals: true
      }

      result = RoleEngine.infer(features)

      assert result.confidence < 0.3
      assert result.abstention == true
      assert result.primary_role == :unknown
      assert "insufficient_evidence" in result.reasons
    end
  end

  describe "evidence_explainability" do
    test "provides clear evidence trail for inferences" do
      features = %{
        pages_visited: ["/api-docs", "/webhooks"],
        code_snippets_copied: 10,
        language_preferences: ["python"],
        time_on_pages: %{"/api-docs" => 400}
      }

      result = RoleEngine.infer(features)

      assert is_list(result.evidence)
      assert length(result.evidence) > 0
      assert is_map(result.evidence_weights)
      assert is_list(result.inference_chain)

      # Evidence should be human-readable
      Enum.each(result.evidence, fn evidence ->
        assert is_binary(evidence)
        assert String.length(evidence) > 0
      end)
    end
  end

  # Helper function to generate random features for property testing
  defp feature_generator do
    gen all pages <- list_of(
              member_of(["/api", "/pricing", "/docs", "/features", "/enterprise"])
            ),
            time_values <- list_of(integer(10..600)),
            code_copied <- integer(0..20),
            company_size <- member_of(["1-10", "10-50", "50-200", "200-1000", "1000+"]) do
      %{
        pages_visited: pages,
        time_on_pages: Enum.zip(pages, time_values) |> Map.new(),
        code_snippets_copied: code_copied,
        company_size: company_size
      }
    end
  end
end