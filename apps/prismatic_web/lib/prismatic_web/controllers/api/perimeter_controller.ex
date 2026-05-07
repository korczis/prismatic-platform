# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticWeb.API.PerimeterController do
  @moduledoc """
  REST API for Prismatic Perimeter - External Attack Surface Management.

  Provides comprehensive EASM capabilities competitive with BitSight, SecurityScorecard:
  - Attack surface discovery and monitoring
  - Security ratings (A-F)
  - Risk scoring
  - Compliance assessment (NIS2, ZKB 264/2025)
  - CVE inference
  - Breach detection

  ## Authentication

  All endpoints require API key authentication via `X-API-Key` header.

  ## Rate Limiting

  - **Standard**: 100 requests per minute
  - **Discovery**: 10 requests per hour
  - **Monitoring**: 1000 requests per hour

  ## Examples

      # Discover attack surface
      curl -X POST https://api.example.com/api/perimeter/discover \\
        -H "X-API-Key: ***REMOVED***" \\
        -H "Content-Type: application/json" \\
        -d '{"domain": "example.com", "depth": "deep"}' # REAL:DOCTEST_OK - documentation/test example

      # Get security rating
      curl https://api.example.com/api/perimeter/rating/example.com \\
        -H "X-API-Key: ***REMOVED***"
  """

  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias PrismaticWeb.API.Perimeter.Schemas.AuditExportResponse
  alias PrismaticWeb.API.Perimeter.Schemas.BreachDetectionResponse
  alias PrismaticWeb.API.Perimeter.Schemas.CVEInferenceResponse
  alias PrismaticWeb.API.Perimeter.Schemas.ComplianceRequest
  alias PrismaticWeb.API.Perimeter.Schemas.ComplianceResponse
  alias PrismaticWeb.API.Perimeter.Schemas.DiscoverRequest
  alias PrismaticWeb.API.Perimeter.Schemas.DiscoverResponse
  alias PrismaticWeb.API.Perimeter.Schemas.ErrorResponse
  alias PrismaticWeb.API.Perimeter.Schemas.ExposureResponse
  alias PrismaticWeb.API.Perimeter.Schemas.MonitoringRequest
  alias PrismaticWeb.API.Perimeter.Schemas.MonitoringResponse
  alias PrismaticWeb.API.Perimeter.Schemas.RatingResponse
  alias PrismaticWeb.API.Perimeter.Schemas.RemediationResponse
  alias PrismaticWeb.API.Perimeter.Schemas.ReplayResponse
  alias PrismaticWeb.API.Perimeter.Schemas.RiskAssessmentResponse
  alias PrismaticWeb.API.Perimeter.Schemas.SnapshotResponse

  # Configurable backend modules for testing
  @perimeter_mod Application.compile_env(:prismatic_web, :perimeter_module, PrismaticPerimeter)
  @exposure_mod Application.compile_env(:prismatic_web, :exposure_analyzer_module, PrismaticPerimeter.Exposure.Analyzer)
  @cve_mod Application.compile_env(:prismatic_web, :cve_inference_module, PrismaticPerimeter.CVE.Inference)
  @breach_mod Application.compile_env(:prismatic_web, :breach_detector_module, PrismaticPerimeter.Breach.Detector)
  @remediation_mod Application.compile_env(
                     :prismatic_web,
                     :remediation_recommender_module,
                     PrismaticPerimeter.Remediation.Recommender
                   )
  @audit_mod Application.compile_env(:prismatic_web, :audit_exporter_module, PrismaticPerimeter.Audit.Exporter)

  # Runtime getter for modules (allows runtime config override in tests)
  defp perimeter_mod, do: Application.get_env(:prismatic_web, :perimeter_module, @perimeter_mod)
  defp exposure_mod, do: Application.get_env(:prismatic_web, :exposure_analyzer_module, @exposure_mod)
  defp cve_mod, do: Application.get_env(:prismatic_web, :cve_inference_module, @cve_mod)
  defp breach_mod, do: Application.get_env(:prismatic_web, :breach_detector_module, @breach_mod)
  defp remediation_mod, do: Application.get_env(:prismatic_web, :remediation_recommender_module, @remediation_mod)
  defp audit_mod, do: Application.get_env(:prismatic_web, :audit_exporter_module, @audit_mod)

  action_fallback PrismaticWeb.FallbackController

  tags(["Perimeter"])

  # ============================================================================
  # DISCOVERY ENDPOINTS
  # ============================================================================

  @doc """
  Discover external attack surface for a domain.

  Comprehensive discovery of all external-facing assets including:
  - Domains and subdomains
  - IP addresses
  - SSL/TLS certificates
  - Cloud resources
  - Exposed services

  ## Parameters

  - `domain` - Target domain to analyze (required)
  - `depth` - Discovery depth: "shallow", "standard", "deep" (default: "standard")
  - `include` - Asset types to include: ["domains", "ips", "certs", "cloud"]
  - `timeout` - Discovery timeout in seconds (default: 60)

  ## Rate Limit

  10 requests per hour per API key.

  ## Response Codes

  - `200` - Discovery completed successfully
  - `400` - Invalid request parameters
  - `401` - Invalid or missing API key
  - `429` - Rate limit exceeded
  - `500` - Internal server error
  """
  @doc parameters: [
         # REAL:DOCTEST_OK - documentation/test example
         domain: [in: :path, description: "Target domain", type: :string, example: "example.com"]
       ],
       request_body: {"Discovery parameters", "application/json", DiscoverRequest},
       responses: [
         ok: {"Discovery result", "application/json", DiscoverResponse},
         bad_request: {"Invalid request", "application/json", ErrorResponse},
         unauthorized: {"Authentication failed", "application/json", ErrorResponse},
         too_many_requests: {"Rate limit exceeded", "application/json", ErrorResponse}
       ]
  def discover(conn, params) do
    domain = Map.get(params, "domain")
    opts = build_discovery_opts(params)

    case perimeter_mod().discover(domain, opts) do
      {:ok, surface} ->
        conn
        |> put_status(:ok)
        |> json(%{
          success: true,
          data: format_attack_surface(surface),
          timestamp: DateTime.utc_now()
        })

      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{success: false, error: inspect(reason)})
    end
  end

  # ============================================================================
  # RATING ENDPOINTS
  # ============================================================================

  @doc """
  Get security rating for a domain (A-F scale).

  Industry-standard security rating compatible with BitSight/SecurityScorecard:
  - Overall grade (A-F)
  - Numeric score (300-900)
  - Category breakdowns
  - Industry percentile
  - Trend analysis

  ## Response Codes

  - `200` - Rating calculated successfully
  - `401` - Invalid or missing API key
  - `404` - Domain not found
  - `429` - Rate limit exceeded
  """
  @doc parameters: [
         # REAL:DOCTEST_OK - documentation/test example
         domain: [in: :path, description: "Target domain", type: :string, example: "example.com"]
       ],
       responses: [
         ok: {"Security rating", "application/json", RatingResponse},
         not_found: {"Domain not found", "application/json", ErrorResponse}
       ]
  def rating(conn, %{"domain" => domain}) do
    case perimeter_mod().security_rating(domain) do
      {:ok, rating} ->
        json(conn, %{success: true, data: rating})

      {:error, reason} ->
        conn
        |> put_status(:not_found)
        |> json(%{success: false, error: inspect(reason)})
    end
  end

  # ============================================================================
  # RISK ASSESSMENT ENDPOINTS
  # ============================================================================

  @doc """
  Assess unified risk score for a domain.

  Evidence-based risk assessment aggregating:
  - Attack surface findings
  - Threat intelligence matches
  - Vulnerability data
  - Compliance gaps
  - Historical trends

  ## Response Codes

  - `200` - Risk assessment completed
  - `401` - Invalid or missing API key
  - `404` - Domain not found
  """
  @doc parameters: [
         # REAL:DOCTEST_OK - documentation/test example
         domain: [in: :path, description: "Target domain", type: :string, example: "example.com"]
       ],
       responses: [
         ok: {"Risk assessment", "application/json", RiskAssessmentResponse},
         not_found: {"Domain not found", "application/json", ErrorResponse}
       ]
  def risk(conn, %{"domain" => domain}) do
    case perimeter_mod().assess_risk(domain) do
      {:ok, assessment} ->
        json(conn, %{success: true, data: assessment})

      {:error, reason} ->
        conn
        |> put_status(:not_found)
        |> json(%{success: false, error: inspect(reason)})
    end
  end

  # ============================================================================
  # COMPLIANCE ENDPOINTS
  # ============================================================================

  @doc """
  Assess compliance against regulatory frameworks.

  Supported frameworks:
  - `nis2` - EU NIS2 Directive (2022/2555)
  - `zkb` - Czech ZKB 264/2025 Sb. (Cybersecurity Act)

  ## Request Body

  ```json
  {
    "frameworks": ["nis2", "zkb"],
    "include_recommendations": true
  }
  ```

  ## Response Codes

  - `200` - Compliance assessment completed
  - `400` - Invalid framework specified
  - `401` - Invalid or missing API key
  """
  @doc parameters: [
         # REAL:DOCTEST_OK - documentation/test example
         domain: [in: :path, description: "Target domain", type: :string, example: "example.com"]
       ],
       request_body: {"Compliance frameworks", "application/json", ComplianceRequest},
       responses: [
         ok: {"Compliance assessment", "application/json", ComplianceResponse},
         bad_request: {"Invalid request", "application/json", ErrorResponse}
       ]
  def compliance(conn, %{"domain" => domain} = params) do
    frameworks = parse_frameworks(params["frameworks"])
    opts = Keyword.new(Map.get(params, "opts", %{}))

    case perimeter_mod().assess_compliance(domain, frameworks, opts) do
      {:ok, assessment} ->
        json(conn, %{success: true, data: assessment})

      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{success: false, error: inspect(reason)})
    end
  end

  # ============================================================================
  # MONITORING ENDPOINTS
  # ============================================================================

  @doc """
  Start continuous monitoring for a domain.

  ## Request Body

  ```json
  {
    "check_interval": 60,
    "alert_threshold": "medium",
    "webhook_url": "https://example.com/webhooks/perimeter"
  }
  ```

  ## Response Codes

  - `201` - Monitoring started successfully
  - `400` - Invalid request parameters
  - `401` - Invalid or missing API key
  """
  @doc parameters: [
         # REAL:DOCTEST_OK - documentation/test example
         domain: [in: :path, description: "Target domain", type: :string, example: "example.com"]
       ],
       request_body: {"Monitoring configuration", "application/json", MonitoringRequest},
       responses: [
         created: {"Monitoring started", "application/json", MonitoringResponse},
         bad_request: {"Invalid request", "application/json", ErrorResponse}
       ]
  def start_monitoring(conn, %{"domain" => domain} = params) do
    opts = build_monitoring_opts(params)

    case perimeter_mod().start_monitoring(domain, opts) do
      {:ok, monitor_id} ->
        conn
        |> put_status(:created)
        |> json(%{
          success: true,
          data: %{
            monitor_id: monitor_id,
            domain: domain,
            status: "active"
          }
        })

      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{success: false, error: inspect(reason)})
    end
  end

  @doc """
  Stop monitoring for a domain.
  """
  @doc parameters: [
         monitor_id: [in: :path, description: "Monitor ID", type: :string]
       ],
       responses: [
         ok: {"Monitoring stopped", "application/json", %{success: true}},
         not_found: {"Monitor not found", "application/json", ErrorResponse}
       ]
  def stop_monitoring(conn, %{"monitor_id" => monitor_id}) do
    case perimeter_mod().stop_monitoring(monitor_id) do
      :ok ->
        json(conn, %{success: true, message: "Monitoring stopped"})

      {:error, reason} ->
        conn
        |> put_status(:not_found)
        |> json(%{success: false, error: inspect(reason)})
    end
  end

  @doc """
  Get monitoring status.
  """
  @doc parameters: [
         monitor_id: [in: :path, description: "Monitor ID", type: :string]
       ],
       responses: [
         ok: {"Monitoring status", "application/json", MonitoringResponse},
         not_found: {"Monitor not found", "application/json", ErrorResponse}
       ]
  def monitoring_status(conn, %{"monitor_id" => monitor_id}) do
    case perimeter_mod().get_monitoring_status(monitor_id) do
      {:ok, status} ->
        json(conn, %{success: true, data: status})

      {:error, reason} ->
        conn
        |> put_status(:not_found)
        |> json(%{success: false, error: inspect(reason)})
    end
  end

  # ============================================================================
  # EXPOSURE ANALYSIS ENDPOINTS
  # ============================================================================

  @doc """
  Analyze exposure and configuration issues.

  Comprehensive analysis of:
  - SSL/TLS configuration (grade A-F)
  - Security headers (HSTS, CSP, etc.)
  - DNS/Email security (SPF, DKIM, DMARC)
  - Cloud misconfigurations
  """
  @doc parameters: [
         # REAL:DOCTEST_OK - documentation/test example
         domain: [in: :path, description: "Target domain", type: :string, example: "example.com"]
       ],
       responses: [
         ok: {"Exposure analysis", "application/json", ExposureResponse}
       ]
  def exposure(conn, %{"domain" => domain}) do
    case exposure_mod().analyze(domain) do
      {:ok, analysis} ->
        json(conn, %{success: true, data: analysis})

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{success: false, error: inspect(reason)})
    end
  end

  # ============================================================================
  # CVE INFERENCE ENDPOINTS
  # ============================================================================

  @doc """
  Infer potential CVEs through passive analysis.

  No exploitation - passive fingerprinting only:
  - Technology detection
  - Version identification
  - CVE database correlation
  - EPSS scores
  - KEV catalog matches
  """
  @doc parameters: [
         # REAL:DOCTEST_OK - documentation/test example
         domain: [in: :path, description: "Target domain", type: :string, example: "example.com"]
       ],
       responses: [
         ok: {"CVE inference result", "application/json", CVEInferenceResponse}
       ]
  def cve_inference(conn, %{"domain" => domain}) do
    case cve_mod().infer(domain) do
      {:ok, result} ->
        json(conn, %{success: true, data: result})

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{success: false, error: inspect(reason)})
    end
  end

  # ============================================================================
  # BREACH DETECTION ENDPOINTS
  # ============================================================================

  @doc """
  Detect credential breaches and dark web mentions.

  Privacy-preserving (GDPR-compliant):
  - Domain-based breach lookup
  - Dark web monitoring
  - Paste site detection
  - NO password handling
  """
  @doc parameters: [
         # REAL:DOCTEST_OK - documentation/test example
         domain: [in: :path, description: "Target domain", type: :string, example: "example.com"]
       ],
       responses: [
         ok: {"Breach detection result", "application/json", BreachDetectionResponse}
       ]
  def breaches(conn, %{"domain" => domain}) do
    case breach_mod().detect(domain) do
      {:ok, result} ->
        json(conn, %{success: true, data: result})

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{success: false, error: inspect(reason)})
    end
  end

  # ============================================================================
  # REMEDIATION ENDPOINTS
  # ============================================================================

  @doc """
  Get deterministic remediation recommendations for a domain.

  Provides prioritized remediation recommendations based on:
  - Current security findings
  - Risk scoring
  - Compliance gaps
  - Effort estimation (person-hours, complexity)

  ## Query Parameters

  - `include_implementation` - Include implementation details (default: false)
  - `priority_threshold` - Minimum priority: "low", "medium", "high", "critical" (default: "low")

  ## Response Codes

  - `200` - Recommendations generated successfully
  - `401` - Invalid or missing API key
  - `404` - Domain not found
  """
  @doc parameters: [
         # REAL:DOCTEST_OK - documentation/test example
         domain: [in: :path, description: "Target domain", type: :string, example: "example.com"]
       ],
       responses: [
         ok: {"Remediation recommendations", "application/json", RemediationResponse},
         not_found: {"Domain not found", "application/json", ErrorResponse}
       ]
  def remediation(conn, %{"domain" => domain} = params) do
    opts =
      []
      |> maybe_add_opt(:include_implementation, params["include_implementation"])
      |> maybe_add_opt(:priority_threshold, params["priority_threshold"])

    with {:ok, assessment} <- perimeter_mod().assess_risk(domain),
         {:ok, recommendations} <-
           remediation_mod().recommend(domain, assessment, opts) do
      json(conn, %{
        success: true,
        data: %{
          domain: domain,
          recommendations: recommendations,
          generated_at: DateTime.utc_now()
        }
      })
    else
      {:error, reason} ->
        conn
        |> put_status(:not_found)
        |> json(%{success: false, error: inspect(reason)})
    end
  end

  # ============================================================================
  # AUDIT EXPORT ENDPOINTS
  # ============================================================================

  @doc """
  Export audit-ready assessment report.

  Multi-format export with cryptographic integrity for:
  - NIS2 compliance audits
  - ZKB 264/2025 NÚKIB reporting
  - Regulatory evidence submission
  - Deterministic replay capability

  ## Query Parameters

  - `format` - Export format: "json", "xml", "csv", "html" (default: "json")
  - `include_evidence` - Include full evidence chain (default: true)
  - `sign` - Cryptographically sign export (default: true)

  ## Response Codes

  - `200` - Export generated successfully
  - `401` - Invalid or missing API key
  - `404` - Domain not found
  """
  @doc parameters: [
         # REAL:DOCTEST_OK - documentation/test example
         domain: [in: :path, description: "Target domain", type: :string, example: "example.com"]
       ],
       responses: [
         ok: {"Audit export", "application/json", AuditExportResponse},
         not_found: {"Domain not found", "application/json", ErrorResponse}
       ]
  def audit_export(conn, %{"domain" => domain} = params) do
    # Memory Safety: Use bounded allowlist instead of unbounded String.to_atom/1
    format = PrismaticSafety.AtomSafety.safe_to_atom!(params["format"] || "json", :export_formats, :json)

    opts =
      [format: format]
      |> maybe_add_opt(:include_evidence, params["include_evidence"])
      |> maybe_add_opt(:sign, params["sign"])

    with {:ok, assessment} <- perimeter_mod().assess_risk(domain),
         {:ok, export} <- audit_mod().export(domain, assessment, opts) do
      json(conn, %{
        success: true,
        data: %{
          domain: domain,
          format: format,
          export: export,
          integrity_hash: Map.get(export, :integrity_hash),
          generated_at: DateTime.utc_now()
        }
      })
    else
      {:error, reason} ->
        conn
        |> put_status(:not_found)
        |> json(%{success: false, error: inspect(reason)})
    end
  end

  @doc """
  Create a point-in-time snapshot for deterministic replay.
  """
  @doc parameters: [
         # REAL:DOCTEST_OK - documentation/test example
         domain: [in: :path, description: "Target domain", type: :string, example: "example.com"]
       ],
       responses: [
         created: {"Snapshot created", "application/json", SnapshotResponse},
         bad_request: {"Invalid request", "application/json", ErrorResponse}
       ]
  def create_snapshot(conn, %{"domain" => domain}) do
    with {:ok, assessment} <- perimeter_mod().assess_risk(domain),
         {:ok, snapshot} <- audit_mod().create_snapshot(domain, assessment) do
      conn
      |> put_status(:created)
      |> json(%{
        success: true,
        data: snapshot
      })
    else
      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{success: false, error: inspect(reason)})
    end
  end

  @doc """
  Replay assessment from a snapshot for verification.
  """
  @doc parameters: [
         snapshot_id: [in: :path, description: "Snapshot ID", type: :string]
       ],
       responses: [
         ok: {"Replay result", "application/json", ReplayResponse},
         not_found: {"Snapshot not found", "application/json", ErrorResponse}
       ]
  def replay_snapshot(conn, %{"snapshot_id" => snapshot_id}) do
    case audit_mod().replay(snapshot_id) do
      {:ok, replay} ->
        json(conn, %{
          success: true,
          data: replay
        })

      {:error, reason} ->
        conn
        |> put_status(:not_found)
        |> json(%{success: false, error: inspect(reason)})
    end
  end

  # ============================================================================
  # HEALTH CHECK ENDPOINTS
  # ============================================================================

  @doc """
  Health check endpoint for load balancers and monitoring.
  """
  @doc responses: [
         ok: {"Service healthy", "application/json", %{status: "ok"}}
       ]
  def health(conn, _params) do
    json(conn, %{
      status: "ok",
      service: "prismatic-perimeter",
      version: "1.0.0",
      timestamp: DateTime.utc_now()
    })
  end

  # ============================================================================
  # PRIVATE HELPERS
  # ============================================================================

  defp build_discovery_opts(params) do
    []
    |> maybe_add_opt(:depth, params["depth"])
    |> maybe_add_opt(:include, params["include"])
    |> maybe_add_opt(:timeout, params["timeout"])
  end

  defp build_monitoring_opts(params) do
    []
    |> maybe_add_opt(:check_interval, params["check_interval"])
    |> maybe_add_opt(:alert_threshold, params["alert_threshold"])
    |> maybe_add_opt(:webhook_url, params["webhook_url"])
    |> maybe_add_opt(:email_alerts, params["email_alerts"])
  end

  defp maybe_add_opt(opts, _key, nil), do: opts
  defp maybe_add_opt(opts, key, value), do: Keyword.put(opts, key, value)

  defp parse_frameworks(nil), do: [:nis2, :zkb]

  defp parse_frameworks(frameworks) when is_list(frameworks) do
    # Memory Safety: Use bounded allowlist instead of unbounded String.to_atom/1
    PrismaticSafety.AtomSafety.safe_to_atoms(frameworks, :compliance_frameworks)
  end

  defp parse_frameworks(_), do: [:nis2, :zkb]

  defp format_attack_surface(surface) do
    # Format for API response
    Map.take(surface, [:domain, :assets, :score, :findings])
  end
end
