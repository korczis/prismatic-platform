defmodule PrismaticVisitorIntelligence.RoleInferenceTest do
  use ExUnit.Case, async: true
  alias PrismaticVisitorIntelligence.RoleInference

  describe "infer_roles/1" do
    test "identifies sales_leadership role with high confidence" do
      features = %{
        viewed_pricing: true,
        viewed_demo: true,
        viewed_case_studies: true,
        time_on_site_seconds: 350,
        company_size: "100-500",
        business_hours_visit: true,
        return_visitor: true
      }

      result = RoleInference.infer_roles(features)

      assert length(result) > 0
      sales_role = Enum.find(result, fn r -> r.role == :sales_leadership end)
      assert sales_role != nil
      assert sales_role.confidence >= 0.60
      assert "Viewed pricing page" in sales_role.evidence
      assert "Viewed demo" in sales_role.evidence
    end

    test "identifies sales_leadership with medium confidence" do
      features = %{
        viewed_pricing: true,
        viewed_demo: false,
        viewed_case_studies: true,
        time_on_site_seconds: 200,
        business_hours_visit: true
      }

      result = RoleInference.infer_roles(features)

      sales_role = Enum.find(result, fn r -> r.role == :sales_leadership end)
      assert sales_role != nil
      assert sales_role.confidence >= 0.30
      assert sales_role.confidence <= 0.60
    end

    test "does not identify sales_leadership below threshold" do
      features = %{
        viewed_pricing: false,
        viewed_demo: false,
        viewed_case_studies: false,
        time_on_site_seconds: 50
      }

      result = RoleInference.infer_roles(features)

      sales_role = Enum.find(result, fn r -> r.role == :sales_leadership end)
      assert sales_role == nil
    end

    test "identifies marketing_leadership role with high confidence" do
      features = %{
        viewed_blog: true,
        viewed_resources: true,
        viewed_case_studies: true,
        viewed_about: true,
        social_referrer: true,
        utm_campaign: "linkedin_campaign",
        content_downloads: true
      }

      result = RoleInference.infer_roles(features)

      marketing_role = Enum.find(result, fn r -> r.role == :marketing_leadership end)
      assert marketing_role != nil
      assert marketing_role.confidence >= 0.70
      assert "Viewed blog content" in marketing_role.evidence
      assert "Social media referral" in marketing_role.evidence
    end

    test "identifies marketing_leadership with medium confidence" do
      features = %{
        viewed_blog: true,
        viewed_resources: true,
        viewed_case_studies: false,
        social_referrer: false,
        utm_source: "newsletter"
      }

      result = RoleInference.infer_roles(features)

      marketing_role = Enum.find(result, fn r -> r.role == :marketing_leadership end)
      assert marketing_role != nil
      assert marketing_role.confidence >= 0.30
      assert marketing_role.confidence < 0.60
    end

    test "does not identify marketing_leadership below threshold" do
      features = %{
        viewed_blog: false,
        viewed_resources: false,
        social_referrer: false
      }

      result = RoleInference.infer_roles(features)

      marketing_role = Enum.find(result, fn r -> r.role == :marketing_leadership end)
      assert marketing_role == nil
    end

    test "identifies technical_leadership role with high confidence" do
      features = %{
        viewed_api_docs: true,
        viewed_security: true,
        depth_score: 0.8,
        viewed_integrations: true,
        viewed_technical_specs: true,
        developer_tools: true
      }

      result = RoleInference.infer_roles(features)

      tech_role = Enum.find(result, fn r -> r.role == :technical_leadership end)
      assert tech_role != nil
      assert tech_role.confidence >= 0.80
      assert "Viewed API documentation" in tech_role.evidence
      assert "Deep technical exploration" in tech_role.evidence
    end

    test "identifies technical_leadership with medium confidence" do
      features = %{
        viewed_api_docs: true,
        viewed_security: false,
        depth_score: 0.5,
        viewed_integrations: true
      }

      result = RoleInference.infer_roles(features)

      tech_role = Enum.find(result, fn r -> r.role == :technical_leadership end)
      assert tech_role != nil
      assert tech_role.confidence >= 0.30
      assert tech_role.confidence < 0.70
    end

    test "does not identify technical_leadership below threshold" do
      features = %{
        viewed_api_docs: false,
        viewed_security: false,
        depth_score: 0.2
      }

      result = RoleInference.infer_roles(features)

      tech_role = Enum.find(result, fn r -> r.role == :technical_leadership end)
      assert tech_role == nil
    end

    test "identifies procurement role with high confidence" do
      features = %{
        viewed_pricing: true,
        viewed_enterprise: true,
        viewed_security: true,
        company_size: "1000-5000",
        time_on_site_seconds: 400,
        viewed_compliance: true,
        viewed_terms: true
      }

      result = RoleInference.infer_roles(features)

      procurement_role = Enum.find(result, fn r -> r.role == :procurement end)
      assert procurement_role != nil
      assert procurement_role.confidence >= 0.70
      assert "Viewed enterprise info" in procurement_role.evidence
      assert "Large company (>200 employees)" in procurement_role.evidence
    end

    test "identifies procurement with medium confidence" do
      features = %{
        viewed_pricing: true,
        viewed_enterprise: true,
        company_size: "50-200",
        viewed_compliance: false
      }

      result = RoleInference.infer_roles(features)

      procurement_role = Enum.find(result, fn r -> r.role == :procurement end)
      assert procurement_role != nil
      assert procurement_role.confidence >= 0.30
      assert procurement_role.confidence < 0.60
    end

    test "does not identify procurement below threshold" do
      features = %{
        viewed_pricing: false,
        viewed_enterprise: false,
        company_size: "1-50"
      }

      result = RoleInference.infer_roles(features)

      procurement_role = Enum.find(result, fn r -> r.role == :procurement end)
      assert procurement_role == nil
    end

    test "identifies c_suite role with high confidence" do
      features = %{
        viewed_about: true,
        viewed_investors: true,
        viewed_leadership: true,
        viewed_strategy: true,
        company_size: "5000+",
        business_hours_visit: true,
        page_count: 4
      }

      result = RoleInference.infer_roles(features)

      c_suite_role = Enum.find(result, fn r -> r.role == :c_suite end)
      assert c_suite_role != nil
      assert c_suite_role.confidence >= 0.60
      assert "Viewed investor info" in c_suite_role.evidence
      assert "Viewed leadership team" in c_suite_role.evidence
    end

    test "identifies c_suite with medium confidence" do
      features = %{
        viewed_about: true,
        viewed_leadership: true,
        company_size: "200-1000",
        business_hours_visit: false
      }

      result = RoleInference.infer_roles(features)

      c_suite_role = Enum.find(result, fn r -> r.role == :c_suite end)
      assert c_suite_role != nil
      assert c_suite_role.confidence >= 0.30
      assert c_suite_role.confidence <= 0.65
    end

    test "does not identify c_suite below threshold" do
      features = %{
        viewed_about: false,
        viewed_leadership: false,
        company_size: "1-50"
      }

      result = RoleInference.infer_roles(features)

      c_suite_role = Enum.find(result, fn r -> r.role == :c_suite end)
      assert c_suite_role == nil
    end
  end

  describe "multiple role detection" do
    test "can identify multiple roles above threshold" do
      features = %{
        viewed_pricing: true,
        viewed_demo: true,
        viewed_api_docs: true,
        viewed_security: true,
        depth_score: 0.8,
        company_size: "500-1000",
        business_hours_visit: true,
        time_on_site_seconds: 400
      }

      result = RoleInference.infer_roles(features)

      assert length(result) >= 2
      role_types = Enum.map(result, & &1.role)
      assert :technical_leadership in role_types
      assert :sales_leadership in role_types || :procurement in role_types
    end

    test "returns roles sorted by confidence" do
      features = %{
        viewed_api_docs: true,
        viewed_security: true,
        depth_score: 0.9,
        viewed_integrations: true,
        viewed_pricing: true,
        viewed_demo: true
      }

      result = RoleInference.infer_roles(features)

      confidences = Enum.map(result, & &1.confidence)
      assert confidences == Enum.sort(confidences, :desc)
    end

    test "returns empty list when no roles meet threshold" do
      features = %{
        page_count: 1,
        time_on_site_seconds: 10
      }

      result = RoleInference.infer_roles(features)

      assert result == []
    end
  end

  describe "process_session/1" do
    test "successfully processes a session with multiple indicators" do
      session = %{
        total_duration_ms: 420_000,
        company_size: "200-1000",
        page_views: 8,
        engagement_score: 0.75,
        first_seen_at: ~N[2024-01-15 14:30:00],
        referrer_domain: "linkedin.com"
      }

      assert {:ok, roles} = RoleInference.process_session(session)
      assert is_list(roles)
    end

    test "handles missing session data gracefully" do
      session = %{}

      assert {:ok, roles} = RoleInference.process_session(session)
      assert is_list(roles)
      assert roles == [] || length(roles) >= 0
    end
  end

  describe "performance" do
    test "completes inference within 5ms target" do
      features = %{
        viewed_pricing: true,
        viewed_demo: true,
        viewed_api_docs: true,
        viewed_security: true,
        viewed_blog: true,
        viewed_resources: true,
        depth_score: 0.8,
        company_size: "500-1000",
        business_hours_visit: true,
        time_on_site_seconds: 400,
        social_referrer: true,
        utm_campaign: "test"
      }

      {time, result} = :timer.tc(fn -> RoleInference.infer_roles(features) end)

      assert is_list(result)
      # Convert microseconds to milliseconds
      assert time / 1000 < 5, "Inference took #{time / 1000}ms, expected < 5ms"
    end
  end

  describe "evidence collection" do
    test "collects correct evidence for sales_leadership" do
      features = %{
        viewed_pricing: true,
        viewed_demo: true,
        business_hours_visit: true,
        return_visitor: true,
        time_on_site_seconds: 400
      }

      result = RoleInference.infer_roles(features)
      sales_role = Enum.find(result, fn r -> r.role == :sales_leadership end)

      assert sales_role != nil
      assert "Viewed pricing page" in sales_role.evidence
      assert "Viewed demo" in sales_role.evidence
      assert "Business hours visit" in sales_role.evidence
      assert "Return visitor" in sales_role.evidence
      assert "Extended session (>5 min)" in sales_role.evidence
    end

    test "collects correct evidence for technical_leadership" do
      features = %{
        viewed_api_docs: true,
        viewed_security: true,
        depth_score: 0.85,
        viewed_integrations: true
      }

      result = RoleInference.infer_roles(features)
      tech_role = Enum.find(result, fn r -> r.role == :technical_leadership end)

      assert tech_role != nil
      assert "Viewed API documentation" in tech_role.evidence
      assert "Viewed security info" in tech_role.evidence
      assert "Deep technical exploration" in tech_role.evidence
      assert "Viewed integrations" in tech_role.evidence
    end
  end
end