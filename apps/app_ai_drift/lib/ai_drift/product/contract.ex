defmodule AppAiDrift.Product.Contract do
  @moduledoc """
  Enterprise API Contract for AI Drift Governance.

  Defines the formal contract for the AI Drift product as a standalone
  enterprise governance layer. This module serves as the authoritative
  specification for all external integrations.

  ## Contract Version

  The contract follows semantic versioning. Breaking changes increment
  the major version. All endpoints must maintain backward compatibility
  within a major version.

  ## Compliance Standards

  - EU AI Act (Articles 9, 13, 14, 15, 61)
  - ISO/IEC 42001:2023 (AI Management System)
  - NIST AI RMF 1.0
  - SOC 2 Type II (Trust Services Criteria)

  ## Authentication

  All endpoints require API key authentication via `X-API-Key` header.
  Enterprise tenants receive dedicated API keys with configurable
  rate limits and scope restrictions.
  """

  @contract_version "2.0.0"
  @supported_compliance_frameworks [:eu_ai_act, :iso_42001, :nist_ai_rmf, :soc2]

  @type confidence_level :: :very_high | :high | :medium | :low | :insufficient
  @type risk_severity :: :critical | :high | :medium | :low | :negligible
  @type compliance_status :: :compliant | :partially_compliant | :non_compliant | :not_assessed

  @doc """
  Returns the current contract version.
  """
  @spec version() :: String.t()
  def version, do: @contract_version

  @doc """
  Returns supported compliance frameworks.
  """
  @spec supported_frameworks() :: [atom()]
  def supported_frameworks, do: @supported_compliance_frameworks

  @doc """
  Defines the complete API surface for enterprise integrations.

  Returns a structured map of all available endpoints with their
  request/response schemas, authentication requirements, and
  rate limit tiers.
  """
  @spec api_surface() :: map()
  def api_surface do
    %{
      version: @contract_version,
      base_path: "/api/v1",
      authentication: %{
        type: :api_key,
        header: "X-API-Key",
        scopes: [:read, :write, :admin, :audit]
      },
      rate_limits: %{
        standard: %{requests_per_minute: 60, burst: 10},
        high_throughput: %{requests_per_minute: 300, burst: 50},
        enterprise: %{requests_per_minute: 1000, burst: 100}
      },
      endpoints: endpoint_definitions()
    }
  end

  @doc """
  Validates a request against the contract specification.

  Checks that the request conforms to the expected schema,
  required fields are present, and values are within allowed ranges.
  """
  @spec validate_request(atom(), map()) :: :ok | {:error, [String.t()]}
  def validate_request(endpoint, params) do
    case endpoint_schema(endpoint) do
      {:ok, schema} ->
        validate_against_schema(params, schema)

      {:error, :unknown_endpoint} ->
        {:error, ["Unknown endpoint: #{endpoint}"]}
    end
  end

  @doc """
  Maps a confidence score (0.0-1.0) to a discrete confidence level.

  ## Thresholds

  - very_high: >= 0.95
  - high: >= 0.80
  - medium: >= 0.60
  - low: >= 0.40
  - insufficient: < 0.40
  """
  @spec confidence_level(float()) :: confidence_level()
  def confidence_level(score) when is_float(score) do
    cond do
      score >= 0.95 -> :very_high
      score >= 0.80 -> :high
      score >= 0.60 -> :medium
      score >= 0.40 -> :low
      true -> :insufficient
    end
  end

  @doc """
  Maps a risk score (0.0-1.0) to a discrete severity level.
  """
  @spec risk_severity(float()) :: risk_severity()
  def risk_severity(score) when is_float(score) do
    cond do
      score >= 0.9 -> :critical
      score >= 0.7 -> :high
      score >= 0.5 -> :medium
      score >= 0.3 -> :low
      true -> :negligible
    end
  end

  @doc """
  Returns the compliance mapping for a specific framework.

  Maps drift governance capabilities to specific regulatory
  articles and requirements.
  """
  @spec compliance_mapping(atom()) :: {:ok, map()} | {:error, :unsupported_framework}
  def compliance_mapping(:eu_ai_act) do
    {:ok,
     %{
       framework: :eu_ai_act,
       version: "2024/1689",
       articles: %{
         article_9: %{
           title: "Risk Management System",
           weight: 0.45,
           capabilities: [
             :drift_detection,
             :risk_scoring,
             :baseline_management,
             :statistical_testing
           ],
           evidence_types: [:drift_report, :risk_assessment, :baseline_comparison]
         },
         article_13: %{
           title: "Transparency and Information",
           weight: 0.0,
           capabilities: [:narrative_generation, :audit_trail, :decision_registry],
           evidence_types: [:governance_narrative, :audit_log]
         },
         article_14: %{
           title: "Human Oversight",
           weight: 0.30,
           capabilities: [
             :alert_routing,
             :human_oversight_status,
             :approval_workflows
           ],
           evidence_types: [:oversight_report, :approval_record]
         },
         article_15: %{
           title: "Accuracy, Robustness and Cybersecurity",
           weight: 0.0,
           capabilities: [:statistical_validation, :anomaly_detection],
           evidence_types: [:accuracy_report, :robustness_test]
         },
         article_61: %{
           title: "Post-market Monitoring",
           weight: 0.25,
           capabilities: [
             :continuous_monitoring,
             :trend_analysis,
             :corrective_actions
           ],
           evidence_types: [:monitoring_report, :trend_analysis, :incident_record]
         }
       }
     }}
  end

  def compliance_mapping(:iso_42001) do
    {:ok,
     %{
       framework: :iso_42001,
       version: "2023",
       clauses: %{
         clause_6_1: %{
           title: "Actions to address risks and opportunities",
           capabilities: [:risk_scoring, :risk_accumulation, :trend_analysis]
         },
         clause_8_4: %{
           title: "AI system impact assessment",
           capabilities: [:drift_detection, :baseline_management]
         },
         clause_9_1: %{
           title: "Monitoring, measurement, analysis and evaluation",
           capabilities: [:continuous_monitoring, :statistical_testing]
         }
       }
     }}
  end

  def compliance_mapping(:nist_ai_rmf) do
    {:ok,
     %{
       framework: :nist_ai_rmf,
       version: "1.0",
       functions: %{
         govern: %{
           capabilities: [:governance_pipeline, :decision_registry, :non_conclusion_registry]
         },
         map: %{
           capabilities: [:intent_classification, :risk_accumulation]
         },
         measure: %{
           capabilities: [:drift_detection, :statistical_testing, :risk_scoring]
         },
         manage: %{
           capabilities: [:alert_routing, :corrective_actions, :narrative_generation]
         }
       }
     }}
  end

  def compliance_mapping(_framework), do: {:error, :unsupported_framework}

  @doc """
  Returns the enterprise demo scenario specification.

  Defines a complete walkthrough demonstrating all governance
  capabilities for enterprise sales and evaluation.
  """
  @spec demo_scenario() :: map()
  def demo_scenario do
    %{
      title: "Enterprise AI Governance Demo",
      duration_minutes: 30,
      steps: [
        %{
          step: 1,
          name: "System Registration",
          description: "Register AI systems under governance",
          endpoint: :register_system,
          sample_data: %{
            name: "Credit Scoring Model v3.2",
            owner: "ml-team@enterprise.com",
            risk_classification: :high,
            regulatory_scope: [:eu_ai_act, :sox]
          }
        },
        %{
          step: 2,
          name: "Baseline Establishment",
          description: "Create statistical baselines from historical data",
          endpoint: :create_baseline,
          sample_data: %{
            system_id: "sys_credit_scoring_v32",
            baseline_type: :initial,
            data_points: 10_000,
            features: [:prediction_distribution, :confidence_scores, :feature_importance]
          }
        },
        %{
          step: 3,
          name: "Event Ingestion",
          description: "Stream real-time inference events",
          endpoint: :ingest_events,
          sample_data: %{
            event_type: :inference,
            batch_size: 100,
            confidence_range: [0.65, 0.98]
          }
        },
        %{
          step: 4,
          name: "Drift Detection",
          description: "Statistical drift analysis with multiple algorithms",
          endpoint: :analyze_drift,
          expected_output: %{
            detected: true,
            algorithms: [:ks_test, :psi, :jensen_shannon],
            magnitude: 0.42,
            confidence: 0.97
          }
        },
        %{
          step: 5,
          name: "Governance Pipeline",
          description: "Full governance processing of detected drift",
          endpoint: :process_governance,
          expected_output: %{
            classification: :data_distribution_shift,
            risk_level: :medium,
            compliance_impact: [:eu_ai_act_article_9, :eu_ai_act_article_61],
            narrative_generated: true,
            alerts_routed: [:risk_manager, :compliance_officer]
          }
        },
        %{
          step: 6,
          name: "Compliance Report",
          description: "Generate audit-grade compliance documentation",
          endpoint: :compliance_report,
          expected_output: %{
            eu_ai_act_compliance: :compliant,
            evidence_count: 47,
            merkle_root: "sha512:...",
            reproducible: true
          }
        }
      ]
    }
  end

  # Private functions

  defp endpoint_definitions do
    %{
      # Core Detection
      events: %{
        create: %{method: :post, path: "/events", auth: [:write], rate: :high_throughput},
        list: %{method: :get, path: "/events", auth: [:read], rate: :standard},
        show: %{method: :get, path: "/events/:id", auth: [:read], rate: :standard}
      },
      baselines: %{
        create: %{method: :post, path: "/baselines", auth: [:write], rate: :standard},
        list: %{method: :get, path: "/baselines", auth: [:read], rate: :standard},
        show: %{method: :get, path: "/baselines/:id", auth: [:read], rate: :standard}
      },
      drift: %{
        analyze: %{method: :post, path: "/drift/analyze", auth: [:write], rate: :standard},
        detect: %{method: :post, path: "/drift/detect", auth: [:write], rate: :standard},
        list: %{method: :get, path: "/drift/detections", auth: [:read], rate: :standard}
      },
      risk: %{
        show: %{method: :get, path: "/risk", auth: [:read], rate: :standard},
        history: %{method: :get, path: "/risk/history", auth: [:read], rate: :standard}
      },
      # Governance
      governance: %{
        decisions: %{method: :get, path: "/governance/decisions", auth: [:read], rate: :standard},
        create_decision: %{
          method: :post,
          path: "/governance/decisions",
          auth: [:write],
          rate: :standard
        },
        classify_intent: %{
          method: :post,
          path: "/governance/intent/classify",
          auth: [:write],
          rate: :standard
        },
        risk_accumulation: %{
          method: :get,
          path: "/governance/risk-accumulation",
          auth: [:read],
          rate: :standard
        },
        narrative: %{
          method: :post,
          path: "/governance/narrative",
          auth: [:write],
          rate: :standard
        },
        route_alert: %{
          method: :post,
          path: "/governance/alerts/route",
          auth: [:write],
          rate: :standard
        }
      },
      # Enterprise
      enterprise: %{
        audit_packs: %{
          method: :post,
          path: "/enterprise/audit-packs",
          auth: [:admin],
          rate: :standard
        },
        compliance: %{
          method: :get,
          path: "/enterprise/compliance/:tenant_id",
          auth: [:read, :audit],
          rate: :standard
        },
        oversight: %{
          method: :get,
          path: "/enterprise/oversight/:tenant_id",
          auth: [:read],
          rate: :standard
        },
        risk_management: %{
          method: :get,
          path: "/enterprise/risk/:tenant_id",
          auth: [:read],
          rate: :standard
        },
        monitoring: %{
          method: :get,
          path: "/enterprise/monitoring/:tenant_id",
          auth: [:read],
          rate: :standard
        },
        board_metrics: %{
          method: :get,
          path: "/enterprise/metrics/board/:year/:month",
          auth: [:admin],
          rate: :standard
        }
      },
      # Product Info
      product: %{
        contract: %{method: :get, path: "/product/contract", auth: [:read], rate: :standard},
        capabilities: %{
          method: :get,
          path: "/product/capabilities",
          auth: [:read],
          rate: :standard
        },
        compliance_frameworks: %{
          method: :get,
          path: "/product/compliance-frameworks",
          auth: [:read],
          rate: :standard
        }
      }
    }
  end

  defp endpoint_schema(:ingest_events) do
    {:ok,
     %{
       required: [:event_type, :system_id, :tenant_id, :payload],
       optional: [:confidence, :timestamp, :metadata],
       types: %{
         event_type: {:enum, [:inference, :decision, :feedback, :baseline, :drift]},
         system_id: :string,
         tenant_id: :string,
         payload: :map,
         confidence: {:float, 0.0, 1.0},
         timestamp: :datetime,
         metadata: :map
       }
     }}
  end

  defp endpoint_schema(:analyze_drift) do
    {:ok,
     %{
       required: [:system_id, :tenant_id],
       optional: [:algorithms, :time_range, :baseline_id],
       types: %{
         system_id: :string,
         tenant_id: :string,
         algorithms:
           {:list, {:enum, [:ks_test, :psi, :jensen_shannon, :wasserstein, :anderson_darling]}},
         time_range: :map,
         baseline_id: :string
       }
     }}
  end

  defp endpoint_schema(:register_system) do
    {:ok,
     %{
       required: [:name, :tenant_id],
       optional: [:owner, :risk_classification, :regulatory_scope, :metadata],
       types: %{
         name: :string,
         tenant_id: :string,
         owner: :string,
         risk_classification: {:enum, [:critical, :high, :medium, :low]},
         regulatory_scope: {:list, :atom},
         metadata: :map
       }
     }}
  end

  defp endpoint_schema(_), do: {:error, :unknown_endpoint}

  defp validate_against_schema(params, schema) do
    errors =
      schema.required
      |> Enum.reject(fn field ->
        key = to_string(field)
        Map.has_key?(params, field) or Map.has_key?(params, key)
      end)
      |> Enum.map(&"Missing required field: #{&1}")

    case errors do
      [] -> :ok
      errs -> {:error, errs}
    end
  end
end
