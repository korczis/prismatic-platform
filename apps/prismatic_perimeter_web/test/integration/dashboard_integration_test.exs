defmodule PrismaticPerimeterWeb.Integration.DashboardTest do
  @moduledoc """
  Integration tests for the MVP Dashboard.
  Tests dashboard generation and API functionality.
  """
  use ExUnit.Case, async: false

  alias PrismaticPerimeterWeb.Dashboard.MVPDashboard
  alias PrismaticPerimeterWeb.DashboardAPI

  @test_domain "test.example.com"

  describe "Dashboard Generation" do
    test "generates complete dashboard structure" do
      # Generate dashboard
      {:ok, dashboard} = MVPDashboard.generate_dashboard(@test_domain)

      # Verify structure
      assert Map.has_key?(dashboard, :summary)
      assert Map.has_key?(dashboard, :attack_surface)
      assert Map.has_key?(dashboard, :risk_assessment)
      assert Map.has_key?(dashboard, :security_rating)
      assert Map.has_key?(dashboard, :threat_intelligence)
      assert Map.has_key?(dashboard, :compliance)
      assert Map.has_key?(dashboard, :monitoring)
      assert Map.has_key?(dashboard, :recent_changes)
      assert Map.has_key?(dashboard, :recommendations)
    end

    test "generates valid summary metrics" do
      {:ok, dashboard} = MVPDashboard.generate_dashboard(@test_domain)

      summary = dashboard.summary
      assert is_integer(summary.total_assets)
      assert is_integer(summary.critical_risks)
      assert summary.security_grade in [:A, :B, :C, :D, :F]
      assert is_float(summary.compliance_score)
      assert is_integer(summary.active_threats)
      assert is_integer(summary.monitored_domains)
    end

    test "generates risk assessment with proper fields" do
      {:ok, dashboard} = MVPDashboard.generate_dashboard(@test_domain)

      risk = dashboard.risk_assessment
      assert is_float(risk.overall_score)
      assert risk.overall_score >= 0 and risk.overall_score <= 1
      assert risk.risk_level in [:minimal, :low, :medium, :high, :critical]
      assert risk.trend in [:improving, :stable, :worsening]
      assert is_list(risk.top_risks)
      assert is_map(risk.risk_distribution)
    end

    test "generates security rating with valid grades" do
      {:ok, dashboard} = MVPDashboard.generate_dashboard(@test_domain)

      rating = dashboard.security_rating
      assert rating.grade in [:A, :B, :C, :D, :F]
      assert is_integer(rating.score)
      assert rating.score >= 300 and rating.score <= 900
      assert is_integer(rating.industry_percentile)
      assert rating.industry_percentile >= 0 and rating.industry_percentile <= 100
    end

    test "generates compliance assessment" do
      {:ok, dashboard} = MVPDashboard.generate_dashboard(@test_domain)

      compliance = dashboard.compliance

      # NIS2
      assert is_boolean(compliance.nis2.compliant)
      assert is_float(compliance.nis2.score)
      assert is_integer(compliance.nis2.gaps)

      # ZKB
      assert is_boolean(compliance.zkb_264_2025.compliant)
      assert is_float(compliance.zkb_264_2025.score)
      assert is_integer(compliance.zkb_264_2025.gaps)

      # Overall
      assert is_float(compliance.overall_compliance)
      assert is_list(compliance.critical_gaps)
    end

    test "generates recommendations list" do
      {:ok, dashboard} = MVPDashboard.generate_dashboard(@test_domain)

      assert is_list(dashboard.recommendations)
      assert length(dashboard.recommendations) <= 10

      Enum.each(dashboard.recommendations, fn rec ->
        assert rec.priority in [:critical, :high, :medium, :low]
        assert rec.category in [:security, :compliance, :operational]
        assert is_binary(rec.title)
        assert is_binary(rec.description)
        assert is_binary(rec.impact)
        assert rec.effort in [:minimal, :low, :medium, :high]
      end)
    end

    test "exports dashboard as JSON" do
      {:ok, dashboard} = MVPDashboard.generate_dashboard(@test_domain)
      {:ok, json} = MVPDashboard.export_dashboard(dashboard, :json)

      assert is_binary(json)

      # Verify JSON is valid
      assert {:ok, _decoded} = Jason.decode(json)
    end

    test "exports dashboard as CSV" do
      {:ok, dashboard} = MVPDashboard.generate_dashboard(@test_domain)
      {:ok, csv} = MVPDashboard.export_dashboard(dashboard, :csv)

      assert is_binary(csv)
      assert String.contains?(csv, "Metric,Value")
      assert String.contains?(csv, "Total Assets")
      assert String.contains?(csv, "Security Grade")
    end

    test "generates real-time snapshot" do
      {:ok, snapshot} = MVPDashboard.real_time_snapshot(@test_domain)

      assert Map.has_key?(snapshot, :timestamp)
      assert Map.has_key?(snapshot, :critical_metrics)
      assert Map.has_key?(snapshot, :requires_attention)

      metrics = snapshot.critical_metrics
      assert is_integer(metrics.assets_at_risk)
      assert metrics.current_grade in [:A, :B, :C, :D, :F]
      assert is_float(metrics.risk_score)
      assert is_integer(metrics.active_threats)
      assert is_integer(metrics.recent_alerts)
    end
  end

  describe "Dashboard API" do
    test "gets full dashboard via API" do
      {:ok, dashboard} = DashboardAPI.get_dashboard(@test_domain)

      assert Map.has_key?(dashboard, :summary)
      assert Map.has_key?(dashboard, :attack_surface)
      assert Map.has_key?(dashboard, :risk_assessment)
      assert Map.has_key?(dashboard, :recommendations)
    end

    test "gets dashboard in JSON format" do
      {:ok, json} = DashboardAPI.get_dashboard(@test_domain, format: :json)

      assert is_binary(json)
      assert {:ok, _} = Jason.decode(json)
    end

    test "gets dashboard in CSV format" do
      {:ok, csv} = DashboardAPI.get_dashboard(@test_domain, format: :csv)

      assert is_binary(csv)
      assert String.contains?(csv, "Metric,Value")
    end

    test "gets summary metrics only" do
      {:ok, summary} = DashboardAPI.get_summary(@test_domain)

      assert is_map(summary)
      assert Map.has_key?(summary, :total_assets)
      assert Map.has_key?(summary, :security_grade)
      assert Map.has_key?(summary, :compliance_score)
    end

    test "gets snapshot via API" do
      {:ok, snapshot} = DashboardAPI.get_snapshot(@test_domain)

      assert Map.has_key?(snapshot, :timestamp)
      assert Map.has_key?(snapshot, :critical_metrics)
      assert Map.has_key?(snapshot, :requires_attention)
    end

    test "gets recommendations via API" do
      {:ok, recommendations} = DashboardAPI.get_recommendations(@test_domain)

      assert is_list(recommendations)
      assert length(recommendations) <= 10

      if length(recommendations) > 0 do
        rec = hd(recommendations)
        assert rec.priority in [:critical, :high, :medium, :low]
        assert is_binary(rec.title)
      end
    end

    test "limits recommendations count" do
      {:ok, recommendations} = DashboardAPI.get_recommendations(@test_domain, limit: 5)

      assert is_list(recommendations)
      assert length(recommendations) <= 5
    end

    test "exports via API in JSON" do
      {:ok, json} = DashboardAPI.export(@test_domain, :json)

      assert is_binary(json)
      {:ok, decoded} = Jason.decode(json)
      assert Map.has_key?(decoded, "summary")
    end

    test "exports via API in CSV" do
      {:ok, csv} = DashboardAPI.export(@test_domain, :csv)

      assert is_binary(csv)
      assert String.contains?(csv, "Metric,Value")
    end

    test "handles invalid format gracefully" do
      result = DashboardAPI.get_dashboard(@test_domain, format: :invalid)
      assert {:error, :invalid_format} = result
    end
  end

  describe "Performance" do
    test "generates dashboard within 5 seconds" do
      start = System.monotonic_time(:millisecond)
      {:ok, _dashboard} = MVPDashboard.generate_dashboard(@test_domain)
      elapsed = System.monotonic_time(:millisecond) - start

      assert elapsed < 5000, "Dashboard generation took #{elapsed}ms"
    end

    test "generates snapshot within 3 seconds" do
      start = System.monotonic_time(:millisecond)
      {:ok, _snapshot} = MVPDashboard.real_time_snapshot(@test_domain)
      elapsed = System.monotonic_time(:millisecond) - start

      assert elapsed < 3000, "Snapshot generation took #{elapsed}ms"
    end
  end
end
