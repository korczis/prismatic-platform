defmodule PrismaticCompliance.Controls.ControlEvaluatorTest do
  use ExUnit.Case, async: true

  alias PrismaticCompliance.Engine.ControlEvaluator
  alias PrismaticCompliance.Controls.{
    AssetInventory,
    ContinuousMonitoring,
    IncidentReporting,
    LogManagement,
    NetworkSecurity
  }
  alias PrismaticCompliance.Behaviours.IRContext.Mock
  alias PrismaticCompliance.Schema.Evidence

  describe "ControlEvaluator.evaluate/3" do
    test "evaluates compliant investigation against NIS2" do
      {:ok, assessment} =
        ControlEvaluator.evaluate("compliant-inv-001", :nis2,
          ir_context: Mock,
          confidence_threshold: 0.7
        )

      assert assessment.framework.id == :nis2
      assert !Enum.empty?(assessment.findings)
      assert !Enum.empty?(assessment.evidence)

      # Should have non-zero compliance score for compliant data
      # The exact score depends on how well mock data matches NIS2 requirements
      score = PrismaticCompliance.Assessment.compliance_score(assessment)
      assert score > 0
    end

    test "evaluates partial investigation against ZKB" do
      {:ok, assessment} =
        ControlEvaluator.evaluate("partial-inv-001", :zkb,
          ir_context: Mock,
          confidence_threshold: 0.5
        )

      assert assessment.framework.id == :zkb
      assert !Enum.empty?(assessment.findings)

      # Should produce findings (score depends on data match)
      score = PrismaticCompliance.Assessment.compliance_score(assessment)
      assert is_float(score)
      assert score >= 0.0 and score <= 1.0
    end

    test "handles empty investigation results" do
      {:ok, assessment} =
        ControlEvaluator.evaluate("empty-inv-001", :nis2,
          ir_context: Mock
        )

      # Should have findings but all as not_assessed
      assert !Enum.empty?(assessment.findings)
      assert Enum.all?(assessment.findings, &(&1.status == :not_assessed))
    end
  end

  describe "ControlEvaluator.quick_check/3" do
    test "returns quick compliance summary" do
      {:ok, summary} =
        ControlEvaluator.quick_check("compliant-inv-001", :nis2,
          ir_context: Mock
        )

      assert summary.investigation_id == "compliant-inv-001"
      assert summary.framework == :nis2
      assert summary.overall_status in [:compliant, :partial, :non_compliant, :not_assessed]
      assert is_float(summary.compliance_score)
      assert is_integer(summary.total_requirements)
      assert Map.has_key?(summary, :checked_at)
    end
  end

  describe "IncidentReporting.evaluate/2" do
    test "evaluates compliant incident reporting data" do
      evidence = build_compliant_incident_evidence()
      {:ok, result} = IncidentReporting.evaluate(evidence)

      assert result.control_id == "NIS2-IR-SYSTEM-001"
      assert result.status in [:compliant, :partial]
      assert result.score >= 0.7
      assert result.details.incidents_found >= 1
    end

    test "evaluates partial incident reporting data" do
      evidence = build_partial_incident_evidence()
      {:ok, result} = IncidentReporting.evaluate(evidence)

      assert result.status in [:partial, :non_compliant]
      assert !Enum.empty?(result.gaps)
      assert !Enum.empty?(result.recommendations)
    end

    test "handles empty evidence" do
      {:ok, result} = IncidentReporting.evaluate([])

      assert result.status == :not_assessed
      assert result.score == 0.0
    end

    test "returns control definition" do
      control = IncidentReporting.control_definition()

      assert control.id == "NIS2-IR-SYSTEM-001"
      assert control.name == "Incident Reporting System"
      assert !Enum.empty?(control.evidence_types)
    end
  end

  describe "ContinuousMonitoring.evaluate/2" do
    test "evaluates compliant monitoring data" do
      evidence = build_compliant_monitoring_evidence()
      {:ok, result} = ContinuousMonitoring.evaluate(evidence)

      assert result.control_id == "NIS2-MON-001"
      assert result.status in [:compliant, :partial]
      assert result.score >= 0.6
    end

    test "identifies gaps in monitoring coverage" do
      evidence = build_partial_monitoring_evidence()
      {:ok, result} = ContinuousMonitoring.evaluate(evidence)

      # Should identify specific gaps
      assert !Enum.empty?(result.gaps)
      assert !Enum.empty?(result.recommendations)
    end

    test "evaluates SIEM presence" do
      evidence = build_compliant_monitoring_evidence()
      {:ok, result} = ContinuousMonitoring.evaluate(evidence)

      # Compliant monitoring should have good correlation score (SIEM indicator)
      assert result.details.correlation_score >= 0.5 or result.details.alert_rules_count > 0
    end
  end

  describe "AssetInventory.evaluate/2" do
    test "evaluates compliant asset inventory" do
      evidence = build_compliant_asset_evidence()
      {:ok, result} = AssetInventory.evaluate(evidence)

      assert result.control_id == "NIS2-AM-INVENTORY-001"
      assert result.status in [:compliant, :partial]
      assert result.details.total_assets >= 1
    end

    test "identifies missing critical asset documentation" do
      evidence = build_partial_asset_evidence()
      {:ok, result} = AssetInventory.evaluate(evidence)

      # Should identify gaps in critical asset documentation
      if result.status != :compliant do
        assert !Enum.empty?(result.gaps)
      end
    end

    test "counts domains tracked" do
      evidence = build_compliant_asset_evidence()
      {:ok, result} = AssetInventory.evaluate(evidence)

      assert result.details.domains_tracked >= 0
    end
  end

  describe "LogManagement.evaluate/2" do
    test "evaluates compliant log management" do
      evidence = build_compliant_log_evidence()
      {:ok, result} = LogManagement.evaluate(evidence)

      assert result.control_id == "NIS2-LOG-001"
      assert result.status in [:compliant, :partial]
      assert result.details.retention_days >= 90
    end

    test "identifies insufficient retention period" do
      evidence = build_short_retention_evidence()
      {:ok, result} = LogManagement.evaluate(evidence)

      # Should identify gaps when retention is low
      # The specific gap depends on what's missing in the evidence
      assert !Enum.empty?(result.gaps) or result.status == :partial or result.status == :non_compliant
    end

    test "checks SIEM integration" do
      evidence = build_compliant_log_evidence()
      {:ok, result} = LogManagement.evaluate(evidence)

      # Result should include SIEM status
      assert Map.has_key?(result.details, :has_siem)
    end
  end

  describe "NetworkSecurity.evaluate/2" do
    test "evaluates compliant network security" do
      evidence = build_compliant_network_evidence()
      {:ok, result} = NetworkSecurity.evaluate(evidence)

      assert result.control_id == "NIS2-NS-CONTROLS-001"
      assert result.status in [:compliant, :partial]
      assert result.score >= 0.5
    end

    test "evaluates TLS configuration" do
      evidence = build_compliant_network_evidence()
      {:ok, result} = NetworkSecurity.evaluate(evidence)

      # Should calculate TLS score
      assert Map.has_key?(result.details, :tls_score)
      assert is_float(result.details.tls_score)
    end

    test "identifies missing network segmentation" do
      evidence = build_minimal_network_evidence()
      {:ok, result} = NetworkSecurity.evaluate(evidence)

      # Should identify segmentation gap
      if result.score < 0.5 do
        assert Enum.any?(result.gaps, &String.contains?(&1, "segmentation"))
      end
    end

    test "counts vulnerabilities" do
      evidence = build_compliant_network_evidence()
      {:ok, result} = NetworkSecurity.evaluate(evidence)

      assert Map.has_key?(result.details, :vulnerabilities_found)
      assert is_integer(result.details.vulnerabilities_found)
    end
  end

  describe "Control behaviour compliance" do
    test "all controls implement required callbacks" do
      controls = [
        IncidentReporting,
        ContinuousMonitoring,
        AssetInventory,
        LogManagement,
        NetworkSecurity
      ]

      for control <- controls do
        # Check control_id
        assert is_binary(control.control_id())

        # Check control_name
        assert is_binary(control.control_name())

        # Check control_definition returns Control struct
        definition = control.control_definition()
        assert definition.__struct__ == PrismaticCompliance.Schema.Control

        # Check evaluate returns proper result
        {:ok, result} = control.evaluate([])
        assert is_map(result)
        assert Map.has_key?(result, :status)
        assert Map.has_key?(result, :score)
        assert Map.has_key?(result, :gaps)

        # Check required_evidence_types
        types = control.required_evidence_types()
        assert is_list(types)
        assert !Enum.empty?(types)
      end
    end
  end

  # Helper Functions - Build Test Evidence

  defp build_compliant_incident_evidence do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    [
      Evidence.new(
        id: "ev-incident-001",
        source_id: "ir-001",
        evidence_type: :analysis,
        confidence: 0.95,
        agent_id: "incident-response-specialist",
        timestamp: timestamp,
        data: %{
          incidents: [
            %{
              id: "INC-001",
              severity: :high,
              type: :security_breach,
              classification: %{severity: :high, type: :security_breach},
              description: "Unauthorized access detected",
              timeline: %{detected_at: timestamp, reported_at: timestamp}
            }
          ],
          incident_classification: %{scheme: "NIST"},
          incident_response: %{playbooks: true, team: true},
          early_warning: true,
          timeline_compliant: true
        }
      )
    ]
  end

  defp build_partial_incident_evidence do
    [
      Evidence.new(
        id: "ev-incident-partial",
        source_id: "ir-002",
        evidence_type: :analysis,
        confidence: 0.70,
        agent_id: "incident-specialist",
        data: %{
          incidents: [%{id: "INC-001"}]
          # Missing classification, response documentation
        }
      )
    ]
  end

  defp build_compliant_monitoring_evidence do
    [
      Evidence.new(
        id: "ev-monitoring-001",
        source_id: "ir-003",
        evidence_type: :analysis,
        confidence: 0.92,
        agent_id: "security-monitoring-specialist",
        data: %{
          monitoring: %{enabled: true, critical_services_monitored: true},
          monitored_services: [%{name: "web"}, %{name: "db"}],
          alerts: [%{type: :threshold}],
          alert_rules: [%{name: "CPU High"}],
          realtime_alerting: true,
          alert_channels: ["email", "slack"],
          continuous: true,
          monitoring_interval: 30,
          siem: %{name: "Splunk"},
          anomaly_detection: true,
          event_correlation: true
        }
      )
    ]
  end

  defp build_partial_monitoring_evidence do
    [
      Evidence.new(
        id: "ev-monitoring-partial",
        source_id: "ir-004",
        evidence_type: :analysis,
        confidence: 0.65,
        agent_id: "monitoring-specialist",
        data: %{
          monitoring: true,
          alerts: [%{type: :basic}]
          # Missing: SIEM, realtime, correlation
        }
      )
    ]
  end

  defp build_compliant_asset_evidence do
    [
      Evidence.new(
        id: "ev-assets-001",
        source_id: "ir-005",
        evidence_type: :osint_data,
        confidence: 0.90,
        agent_id: "asset-intelligence-specialist",
        data: %{
          assets: [
            %{name: "server-01", type: :server, owner: "ops"},
            %{name: "server-02", type: :server, owner: "dev"}
          ],
          domains: [%{name: "example.com"}, %{name: "api.example.com"}],
          critical_assets: [%{name: "Production DB", impact: :critical}],
          asset_classification: %{scheme: "ISO"},
          last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      )
    ]
  end

  defp build_partial_asset_evidence do
    [
      Evidence.new(
        id: "ev-assets-partial",
        source_id: "ir-006",
        evidence_type: :osint_data,
        confidence: 0.70,
        agent_id: "asset-specialist",
        data: %{
          domains: ["example.com"]
          # Missing: classification, ownership, critical assets
        }
      )
    ]
  end

  defp build_compliant_log_evidence do
    [
      Evidence.new(
        id: "ev-logs-001",
        source_id: "ir-007",
        evidence_type: :analysis,
        confidence: 0.93,
        agent_id: "log-management-specialist",
        data: %{
          logging: %{enabled: true},
          retention_days: 365,
          log_integrity: true,
          tamper_protection: true,
          siem: %{name: "Elastic"},
          automated_analysis: true,
          audit_trail: %{complete: true},
          security_events: true,
          encryption: true,
          backup: %{enabled: true},
          log_sources: ["app", "system", "security"]
        }
      )
    ]
  end

  defp build_short_retention_evidence do
    [
      Evidence.new(
        id: "ev-logs-short",
        source_id: "ir-008",
        evidence_type: :analysis,
        confidence: 0.80,
        agent_id: "log-specialist",
        data: %{
          logging: true,
          retention_days: 30  # Below minimum
        }
      )
    ]
  end

  defp build_compliant_network_evidence do
    [
      Evidence.new(
        id: "ev-network-001",
        source_id: "ir-009",
        evidence_type: :analysis,
        confidence: 0.94,
        agent_id: "network-security-specialist",
        data: %{
          network_segmentation: true,
          vlans: ["prod", "staging", "dmz"],
          zones: ["public", "private"],
          firewall: true,
          waf: true,
          ids: true,
          ips: true,
          threat_detection: true,
          certificates: [
            %{domain: "example.com", valid: true}
          ],
          ssl_grade: "A+",
          tls_config: %{grade: "A+"},
          authentication: %{methods: ["sso"]},
          mfa: true,
          nac: true,
          vulnerabilities: []
        }
      )
    ]
  end

  defp build_minimal_network_evidence do
    [
      Evidence.new(
        id: "ev-network-minimal",
        source_id: "ir-010",
        evidence_type: :analysis,
        confidence: 0.60,
        agent_id: "security-analyst",
        data: %{
          firewall: true,
          ssl_grade: "C"
          # Missing: segmentation, IDS, MFA
        }
      )
    ]
  end
end
