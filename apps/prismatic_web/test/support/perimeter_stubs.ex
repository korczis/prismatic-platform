defmodule PrismaticWeb.Test.PerimeterStub do
  @moduledoc """
  Stub module for PrismaticPerimeter in tests.
  Provides deterministic responses for all API endpoints.
  """

  @doc """
  Returns mock attack surface discovery results.
  """
  def discover("success.com", _opts) do
    {:ok,
     %{
       domain: "success.com",
       assets: [
         %{type: :subdomain, value: "api.success.com", ip: "192.168.1.1"},
         %{type: :subdomain, value: "www.success.com", ip: "192.168.1.2"}
       ],
       score: 85,
       findings: [
         %{severity: :low, title: "Informational finding"}
       ]
     }}
  end

  def discover("error.com", _opts), do: {:error, :domain_not_resolvable}
  def discover(domain, _opts) when is_binary(domain), do: {:ok, %{domain: domain, assets: [], score: 0, findings: []}}

  @doc """
  Returns mock security rating.
  """
  def security_rating("success.com") do
    {:ok,
     %{
       grade: :A,
       score: 850,
       industry_percentile: 92,
       categories: %{
         network_security: 90,
         application_security: 88,
         patching_cadence: 85,
         dns_email_security: 95,
         ip_reputation: 90,
         ssl_tls: 88,
         endpoint_security: 80
       },
       trend: :stable
     }}
  end

  def security_rating("error.com"), do: {:error, :not_found}
  def security_rating(domain) when is_binary(domain), do: {:ok, %{grade: :C, score: 650, industry_percentile: 50}}

  @doc """
  Returns mock risk assessment.
  """
  def assess_risk("success.com") do
    {:ok,
     %{
       score: 0.25,
       level: :low,
       trend: :improving,
       risk_factors: [
         %{name: "Exposed Services", score: 0.2, weight: 0.3},
         %{name: "Vulnerability Age", score: 0.3, weight: 0.25}
       ],
       evidence_chain: [
         %{source: "shodan", finding: "SSH on port 22", confidence: 0.95}
       ]
     }}
  end

  def assess_risk("error.com"), do: {:error, :assessment_failed}
  def assess_risk(domain) when is_binary(domain), do: {:ok, %{score: 0.5, level: :medium, trend: :stable}}

  @doc """
  Returns mock compliance assessment.
  """
  def assess_compliance("success.com", frameworks, _opts) do
    framework_results =
      Enum.map(frameworks, fn framework ->
        {framework,
         %{
           compliant: true,
           score: 92,
           gaps: [],
           recommendations: []
         }}
      end)
      |> Enum.into(%{})

    {:ok, %{frameworks: framework_results, overall_score: 92}}
  end

  def assess_compliance("error.com", _frameworks, _opts), do: {:error, :invalid_framework}
  def assess_compliance(domain, frameworks, _opts) when is_binary(domain), do: {:ok, %{frameworks: frameworks, overall_score: 70}}

  @doc """
  Starts mock monitoring.
  """
  def start_monitoring("success.com", _opts) do
    {:ok, "monitor-#{:erlang.unique_integer([:positive])}"}
  end

  def start_monitoring("error.com", _opts), do: {:error, :monitoring_failed}
  def start_monitoring(domain, _opts) when is_binary(domain), do: {:ok, "monitor-#{:erlang.unique_integer([:positive])}"}

  @doc """
  Stops mock monitoring.
  """
  def stop_monitoring("valid-monitor-id"), do: :ok
  def stop_monitoring("error-monitor-id"), do: {:error, :not_found}
  def stop_monitoring(_monitor_id), do: :ok

  @doc """
  Returns mock monitoring status.
  """
  def get_monitoring_status("valid-monitor-id") do
    {:ok,
     %{
       monitor_id: "valid-monitor-id",
       domain: "success.com",
       status: :active,
       last_check: DateTime.utc_now(),
       checks_performed: 42,
       alerts_triggered: 0
     }}
  end

  def get_monitoring_status("error-monitor-id"), do: {:error, :not_found}
  def get_monitoring_status(monitor_id), do: {:ok, %{monitor_id: monitor_id, status: :active}}
end

defmodule PrismaticWeb.Test.ExposureAnalyzerStub do
  @moduledoc """
  Stub for PrismaticPerimeter.Exposure.Analyzer.
  """

  def analyze("success.com") do
    {:ok,
     %{
       ssl_grade: :A,
       headers_score: 85,
       dns_security: %{spf: true, dkim: true, dmarc: true},
       exposed_services: [],
       cloud_misconfigurations: []
     }}
  end

  def analyze("error.com"), do: {:error, :analysis_failed}
  def analyze(domain) when is_binary(domain), do: {:ok, %{ssl_grade: :B, headers_score: 70}}
end

defmodule PrismaticWeb.Test.CVEInferenceStub do
  @moduledoc """
  Stub for PrismaticPerimeter.CVE.Inference.
  """

  def infer("success.com") do
    {:ok,
     %{
       technologies: [
         %{name: "nginx", version: "1.24.0", confidence: 0.95}
       ],
       potential_cves: [
         %{
           cve_id: "CVE-2023-44487",
           severity: :high,
           epss_score: 0.85,
           in_kev: true,
           technology: "nginx"
         }
       ],
       risk_summary: %{critical: 0, high: 1, medium: 2, low: 5}
     }}
  end

  def infer("error.com"), do: {:error, :inference_failed}
  def infer(domain) when is_binary(domain), do: {:ok, %{technologies: [], potential_cves: []}}
end

defmodule PrismaticWeb.Test.BreachDetectorStub do
  @moduledoc """
  Stub for PrismaticPerimeter.Breach.Detector.
  """

  def detect("success.com") do
    {:ok,
     %{
       breaches_found: 2,
       breaches: [
         %{
           source: "haveibeenpwned",
           date: ~D[2023-01-15],
           records_exposed: 1000,
           data_types: ["email", "password_hash"]
         }
       ],
       dark_web_mentions: 0,
       paste_detections: 1,
       last_checked: DateTime.utc_now()
     }}
  end

  def detect("error.com"), do: {:error, :detection_failed}
  def detect(domain) when is_binary(domain), do: {:ok, %{breaches_found: 0, breaches: []}}
end

defmodule PrismaticWeb.Test.RemediationRecommenderStub do
  @moduledoc """
  Stub for PrismaticPerimeter.Remediation.Recommender.
  """

  def recommend("success.com", _assessment, _opts) do
    {:ok,
     [
       %{
         id: "REM-001",
         priority: :high,
         title: "Update SSL/TLS Configuration",
         description: "Enable TLS 1.3 and disable older protocols",
         effort_hours: 4,
         complexity: :low,
         compliance_impact: [:nis2, :zkb]
       },
       %{
         id: "REM-002",
         priority: :medium,
         title: "Implement Security Headers",
         description: "Add CSP, HSTS, and X-Frame-Options headers",
         effort_hours: 2,
         complexity: :low,
         compliance_impact: [:nis2]
       }
     ]}
  end

  def recommend("error.com", _assessment, _opts), do: {:error, :recommendation_failed}
  def recommend(domain, _assessment, _opts) when is_binary(domain), do: {:ok, []}
end

defmodule PrismaticWeb.Test.AuditExporterStub do
  @moduledoc """
  Stub for PrismaticPerimeter.Audit.Exporter.
  """

  def export("success.com", _assessment, opts) do
    format = Keyword.get(opts, :format, :json)

    {:ok,
     %{
       format: format,
       export_id: "export-#{:erlang.unique_integer([:positive])}",
       generated_at: DateTime.utc_now(),
       integrity_hash: "sha3-256:abc123def456",
       content: %{
         domain: "success.com",
         assessment_date: DateTime.utc_now(),
         findings: [],
         compliance_status: %{nis2: :compliant, zkb: :compliant}
       }
     }}
  end

  def export("error.com", _assessment, _opts), do: {:error, :export_failed}
  def export(domain, _assessment, opts) when is_binary(domain) do
    {:ok, %{format: Keyword.get(opts, :format, :json), domain: domain, integrity_hash: "sha3-256:stub"}}
  end

  def create_snapshot("success.com", _assessment) do
    {:ok,
     %{
       snapshot_id: "snap-#{:erlang.unique_integer([:positive])}",
       domain: "success.com",
       created_at: DateTime.utc_now(),
       version: 1,
       integrity_hash: "sha3-256:snapshot123"
     }}
  end

  def create_snapshot("error.com", _assessment), do: {:error, :snapshot_failed}
  def create_snapshot(domain, _assessment) when is_binary(domain) do
    {:ok, %{snapshot_id: "snap-test", domain: domain}}
  end

  def replay("valid-snapshot-id") do
    {:ok,
     %{
       snapshot_id: "valid-snapshot-id",
       replayed_at: DateTime.utc_now(),
       original_assessment: %{score: 0.25, level: :low},
       verification_status: :verified,
       integrity_valid: true
     }}
  end

  def replay("invalid-snapshot-id"), do: {:error, :snapshot_not_found}
  def replay(snapshot_id), do: {:ok, %{snapshot_id: snapshot_id, verification_status: :verified}}
end
