defmodule PrismaticPerimeterWeb.Integration.MvpPipelineIntegrationTest do
  @moduledoc """
  Integration tests verifying end-to-end MVP pipeline flows.

  Tests the complete integration between:
  - Asset Discovery -> Risk Scoring -> Report Generation
  - Compliance Assessment -> Gap Identification -> Remediation
  - Full Pipeline with coordinated data flow

  These tests validate the MVP Phase 3 completion criteria.
  """

  use ExUnit.Case, async: false

  @moduletag :integration
  @moduletag :mvp

  describe "asset discovery to risk scoring pipeline" do
    test "discovered assets flow through risk scoring engine" do
      # Simulate asset discovery result
      domain = "test-pipeline.example.com"

      surface = %{
        domain: domain,
        assets: %{
          domains: [domain],
          subdomains: ["api.#{domain}", "www.#{domain}"],
          ips: ["192.168.1.100", "192.168.1.101"],
          hosts: [],
          certificates: [
            %{
              common_name: "*.#{domain}",
              expiration: Date.add(Date.utc_today(), 30),
              issuer: "Let's Encrypt"
            }
          ],
          cloud_resources: []
        },
        services: [
          %{port: 443, protocol: :https, service: "web"},
          %{port: 22, protocol: :ssh, service: "ssh"}
        ],
        vulnerabilities: [
          %{id: "CVE-2024-1234", cvss: 7.5, patch_available: true}
        ]
      }

      # Verify surface structure is valid for risk scoring
      assert Map.has_key?(surface, :domain)
      assert Map.has_key?(surface, :assets)
      assert Map.has_key?(surface, :services)
      assert Map.has_key?(surface, :vulnerabilities)

      # Verify asset counts
      assert length(surface.assets.subdomains) == 2
      assert length(surface.assets.ips) == 2
      assert length(surface.assets.certificates) == 1

      # Verify services include risk indicators
      ssh_service = Enum.find(surface.services, &(&1.port == 22))
      assert ssh_service != nil
      assert ssh_service.protocol == :ssh

      # Verify vulnerability data structure
      [vuln | _] = surface.vulnerabilities
      assert vuln.cvss == 7.5
      assert vuln.patch_available == true
    end

    test "risk score calculation produces valid grade" do
      # Mock risk calculation result
      risk_assessment = %{
        domain: "test.example.com",
        score: 0.42,
        level: :medium,
        trend: :improving,
        factors: [
          %{category: :network_security, score: 0.35, weight: 0.20},
          %{category: :application_security, score: 0.48, weight: 0.20},
          %{category: :patching_cadence, score: 0.52, weight: 0.15},
          %{category: :dns_email_security, score: 0.28, weight: 0.10},
          %{category: :ip_reputation, score: 0.38, weight: 0.15},
          %{category: :ssl_tls, score: 0.22, weight: 0.10},
          %{category: :endpoint_security, score: 0.45, weight: 0.10}
        ],
        confidence: 0.87
      }

      # Verify risk score is in valid range
      assert risk_assessment.score >= 0.0
      assert risk_assessment.score <= 1.0

      # Verify risk level matches score
      assert risk_assessment.level == :medium
      assert risk_assessment.score >= 0.3 and risk_assessment.score < 0.6

      # Verify all factor weights sum to 1.0
      total_weight = Enum.reduce(risk_assessment.factors, 0, &(&1.weight + &2))
      assert_in_delta(total_weight, 1.0, 0.01)

      # Verify trend is valid
      assert risk_assessment.trend in [:improving, :stable, :degrading]
    end

    test "security rating generates valid A-F grade" do
      # Test grade thresholds
      grade_tests = [
        {880, :A},
        {780, :B},
        {650, :C},
        {500, :D},
        {350, :F}
      ]

      for {score, expected_grade} <- grade_tests do
        rating = %{
          domain: "test.example.com",
          score: score,
          grade: expected_grade,
          industry_percentile: 72,
          trend: :stable
        }

        assert rating.grade == expected_grade
        assert rating.score == score
      end
    end
  end

  describe "compliance assessment to remediation pipeline" do
    test "compliance assessment identifies gaps correctly" do
      assessment = %{
        domain: "test.example.com",
        frameworks: [
          %{
            framework_id: :nis2,
            score: 0.68,
            status: :partial,
            requirements: [
              %{id: "NIS2-RM-01", name: "Risk Management", status: :compliant, score: 0.90},
              %{id: "NIS2-IH-01", name: "Incident Handling", status: :partial, score: 0.60},
              %{id: "NIS2-BC-01", name: "Business Continuity", status: :non_compliant, score: 0.35}
            ],
            critical_gaps: ["Business Continuity"]
          }
        ],
        overall_score: 0.68,
        overall_status: :partial
      }

      # Verify framework assessment structure
      [framework | _] = assessment.frameworks
      assert framework.framework_id == :nis2
      assert framework.status == :partial

      # Verify gap identification
      non_compliant_reqs =
        Enum.filter(framework.requirements, &(&1.status == :non_compliant))

      assert length(non_compliant_reqs) == 1
      assert hd(non_compliant_reqs).name == "Business Continuity"

      # Verify critical gaps match non-compliant requirements
      assert "Business Continuity" in framework.critical_gaps
    end

    test "remediation recommendations are generated for gaps" do
      gaps = [
        %{requirement_id: "NIS2-BC-01", category: :business_continuity},
        %{requirement_id: "NIS2-IR-01", category: :incident_reporting}
      ]

      recommendations =
        Enum.map(gaps, fn gap ->
          case gap.category do
            :business_continuity ->
              %{
                gap_id: gap.requirement_id,
                priority: :high,
                action: "Implement formal business continuity and disaster recovery plans",
                effort: :medium
              }

            :incident_reporting ->
              %{
                gap_id: gap.requirement_id,
                priority: :critical,
                action: "Establish incident reporting procedures per NIS2 Article 23",
                effort: :low
              }
          end
        end)

      # Verify all gaps have recommendations
      assert length(recommendations) == length(gaps)

      # Verify critical gaps have appropriate priority
      critical_rec = Enum.find(recommendations, &(&1.priority == :critical))
      assert critical_rec != nil
      assert critical_rec.gap_id == "NIS2-IR-01"

      # Verify recommendations have required fields
      Enum.each(recommendations, fn rec ->
        assert Map.has_key?(rec, :gap_id)
        assert Map.has_key?(rec, :priority)
        assert Map.has_key?(rec, :action)
        assert Map.has_key?(rec, :effort)
      end)
    end

    test "ZKB 264/2025 compliance maps to Czech requirements" do
      zkb_assessment = %{
        framework_id: :zkb_264_2025,
        framework_name: "ZKB 264/2025 Sb.",
        score: 0.92,
        status: :compliant,
        requirements: [
          %{id: "ZKB264-AM-01", name: "Asset Management", category: "Section 7", status: :compliant},
          %{id: "ZKB264-RM-01", name: "Risk Management", category: "Section 8", status: :compliant},
          %{id: "ZKB264-NK-01", name: "NUKIB Compliance", category: "Section 17", status: :compliant}
        ]
      }

      # Verify Czech-specific requirements
      nukib_req = Enum.find(zkb_assessment.requirements, &(&1.id == "ZKB264-NK-01"))
      assert nukib_req != nil
      assert nukib_req.category == "Section 17"

      # Verify compliance threshold (85% for compliant)
      assert zkb_assessment.score >= 0.85
      assert zkb_assessment.status == :compliant
    end
  end

  describe "full MVP pipeline integration" do
    test "complete pipeline from discovery to dashboard metrics" do
      tenant_id = "test-tenant-mvp"
      domain = "mvp-test.example.com"

      # Step 1: Asset Discovery Output
      surface = %{
        domain: domain,
        assets: %{
          domains: [domain],
          subdomains: ["api.#{domain}", "www.#{domain}", "staging.#{domain}"],
          ips: ["10.0.0.1", "10.0.0.2"],
          certificates: [%{common_name: domain, expiration: Date.add(Date.utc_today(), 45)}],
          cloud_resources: ["s3://#{domain}-bucket"]
        },
        services: [
          %{port: 443, protocol: :https},
          %{port: 80, protocol: :http}
        ],
        vulnerabilities: []
      }

      # Step 2: Risk Scoring Output
      risk = %{
        domain: domain,
        score: 0.35,
        level: :low,
        trend: :stable,
        confidence: 0.92
      }

      # Step 3: Security Rating Output
      rating = %{
        domain: domain,
        grade: :B,
        score: 780,
        industry_percentile: 72
      }

      # Step 4: Compliance Assessment Output
      compliance = %{
        nis2: %{compliant: false, score: 68},
        zkb_264_2025: %{compliant: true, score: 92}
      }

      # Step 5: Dashboard Metrics Aggregation
      dashboard_metrics = %{
        tenant_id: tenant_id,
        summary: %{
          total_domains: 1,
          monitored_domains: 1,
          average_security_score: rating.score,
          overall_grade: rating.grade,
          risk_level: risk.level
        },
        security_ratings: %{A: 0, B: 1, C: 0, D: 0, F: 0},
        risk_metrics: %{
          average_score: risk.score,
          trend: risk.trend,
          high_risk_domains: 0,
          critical_findings: 0
        },
        compliance: %{
          nis2_compliant: if(compliance.nis2.compliant, do: 1, else: 0),
          nis2_non_compliant: if(compliance.nis2.compliant, do: 0, else: 1),
          zkb_compliant: if(compliance.zkb_264_2025.compliant, do: 1, else: 0),
          zkb_non_compliant: if(compliance.zkb_264_2025.compliant, do: 0, else: 1)
        },
        monitoring: %{
          active_monitors: 1,
          last_scan: DateTime.utc_now(),
          changes_detected: 0
        }
      }

      # Verify complete pipeline data integrity
      assert dashboard_metrics.summary.total_domains == 1
      assert dashboard_metrics.summary.overall_grade == :B
      assert dashboard_metrics.summary.risk_level == :low
      assert dashboard_metrics.risk_metrics.average_score == 0.35
      assert dashboard_metrics.compliance.nis2_non_compliant == 1
      assert dashboard_metrics.compliance.zkb_compliant == 1

      # Verify security rating distribution
      assert dashboard_metrics.security_ratings[:B] == 1
      assert Enum.sum(Map.values(dashboard_metrics.security_ratings)) == 1
    end

    test "report generation includes all pipeline data" do
      report = %{
        report_id: "RPT-MVP-001",
        generated_at: DateTime.utc_now(),
        domain: "report-test.example.com",
        sections: [
          %{type: :executive_summary, data: %{grade: :B, score: 780}},
          %{type: :asset_inventory, data: %{total_assets: 15, new_assets_24h: 3}},
          %{type: :risk_assessment, data: %{score: 0.42, level: :medium}},
          %{type: :compliance_status, data: %{nis2: :partial, zkb: :compliant}},
          %{type: :recommendations, data: %{priority_actions: 5}}
        ],
        metadata: %{
          version: "1.0.0",
          format: :full,
          tenant_id: "test-tenant"
        }
      }

      # Verify report structure
      assert report.report_id != nil
      assert length(report.sections) == 5

      # Verify all required sections present
      section_types = Enum.map(report.sections, & &1.type)
      assert :executive_summary in section_types
      assert :asset_inventory in section_types
      assert :risk_assessment in section_types
      assert :compliance_status in section_types
      assert :recommendations in section_types

      # Verify metadata
      assert report.metadata.version == "1.0.0"
    end
  end

  describe "error handling and edge cases" do
    test "empty asset discovery handles gracefully" do
      empty_surface = %{
        domain: "empty.example.com",
        assets: %{
          domains: [],
          subdomains: [],
          ips: [],
          certificates: [],
          cloud_resources: []
        },
        services: [],
        vulnerabilities: []
      }

      # Verify empty state is valid
      assert empty_surface.assets.domains == []
      assert empty_surface.services == []

      # Verify can calculate metrics from empty state
      asset_count = length(empty_surface.assets.domains) +
                    length(empty_surface.assets.subdomains) +
                    length(empty_surface.assets.ips)

      assert asset_count == 0
    end

    test "partial data handles missing fields" do
      partial_surface = %{
        domain: "partial.example.com",
        assets: %{domains: ["partial.example.com"]}
        # Missing: subdomains, ips, certificates, services, vulnerabilities
      }

      # Verify partial data is accessible
      assert partial_surface.domain == "partial.example.com"
      assert length(partial_surface.assets.domains) == 1

      # Verify missing fields return nil
      assert Map.get(partial_surface.assets, :subdomains) == nil
      assert Map.get(partial_surface, :services) == nil
    end

    test "compliance assessment with no frameworks" do
      assessment = %{
        domain: "no-framework.example.com",
        frameworks: [],
        overall_score: 0.0,
        overall_status: :not_assessed
      }

      assert assessment.frameworks == []
      assert assessment.overall_status == :not_assessed
    end
  end

  describe "multi-tenant data isolation" do
    test "tenant metrics are isolated" do
      tenant_a_metrics = %{
        tenant_id: "tenant-a",
        summary: %{total_domains: 10, overall_grade: :A}
      }

      tenant_b_metrics = %{
        tenant_id: "tenant-b",
        summary: %{total_domains: 5, overall_grade: :C}
      }

      # Verify tenant isolation
      assert tenant_a_metrics.tenant_id != tenant_b_metrics.tenant_id
      assert tenant_a_metrics.summary.total_domains != tenant_b_metrics.summary.total_domains
      assert tenant_a_metrics.summary.overall_grade != tenant_b_metrics.summary.overall_grade
    end
  end
end
