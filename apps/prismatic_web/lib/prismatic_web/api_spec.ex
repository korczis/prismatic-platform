defmodule PrismaticWeb.ApiSpec do
  @moduledoc """
  OpenAPI specification for the Prismatic Platform API.

  This module defines the complete OpenAPI 3.0 specification for all API endpoints,
  including MCP (Model Context Protocol) routes, OSINT operations, investigations,
  and system monitoring endpoints.

  ## Design Philosophy

  - **Comprehensive Documentation**: Every endpoint is fully documented with examples
  - **Type Safety**: All request/response schemas are strictly typed
  - **Consistent Patterns**: Following REST and OpenAPI best practices
  - **Developer Experience**: Rich examples and clear error responses
  - **MCP Integration**: Full support for Claude Code introspection protocols

  ## API Categories

  1. **MCP (Model Context Protocol)**: Claude Code introspection and tool execution
  2. **OSINT Intelligence**: Open source intelligence operations and reports
  3. **Due Diligence**: M&A investigation and analysis endpoints
  4. **System Monitoring**: Health checks, metrics, and adapter status
  5. **Agent Registry**: Multi-agent system coordination and management

  ## Usage

  The specification is automatically served at:
  - `/api/openapi` - OpenAPI JSON specification
  - `/swaggerui` - Interactive Swagger UI documentation
  """

  @behaviour OpenApiSpex.OpenApi

  alias OpenApiSpex.Contact
  alias OpenApiSpex.Info
  alias OpenApiSpex.License
  alias OpenApiSpex.OpenApi
  alias OpenApiSpex.Paths
  alias OpenApiSpex.Server
  alias PrismaticWeb.Endpoint
  alias PrismaticWeb.Router

  @impl OpenApi
  @spec spec() :: term()
  def spec do
    %OpenApi{
      servers: [
        # Development server
        Server.from_endpoint(Endpoint),
        # Production servers will be added based on deployment
        %Server{
          url: "https://prismatic-prod.fly.dev",
          description: "Production server"
        }
      ],
      info: %Info{
        title: "Prismatic Platform API",
        description: """
        **Comprehensive Intelligence Platform API**

        The Prismatic Platform provides a unified API for:

        ## 🔍 OSINT Intelligence Operations
        - **27,000+ EU Data Sources**: Comprehensive European intelligence coverage
        - **Real-time Analysis**: Email, domain, IP, social media investigations
        - **Multi-engine OSINT**: Coordinated search across specialized platforms
        - **Czech Legal Intelligence**: Business registry, court cases, enforcement

        ## 🎯 Model Context Protocol (MCP)
        - **Claude Code Integration**: Direct introspection and tool execution
        - **State Management**: Runtime state inspection and manipulation
        - **Event Streaming**: Real-time development workflow integration
        - **Tool Registry**: Dynamic tool discovery and execution

        ## 🏢 Due Diligence & M&A Intelligence
        - **Business Intelligence**: Corporate structure and financial analysis
        - **Risk Assessment**: Comprehensive risk profiling and compliance
        - **Asset Discovery**: Hidden asset identification and valuation
        - **Cross-border Analysis**: International business relationship mapping

        ## ⚡ High-Performance Architecture
        - **Elixir/Phoenix**: Fault-tolerant, concurrent processing
        - **Real-time Updates**: Phoenix LiveView and WebSocket integration
        - **Multi-adapter Storage**: ETS, PostgreSQL, Meilisearch, Graph DB
        - **Agent Coordination**: 550+ specialized AI agents

        ## 🔒 Security & Compliance
        - **GDPR Compliant**: Privacy-first intelligence gathering
        - **Rate Limiting**: Intelligent throttling and backpressure
        - **Audit Logging**: Comprehensive operation tracking
        - **Role-based Access**: Granular permission system

        ## 📊 Business Intelligence
        - **Real-time Dashboards**: Chart.js integration with live metrics
        - **Performance Analytics**: Latency, throughput, success rates
        - **Capacity Planning**: Resource utilization and scaling insights
        - **Health Monitoring**: System-wide health and alert management

        All endpoints follow REST principles with comprehensive error handling,
        rate limiting, and detailed response schemas for reliable integration.
        """,
        version: :prismatic_web |> Application.spec(:vsn) |> to_string(),
        contact: %Contact{
          name: "Prismatic Platform Team",
          url: "https://github.com/your-org/prismatic-platform"
        },
        license: %License{
          name: "MIT",
          url: "https://opensource.org/licenses/MIT"
        }
      },
      # Extract paths from router with strict allowlist filtering
      paths: filter_paths_allowlist(Paths.from_router(Router)),
      components: %{
        schemas: %{
          # Common schemas
          "Error" => %OpenApiSpex.Schema{
            title: "Error Response",
            description: "Standard error response format",
            type: :object,
            properties: %{
              error: %OpenApiSpex.Schema{
                type: :string,
                description: "Error message",
                example: "Invalid request parameters"
              },
              code: %OpenApiSpex.Schema{
                type: :string,
                description: "Error code for programmatic handling",
                example: "INVALID_PARAMS"
              },
              details: %OpenApiSpex.Schema{
                type: :object,
                description: "Additional error details",
                additionalProperties: true
              }
            },
            required: [:error],
            example: %{
              "error" => "Resource not found",
              "code" => "NOT_FOUND",
              "details" => %{
                "resource" => "investigation",
                "id" => "inv-123"
              }
            }
          },
          "HealthCheck" => %OpenApiSpex.Schema{
            title: "Health Check Response",
            description: "System health status",
            type: :object,
            properties: %{
              status: %OpenApiSpex.Schema{
                type: :string,
                enum: ["healthy", "degraded", "unhealthy"],
                description: "Overall system health status"
              },
              timestamp: %OpenApiSpex.Schema{
                type: :string,
                format: :"date-time",
                description: "Health check timestamp"
              },
              version: %OpenApiSpex.Schema{
                type: :string,
                description: "Application version"
              },
              uptime_seconds: %OpenApiSpex.Schema{
                type: :integer,
                description: "System uptime in seconds"
              },
              checks: %OpenApiSpex.Schema{
                type: :object,
                description: "Individual component health checks",
                additionalProperties: %OpenApiSpex.Schema{
                  type: :object,
                  properties: %{
                    status: %OpenApiSpex.Schema{type: :string, enum: ["ok", "error"]},
                    latency_ms: %OpenApiSpex.Schema{type: :integer},
                    details: %OpenApiSpex.Schema{type: :object, additionalProperties: true}
                  }
                }
              }
            },
            required: [:status, :timestamp, :version],
            example: %{
              "status" => "healthy",
              "timestamp" => "2025-01-10T14:30:00Z",
              "version" => "0.1.0",
              "uptime_seconds" => 86_400,
              "checks" => %{
                "database" => %{
                  "status" => "ok",
                  "latency_ms" => 5,
                  "details" => %{"connections" => 10}
                },
                "meilisearch" => %{
                  "status" => "ok",
                  "latency_ms" => 12,
                  "details" => %{"indexes" => 5}
                }
              }
            }
          },
          # MCP (Model Context Protocol) schemas - call schema() function from macro
          "MCPResponse" => PrismaticWeb.Schemas.MCPSchemas.MCPResponse.schema(),
          "MCPError" => PrismaticWeb.Schemas.MCPSchemas.MCPError.schema(),
          "MCPExecRequest" => PrismaticWeb.Schemas.MCPSchemas.MCPExecRequest.schema(),
          "MCPExecResponse" => PrismaticWeb.Schemas.MCPSchemas.MCPExecResponse.schema(),
          "MCPManifest" => PrismaticWeb.Schemas.MCPSchemas.MCPManifest.schema(),
          "MCPState" => PrismaticWeb.Schemas.MCPSchemas.MCPState.schema(),
          "MCPTool" => PrismaticWeb.Schemas.MCPSchemas.MCPTool.schema(),
          "MCPToolsRegistry" => PrismaticWeb.Schemas.MCPSchemas.MCPToolsRegistry.schema(),
          "MCPStateParams" => PrismaticWeb.Schemas.MCPSchemas.MCPStateParams.schema(),
          # Mirror diagnostic schemas
          "MirrorResponse" => PrismaticWeb.Schemas.MirrorSchemas.MirrorResponse.schema(),
          "MirrorError" => PrismaticWeb.Schemas.MirrorSchemas.MirrorError.schema(),
          # CER (Critical Entity Resilience) API schemas
          "CerScreeningRequest" => PrismaticWeb.Schemas.CerSchemas.ScreeningRequest.schema(),
          "CerScreeningResponse" => PrismaticWeb.Schemas.CerSchemas.ScreeningResponse.schema(),
          "CerBatchScreeningRequest" => PrismaticWeb.Schemas.CerSchemas.BatchScreeningRequest.schema(),
          "CerBatchScreeningResponse" => PrismaticWeb.Schemas.CerSchemas.BatchScreeningResponse.schema(),
          "CerVettingRequest" => PrismaticWeb.Schemas.CerSchemas.VettingRequest.schema(),
          "CerVettingResponse" => PrismaticWeb.Schemas.CerSchemas.VettingResponse.schema(),
          "CerRiskAssessmentRequest" => PrismaticWeb.Schemas.CerSchemas.RiskAssessmentRequest.schema(),
          "CerRiskAssessmentResponse" => PrismaticWeb.Schemas.CerSchemas.RiskAssessmentResponse.schema(),
          "CerReportRequest" => PrismaticWeb.Schemas.CerSchemas.ReportRequest.schema(),
          "CerReportResponse" => PrismaticWeb.Schemas.CerSchemas.ReportResponse.schema(),
          "CerReportListResponse" => PrismaticWeb.Schemas.CerSchemas.ReportListResponse.schema(),
          "CerReportStatusResponse" => PrismaticWeb.Schemas.CerSchemas.ReportStatusResponse.schema(),
          "CerFinding" => PrismaticWeb.Schemas.CerSchemas.Finding.schema(),
          "CerBeneficialOwner" => PrismaticWeb.Schemas.CerSchemas.BeneficialOwner.schema(),
          "CerLegalIssue" => PrismaticWeb.Schemas.CerSchemas.LegalIssue.schema(),
          "CerHealthResponse" => PrismaticWeb.Schemas.CerSchemas.HealthResponse.schema(),
          "CerError" => PrismaticWeb.Schemas.CerSchemas.CerError.schema(),
          "CerRateLimitError" => PrismaticWeb.Schemas.CerSchemas.RateLimitError.schema(),
          # Decision Core schemas
          "DecisionRequest" => PrismaticWeb.Schemas.DecisionCoreSchemas.DecisionRequest.schema(),
          "DecisionTrace" => PrismaticWeb.Schemas.DecisionCoreSchemas.DecisionTrace.schema(),
          "OutcomeRequest" => PrismaticWeb.Schemas.DecisionCoreSchemas.OutcomeRequest.schema(),
          "OutcomeResponse" => PrismaticWeb.Schemas.DecisionCoreSchemas.OutcomeResponse.schema(),
          "CalibrationSummary" => PrismaticWeb.Schemas.DecisionCoreSchemas.CalibrationSummary.schema(),
          "DecisionListItem" => PrismaticWeb.Schemas.DecisionCoreSchemas.DecisionListItem.schema()
        },
        securitySchemes: %{
          "SessionCookie" => %{
            type: "apiKey",
            in: "cookie",
            name: "_prismatic_key",
            description: "Session cookie for web authentication (read-only in API docs)"
          },
          "ApiToken" => %{
            type: "http",
            scheme: "bearer",
            bearerFormat: "prism_xxx",
            description: "Opaque API token with prefix"
          },
          "JWT" => %{
            type: "http",
            scheme: "bearer",
            bearerFormat: "JWT",
            description: "Optional signed JWT token"
          },
          "CerApiKey" => %{
            type: "apiKey",
            in: "header",
            name: "X-API-Key",
            description: "CER API Key for Critical Entity Resilience endpoints. Format: cer_xxx..."
          }
        }
      },
      security: [
        %{"ApiToken" => ["read"]},
        %{"JWT" => ["read"]}
      ],
      tags: [
        %{
          name: "MCP",
          description: """
          **Model Context Protocol Integration**

          Claude Code introspection and tool execution endpoints. These endpoints
          provide direct integration with development workflows, allowing real-time
          inspection of system state, tool discovery, and command execution.

          **Key Features**:
          - System state introspection
          - Dynamic tool discovery
          - Event streaming for development workflows
          - Real-time execution monitoring
          """
        },
        %{
          name: "OSINT",
          description: """
          **Open Source Intelligence Operations**

          Comprehensive intelligence gathering and analysis endpoints covering
          27,000+ European data sources, real-time analysis capabilities, and
          specialized investigation workflows.

          **Capabilities**:
          - Multi-source intelligence fusion
          - Real-time entity analysis
          - Relationship mapping and visualization
          - Compliance-aware data collection
          """
        },
        %{
          name: "Investigations",
          description: """
          **Due Diligence & Investigation Management**

          M&A intelligence, corporate due diligence, and comprehensive investigation
          workflows with triple-verification and risk assessment capabilities.

          **Features**:
          - Business intelligence analysis
          - Financial forensics and asset discovery
          - Cross-border regulatory compliance
          - Automated risk profiling
          """
        },
        %{
          name: "System",
          description: """
          **System Monitoring & Health**

          Real-time system health monitoring, performance metrics, and administrative
          endpoints for platform management and observability.

          **Monitoring**:
          - Adapter health and performance
          - Real-time metrics and analytics
          - Capacity planning and alerting
          - Audit trail and compliance reporting
          """
        },
        %{
          name: "Agents",
          description: """
          **Multi-Agent System Coordination**

          Management and coordination of 550+ specialized AI agents for intelligence
          gathering, analysis, and automated workflows.

          **Agent Types**:
          - OSINT specialists and coordinators
          - Legal and compliance experts
          - Financial analysis and risk assessment
          - Technical and infrastructure management
          """
        },
        %{
          name: "Diagnostics",
          description: """
          **Diagnostic & Development Tools**

          HTTP/SSE/WebSocket mirror endpoints with chaos engineering for development,
          testing, and debugging of client applications and infrastructure.

          **Features**:
          - Complete request echo (headers, body, params, method)
          - Chaos engineering (delay, jitter, drop rate, status override)
          - Session history with configurable TTL
          - PII redaction (Authorization, Cookie headers)
          - Rate limiting (100 req/min)
          """
        },
        %{
          name: "Decisions",
          description: """
          **Decision Core Closed-Loop Pipeline**

          Deterministic decision-making pipeline with hypothesis generation,
          evaluation, outcome tracking, and calibration feedback loop.

          **Capabilities**:
          - Submit decisions and run full pipeline
          - Retrieve decision traces with full audit trail
          - Record real-world outcomes
          - Calibration summary with per-bucket breakdown
          - Deterministic reproducibility via SHA-256 fingerprints
          """
        },
        %{
          name: "CER",
          description: """
          **Critical Entity Resilience (CER) Compliance API**

          Czech compliance operations under Law 266/2025 Sb. and Law 264/2025 Sb. (NIS2 transposition).
          Provides complete screening, vetting, and reporting capabilities for critical infrastructure operators.

          **Employee Screening** (POST /api/cer/screen):
          - Identity verification and criminal record checks
          - OSINT profiling and adverse media monitoring
          - PEP and sanctions screening
          - Risk scoring and compliance determination

          **Supplier Vetting** (POST /api/cer/vet):
          - Beneficial ownership analysis (25%+ stake identification)
          - Financial health assessment
          - Legal status verification (insolvency, court cases, enforcement)
          - Czech registry integration (ARES, ISIR, Justice Portal)

          **Risk Assessment** (POST /api/cer/risk):
          - Real-time risk scoring with configurable thresholds
          - Factor-based analysis with impact weighting
          - Compliance recommendations

          **Compliance Reports** (POST /api/cer/reports):
          - CER annual reports (Law 266/2025 s.22)
          - NIS2 incident reports (Law 264/2025 s.16)
          - Due diligence documentation
          - Multiple output formats (PDF, HTML, JSON, XML, CSV)

          **Authentication**: X-API-Key header required for all endpoints.
          **Rate Limits**: Per-endpoint limits (100/min screening, 50/min vetting, 20/min reports).
          """
        }
      ],
      externalDocs: %{
        description: "Prismatic Platform Documentation",
        url: "https://github.com/your-org/prismatic-platform/blob/main/README.md"
      }
    }
  end

  # Strict allowlist filtering for Swagger hygiene hardening
  # Only allows specific endpoints to appear in the OpenAPI documentation.
  # This prevents any subscription/plan endpoints from appearing even if added later.
  #
  # IMPORTANT: This is a STRICT ALLOWLIST approach:
  # - Only endpoints with these exact prefixes will appear in Swagger
  # - Any new endpoints MUST be explicitly added to this list to be visible
  # - This ensures no subscription/plan endpoints can leak through
  #
  # Explicitly BLOCKED (will never appear):
  # - /api/v1/billing/subscription*
  # - /api/v1/billing/plans*
  # - Any endpoints not in the allowlist
  #
  @spec filter_paths_allowlist(map()) :: map()
  defp filter_paths_allowlist(paths) do
    # STRICT ALLOWLIST - Only these prefixes are allowed in Swagger/OpenAPI
    allowed_prefixes = [
      # Analysis endpoints
      "/api/v1/analyze",

      # Billing endpoints - ONLY credit-based operations (NO subscriptions/plans)
      "/api/v1/billing/credits",
      "/api/v1/billing/payment_methods",
      "/api/v1/billing/invoices",
      "/api/v1/billing/webhooks",

      # Health and monitoring
      "/api/health",

      # OpenAPI documentation endpoints
      "/api/openapi",

      # MCP endpoints (protocol + v1 API)
      "/api/mcp",
      "/api/v1/mcp",

      # OSINT endpoints (direct + v1 auto-dispatch for all 131 self-registered tools)
      "/api/osint",
      "/api/v1/osint",

      # Investigation endpoints
      "/api/investigations",

      # System endpoints
      "/api/system",

      # Agent endpoints
      "/api/agents",

      # CER endpoints
      "/api/cer",

      # Mirror/diagnostics endpoints
      "/api/mirror",

      # Decision Core endpoints
      "/api/v1/decisions"
    ]

    paths
    |> Enum.filter(fn {path, _path_item} ->
      # Check if the path starts with any of the allowed prefixes
      Enum.any?(allowed_prefixes, fn prefix ->
        # Exact match or starts with prefix followed by / or end of string
        path == prefix || String.starts_with?(path, prefix <> "/") || String.starts_with?(path, prefix <> ".")
      end)
    end)
    |> Map.new()
  end
end
