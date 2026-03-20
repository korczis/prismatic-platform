# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticWeb.ApiSpecs.PerimeterSpec do
  @moduledoc """
  OpenAPI 3.0 specification for Prismatic Perimeter API.

  Enterprise-grade external attack surface management API documentation.
  """

  @behaviour OpenApiSpex.OpenApi

  alias OpenApiSpex.Components
  alias OpenApiSpex.Info
  alias OpenApiSpex.OpenApi
  alias OpenApiSpex.Paths
  alias OpenApiSpex.SecurityScheme
  alias OpenApiSpex.Server
  alias PrismaticWeb.Router

  # Note: Endpoint alias previously unused - removed per ZERO-WARNING compliance

  @impl OpenApi
  def spec do
    OpenApiSpex.resolve_schema_modules(%OpenApi{
      info: %Info{
        title: "Prismatic Perimeter API",
        version: "1.0.0",
        description: """
        # Prismatic Perimeter - External Attack Surface Management

        Enterprise-grade EASM API competitive with BitSight, Black Kite, and SecurityScorecard.

        ## Features

        - **Attack Surface Discovery** - Comprehensive asset discovery and enumeration
        - **Security Ratings** - Industry-standard A-F security grades
        - **Risk Scoring** - Evidence-based unified risk assessment
        - **Compliance** - NIS2 Directive and Czech ZKB 264/2025 compliance
        - **CVE Inference** - Passive vulnerability detection
        - **Breach Detection** - Privacy-preserving breach monitoring
        - **Continuous Monitoring** - Real-time attack surface monitoring

        ## Authentication

        All API endpoints require authentication using an API key passed in the `X-API-Key` header:

        ```bash
        curl -H "X-API-Key: ***REMOVED***" https://api.prismatic.com/api/perimeter/health
        ```

        Contact your administrator to obtain an API key.

        ## Rate Limits

        | Endpoint Type | Limit |
        |--------------|-------|
        | Discovery | 10 requests/hour |
        | Monitoring | 1000 requests/hour |
        | Standard | 100 requests/minute |

        Rate limit information is returned in response headers:
        - `X-RateLimit-Limit` - Maximum requests allowed
        - `X-RateLimit-Remaining` - Requests remaining
        - `X-RateLimit-Reset` - Time when limit resets (Unix timestamp)

        ## Error Handling

        All errors follow a consistent format:

        ```json
        {
          "success": false,
          "error": "Error description",
          "code": "ERROR_CODE",
          "details": {}
        }
        ```

        ### HTTP Status Codes

        | Code | Meaning |
        |------|---------|
        | 200 | Success |
        | 201 | Created |
        | 400 | Bad Request - Invalid parameters |
        | 401 | Unauthorized - Invalid/missing API key |
        | 403 | Forbidden - Insufficient permissions |
        | 404 | Not Found - Resource not found |
        | 429 | Too Many Requests - Rate limit exceeded |
        | 500 | Internal Server Error |

        ## Webhooks

        Configure webhooks to receive real-time alerts:

        ```json
        {
          "event": "finding_detected",
          "severity": "high",
          "domain": "example.com", # REAL:DOCTEST_OK - documentation/test example
          "finding": {
            "type": "exposed_service",
            "details": "..."
          },
          "timestamp": "2025-12-27T10:00:00Z"
        }
        ```

        ## SDK Support

        Official SDKs available for:
        - Python
        - Node.js
        - Ruby
        - Go
        - Java

        ## Support

        - Documentation: https://docs.prismatic.com/perimeter
        - API Support: api-support@prismatic.com
        - Emergency: +1-555-PERIMETER
        """,
        contact: %{
          name: "Prismatic API Support",
          email: "api-support@prismatic.com",
          url: "https://docs.prismatic.com/perimeter"
        },
        license: %{name: "Commercial", url: "https://prismatic.com/terms"}
      },
      servers: [
        %Server{url: "https://api.prismatic.com", description: "Production"},
        %Server{url: "https://api-staging.prismatic.com", description: "Staging"},
        %Server{url: "http://localhost:4000", description: "Development"}
      ],
      paths: Paths.from_router(Router),
      components: %Components{
        securitySchemes: %{
          "ApiKeyAuth" => %SecurityScheme{
            type: "apiKey",
            name: "X-API-Key",
            in: "header",
            description: "API key for authentication. Contact your administrator to obtain a key."
          }
        }
      },
      security: [%{"ApiKeyAuth" => []}],
      tags: [
        %{
          name: "Perimeter",
          description: """
          External Attack Surface Management endpoints for comprehensive security monitoring.

          These endpoints provide enterprise-grade capabilities for discovering, monitoring, and
          assessing external attack surfaces.
          """
        },
        %{name: "Discovery", description: "Asset discovery and enumeration endpoints"},
        %{name: "Ratings", description: "Security rating and scoring endpoints"},
        %{name: "Compliance", description: "Regulatory compliance assessment endpoints"},
        %{name: "Monitoring", description: "Continuous monitoring and alerting endpoints"},
        %{name: "Analysis", description: "Security analysis and vulnerability detection endpoints"}
      ]
    })
  end
end
