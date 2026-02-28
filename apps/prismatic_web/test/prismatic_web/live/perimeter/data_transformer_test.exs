defmodule PrismaticWeb.Perimeter.DataTransformerTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Perimeter.DataTransformer

  # ============================================================================
  # transform_attack_surface/1
  # ============================================================================

  describe "transform_attack_surface/1" do
    test "transforms valid surface data" do
      result =
        DataTransformer.transform_attack_surface(
          {:ok,
           %{
             assets: %{
               domains: ["example.com"],
               subdomains: ["api.example.com", "www.example.com"],
               ip_addresses: ["1.2.3.4"],
               certificates: [%{cn: "*.example.com"}],
               services: [%{port: 443}],
               cloud_resources: []
             },
             new_assets_24h: 3,
             changes_detected: 2,
             scan_coverage: 95.5,
             last_scan: ~U[2026-01-01 00:00:00Z]
           }}
        )

      assert result.total_assets == 6
      assert result.monitored_assets == 6
      assert result.new_assets_24h == 3
      assert result.changes_detected == 2
      assert result.scan_coverage == 95.5
      assert result.last_scan == ~U[2026-01-01 00:00:00Z]
    end

    test "returns default on error" do
      result = DataTransformer.transform_attack_surface({:error, :timeout})
      assert result.total_assets == 0
      assert result.monitored_assets == 0
    end

    test "returns default on unexpected input" do
      result = DataTransformer.transform_attack_surface(:unexpected)
      assert result.total_assets == 0
    end
  end

  # ============================================================================
  # transform_risk_score/1
  # ============================================================================

  describe "transform_risk_score/1" do
    test "transforms valid assessment data" do
      result =
        DataTransformer.transform_risk_score(
          {:ok,
           %{
             score: 0.35,
             level: :medium,
             trend: :improving,
             trend_data: [
               %{score: 0.35},
               %{score: 0.42}
             ],
             factors: [
               %{name: :network_security, score: 0.30},
               %{name: :application_security, score: 0.40}
             ]
           }}
        )

      assert result.overall_score == 0.35
      assert result.level == :medium
      assert result.trend == :improving
      assert result.components.network_security == 0.30
      assert result.components.application_security == 0.40
    end

    test "returns default on error" do
      result = DataTransformer.transform_risk_score({:error, :not_found})
      assert result.overall_score == 0.0
      assert result.level == :unknown
    end
  end

  # ============================================================================
  # transform_security_rating/1
  # ============================================================================

  describe "transform_security_rating/1" do
    test "transforms valid rating data" do
      result =
        DataTransformer.transform_security_rating(
          {:ok,
           %{
             grade: :A,
             score: 870,
             industry_percentile: 95
           }}
        )

      assert result.grade == :A
      assert result.score == 870
      assert result.industry_percentile == 95
      assert result.peer_comparison == :above_average
    end

    test "maps percentile to peer comparison correctly" do
      above = DataTransformer.transform_security_rating({:ok, %{grade: :A, score: 900, industry_percentile: 80}})
      assert above.peer_comparison == :above_average

      average = DataTransformer.transform_security_rating({:ok, %{grade: :B, score: 750, industry_percentile: 60}})
      assert average.peer_comparison == :average

      below = DataTransformer.transform_security_rating({:ok, %{grade: :C, score: 650, industry_percentile: 30}})
      assert below.peer_comparison == :below_average

      poor = DataTransformer.transform_security_rating({:ok, %{grade: :D, score: 500, industry_percentile: 10}})
      assert poor.peer_comparison == :poor
    end

    test "returns default on error" do
      result = DataTransformer.transform_security_rating({:error, :timeout})
      assert result.grade == :C
      assert result.score == 0
    end
  end

  # ============================================================================
  # transform_findings/1
  # ============================================================================

  describe "transform_findings/1" do
    test "transforms evidence into findings" do
      now = DateTime.utc_now()

      result =
        DataTransformer.transform_findings(
          {:ok,
           %{
             evidence: [
               %{
                 id: "e-001",
                 severity: :critical,
                 finding: "Exposed Admin Panel",
                 source: :shodan_scan,
                 timestamp: now,
                 corroborating_sources: [:manual_verification]
               }
             ]
           }}
        )

      assert length(result) == 1
      [finding] = result
      assert finding.id == "e-001"
      assert finding.severity == :critical
      assert finding.title == "Exposed Admin Panel"
      assert finding.evidence_chain == ["manual_verification"]
    end

    test "returns empty list on error" do
      assert DataTransformer.transform_findings({:error, :timeout}) == []
    end
  end

  # ============================================================================
  # transform_compliance/1
  # ============================================================================

  describe "transform_compliance/1" do
    test "transforms compliance assessment" do
      result =
        DataTransformer.transform_compliance(
          {:ok,
           %{
             frameworks: [
               %{
                 framework_id: :nis2,
                 status: :partial,
                 score: 0.68,
                 requirements: [
                   %{status: :compliant},
                   %{status: :partial},
                   %{status: :non_compliant}
                 ],
                 critical_gaps: ["Gap 1"]
               },
               %{
                 framework_id: :zkb_264_2025,
                 status: :compliant,
                 score: 0.92,
                 requirements: [
                   %{status: :compliant},
                   %{status: :compliant}
                 ],
                 critical_gaps: []
               }
             ]
           }}
        )

      assert result.nis2.compliant == false
      assert result.nis2.score == 68
      assert result.nis2.requirements_met == 1
      assert result.nis2.requirements_total == 3
      assert result.nis2.critical_gaps == 1

      assert result.zkb_264_2025.compliant == true
      assert result.zkb_264_2025.score == 92
      assert result.zkb_264_2025.requirements_met == 2
      assert result.zkb_264_2025.requirements_total == 2
    end

    test "returns default on error" do
      result = DataTransformer.transform_compliance({:error, :timeout})
      assert result.nis2.compliant == false
      assert result.nis2.score == 0
    end
  end

  # ============================================================================
  # transform_assets_summary/1
  # ============================================================================

  describe "transform_assets_summary/1" do
    test "transforms surface data into asset counts" do
      result =
        DataTransformer.transform_assets_summary(
          {:ok,
           %{
             assets: %{
               domains: ["a.com", "b.com"],
               subdomains: ["api.a.com"],
               ip_addresses: ["1.1.1.1", "2.2.2.2"],
               certificates: [%{}],
               cloud_resources: [],
               services: [%{}, %{}, %{}]
             }
           }}
        )

      assert result.domains == 2
      assert result.subdomains == 1
      assert result.ip_addresses == 2
      assert result.ssl_certificates == 1
      assert result.cloud_resources == 0
      assert result.exposed_services == 3
    end

    test "returns zeroes on error" do
      result = DataTransformer.transform_assets_summary({:error, :crash})
      assert result.domains == 0
      assert result.subdomains == 0
    end
  end

  # ============================================================================
  # transform_active_threats/1
  # ============================================================================

  describe "transform_active_threats/1" do
    test "transforms correlations into threats" do
      now = DateTime.utc_now()

      result =
        DataTransformer.transform_active_threats(
          {:ok,
           %{
             correlations: [
               %{
                 id: "c-001",
                 type: :malware,
                 severity: :critical,
                 description: "Malicious IP",
                 source: :alienvault,
                 timestamp: now,
                 blocked: true
               }
             ]
           }}
        )

      assert length(result) == 1
      [threat] = result
      assert threat.id == "c-001"
      assert threat.type == :malware
      assert threat.blocked == true
    end

    test "returns empty list on error" do
      assert DataTransformer.transform_active_threats({:error, :timeout}) == []
    end
  end

  # ============================================================================
  # default_for/1
  # ============================================================================

  describe "default_for/1" do
    test "returns proper defaults for all known keys" do
      assert %{total_assets: 0} = DataTransformer.default_for(:attack_surface)
      assert %{overall_score: 0.0} = DataTransformer.default_for(:risk_score)
      assert %{grade: :C} = DataTransformer.default_for(:security_rating)
      assert [] = DataTransformer.default_for(:findings)
      assert %{nis2: _} = DataTransformer.default_for(:compliance)
      assert %{domains: 0} = DataTransformer.default_for(:assets_summary)
      assert [] = DataTransformer.default_for(:active_threats)
      assert %{nis2: _} = DataTransformer.default_for(:compliance_details)
      assert [] = DataTransformer.default_for(:risk_trend)
      assert [] = DataTransformer.default_for(:recent_discoveries)
    end

    test "returns empty map for unknown keys" do
      assert %{} = DataTransformer.default_for(:unknown_key)
    end
  end
end
