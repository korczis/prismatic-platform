defmodule PrismaticCompliance.Behaviours.IRContext.Mock do
  @moduledoc """
  Mock implementation of IRContext for testing compliance controls.

  This implementation provides realistic test data for all 5 concrete controls:
  - Incident Reporting System
  - Continuous Monitoring
  - Asset Inventory Maintenance
  - Log Management Compliance
  - Network Security Controls

  ## Usage

      config :prismatic_compliance, :ir_context, PrismaticCompliance.Behaviours.IRContext.Mock

  Or use directly in tests:

      results = Mock.fetch_investigation_results("test-inv-001")

  ## Test Scenarios

  The mock provides different data sets based on investigation ID:
  - `"compliant-*"` - Returns data that satisfies all controls
  - `"partial-*"` - Returns data for partial compliance
  - `"non-compliant-*"` - Returns minimal data resulting in non-compliance
  - `"empty-*"` - Returns empty results for not_assessed scenarios
  - Default - Returns mixed realistic data

  """

  @behaviour PrismaticCompliance.Behaviours.IRContext

  @impl true
  @spec fetch_investigation_results(String.t() | integer()) :: {:ok, term()} | {:error, term()}
  @doc """
  Fetches investigation results given investigation id.

iex> PrismaticCompliance.Behaviours.IRContext.Mock.fetch_investigation_results("id_1")
    {:ok, result}

iex> PrismaticCompliance.Behaviours.IRContext.Mock.fetch_investigation_results("id_2")
    {:ok, result}

iex> PrismaticCompliance.Behaviours.IRContext.Mock.fetch_investigation_results("id_3")
    {:ok, result}
  """
  def fetch_investigation_results(investigation_id) do
    results =
      case investigation_id do
        "compliant-" <> _ -> compliant_investigation_results()
        "partial-" <> _ -> partial_investigation_results()
        "non-compliant-" <> _ -> non_compliant_investigation_results()
        "empty-" <> _ -> []
        _ -> mixed_investigation_results()
      end

    {:ok, results}
  end

  @impl true
  @spec fetch_case(String.t() | integer()) :: {:ok, term()} | {:error, term()}
  @doc """
  Fetches case given case id.

iex> PrismaticCompliance.Behaviours.IRContext.Mock.fetch_case("id_1")
    {:ok, result}

iex> PrismaticCompliance.Behaviours.IRContext.Mock.fetch_case("id_2")
    {:ok, result}

iex> PrismaticCompliance.Behaviours.IRContext.Mock.fetch_case("id_3")
    {:ok, result}
  """
  def fetch_case(case_id) do
    {:ok,
     %{
       id: case_id,
       identifier: "test@example.com",
       identifier_type: :email,
       status: :completed,
       priority: :high,
       title: "Test Investigation Case",
       description: "Mock case for compliance testing",
       metadata: %{source: "mock"},
       tags: ["test", "compliance"],
       inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
       updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  @impl true
  @spec fetch_run(String.t() | integer()) :: {:ok, term()} | {:error, term()}
  @doc """
  Fetches run given run id.

iex> PrismaticCompliance.Behaviours.IRContext.Mock.fetch_run("id_1")
    {:ok, result}

iex> PrismaticCompliance.Behaviours.IRContext.Mock.fetch_run("id_2")
    {:ok, result}

iex> PrismaticCompliance.Behaviours.IRContext.Mock.fetch_run("id_3")
    {:ok, result}
  """
  def fetch_run(run_id) do
    {:ok,
     %{
       id: run_id,
       case_id: "case-#{run_id}",
       status: :completed,
       progress: %{completion_pct: 100},
       agents_used: [
         "risk-intelligence-commander",
         "security-analyst",
         "business-intelligence-specialist"
       ],
       started_at: DateTime.add(DateTime.utc_now(), -3600, :second) |> DateTime.truncate(:second),
       completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
       duration_ms: 3_600_000,
       metadata: %{}
     }}
  end

  @impl true
  @spec fetch_results_by_type(String.t() | integer(), atom()) :: {:ok, term()} | {:error, term()}
  @doc """
  Fetches results by type given investigation id and given artifact type.

iex> PrismaticCompliance.Behaviours.IRContext.Mock.fetch_results_by_type("id_1", arg_1)
    {:ok, result}

iex> PrismaticCompliance.Behaviours.IRContext.Mock.fetch_results_by_type("id_2", arg_2)
    {:ok, result}

iex> PrismaticCompliance.Behaviours.IRContext.Mock.fetch_results_by_type("id_3", arg_3)
    {:ok, result}
  """
  def fetch_results_by_type(investigation_id, artifact_type) do
    with {:ok, all_results} <- fetch_investigation_results(investigation_id) do
      filtered = Enum.filter(all_results, &(&1.artifact_type == artifact_type))
      {:ok, filtered}
    end
  end

  @impl true
  @spec fetch_results_by_agent(String.t() | integer(), String.t() | integer()) :: {:ok, term()} | {:error, term()}
  @doc """
  Fetches results by agent given investigation id and given agent id.

iex> PrismaticCompliance.Behaviours.IRContext.Mock.fetch_results_by_agent("id_1", "id_1")
    {:ok, result}

iex> PrismaticCompliance.Behaviours.IRContext.Mock.fetch_results_by_agent("id_2", "id_2")
    {:ok, result}

iex> PrismaticCompliance.Behaviours.IRContext.Mock.fetch_results_by_agent("id_3", "id_3")
    {:ok, result}
  """
  def fetch_results_by_agent(investigation_id, agent_id) do
    with {:ok, all_results} <- fetch_investigation_results(investigation_id) do
      filtered = Enum.filter(all_results, &(&1.agent_id == agent_id))
      {:ok, filtered}
    end
  end

  @impl true
  @spec list_investigations(list()) :: list()
  @doc """
  Lists investigations.

iex> PrismaticCompliance.Behaviours.IRContext.Mock.list_investigations(arg_1)
    [...]

iex> PrismaticCompliance.Behaviours.IRContext.Mock.list_investigations(arg_2)
    [...]

iex> PrismaticCompliance.Behaviours.IRContext.Mock.list_investigations(arg_3)
    [...]
  """
  def list_investigations(_opts \\ []) do
    {:ok,
     [
       "inv-001",
       "inv-002",
       "compliant-inv-001",
       "partial-inv-001",
       "non-compliant-inv-001"
     ]}
  end

  # Private Functions - Test Data Generators

  defp compliant_investigation_results do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    [
      # Incident Reporting - Full Compliance
      %{
        id: "ir-incident-001",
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
              description: "Unauthorized access attempt detected",
              timeline: %{
                detected_at: DateTime.add(timestamp, -7200, :second),
                reported_at: DateTime.add(timestamp, -3600, :second)
              },
              root_cause: "Weak credential management"
            }
          ],
          incident_classification: %{
            scheme: "NIST",
            levels: [:critical, :high, :medium, :low]
          },
          incident_response: %{
            playbooks: true,
            team: true,
            documentation: true
          },
          reported_at: timestamp,
          early_warning: true,
          timeline_compliant: true
        },
        metadata: %{source: "incident_management_system"}
      },

      # Continuous Monitoring - Full Compliance
      %{
        id: "ir-monitoring-001",
        agent_id: "security-monitoring-specialist",
        artifact_type: :analysis,
        confidence: 0.93,
        timestamp: timestamp,
        data: %{
          monitoring: %{
            enabled: true,
            coverage: 0.98,
            critical_services_monitored: true
          },
          monitored_services: [
            %{name: "web-app", status: :monitored},
            %{name: "database", status: :monitored},
            %{name: "api-gateway", status: :monitored}
          ],
          alerts: [
            %{type: :threshold, enabled: true},
            %{type: :anomaly, enabled: true}
          ],
          alert_rules: [
            %{name: "CPU High", threshold: 80},
            %{name: "Memory High", threshold: 90},
            %{name: "Error Rate", threshold: 5}
          ],
          realtime_alerting: true,
          alert_channels: ["email", "slack", "pagerduty"],
          thresholds: %{cpu: 80, memory: 90, disk: 85},
          continuous: true,
          monitoring_type: :continuous,
          monitoring_interval: 30,
          siem: %{name: "Splunk", enabled: true},
          anomaly_detection: true,
          event_correlation: true,
          critical_assets: [
            %{name: "Production DB", criticality: :critical},
            %{name: "API Server", criticality: :high}
          ]
        },
        metadata: %{}
      },

      # Asset Inventory - Full Compliance
      %{
        id: "ir-assets-001",
        agent_id: "asset-intelligence-specialist",
        artifact_type: :osint_data,
        confidence: 0.92,
        timestamp: timestamp,
        data: %{
          assets: [
            %{name: "web-server-01", type: :server, owner: "ops-team", category: :infrastructure},
            %{name: "db-server-01", type: :server, owner: "dba-team", category: :data},
            %{name: "app-server-01", type: :server, owner: "dev-team", category: :application}
          ],
          domains: [
            %{name: "example.com", owner: "it-team"},
            %{name: "api.example.com", owner: "dev-team"}
          ],
          systems: [
            %{name: "ERP", type: :application, criticality: :critical},
            %{name: "CRM", type: :application, criticality: :high}
          ],
          critical_assets: [
            %{name: "Production Database", type: :data, impact: :critical},
            %{name: "Payment Gateway", type: :service, impact: :critical}
          ],
          asset_classification: %{
            scheme: "ISO 27001",
            categories: [:infrastructure, :data, :application, :service]
          },
          criticality: %{
            critical: 5,
            high: 10,
            medium: 20,
            low: 15
          },
          last_updated: timestamp,
          inventory_date: timestamp
        },
        metadata: %{}
      },

      # Log Management - Full Compliance
      %{
        id: "ir-logs-001",
        agent_id: "log-management-specialist",
        artifact_type: :analysis,
        confidence: 0.94,
        timestamp: timestamp,
        data: %{
          logging: %{enabled: true, centralized: true},
          retention_policy: %{days: 365, type: :rolling},
          retention_days: 365,
          log_retention: 365,
          log_integrity: true,
          tamper_protection: true,
          immutable_logs: true,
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
          encrypted_storage: true,
          backup: %{enabled: true, frequency: :daily},
          access_control: true,
          storage_security: true,
          log_sources: ["application", "system", "security", "network"]
        },
        metadata: %{}
      },

      # Network Security - Full Compliance
      %{
        id: "ir-network-001",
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
          firewall_rules: [
            %{name: "allow-https", action: :allow},
            %{name: "block-telnet", action: :deny}
          ],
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
    ]
  end

  defp partial_investigation_results do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    [
      # Incident Reporting - Partial (missing classification)
      %{
        id: "ir-incident-partial",
        agent_id: "incident-specialist",
        artifact_type: :analysis,
        confidence: 0.75,
        timestamp: timestamp,
        data: %{
          incidents: [
            %{id: "INC-001", description: "Security event detected"}
          ],
          incident_response: %{team: true}
          # Missing: classification, reporting timeline
        },
        metadata: %{}
      },

      # Monitoring - Partial (no SIEM)
      %{
        id: "ir-monitoring-partial",
        agent_id: "monitoring-specialist",
        artifact_type: :analysis,
        confidence: 0.70,
        timestamp: timestamp,
        data: %{
          monitoring: true,
          alerts: [%{type: :basic}],
          monitoring_interval: 300
          # Missing: SIEM, anomaly detection, correlation
        },
        metadata: %{}
      },

      # Assets - Partial (missing criticality)
      %{
        id: "ir-assets-partial",
        agent_id: "asset-specialist",
        artifact_type: :osint_data,
        confidence: 0.72,
        timestamp: timestamp,
        data: %{
          domains: ["example.com"],
          assets: [%{name: "server-01"}]
          # Missing: classification, ownership, critical assets
        },
        metadata: %{}
      },

      # Logs - Partial (short retention)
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
          # Missing: integrity, SIEM, encryption
        },
        metadata: %{}
      },

      # Network - Partial (basic security)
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
          # Missing: segmentation, IDS/IPS, MFA
        },
        metadata: %{}
      }
    ]
  end

  defp non_compliant_investigation_results do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    [
      # Minimal data - no specific control data
      %{
        id: "ir-basic-001",
        agent_id: "basic-osint",
        artifact_type: :osint_data,
        confidence: 0.50,
        timestamp: timestamp,
        data: %{
          email: "test@example.com",
          status: :active
        },
        metadata: %{}
      }
    ]
  end

  defp mixed_investigation_results do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    [
      # Risk Analysis (NIS2)
      %{
        id: "ir-risk-001",
        agent_id: "risk-intelligence-commander",
        artifact_type: :analysis,
        confidence: 0.90,
        timestamp: timestamp,
        data: %{
          risk_level: :medium,
          risk_score: 0.55,
          risk_factors: ["data_exposure", "weak_controls"],
          vulnerabilities: [
            %{severity: :medium, type: :outdated_software}
          ],
          breaches: []
        },
        metadata: %{analysis_type: "comprehensive"}
      },

      # Business Intelligence (ZKB)
      %{
        id: "ir-business-001",
        agent_id: "czech-business-intelligence-specialist",
        artifact_type: :osint_data,
        confidence: 0.95,
        timestamp: timestamp,
        data: %{
          ico: "12345678",
          ico_valid: true,
          company_name: "Test Company s.r.o.",
          beneficial_owners: [
            %{name: "Jan Novak", ownership_percentage: 60}
          ],
          ownership_structure: %{type: "simple"},
          justice_registry: %{registered: true, status: "active"},
          sanctions_status: :clear,
          pep_status: :not_pep,
          domains: ["testcompany.cz", "test-api.cz"],
          supplier_risk: :low
        },
        metadata: %{}
      },

      # Security Assessment
      %{
        id: "ir-security-001",
        agent_id: "security-analyst",
        artifact_type: :analysis,
        confidence: 0.85,
        timestamp: timestamp,
        data: %{
          technical_security: %{score: 75},
          encryption: true,
          certificates: [
            %{domain: "testcompany.cz", valid: true, expires: Date.add(Date.utc_today(), 90)}
          ],
          ssl_grade: "B+",
          firewall: true,
          monitoring: true,
          alerts: [%{type: :threshold, enabled: true}],
          logging: true,
          retention_days: 90
        },
        metadata: %{}
      },

      # Identity Verification
      %{
        id: "ir-identity-001",
        agent_id: "identity-intelligence-commander",
        artifact_type: :verification,
        confidence: 0.88,
        timestamp: timestamp,
        data: %{
          identity_verified: true,
          verification_method: "document_check",
          authentication: %{methods: ["password", "sms"]}
        },
        metadata: %{}
      }
    ]
  end
end
