defmodule PrismaticPerimeterWeb.ApiSpec do
  @moduledoc """
  OpenAPI specification for Prismatic Perimeter EASM API

  External Attack Surface Management (EASM) platform providing:
  - Security ratings and scoring
  - Asset discovery and inventory
  - Compliance assessment (NIS2, ZKB)
  - Risk scoring and vulnerability detection
  """

  alias OpenApiSpex.{OpenApi, Info}
  alias PrismaticPerimeterWeb.CanonicalRouter

  alias PrismaticPerimeterWeb.Schemas.{
    SecurityRatingApi,
    AssetDiscoveryApi,
    DiscoveryApi,
    Common
  }

  @behaviour OpenApi

  @impl OpenApi
  def spec do
    %OpenApi{
      info: %Info{
        title: "Prismatic Perimeter EASM API",
        version: "1.0.0",
        description: """
        ## Prismatic Perimeter - External Attack Surface Management

        Production API for comprehensive EASM operations competing with BitSight, Black Kite, and SecurityScorecard.

        ### Core Features:

        #### Security Ratings
        - **Letter Grades**: A-F security ratings based on comprehensive analysis
        - **Numeric Scores**: 300-900 point scoring system
        - **Industry Benchmarking**: Percentile ranking within industry
        - **Trend Analysis**: Historical rating changes and trajectory

        #### Asset Discovery
        - **Domains**: Subdomain enumeration and discovery
        - **IP Addresses**: Network infrastructure mapping
        - **Certificates**: SSL/TLS certificate inventory
        - **Cloud Resources**: AWS, Azure, GCP asset detection
        - **Services**: Port scanning and service identification
        - **Technologies**: Technology stack fingerprinting

        #### Compliance Assessment
        - **NIS2 Directive**: EU Directive 2022/2555 compliance
        - **ZKB 264/2025**: Czech cybersecurity law compliance
        - **Evidence-Based**: Automated evidence collection
        - **Gap Analysis**: Compliance gap identification
        - **Remediation**: Actionable remediation guidance

        #### Risk Scoring
        - **Evidence-Based**: Risk scores backed by verifiable evidence
        - **Confidence Levels**: Uncertainty quantification
        - **Impact Assessment**: Business impact analysis
        - **Prioritization**: Risk-based vulnerability prioritization

        #### Vulnerability Detection
        - **CVE Tracking**: Known vulnerability identification
        - **Exposure Detection**: Internet-facing vulnerability assessment
        - **Configuration Issues**: Security misconfigurations
        - **Patch Management**: Missing security updates
        """
      },
      servers: servers_for_environment(),
      paths: OpenApiSpex.Paths.from_router(CanonicalRouter),
      components: %OpenApiSpex.Components{
        securitySchemes: %{
          "ApiKeyAuth" => %OpenApiSpex.SecurityScheme{
            type: "apiKey",
            in: :header,
            name: "X-API-Key",
            description: """
            API Key authentication for programmatic access.

            To authenticate:
            1. Obtain your API key from the Perimeter dashboard
            2. Include the API key in the X-API-Key header
            3. Example: X-API-Key: sk_live_...

            All API endpoints require authentication unless otherwise specified.
            """
          }
        },
        schemas: get_schemas()
      },
      tags: [
        %{
          name: "Health",
          description: "Service health and dependency status"
        },
        %{
          name: "Security Ratings",
          description: "Security rating and scoring operations"
        },
        %{
          name: "Asset Discovery",
          description: "Asset discovery and inventory management"
        },
        %{
          name: "Discovery",
          description: "STRICT atomic discovery with all-or-nothing persistence"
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

  defp get_schemas do
    # CANONICAL SCHEMAS ONLY - matching MVP specification
    %{
      # Common schemas
      "ErrorResponse" => Common.ErrorResponse,
      "HealthResponse" => Common.HealthResponse,
      "PaginationMeta" => Common.PaginationMeta,

      # Security Rating schemas (Phase 3)
      "SecurityRatingRequest" => SecurityRatingApi.SecurityRatingRequest,
      "SecurityRatingResponse" => SecurityRatingApi.SecurityRatingResponse,
      "SecurityRating" => SecurityRatingApi.SecurityRating,
      "RatingTrend" => SecurityRatingApi.RatingTrend,

      # Asset Discovery schemas (Phase 2)
      "AssetDiscoveryRequest" => AssetDiscoveryApi.AssetDiscoveryRequest,
      "AssetDiscoveryResponse" => AssetDiscoveryApi.AssetDiscoveryResponse,
      "Asset" => AssetDiscoveryApi.Asset,
      "AssetList" => AssetDiscoveryApi.AssetList,
      "AssetDetails" => AssetDiscoveryApi.AssetDetails,

      # Discovery schemas (Phase 2 - STRICT Atomic)
      "DiscoveryRequest" => DiscoveryApi.DiscoveryRequest,
      "DiscoveryResponse" => DiscoveryApi.DiscoveryResponse,
      "DiscoveryAsset" => DiscoveryApi.DiscoveryAsset,
      "DiscoveryList" => DiscoveryApi.DiscoveryList,
      "DiscoveryErrorResponse" => DiscoveryApi.DiscoveryErrorResponse
    }
  end
end
