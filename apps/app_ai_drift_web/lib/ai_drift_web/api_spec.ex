defmodule AppAiDriftWeb.ApiSpec do
  @moduledoc """
  OpenAPI specification for AI Drift Detection API

  AI Drift Detection and Monitoring platform providing:
  - Event ingestion and processing
  - Baseline management
  - Drift detection algorithms
  - Risk assessment
  - Analytics and trending
  - Alert management
  """

  alias OpenApiSpex.{OpenApi, Info}
  alias AppAiDriftWeb.Router

  alias AppAiDriftWeb.Schemas.{
    EventApi,
    BaselineApi,
    DriftApi,
    RiskApi,
    AnalyticsApi,
    AlertApi,
    Common,
    GovernanceSchemas,
    ProductSchemas
  }

  @behaviour OpenApi

  @impl OpenApi
  def spec do
    require Logger

    %OpenApi{
      info: %Info{
        title: "AI Drift Detection API",
        version: "1.0.0",
        description: """
        ## AI Drift Detection and Monitoring Platform

        Production API for detecting and tracking behavioral changes in AI systems through statistical analysis and multi-dimensional risk scoring.

        ### Core Features:

        #### Event Ingestion
        - **Event Processing**: High-throughput event ingestion pipeline
        - **Event Types**: Inference, decision, feedback, baseline, drift
        - **Validation**: JSON schema validation with confidence scoring
        - **Batch Processing**: Efficient batch event submission

        #### Baseline Management
        - **Baseline Types**: Initial, rolling, seasonal baselines
        - **Statistical Computation**: Aggregated historical analysis
        - **Anomaly Thresholds**: Dynamic threshold calculation
        - **Comparison**: Current vs baseline drift detection

        #### Drift Detection
        - **Algorithms**: KS test, PSI, Jensen-Shannon, Wasserstein, Anderson-Darling
        - **Statistical Tests**: Distribution comparison with confidence intervals
        - **Real-time Detection**: Continuous monitoring and alerting
        - **Multi-dimensional**: Content, outcome, confidence drift

        #### Risk Assessment
        - **Risk Scoring**: Weighted multi-component scoring (0.0-1.0)
        - **Severity Levels**: Critical, High, Medium, Low, Negligible
        - **Impact Analysis**: Business and operational impact assessment
        - **Evidence Collection**: Traceable risk evidence chains

        #### Analytics
        - **Trend Analysis**: Decision trends over time
        - **Distribution Analysis**: Statistical distribution views
        - **Confidence Tracking**: Model confidence trends
        - **Temporal Patterns**: Seasonality and time-based analysis

        #### Alert Management
        - **Threshold Configuration**: Customizable alert thresholds
        - **Webhook Integration**: Real-time alert dispatch
        - **Alert History**: Complete audit trail
        - **Priority Management**: Critical to low priority alerts
        """
      },
      servers: servers_for_environment(),
      paths: OpenApiSpex.Paths.from_router(Router),
      components: %OpenApiSpex.Components{
        securitySchemes: %{
          "ApiKeyAuth" => %OpenApiSpex.SecurityScheme{
            type: "apiKey",
            in: :header,
            name: "X-API-Key",
            description: """
            API Key authentication for programmatic access.

            To authenticate:
            1. Obtain your API key from the AI Drift dashboard
            2. Include the API key in the X-API-Key header
            3. Example: X-API-Key: drift_live_...

            All API endpoints require authentication unless otherwise specified.
            """
          }
        },
        schemas: %{
          # Common schemas
          "ErrorResponse" => Common.ErrorResponse.schema(),
          "PaginationMeta" => Common.PaginationMeta.schema(),

          # Event schemas
          "EventRequest" => EventApi.EventRequest.schema(),
          "EventResponse" => EventApi.EventResponse.schema(),
          "EventList" => EventApi.EventList.schema(),
          "Event" => EventApi.Event.schema(),

          # Baseline schemas
          "BaselineRequest" => BaselineApi.BaselineRequest.schema(),
          "BaselineResponse" => BaselineApi.BaselineResponse.schema(),
          "Baseline" => BaselineApi.Baseline.schema(),

          # Drift schemas
          "DriftAnalysisRequest" => DriftApi.DriftAnalysisRequest.schema(),
          "DriftAnalysisResponse" => DriftApi.DriftAnalysisResponse.schema(),
          "DriftDetection" => DriftApi.DriftDetection.schema(),

          # Risk schemas
          "RiskScore" => RiskApi.RiskScore.schema(),
          "RiskComponent" => RiskApi.RiskComponent.schema(),

          # Analytics schemas
          "TrendData" => AnalyticsApi.TrendData.schema(),
          "DistributionData" => AnalyticsApi.DistributionData.schema(),

          # Alert schemas
          "AlertRequest" => AlertApi.AlertRequest.schema(),
          "AlertResponse" => AlertApi.AlertResponse.schema(),
          "Alert" => AlertApi.Alert.schema(),

          # Governance schemas
          "Decision" => GovernanceSchemas.Decision.schema(),
          "DecisionInput" => GovernanceSchemas.DecisionInput.schema(),
          "DecisionList" => GovernanceSchemas.DecisionList.schema(),
          "DecisionDetails" => GovernanceSchemas.DecisionDetails.schema(),
          "NonConclusion" => GovernanceSchemas.NonConclusion.schema(),
          "NonConclusionInput" => GovernanceSchemas.NonConclusionInput.schema(),
          "NonConclusionList" => GovernanceSchemas.NonConclusionList.schema(),
          "RiskAccumulation" => GovernanceSchemas.RiskAccumulation.schema(),
          "IntentClassification" => GovernanceSchemas.IntentClassification.schema(),
          "IntentClassificationInput" => GovernanceSchemas.IntentClassificationInput.schema(),
          "TimingContext" => GovernanceSchemas.TimingContext.schema(),
          "NarrativeInput" => GovernanceSchemas.NarrativeInput.schema(),
          "NarrativeResponse" => GovernanceSchemas.NarrativeResponse.schema(),
          "AlertRoutingInput" => GovernanceSchemas.AlertRoutingInput.schema(),
          "AlertRoutingResponse" => GovernanceSchemas.AlertRoutingResponse.schema(),

          # Product schemas
          "ContractResponse" => ProductSchemas.ContractResponse.schema(),
          "CapabilitiesResponse" => ProductSchemas.CapabilitiesResponse.schema(),
          "ComplianceFrameworksResponse" => ProductSchemas.ComplianceFrameworksResponse.schema(),
          "ManifestResponse" => ProductSchemas.ManifestResponse.schema(),
          "DemoScenarioResponse" => ProductSchemas.DemoScenarioResponse.schema(),
          "TelemetryResponse" => ProductSchemas.TelemetryResponse.schema(),
          "ComplianceOverviewResponse" => ProductSchemas.ComplianceOverviewResponse.schema()
        }
      },
      tags: [
        %{
          name: "Events",
          description: "Event ingestion and management operations"
        },
        %{
          name: "Baselines",
          description: "Baseline creation and management"
        },
        %{
          name: "Drift Detection",
          description: "Drift analysis and detection operations"
        },
        %{
          name: "Risk Assessment",
          description: "Risk scoring and impact analysis"
        },
        %{
          name: "Analytics",
          description: "Trend analysis and statistics"
        },
        %{
          name: "Alerts",
          description: "Alert configuration and management"
        },
        %{
          name: "Governance",
          description: "AI governance, compliance, and decision tracking for HRAiME compliance"
        },
        %{
          name: "Product",
          description:
            "Product information, enterprise contract, capabilities, and compliance frameworks"
        }
      ]
    }
  end

  defp servers_for_environment do
    [
      %OpenApiSpex.Server{
        url: "/",
        description: "Current server (relative URL)",
        variables: %{}
      }
    ]
  end
end
