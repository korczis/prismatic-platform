defmodule PrismaticPerimeterFacadeTest do
  @moduledoc """
  Unit tests for PrismaticPerimeter facade module.

  Tests cover:
  - Tenant management (create_tenant/1, list_organizations/1, add_organization/2)
  - Dashboard metrics (dashboard_metrics/1)
  - Score-to-grade conversion logic
  - Score-to-risk-level conversion logic
  - Metrics building for security ratings distribution
  - Compliance metrics
  - Risk metrics
  """

  use ExUnit.Case, async: true

  # ==========================================================================
  # Tenant Management
  # ==========================================================================

  describe "create_tenant/1" do
    test "creates tenant with default values" do
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{})

      assert is_binary(tenant.id)
      assert String.starts_with?(tenant.id, "tenant-")
      assert tenant.name == "Default Tenant"
      assert tenant.active == true
      assert tenant.settings == %{}
      assert %DateTime{} = tenant.created_at
    end

    test "creates tenant with custom id" do
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{id: "custom-id-123"})

      assert tenant.id == "custom-id-123"
    end

    test "creates tenant with custom name" do
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{name: "Test Organization"})

      assert tenant.name == "Test Organization"
    end

    test "creates tenant with custom settings" do
      settings = %{monitoring_interval: 30, alert_threshold: :high}
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{settings: settings})

      assert tenant.settings == settings
    end

    test "stores tenant in process dictionary" do
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{id: "proc-test-tenant"})

      stored = Process.get({:tenant, "proc-test-tenant"})
      assert stored.id == tenant.id
    end
  end

  describe "list_organizations/1" do
    test "returns empty list for new tenant" do
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{id: "list-orgs-test"})

      assert {:ok, []} = PrismaticPerimeter.list_organizations(tenant.id)
    end

    test "returns error for non-existent tenant" do
      assert {:error, :tenant_not_found} = PrismaticPerimeter.list_organizations("nonexistent-tenant")
    end

    test "returns organizations after adding them" do
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{id: "list-orgs-with-data"})
      {:ok, _org} = PrismaticPerimeter.add_organization(tenant.id, %{domain: "example.com"})

      {:ok, orgs} = PrismaticPerimeter.list_organizations(tenant.id)
      assert length(orgs) == 1
    end
  end

  describe "add_organization/2" do
    test "adds organization to existing tenant" do
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{id: "add-org-test"})

      {:ok, org} = PrismaticPerimeter.add_organization(tenant.id, %{domain: "test.com"})

      assert is_binary(org.id)
      assert String.starts_with?(org.id, "org-")
      assert org.tenant_id == tenant.id
      assert org.domain == "test.com"
      assert org.monitoring_active == false
      assert org.security_score == 0
      assert org.risk_score == 0.0
      assert org.nis2_compliant == false
      assert org.zkb_compliant == false
      assert org.critical_findings_count == 0
      assert %DateTime{} = org.created_at
    end

    test "returns error for non-existent tenant" do
      assert {:error, :tenant_not_found} =
               PrismaticPerimeter.add_organization("nonexistent-tenant", %{domain: "test.com"})
    end

    test "uses domain as name when name not provided" do
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{id: "add-org-name-test"})
      {:ok, org} = PrismaticPerimeter.add_organization(tenant.id, %{domain: "example.org"})

      assert org.name == "example.org"
    end

    test "uses custom name when provided" do
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{id: "add-org-custom-name"})
      {:ok, org} = PrismaticPerimeter.add_organization(tenant.id, %{domain: "example.org", name: "Custom Name"})

      assert org.name == "Custom Name"
    end

    test "multiple organizations can be added to same tenant" do
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{id: "add-multi-orgs"})

      {:ok, _org1} = PrismaticPerimeter.add_organization(tenant.id, %{domain: "one.com"})
      {:ok, _org2} = PrismaticPerimeter.add_organization(tenant.id, %{domain: "two.com"})
      {:ok, _org3} = PrismaticPerimeter.add_organization(tenant.id, %{domain: "three.com"})

      {:ok, orgs} = PrismaticPerimeter.list_organizations(tenant.id)
      assert length(orgs) == 3
    end
  end

  # ==========================================================================
  # Dashboard Metrics
  # ==========================================================================

  describe "dashboard_metrics/1" do
    test "returns metrics for tenant with no domains" do
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{id: "metrics-empty-test"})

      {:ok, metrics} = PrismaticPerimeter.dashboard_metrics(tenant.id)

      assert is_map(metrics)
      assert is_map(metrics.summary)
      assert is_map(metrics.security_ratings)
      assert is_map(metrics.risk_metrics)
      assert is_map(metrics.monitoring)
      assert is_map(metrics.compliance)
      assert is_map(metrics.threat_intel)
      assert %DateTime{} = metrics.timestamp
    end

    test "summary metrics are correct for empty tenant" do
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{id: "metrics-summary-empty"})

      {:ok, metrics} = PrismaticPerimeter.dashboard_metrics(tenant.id)

      assert metrics.summary.total_domains == 0
      assert metrics.summary.monitored_domains == 0
      assert metrics.summary.average_security_score == 0
    end

    test "security ratings distribution is correct for empty tenant" do
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{id: "metrics-ratings-empty"})

      {:ok, metrics} = PrismaticPerimeter.dashboard_metrics(tenant.id)

      assert metrics.security_ratings == %{A: 0, B: 0, C: 0, D: 0, F: 0}
    end

    test "metrics include domain count after adding organizations" do
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{id: "metrics-with-domains"})

      {:ok, _org1} = PrismaticPerimeter.add_organization(tenant.id, %{domain: "a.com"})
      {:ok, _org2} = PrismaticPerimeter.add_organization(tenant.id, %{domain: "b.com"})

      {:ok, metrics} = PrismaticPerimeter.dashboard_metrics(tenant.id)

      assert metrics.summary.total_domains == 2
    end

    test "risk metrics include correct structure" do
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{id: "metrics-risk-struct"})

      {:ok, metrics} = PrismaticPerimeter.dashboard_metrics(tenant.id)

      assert Map.has_key?(metrics.risk_metrics, :average_score)
      assert Map.has_key?(metrics.risk_metrics, :trend)
      assert Map.has_key?(metrics.risk_metrics, :high_risk_domains)
      assert Map.has_key?(metrics.risk_metrics, :critical_findings)
    end

    test "compliance metrics include NIS2 and ZKB counts" do
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{id: "metrics-compliance-struct"})

      {:ok, metrics} = PrismaticPerimeter.dashboard_metrics(tenant.id)

      assert Map.has_key?(metrics.compliance, :nis2_compliant)
      assert Map.has_key?(metrics.compliance, :nis2_non_compliant)
      assert Map.has_key?(metrics.compliance, :zkb_compliant)
      assert Map.has_key?(metrics.compliance, :zkb_non_compliant)
    end

    test "threat intel metrics include correct structure" do
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{id: "metrics-threat-struct"})

      {:ok, metrics} = PrismaticPerimeter.dashboard_metrics(tenant.id)

      assert Map.has_key?(metrics.threat_intel, :active_iocs)
      assert Map.has_key?(metrics.threat_intel, :new_threats_7d)
      assert Map.has_key?(metrics.threat_intel, :resolved_threats_7d)
    end

    test "monitoring metrics include correct structure" do
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{id: "metrics-monitoring-struct"})

      {:ok, metrics} = PrismaticPerimeter.dashboard_metrics(tenant.id)

      assert Map.has_key?(metrics.monitoring, :active_monitors)
      assert Map.has_key?(metrics.monitoring, :last_scan)
      assert Map.has_key?(metrics.monitoring, :alerts_24h)
      assert Map.has_key?(metrics.monitoring, :changes_detected)
    end
  end

  # ==========================================================================
  # Score to Grade Conversion (tested through dashboard_metrics)
  # ==========================================================================

  describe "score_to_grade via dashboard_metrics" do
    test "score 0 maps to grade F" do
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{id: "grade-f-test"})
      # Add org with score 0 (default)
      {:ok, _org} = PrismaticPerimeter.add_organization(tenant.id, %{domain: "test.com"})

      {:ok, metrics} = PrismaticPerimeter.dashboard_metrics(tenant.id)
      # Default score is 0, which should be :F
      assert metrics.summary.overall_grade == :F
    end

    test "security ratings distribution counts correctly" do
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{id: "ratings-dist-test"})

      # All orgs have score 0 by default -> all should be F
      {:ok, _org1} = PrismaticPerimeter.add_organization(tenant.id, %{domain: "a.com"})
      {:ok, _org2} = PrismaticPerimeter.add_organization(tenant.id, %{domain: "b.com"})

      {:ok, metrics} = PrismaticPerimeter.dashboard_metrics(tenant.id)

      assert Map.get(metrics.security_ratings, :F) == 2
      assert Map.get(metrics.security_ratings, :A) == 0
      assert Map.get(metrics.security_ratings, :B) == 0
      assert Map.get(metrics.security_ratings, :C) == 0
      assert Map.get(metrics.security_ratings, :D) == 0
    end
  end

  # ==========================================================================
  # Risk Metrics Calculation
  # ==========================================================================

  describe "risk metrics calculation via dashboard_metrics" do
    test "average risk score is 0.0 for empty tenant" do
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{id: "risk-avg-empty"})

      {:ok, metrics} = PrismaticPerimeter.dashboard_metrics(tenant.id)

      assert metrics.risk_metrics.average_score == 0.0
    end

    test "high risk domains count is 0 when no domains exceed threshold" do
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{id: "risk-high-count"})
      # Default risk_score is 0.0, below 0.7 threshold
      {:ok, _org} = PrismaticPerimeter.add_organization(tenant.id, %{domain: "safe.com"})

      {:ok, metrics} = PrismaticPerimeter.dashboard_metrics(tenant.id)

      assert metrics.risk_metrics.high_risk_domains == 0
    end

    test "critical findings are summed across domains" do
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{id: "risk-critical-sum"})
      # Default critical_findings_count is 0
      {:ok, _org1} = PrismaticPerimeter.add_organization(tenant.id, %{domain: "a.com"})
      {:ok, _org2} = PrismaticPerimeter.add_organization(tenant.id, %{domain: "b.com"})

      {:ok, metrics} = PrismaticPerimeter.dashboard_metrics(tenant.id)

      assert metrics.risk_metrics.critical_findings == 0
    end

    test "trend defaults to stable" do
      {:ok, tenant} = PrismaticPerimeter.create_tenant(%{id: "risk-trend-stable"})

      {:ok, metrics} = PrismaticPerimeter.dashboard_metrics(tenant.id)

      assert metrics.risk_metrics.trend == :stable
    end
  end
end
