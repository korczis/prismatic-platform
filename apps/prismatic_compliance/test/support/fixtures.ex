defmodule PrismaticCompliance.TestFixtures do
  @moduledoc """
  Test fixtures for PrismaticCompliance tests.

  Provides sample IR results, evidence, and framework data for testing
  compliance mapping and assessment functionality.

  ## Fixture Categories

  - `sample_ir_results/0` - General IR results
  - `nis2_ir_results/0` - NIS2 compliance testing
  - `zkb_ir_results/0` - ZKB compliance testing
  - `compliant_ir_results/0` - Full compliance scenarios
  - `control_specific_ir_results/1` - Control-specific test data

  ## Usage

      fixtures = TestFixtures.sample_ir_results()
      evidence = TestFixtures.sample_evidence()

  """

  alias PrismaticCompliance.Schema.{Control, Evidence, Finding, Framework, Requirement}

  @doc """
  Returns sample IR results for testing.
  """
  def sample_ir_results do
    [
      %{
        id: "ir-001",
        agent_id: "email-intelligence-specialist",
        artifact_type: :osint_data,
        confidence: 0.87,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        data: %{
          email: "test@example.com",
          breaches: [
            %{name: "Breach1", date: "2023-01-15"},
            %{name: "Breach2", date: "2023-06-20"}
          ],
          reputation: :medium
        },
        metadata: %{source: "haveibeenpwned"}
      },
      %{
        id: "ir-002",
        agent_id: "risk-intelligence-commander",
        artifact_type: :analysis,
        confidence: 0.92,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        data: %{
          risk_level: :medium,
          risk_score: 0.65,
          risk_factors: ["data_breaches", "public_exposure"],
          vulnerabilities: ["weak_password_policy"],
          recommendation: "Enable 2FA"
        },
        metadata: %{analysis_type: "comprehensive"}
      },
      %{
        id: "ir-003",
        agent_id: "czech-business-intelligence-specialist",
        artifact_type: :osint_data,
        confidence: 0.95,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        data: %{
          ico: "12345678",
          ico_valid: true,
          company_name: "Test Company s.r.o.",
          registered_address: "Prague, Czech Republic",
          beneficial_owners: [
            %{name: "Jan Novak", ownership_percentage: 60},
            %{name: "Marie Svobodova", ownership_percentage: 40}
          ],
          ownership_structure: %{
            type: "single_layer",
            direct_owners: 2
          },
          justice_registry: %{
            registered: true,
            status: "active"
          },
          sanctions_status: :clear,
          pep_status: :not_pep
        },
        metadata: %{source: "ares"}
      },
      %{
        id: "ir-004",
        agent_id: "identity-intelligence-commander",
        artifact_type: :verification,
        confidence: 0.88,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        data: %{
          identity_verified: true,
          verification_method: "document_check",
          confidence_factors: ["official_registry", "cross_reference"]
        },
        metadata: %{}
      }
    ]
  end

  @doc """
  Returns sample evidence extracted from IR results.
  """
  def sample_evidence do
    sample_ir_results()
    |> Enum.map(&Evidence.from_ir_result/1)
  end

  @doc """
  Returns IR results with low confidence (below threshold).
  """
  def low_confidence_ir_results do
    [
      %{
        id: "ir-low-001",
        agent_id: "osint-specialist",
        artifact_type: :osint_data,
        confidence: 0.3,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        data: %{
          unverified_info: "possibly_relevant"
        }
      }
    ]
  end

  @doc """
  Returns IR results for NIS2 compliance testing.
  """
  def nis2_ir_results do
    [
      # Risk Analysis Evidence
      %{
        id: "ir-nis2-001",
        agent_id: "risk-intelligence-commander",
        artifact_type: :analysis,
        confidence: 0.90,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        data: %{
          risk_level: :medium,
          risk_score: 0.55,
          assessment_date: "2025-01-15",
          risk_factors: ["cyber_threats", "data_exposure"]
        }
      },
      # Vulnerability Evidence
      %{
        id: "ir-nis2-002",
        agent_id: "security-analyst",
        artifact_type: :osint_data,
        confidence: 0.85,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        data: %{
          vulnerabilities: [
            %{severity: "high", type: "outdated_software"},
            %{severity: "medium", type: "misconfiguration"}
          ],
          breaches: []
        }
      },
      # Supply Chain Evidence
      %{
        id: "ir-nis2-003",
        agent_id: "business-intelligence-specialist",
        artifact_type: :osint_data,
        confidence: 0.88,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        data: %{
          supplier_risk: :low,
          third_party_count: 5,
          supplier_assessments: [
            %{name: "Supplier A", risk: :low},
            %{name: "Supplier B", risk: :medium}
          ]
        }
      }
    ]
  end

  @doc """
  Returns IR results for ZKB compliance testing.
  """
  def zkb_ir_results do
    [
      # Business Registration
      %{
        id: "ir-zkb-001",
        agent_id: "czech-business-intelligence-specialist",
        artifact_type: :osint_data,
        confidence: 0.95,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        data: %{
          ico: "87654321",
          ico_valid: true,
          company_name: "Acme Czech s.r.o.",
          justice_registry: %{registered: true, status: "active"}
        }
      },
      # Beneficial Ownership
      %{
        id: "ir-zkb-002",
        agent_id: "czech-business-intelligence-specialist",
        artifact_type: :osint_data,
        confidence: 0.90,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        data: %{
          beneficial_owners: [
            %{name: "Owner 1", percentage: 75}
          ],
          ownership_structure: %{type: "simple", layers: 1}
        }
      },
      # Sanctions Check
      %{
        id: "ir-zkb-003",
        agent_id: "sanctions-specialist",
        artifact_type: :verification,
        confidence: 0.99,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        data: %{
          sanctions_status: :clear,
          eu_sanctions: :clear,
          pep_status: :not_pep,
          checked_lists: ["EU", "UN", "OFAC"]
        }
      },
      # Risk Assessment
      %{
        id: "ir-zkb-004",
        agent_id: "risk-intelligence-commander",
        artifact_type: :analysis,
        confidence: 0.88,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        data: %{
          risk_score: 0.25,
          risk_level: :low,
          country_risk: :low
        }
      }
    ]
  end

  @doc """
  Returns a minimal framework for testing.
  """
  def minimal_framework do
    Framework.new(
      id: :test_framework,
      name: "Test Framework",
      version: "1.0.0",
      requirements: [
        Requirement.new(
          id: "TEST-001",
          name: "Test Requirement",
          category: "Testing",
          priority: :high,
          controls: [
            Control.new(
              id: "TEST-001-C1",
              name: "Test Control",
              evidence_types: [:analysis],
              evidence_matchers: [
                %{field: "data.risk_level", exists: true}
              ]
            )
          ]
        )
      ]
    )
  end

  @doc """
  Returns a compliant finding for testing.
  """
  def compliant_finding do
    Finding.compliant("TEST-001", sample_evidence(),
      requirement_name: "Test Requirement",
      confidence: 0.95
    )
  end

  @doc """
  Returns a non-compliant finding for testing.
  """
  def non_compliant_finding do
    Finding.non_compliant("TEST-002",
      requirement_name: "Missing Requirement",
      gaps: ["No evidence found"],
      recommendations: ["Gather required evidence"]
    )
  end

  @doc """
  Returns IR results for full compliance testing across all controls.
  """
  def compliant_ir_results do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    [
      # Incident Reporting Control Data
      incident_reporting_ir_result(timestamp, :compliant),

      # Continuous Monitoring Control Data
      continuous_monitoring_ir_result(timestamp, :compliant),

      # Asset Inventory Control Data
      asset_inventory_ir_result(timestamp, :compliant),

      # Log Management Control Data
      log_management_ir_result(timestamp, :compliant),

      # Network Security Control Data
      network_security_ir_result(timestamp, :compliant)
    ]
  end

  @doc """
  Returns IR results for a specific control type.

  ## Examples

      TestFixtures.control_specific_ir_results(:incident_reporting)
      TestFixtures.control_specific_ir_results(:network_security, :partial)

  """
  def control_specific_ir_results(control_type, compliance_level \\ :compliant)

  def control_specific_ir_results(:incident_reporting, level) do
    [incident_reporting_ir_result(DateTime.utc_now() |> DateTime.truncate(:second), level)]
  end

  def control_specific_ir_results(:continuous_monitoring, level) do
    [continuous_monitoring_ir_result(DateTime.utc_now() |> DateTime.truncate(:second), level)]
  end

  def control_specific_ir_results(:asset_inventory, level) do
    [asset_inventory_ir_result(DateTime.utc_now() |> DateTime.truncate(:second), level)]
  end

  def control_specific_ir_results(:log_management, level) do
    [log_management_ir_result(DateTime.utc_now() |> DateTime.truncate(:second), level)]
  end

  def control_specific_ir_results(:network_security, level) do
    [network_security_ir_result(DateTime.utc_now() |> DateTime.truncate(:second), level)]
  end

  # Private: Control-specific IR result builders

  defp incident_reporting_ir_result(timestamp, :compliant) do
    %{
      id: "ir-incident-compliant",
      agent_id: "incident-response-specialist",
      artifact_type: :analysis,
      confidence: 0.95,
      timestamp: timestamp,
      data: %{
        incidents: [
          %{
            id: "INC-001",
            severity: :high,
            type: :security_breach,
            classification: %{severity: :high, type: :security_breach},
            description: "Security incident detected and handled",
            timeline: %{
              detected_at: DateTime.add(timestamp, -7200, :second),
              reported_at: DateTime.add(timestamp, -3600, :second)
            },
            root_cause: "Configuration error"
          }
        ],
        incident_classification: %{scheme: "NIST", levels: [:critical, :high, :medium, :low]},
        incident_response: %{playbooks: true, team: true, documentation: true},
        early_warning: true,
        timeline_compliant: true,
        reported_at: timestamp
      },
      metadata: %{source: "incident_management_system"}
    }
  end

  defp incident_reporting_ir_result(timestamp, :partial) do
    %{
      id: "ir-incident-partial",
      agent_id: "incident-specialist",
      artifact_type: :analysis,
      confidence: 0.70,
      timestamp: timestamp,
      data: %{
        incidents: [%{id: "INC-001", description: "Event detected"}],
        incident_response: %{team: true}
      },
      metadata: %{}
    }
  end

  defp incident_reporting_ir_result(timestamp, _) do
    %{
      id: "ir-incident-minimal",
      agent_id: "basic-analyst",
      artifact_type: :osint_data,
      confidence: 0.50,
      timestamp: timestamp,
      data: %{status: :active},
      metadata: %{}
    }
  end

  defp continuous_monitoring_ir_result(timestamp, :compliant) do
    %{
      id: "ir-monitoring-compliant",
      agent_id: "security-monitoring-specialist",
      artifact_type: :analysis,
      confidence: 0.93,
      timestamp: timestamp,
      data: %{
        monitoring: %{enabled: true, coverage: 0.98, critical_services_monitored: true},
        monitored_services: [
          %{name: "web-app", status: :monitored},
          %{name: "database", status: :monitored}
        ],
        alerts: [%{type: :threshold, enabled: true}, %{type: :anomaly, enabled: true}],
        alert_rules: [%{name: "CPU High", threshold: 80}, %{name: "Error Rate", threshold: 5}],
        realtime_alerting: true,
        alert_channels: ["email", "slack", "pagerduty"],
        continuous: true,
        monitoring_type: :continuous,
        monitoring_interval: 30,
        siem: %{name: "Splunk", enabled: true},
        anomaly_detection: true,
        event_correlation: true,
        critical_assets: [%{name: "Production DB", criticality: :critical}]
      },
      metadata: %{}
    }
  end

  defp continuous_monitoring_ir_result(timestamp, :partial) do
    %{
      id: "ir-monitoring-partial",
      agent_id: "monitoring-specialist",
      artifact_type: :analysis,
      confidence: 0.65,
      timestamp: timestamp,
      data: %{
        monitoring: true,
        alerts: [%{type: :basic}],
        monitoring_interval: 300
      },
      metadata: %{}
    }
  end

  defp continuous_monitoring_ir_result(timestamp, _) do
    %{
      id: "ir-monitoring-minimal",
      agent_id: "basic-analyst",
      artifact_type: :osint_data,
      confidence: 0.50,
      timestamp: timestamp,
      data: %{uptime: 99.5},
      metadata: %{}
    }
  end

  defp asset_inventory_ir_result(timestamp, :compliant) do
    %{
      id: "ir-assets-compliant",
      agent_id: "asset-intelligence-specialist",
      artifact_type: :osint_data,
      confidence: 0.92,
      timestamp: timestamp,
      data: %{
        assets: [
          %{name: "web-server-01", type: :server, owner: "ops-team", category: :infrastructure},
          %{name: "db-server-01", type: :server, owner: "dba-team", category: :data}
        ],
        domains: [%{name: "example.com", owner: "it-team"}, %{name: "api.example.com", owner: "dev-team"}],
        systems: [%{name: "ERP", type: :application, criticality: :critical}],
        critical_assets: [
          %{name: "Production Database", type: :data, impact: :critical},
          %{name: "Payment Gateway", type: :service, impact: :critical}
        ],
        asset_classification: %{scheme: "ISO 27001", categories: [:infrastructure, :data, :application]},
        criticality: %{critical: 3, high: 5, medium: 10},
        last_updated: timestamp,
        inventory_date: timestamp
      },
      metadata: %{}
    }
  end

  defp asset_inventory_ir_result(timestamp, :partial) do
    %{
      id: "ir-assets-partial",
      agent_id: "asset-specialist",
      artifact_type: :osint_data,
      confidence: 0.70,
      timestamp: timestamp,
      data: %{
        domains: ["example.com"],
        assets: [%{name: "server-01"}]
      },
      metadata: %{}
    }
  end

  defp asset_inventory_ir_result(timestamp, _) do
    %{
      id: "ir-assets-minimal",
      agent_id: "basic-osint",
      artifact_type: :osint_data,
      confidence: 0.50,
      timestamp: timestamp,
      data: %{company: "Test Company"},
      metadata: %{}
    }
  end

  defp log_management_ir_result(timestamp, :compliant) do
    %{
      id: "ir-logs-compliant",
      agent_id: "log-management-specialist",
      artifact_type: :analysis,
      confidence: 0.94,
      timestamp: timestamp,
      data: %{
        logging: %{enabled: true, centralized: true},
        retention_policy: %{days: 365, type: :rolling},
        retention_days: 365,
        log_integrity: true,
        tamper_protection: true,
        log_signing: %{enabled: true, algorithm: "SHA-256"},
        log_analysis: %{automated: true, frequency: :realtime},
        siem: %{name: "Elastic SIEM", enabled: true},
        automated_analysis: true,
        analysis_frequency: :realtime,
        audit_trail: %{complete: true, types: [:security, :user, :system]},
        security_events: true,
        user_activity: true,
        system_events: true,
        log_storage: %{encrypted: true, redundant: true},
        encryption: true,
        backup: %{enabled: true, frequency: :daily},
        access_control: true,
        log_sources: ["application", "system", "security", "network"]
      },
      metadata: %{}
    }
  end

  defp log_management_ir_result(timestamp, :partial) do
    %{
      id: "ir-logs-partial",
      agent_id: "log-specialist",
      artifact_type: :analysis,
      confidence: 0.68,
      timestamp: timestamp,
      data: %{
        logging: true,
        retention_days: 30,
        audit_trail: true
      },
      metadata: %{}
    }
  end

  defp log_management_ir_result(timestamp, _) do
    %{
      id: "ir-logs-minimal",
      agent_id: "basic-analyst",
      artifact_type: :osint_data,
      confidence: 0.50,
      timestamp: timestamp,
      data: %{has_logs: true},
      metadata: %{}
    }
  end

  defp network_security_ir_result(timestamp, :compliant) do
    %{
      id: "ir-network-compliant",
      agent_id: "network-security-specialist",
      artifact_type: :analysis,
      confidence: 0.96,
      timestamp: timestamp,
      data: %{
        technical_security: %{score: 95, grade: "A"},
        network_segmentation: true,
        vlans: ["production", "staging", "management", "dmz"],
        zones: ["public", "private", "restricted"],
        dmz: true,
        firewall: true,
        firewall_rules: [%{name: "allow-https", action: :allow}, %{name: "block-telnet", action: :deny}],
        waf: true,
        perimeter_security: %{enabled: true, grade: "A"},
        ids: true,
        ips: true,
        intrusion_detection: true,
        intrusion_prevention: true,
        threat_detection: true,
        encryption: true,
        certificates: [
          %{domain: "example.com", valid: true, expires: Date.add(Date.utc_today(), 180)},
          %{domain: "api.example.com", valid: true, expires: Date.add(Date.utc_today(), 180)}
        ],
        tls_config: %{version: "1.3", grade: "A+"},
        ssl_grade: "A+",
        access_control: true,
        authentication: %{methods: ["sso", "mfa"]},
        mfa: true,
        network_access: %{nac: true, radius: true},
        nac: true,
        vulnerabilities: []
      },
      metadata: %{}
    }
  end

  defp network_security_ir_result(timestamp, :partial) do
    %{
      id: "ir-network-partial",
      agent_id: "security-analyst",
      artifact_type: :analysis,
      confidence: 0.65,
      timestamp: timestamp,
      data: %{
        firewall: true,
        ssl_grade: "B",
        certificates: [%{domain: "example.com", valid: true}]
      },
      metadata: %{}
    }
  end

  defp network_security_ir_result(timestamp, _) do
    %{
      id: "ir-network-minimal",
      agent_id: "basic-osint",
      artifact_type: :osint_data,
      confidence: 0.50,
      timestamp: timestamp,
      data: %{ip_address: "1.2.3.4"},
      metadata: %{}
    }
  end
end
