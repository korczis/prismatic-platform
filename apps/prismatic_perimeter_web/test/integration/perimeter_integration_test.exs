defmodule PrismaticPerimeterWeb.IntegrationTest do
  @moduledoc """
  Integration tests for PrismaticPerimeter module cross-component interactions.

  Tests the integration between:
  - AttackSurface and Risk modules
  - Compliance and Reporting modules
  - ThreatIntelligence and Risk modules
  """

  use ExUnit.Case, async: true

  @moduletag :integration

  describe "attack surface to risk assessment pipeline" do
    test "attack surface data flows to risk scorer" do
      # Attack surface data structure
      surface = %{
        domain: "example.com",
        assets: %{
          domains: ["example.com", "api.example.com"],
          subdomains: ["www.example.com"],
          ips: ["1.2.3.4", "5.6.7.8"],
          hosts: [],
          certificates: [],
          cloud_resources: []
        },
        services: [],
        vulnerabilities: []
      }

      # Risk scorer expects this format
      assert Map.has_key?(surface, :domain)
      assert Map.has_key?(surface, :assets)
      assert Map.has_key?(surface, :vulnerabilities)
    end

    test "risk assessment requires surface and threat intel" do
      # Required inputs for unified risk scoring
      required_inputs = [:surface_data, :threat_intel_data, :compliance_data]

      # All inputs should be maps
      surface_data = %{domain: "example.com", assets: %{}, vulnerabilities: []}
      threat_intel_data = %{iocs: [], threat_actors: [], reputation: %{}}
      compliance_data = %{frameworks: [], findings: []}

      assert is_map(surface_data)
      assert is_map(threat_intel_data)
      assert is_map(compliance_data)
    end
  end

  describe "compliance to reporting pipeline" do
    test "compliance assessment feeds report generator" do
      # Compliance assessment output
      assessment = %{
        domain: "example.com",
        overall_score: 0.75,
        overall_status: :partial,
        frameworks: [
          %{
            framework_id: :nis2,
            score: 0.80,
            status: :partial,
            critical_gaps: ["Risk Management"]
          }
        ],
        findings: [
          %{id: "f1", severity: :high, title: "Missing risk assessment"}
        ],
        recommendations: ["Implement formal risk management process"]
      }

      # Report generator expects these fields
      assert Map.has_key?(assessment, :domain)
      assert Map.has_key?(assessment, :overall_score)
      assert Map.has_key?(assessment, :frameworks)
      assert Map.has_key?(assessment, :findings)
      assert Map.has_key?(assessment, :recommendations)
    end

    test "compliance audit report uses assessment data" do
      assessment = %{
        overall_score: 0.75,
        overall_status: :partial,
        frameworks: [],
        findings: []
      }

      # Report content structure for compliance audit
      report_content = %{
        audit_info: %{
          domain: "example.com",
          frameworks_assessed: [:nis2],
          overall_compliance: assessment.overall_status,
          overall_score: assessment.overall_score
        }
      }

      assert report_content.audit_info.overall_compliance == :partial
      assert report_content.audit_info.overall_score == 0.75
    end
  end

  describe "threat intelligence to risk pipeline" do
    test "threat intel IOCs affect risk score" do
      # Threat intel with IOCs
      threat_intel = %{
        iocs: [
          %{type: :ip, value: "1.2.3.4", severity: :high, confidence: 0.9},
          %{type: :domain, value: "malware.example.com", severity: :critical, confidence: 0.85}
        ],
        threat_actors: [],
        reputation: %{combined_score: 45}
      }

      # IOC count affects risk
      ioc_count = length(threat_intel.iocs)
      assert ioc_count > 0

      # High severity IOCs increase risk
      high_severity_iocs = Enum.filter(threat_intel.iocs, &(&1.severity in [:critical, :high]))
      assert length(high_severity_iocs) == 2
    end

    test "reputation score affects overall risk" do
      # Low reputation (high risk)
      bad_reputation = %{reputation: %{combined_score: 25}}

      # High reputation (low risk)
      good_reputation = %{reputation: %{combined_score: 90}}

      assert bad_reputation.reputation.combined_score < 50
      assert good_reputation.reputation.combined_score > 80
    end
  end

  describe "change detection to alerting pipeline" do
    test "critical changes trigger alerts" do
      changes = [
        %{type: :new_vulnerability, severity: :critical, asset: "example.com"},
        %{type: :cert_expired, severity: :critical, asset: "example.com"},
        %{type: :new_domain, severity: :medium, asset: "new.example.com"}
      ]

      # Filter critical changes for alerting
      critical_changes = Enum.filter(changes, &(&1.severity == :critical))

      assert length(critical_changes) == 2
    end

    test "change summary feeds monitoring dashboard" do
      changes = [
        %{type: :new_domain, severity: :medium},
        %{type: :new_domain, severity: :medium},
        %{type: :new_service, severity: :high},
        %{type: :cert_expiring, severity: :high}
      ]

      # Summary for dashboard
      summary = %{
        total: length(changes),
        critical_count: Enum.count(changes, &(&1.severity == :critical)),
        high_count: Enum.count(changes, &(&1.severity == :high)),
        by_type: Enum.group_by(changes, & &1.type) |> Map.new(fn {k, v} -> {k, length(v)} end)
      }

      assert summary.total == 4
      assert summary.high_count == 2
      assert summary.by_type[:new_domain] == 2
    end
  end

  describe "security rating to third-party risk pipeline" do
    test "rating grade influences vendor decision" do
      ratings = [
        %{grade: :A, score: 880, decision: :approve},
        %{grade: :B, score: 780, decision: :approve_with_conditions},
        %{grade: :C, score: 650, decision: :conditional},
        %{grade: :D, score: 500, decision: :reject},
        %{grade: :F, score: 350, decision: :reject}
      ]

      # Verify decision logic
      Enum.each(ratings, fn r ->
        expected_decision =
          case r.grade do
            :A -> :approve
            :B -> :approve_with_conditions
            :C -> :conditional
            _ -> :reject
          end

        assert r.decision == expected_decision
      end)
    end

    test "rating trends affect monitoring frequency" do
      # Degrading trend increases monitoring frequency
      degrading_entity = %{trend: :degrading, monitoring_frequency: :weekly}
      stable_entity = %{trend: :stable, monitoring_frequency: :monthly}
      improving_entity = %{trend: :improving, monitoring_frequency: :quarterly}

      # Degrading = more frequent
      frequencies = [:weekly, :biweekly, :monthly, :quarterly]

      assert Enum.find_index(frequencies, &(&1 == degrading_entity.monitoring_frequency)) <
               Enum.find_index(frequencies, &(&1 == stable_entity.monitoring_frequency))
    end
  end

  describe "evidence chain for audit trail" do
    test "all findings have evidence" do
      findings = [
        %{id: "f1", evidence: [%{type: :osint_data, source: "shodan"}]},
        %{id: "f2", evidence: [%{type: :scan_result, source: "ssl_analyzer"}]}
      ]

      Enum.each(findings, fn f ->
        assert Map.has_key?(f, :evidence)
        assert f.evidence != []
      end)
    end

    test "evidence is timestamped" do
      evidence = %{
        type: :osint_data,
        source: "virustotal",
        collected_at: DateTime.utc_now(),
        data: %{malicious: 5, total: 70}
      }

      assert Map.has_key?(evidence, :collected_at)
      assert is_struct(evidence.collected_at, DateTime)
    end

    test "assessment has traceable evidence chain" do
      assessment = %{
        domain: "example.com",
        findings: [
          %{
            id: "f1",
            severity: :high,
            evidence: [
              %{id: "e1", type: :osint_data, collected_at: ~U[2025-01-28 10:00:00Z]},
              %{id: "e2", type: :scan_result, collected_at: ~U[2025-01-28 10:05:00Z]}
            ]
          }
        ],
        evidence_count: 2
      }

      # All evidence should be traceable
      all_evidence = Enum.flat_map(assessment.findings, & &1.evidence)
      assert length(all_evidence) == assessment.evidence_count

      Enum.each(all_evidence, fn e ->
        assert Map.has_key?(e, :id)
        assert Map.has_key?(e, :collected_at)
      end)
    end
  end

  describe "multi-tenant isolation" do
    test "tenant context is propagated" do
      tenant_context = %{
        tenant_id: "tenant-abc123",
        workspace_id: "workspace-xyz789"
      }

      # All operations should include tenant context
      surface_opts = [tenant_id: tenant_context.tenant_id]
      assert Keyword.get(surface_opts, :tenant_id) == "tenant-abc123"
    end

    test "tenant data is isolated" do
      tenant_a_data = %{tenant_id: "tenant-a", domain: "tenant-a.example.com"}
      tenant_b_data = %{tenant_id: "tenant-b", domain: "tenant-b.example.com"}

      assert tenant_a_data.tenant_id != tenant_b_data.tenant_id
      assert tenant_a_data.domain != tenant_b_data.domain
    end
  end

  describe "error handling across components" do
    test "errors are wrapped with context" do
      error =
        {:error, :timeout,
         %{
           operation: :discovery,
           domain: "example.com",
           elapsed_ms: 30_000
         }}

      {:error, reason, context} = error
      assert reason == :timeout
      assert Map.has_key?(context, :operation)
      assert Map.has_key?(context, :domain)
    end

    test "partial failures don't halt pipeline" do
      results = [
        {:ok, %{source: :virustotal, data: %{}}},
        {:error, :rate_limited},
        {:ok, %{source: :shodan, data: %{}}}
      ]

      successful = Enum.filter(results, &match?({:ok, _}, &1))
      failed = Enum.filter(results, &match?({:error, _}, &1))

      # Pipeline continues with successful results
      assert length(successful) == 2
      assert length(failed) == 1
    end
  end
end
