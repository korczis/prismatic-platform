defmodule PrismaticPerimeter do
  @moduledoc """
  External Attack Surface Management (EASM) for Prismatic Platform.

  Provides comprehensive external perimeter security monitoring including:
  - Asset Discovery (domains, IPs, certificates, cloud resources)
  - Threat Surface Analysis (exposed services, vulnerabilities, misconfigurations)
  - Threat Intelligence Integration (IOCs, malware, dark web monitoring)
  - Risk Scoring Engine (evidence aggregation, confidence calculation)
  - Compliance Framework (NIS2 Directive, Czech ZKB 264/2025 Sb.)
  - Multi-tenant Architecture (workspace isolation, RBAC, audit trails)

  ## Architecture

  PrismaticPerimeter integrates with the existing Prismatic ecosystem:
  - `prismatic_perimeter_core` - Core workspace, evidence, and audit services
  - `prismatic_compliance` - NIS2/ZKB compliance assessment engine
  - `prismatic_osint_sources` - 120+ OSINT source adapters
  - `prismatic_osint_network` - Network discovery and perimeter mapping

  ## Quick Start

      # Discover external attack surface
      {:ok, surface} = PrismaticPerimeter.discover("example.com")

      # Get security rating
      {:ok, rating} = PrismaticPerimeter.security_rating("example.com")
      # => %{grade: :B, score: 720, factors: [...]}

      # Assess compliance
      {:ok, assessment} = PrismaticPerimeter.assess_compliance("example.com", [:nis2, :zkb])

      # Start continuous monitoring
      {:ok, monitor_id} = PrismaticPerimeter.start_monitoring("example.com",
        alert_threshold: :medium,
        webhook_url: "https://example.com/webhooks"
      )

  ## Competitive Features

  Feature parity with BitSight, Black Kite, and SecurityScorecard:
  - A-F Security Ratings with industry benchmarking
  - Continuous attack surface monitoring
  - Third-party risk management
  - Compliance reporting (NIS2, ZKB 264/2025 Sb.)
  - API and webhook integrations

  ## Czech Market Advantage

  Native support for Czech regulatory requirements:
  - ZKB 264/2025 Sb. (Cybersecurity Act - NIS2 transposition)
  - Integration with Czech business registries (ARES, ISIR, OR)
  - Czech-language reporting
  """

  require Logger

  alias PrismaticPerimeterWeb.AttackSurface
  alias PrismaticPerimeterWeb.Risk
  alias PrismaticPerimeterWeb.Compliance
  alias PrismaticPerimeterWeb.Reporting

  @type domain :: String.t()
  @type ip_address :: String.t()
  @type discovery_opts :: keyword()
  @type assessment_result :: map()
  @type security_grade :: :A | :B | :C | :D | :F
  @type risk_level :: :minimal | :low | :medium | :high | :critical

  # ============================================================================
  # Discovery API
  # ============================================================================

  @doc """
  Discovers external attack surface for a given domain or organization.

  ## Options

  - `:depth` - Discovery depth (`:shallow`, `:standard`, `:deep`). Default: `:standard`
  - `:include` - Asset types to include. Default: `[:domains, :ips, :certs, :cloud]`
  - `:timeout` - Discovery timeout in milliseconds. Default: 60_000
  - `:tenant_id` - Tenant context for multi-tenant isolation

  ## Examples

      {:ok, surface} = PrismaticPerimeter.discover("example.com")
      {:ok, surface} = PrismaticPerimeter.discover("example.com", depth: :deep)
  """
  @spec discover(domain(), discovery_opts()) :: {:ok, AttackSurface.t()} | {:error, term()}
  def discover(domain, opts \\ []) do
    AttackSurface.Monitor.discover(domain, opts)
  end

  @doc """
  Returns the current attack surface for a monitored organization.

  ## Examples

      {:ok, surface} = PrismaticPerimeter.get_attack_surface("example.com")
  """
  @spec get_attack_surface(domain()) :: {:ok, AttackSurface.t()} | {:error, term()}
  def get_attack_surface(domain) do
    AttackSurface.Monitor.get_current(domain)
  end

  # ============================================================================
  # Certificate Discovery API
  # ============================================================================

  @doc """
  Discovers certificates for a domain using Certificate Transparency logs.

  ## Options

  - `:depth` - Discovery depth (`:basic`, `:standard`, `:deep`)
  - `:include_expired` - Include expired certificates (default: false)
  - `:include_subdomains` - Include subdomain certificates (default: true)
  - `:max_age_days` - Maximum certificate age in days (default: 365)

  ## Examples

      {:ok, certificates} = PrismaticPerimeter.discover_certificates("example.com")
      {:ok, certificates} = PrismaticPerimeter.discover_certificates("example.com", depth: :deep)
  """
  @spec discover_certificates(domain(), keyword()) :: {:ok, list(map())} | {:error, term()}
  def discover_certificates(domain, opts \\ []) do
    AttackSurface.CertificateDiscovery.discover_certificates(domain, opts)
  end

  @doc """
  Analyzes a certificate for security and compliance issues.

  ## Returns

  Analysis including:
  - Validation status (expiry, chain, trust)
  - Security assessment (key strength, algorithms)
  - Compliance mapping (NIS2, ZKB)
  - Risk score and recommendations

  ## Examples

      {:ok, analysis} = PrismaticPerimeterWeb.analyze_certificate(certificate)
  """
  @spec analyze_certificate(map()) :: {:ok, map()} | {:error, term()}
  def analyze_certificate(certificate) do
    AttackSurface.CertificateDiscovery.analyze_certificate(certificate)
  end

  @doc """
  Builds a timeline of certificate changes for a domain.

  Useful for detecting certificate rotation patterns and anomalies.

  ## Examples

      {:ok, timeline} = PrismaticPerimeterWeb.certificate_timeline("example.com")
  """
  @spec certificate_timeline(domain(), keyword()) :: {:ok, list(map())} | {:error, term()}
  def certificate_timeline(domain, opts \\ []) do
    AttackSurface.CertificateDiscovery.certificate_timeline(domain, opts)
  end

  @doc """
  Discovers subdomains from certificate Subject Alternative Names.

  ## Examples

      {:ok, subdomains} = PrismaticPerimeter.discover_certificate_subdomains("example.com")
  """
  @spec discover_certificate_subdomains(domain(), keyword()) :: {:ok, list(String.t())} | {:error, term()}
  def discover_certificate_subdomains(domain, opts \\ []) do
    AttackSurface.CertificateDiscovery.discover_subdomains_from_certificates(domain, opts)
  end

  # ============================================================================
  # Monitoring API
  # ============================================================================

  @doc """
  Starts continuous monitoring for an organization's attack surface.

  ## Options

  - `:check_interval` - Minutes between checks. Default: 60
  - `:alert_threshold` - Minimum risk level for alerts. Default: `:medium`
  - `:webhook_url` - URL for alert webhooks
  - `:email_alerts` - List of email addresses for alerts
  - `:tenant_id` - Tenant context

  ## Examples

      {:ok, monitor_id} = PrismaticPerimeter.start_monitoring("example.com",
        check_interval: 30,
        alert_threshold: :high,
        webhook_url: "https://hooks.example.com/perimeter"
      )
  """
  @spec start_monitoring(domain(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def start_monitoring(domain, opts \\ []) do
    AttackSurface.Monitor.start(domain, opts)
  end

  @doc """
  Stops monitoring given monitor id.

    iex> PrismaticPerimeter.stop_monitoring("id_1")
    result

    iex> PrismaticPerimeter.stop_monitoring("id_2")
    result

    iex> PrismaticPerimeter.stop_monitoring("id_3")
    result
  """
  @spec stop_monitoring(String.t() | integer()) :: :ok
  def stop_monitoring(monitor_id) do
    AttackSurface.Monitor.stop(monitor_id)
  end

  @doc """
  Gets monitoring status given monitor id.

    iex> PrismaticPerimeterWeb.get_monitoring_status("id_1")
    {:ok, result}

    iex> PrismaticPerimeterWeb.get_monitoring_status("id_2")
    {:ok, result}

    iex> PrismaticPerimeterWeb.get_monitoring_status("id_3")
    {:ok, result}
  """
  @spec get_monitoring_status(String.t() | integer()) :: {:ok, term()} | {:error, term()}
  def get_monitoring_status(monitor_id) do
    AttackSurface.Monitor.status(monitor_id)
  end

  # ============================================================================
  # Risk Scoring API
  # ============================================================================

  @doc """
  Calculates unified risk score for an organization.

  Aggregates evidence from:
  - Attack surface findings
  - Threat intelligence matches
  - Vulnerability data
  - Compliance gaps
  - Historical trends

  ## Options

  - `:frameworks` - Compliance frameworks to include. Default: `[:nis2, :zkb]`
  - `:include_trends` - Include temporal trend analysis. Default: true

  ## Examples

      {:ok, risk} = PrismaticPerimeter.assess_risk("example.com")
      # => %{
      #   score: 0.42,
      #   level: :medium,
      #   factors: [...],
      #   confidence: 0.87,
      #   trend: :improving
      # }
  """
  @spec assess_risk(domain(), keyword()) :: {:ok, Risk.Assessment.t()} | {:error, term()}
  def assess_risk(domain, opts \\ []) do
    Risk.UnifiedScorer.assess(domain, opts)
  end

  @doc """
  Returns security rating (A-F grade) for an organization.

  Compatible with industry-standard security rating systems.

  ## Examples

      {:ok, rating} = PrismaticPerimeter.security_rating("example.com")
      # => %{
      #   grade: :B,
      #   score: 720,
      #   breakdown: %{
      #     network_security: 750,
      #     application_security: 680,
      #     patching_cadence: 720,
      #     ...
      #   },
      #   industry_percentile: 68
      # }
  """
  @spec security_rating(domain(), keyword()) :: {:ok, Reporting.SecurityRating.t()} | {:error, term()}
  def security_rating(domain, opts \\ []) do
    Reporting.SecurityRating.calculate(domain, opts)
  end

  # ============================================================================
  # Compliance API
  # ============================================================================

  @doc """
  Assesses compliance against specified frameworks.

  ## Supported Frameworks

  - `:nis2` - EU NIS2 Directive (Directive 2022/2555)
  - `:zkb` - Czech ZKB 264/2025 Sb. (Cybersecurity Act)

  ## Examples

      {:ok, assessment} = PrismaticPerimeter.assess_compliance("example.com", [:nis2])

      {:ok, assessment} = PrismaticPerimeter.assess_compliance("example.com", [:nis2, :zkb],
        include_recommendations: true
      )
  """
  @spec assess_compliance(domain(), [atom()], keyword()) ::
          {:ok, Compliance.Assessment.t()} | {:error, term()}
  def assess_compliance(domain, frameworks, opts \\ []) do
    Compliance.Assessor.assess(domain, frameworks, opts)
  end

  @doc """
  Returns NIS2 compliance status for an organization.
  """
  @spec nis2_compliance(domain(), keyword()) :: {:ok, map()} | {:error, term()}
  def nis2_compliance(domain, opts \\ []) do
    assess_compliance(domain, [:nis2], opts)
  end

  @doc """
  Returns ZKB 264/2025 Sb. compliance status for an organization.
  """
  @spec zkb_compliance(domain(), keyword()) :: {:ok, map()} | {:error, term()}
  def zkb_compliance(domain, opts \\ []) do
    assess_compliance(domain, [:zkb], opts)
  end

  # ============================================================================
  # Threat Intelligence API
  # ============================================================================

  @doc """
  Queries threat intelligence for an organization's assets.

  ## Examples

      {:ok, threats} = PrismaticPerimeter.threat_intelligence("example.com")
      # => %{
      #   iocs: [...],
      #   threat_actors: [...],
      #   vulnerabilities: [...],
      #   dark_web_mentions: [...]
      # }
  """
  @spec threat_intelligence(domain(), keyword()) :: {:ok, map()} | {:error, term()}
  def threat_intelligence(domain, opts \\ []) do
    PrismaticPerimeterWeb.ThreatIntelligence.Aggregator.query(domain, opts)
  end

  # ============================================================================
  # Reporting API
  # ============================================================================

  @doc """
  Generates compliance report for an organization.

  ## Report Types

  - `:executive_summary` - High-level overview for leadership
  - `:technical_detail` - Detailed findings for security teams
  - `:compliance_audit` - Regulatory compliance documentation
  - `:third_party_risk` - Third-party risk assessment

  ## Formats

  - `:html` - HTML report
  - `:pdf` - PDF document
  - `:json` - JSON data

  ## Examples

      {:ok, report} = PrismaticPerimeterWeb.generate_report("example.com",
        type: :compliance_audit,
        format: :pdf,
        frameworks: [:nis2, :zkb]
      )
  """
  @spec generate_report(domain(), keyword()) :: {:ok, map()} | {:error, term()}
  def generate_report(domain, opts \\ []) do
    Reporting.ReportGenerator.generate(domain, opts)
  end

  # ============================================================================
  # Tenant API
  # ============================================================================

  @doc """
  Creates tenant given attrs.

    iex> PrismaticPerimeterWeb.create_tenant(%{})
    {:ok, struct}

    iex> PrismaticPerimeterWeb.create_tenant(%{})
    {:ok, struct}

    iex> PrismaticPerimeterWeb.create_tenant(%{})
    {:ok, struct}
  """
  @spec create_tenant(map()) :: {:ok, map()} | {:error, term()}
  def create_tenant(attrs) do
    # Simplified single-tenant implementation for MVP
    # In production, this would integrate with full tenant management
    tenant_id = Map.get(attrs, :id, "tenant-#{:erlang.unique_integer([:positive])}")

    tenant = %{
      id: tenant_id,
      name: Map.get(attrs, :name, "Default Tenant"),
      created_at: DateTime.utc_now(),
      settings: Map.get(attrs, :settings, %{}),
      active: true
    }

    # Store tenant in process state for MVP
    # Production would use proper storage
    Process.put({:tenant, tenant_id}, tenant)

    {:ok, tenant}
  end

  @doc """
  Lists organizations given  tenant id.

    iex> PrismaticPerimeterWeb.list_organizations("id_1")
    [...]

    iex> PrismaticPerimeterWeb.list_organizations("id_2")
    [...]

    iex> PrismaticPerimeterWeb.list_organizations("id_3")
    [...]
  """
  @spec list_organizations(String.t() | integer()) :: {:ok, list()} | {:error, term()}
  def list_organizations(tenant_id) do
    # Simplified implementation for MVP
    # In production, this would query from proper storage

    # Check if tenant exists
    case Process.get({:tenant, tenant_id}) do
      nil ->
        {:error, :tenant_not_found}

      _tenant ->
        # Return organizations for tenant
        # MVP: Use process state, production would use database
        organizations = Process.get({:organizations, tenant_id}, [])
        {:ok, organizations}
    end
  end

  @doc """
  Adds an organization to a tenant.

  ## Examples

      iex> PrismaticPerimeterWeb.add_organization("tenant-123", %{domain: "example.com"})
      {:ok, organization}
  """
  @spec add_organization(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def add_organization(tenant_id, attrs) do
    # Check if tenant exists
    case Process.get({:tenant, tenant_id}) do
      nil ->
        {:error, :tenant_not_found}

      _tenant ->
        # Create organization
        org = %{
          id: "org-#{:erlang.unique_integer([:positive])}",
          tenant_id: tenant_id,
          domain: Map.get(attrs, :domain),
          name: Map.get(attrs, :name, attrs[:domain]),
          created_at: DateTime.utc_now(),
          monitoring_active: false,
          security_score: 0,
          risk_score: 0.0,
          nis2_compliant: false,
          zkb_compliant: false,
          critical_findings_count: 0
        }

        # Store organization
        existing = Process.get({:organizations, tenant_id}, [])
        Process.put({:organizations, tenant_id}, [org | existing])

        # Also store in tenant_domains for metrics
        domains = Process.get({:tenant_domains, tenant_id}, [])
        Process.put({:tenant_domains, tenant_id}, [org | domains])

        {:ok, org}
    end
  end

  # ============================================================================
  # Dashboard API
  # ============================================================================

  @doc """
  Retrieves comprehensive dashboard metrics for a tenant's security posture.

  Returns aggregated metrics across all monitored domains including:
  - Security ratings summary (A-F distribution)
  - Risk score statistics (avg, min, max, trend)
  - Active monitoring status
  - Recent alerts and findings
  - Compliance status summary
  - Threat intelligence indicators

  ## Parameters

  - `tenant_id` - The tenant ID for multi-tenant isolation

  ## Returns

  - `{:ok, metrics}` - Dashboard metrics map
  - `{:error, reason}` - If metrics retrieval fails

  ## Examples

      iex> PrismaticPerimeterWeb.dashboard_metrics("tenant-123")
      {:ok, %{
        summary: %{
          total_domains: 15,
          monitored_domains: 12,
          average_security_score: 725,
          overall_grade: :B,
          risk_level: :medium
        },
        security_ratings: %{
          A: 2,
          B: 5,
          C: 4,
          D: 1,
          F: 0
        },
        risk_metrics: %{
          average_score: 0.42,
          trend: :improving,
          high_risk_domains: 3,
          critical_findings: 7
        },
        monitoring: %{
          active_monitors: 12,
          last_scan: ~U[2026-01-25 10:30:00Z],
          alerts_24h: 3,
          changes_detected: 5
        },
        compliance: %{
          nis2_compliant: 8,
          nis2_non_compliant: 4,
          zkb_compliant: 7,
          zkb_non_compliant: 5
        },
        threat_intel: %{
          active_iocs: 15,
          new_threats_7d: 3,
          resolved_threats_7d: 5
        },
        timestamp: ~U[2026-01-25 12:00:00Z]
      }}
  """
  @spec dashboard_metrics(String.t() | integer()) :: {:ok, map()} | {:error, term()}
  def dashboard_metrics(tenant_id) do
    try do
      metrics = %{
        summary: build_summary_metrics(tenant_id),
        security_ratings: build_security_ratings_distribution(tenant_id),
        risk_metrics: build_risk_metrics(tenant_id),
        monitoring: build_monitoring_metrics(tenant_id),
        compliance: build_compliance_metrics(tenant_id),
        threat_intel: build_threat_intel_metrics(tenant_id),
        timestamp: DateTime.utc_now()
      }

      {:ok, metrics}
    rescue
      error ->
        Logger.error("[Perimeter.Dashboard] Failed to build metrics for tenant #{tenant_id}: #{inspect(error)}")
        {:error, {:metrics_error, error}}
    end
  end

  # Private dashboard metric builders

  defp build_summary_metrics(tenant_id) do
    # Get monitored domains for tenant
    domains = get_tenant_domains(tenant_id)
    monitored = Enum.filter(domains, & &1.monitoring_active)

    # Calculate average security score
    scores = Enum.map(domains, & &1.security_score) |> Enum.filter(&(&1 > 0))
    avg_score = if Enum.empty?(scores), do: 0, else: Enum.sum(scores) / length(scores) |> round()

    %{
      total_domains: length(domains),
      monitored_domains: length(monitored),
      average_security_score: avg_score,
      overall_grade: score_to_grade(avg_score),
      risk_level: score_to_risk_level(avg_score)
    }
  end

  defp build_security_ratings_distribution(tenant_id) do
    domains = get_tenant_domains(tenant_id)

    # Count domains by grade
    grades = %{A: 0, B: 0, C: 0, D: 0, F: 0}

    Enum.reduce(domains, grades, fn domain, acc ->
      grade = score_to_grade(domain.security_score)
      Map.update!(acc, grade, &(&1 + 1))
    end)
  end

  defp build_risk_metrics(tenant_id) do
    domains = get_tenant_domains(tenant_id)

    # Calculate risk scores
    risk_scores = Enum.map(domains, & &1.risk_score) |> Enum.filter(&(&1 >= 0))

    avg_risk =
      if Enum.empty?(risk_scores), do: 0.0, else: Enum.sum(risk_scores) / length(risk_scores)

    high_risk_count = Enum.count(domains, &(&1.risk_score >= 0.7))
    critical_findings = Enum.sum(Enum.map(domains, & &1.critical_findings_count))

    # Determine trend based on historical data
    trend = determine_risk_trend(tenant_id)

    %{
      average_score: Float.round(avg_risk, 3),
      trend: trend,
      high_risk_domains: high_risk_count,
      critical_findings: critical_findings
    }
  end

  defp build_monitoring_metrics(tenant_id) do
    domains = get_tenant_domains(tenant_id)
    active_monitors = Enum.count(domains, & &1.monitoring_active)

    # Get recent activity
    last_scan = get_last_scan_time(tenant_id)
    alerts_24h = count_recent_alerts(tenant_id, hours: 24)
    changes_detected = count_recent_changes(tenant_id, hours: 24)

    %{
      active_monitors: active_monitors,
      last_scan: last_scan,
      alerts_24h: alerts_24h,
      changes_detected: changes_detected
    }
  end

  defp build_compliance_metrics(tenant_id) do
    domains = get_tenant_domains(tenant_id)

    nis2_compliant = Enum.count(domains, & &1.nis2_compliant)
    zkb_compliant = Enum.count(domains, & &1.zkb_compliant)
    total = length(domains)

    %{
      nis2_compliant: nis2_compliant,
      nis2_non_compliant: total - nis2_compliant,
      zkb_compliant: zkb_compliant,
      zkb_non_compliant: total - zkb_compliant
    }
  end

  defp build_threat_intel_metrics(tenant_id) do
    # Get threat intelligence counts
    active_iocs = count_active_iocs(tenant_id)
    new_threats = count_new_threats(tenant_id, days: 7)
    resolved_threats = count_resolved_threats(tenant_id, days: 7)

    %{
      active_iocs: active_iocs,
      new_threats_7d: new_threats,
      resolved_threats_7d: resolved_threats
    }
  end

  # Helper functions for metrics calculation

  defp get_tenant_domains(tenant_id) do
    # In production, this would query the database
    # For now, return mock data structure
    case Process.get({:tenant_domains, tenant_id}) do
      nil ->
        # Return empty list if no cached domains
        []

      domains ->
        domains
    end
  end

  defp score_to_grade(score) when is_number(score) do
    cond do
      score >= 850 -> :A
      score >= 750 -> :B
      score >= 600 -> :C
      score >= 450 -> :D
      true -> :F
    end
  end

  defp score_to_grade(_), do: :F

  defp score_to_risk_level(score) when is_number(score) do
    cond do
      score >= 850 -> :minimal
      score >= 750 -> :low
      score >= 600 -> :medium
      score >= 450 -> :high
      true -> :critical
    end
  end

  defp score_to_risk_level(_), do: :critical

  defp determine_risk_trend(_tenant_id) do
    # In production, compare with historical data
    # For now, return stable
    :stable
  end

  defp get_last_scan_time(_tenant_id) do
    # In production, query from monitoring state
    DateTime.utc_now() |> DateTime.add(-3600, :second)
  end

  defp count_recent_alerts(_tenant_id, opts) do
    # In production, query alerts table
    _hours = Keyword.get(opts, :hours, 24)
    # Return 0 for now
    0
  end

  defp count_recent_changes(_tenant_id, opts) do
    # In production, query change detection results
    _hours = Keyword.get(opts, :hours, 24)
    # Return 0 for now
    0
  end

  defp count_active_iocs(_tenant_id) do
    # In production, query threat intel
    0
  end

  defp count_new_threats(_tenant_id, opts) do
    # In production, query threat intel with date filter
    _days = Keyword.get(opts, :days, 7)
    0
  end

  defp count_resolved_threats(_tenant_id, opts) do
    # In production, query resolved threats
    _days = Keyword.get(opts, :days, 7)
    0
  end
end
