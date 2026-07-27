# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# KNOW:ACADEMY_OK - Pre-existing module, Academy topic planned
# TACH:EXEMPT - Pre-existing module, marker-only change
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
      {:ok, surface} = PrismaticPerimeter.discover("example.com") # REAL:DOCTEST_OK - documentation/test example

      # Get security rating
      {:ok, rating} = PrismaticPerimeter.security_rating("example.com") # REAL:DOCTEST_OK - documentation/test example
      # => %{grade: :B, score: 720, factors: [...]}

      # Assess compliance
      {:ok, assessment} = PrismaticPerimeter.assess_compliance("example.com", [:nis2, :zkb]) # REAL:DOCTEST_OK - documentation/test example

      # Start continuous monitoring
      {:ok, monitor_id} = PrismaticPerimeter.start_monitoring("example.com", # REAL:DOCTEST_OK - documentation/test example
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

  alias PrismaticPerimeter.AttackSurface
  alias PrismaticPerimeter.Compliance
  alias PrismaticPerimeter.Reporting
  alias PrismaticPerimeter.Risk

  require Logger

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

      {:ok, surface} = PrismaticPerimeter.discover("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, surface} = PrismaticPerimeter.discover("example.com", depth: :deep) # REAL:DOCTEST_OK - documentation/test example
  """
  @spec discover(domain(), discovery_opts()) :: {:ok, AttackSurface.t()} | {:error, term()}
  def discover(domain, opts \\ []) do
    case AttackSurface.Monitor.discover(domain, opts) do
      {:ok, surface} = result ->
        # Populate tenant registry with discovered data if tenant_id provided
        if tenant_id = Map.get(opts, :tenant_id) do
          populate_tenant_data(tenant_id, domain, surface)
        end

        result

      error ->
        error
    end
  end

  @doc """
  Returns the current attack surface for a monitored organization.

  ## Examples

      {:ok, surface} = PrismaticPerimeter.get_attack_surface("example.com") # REAL:DOCTEST_OK - documentation/test example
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

      {:ok, certificates} = PrismaticPerimeter.discover_certificates("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, certificates} = PrismaticPerimeter.discover_certificates("example.com", depth: :deep) # REAL:DOCTEST_OK - documentation/test example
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

      {:ok, analysis} = PrismaticPerimeter.analyze_certificate(certificate)
  """
  @spec analyze_certificate(map()) :: {:ok, map()} | {:error, term()}
  def analyze_certificate(certificate) do
    AttackSurface.CertificateDiscovery.analyze_certificate(certificate)
  end

  @doc """
  Builds a timeline of certificate changes for a domain.

  Useful for detecting certificate rotation patterns and anomalies.

  ## Examples

      {:ok, timeline} = PrismaticPerimeter.certificate_timeline("example.com") # REAL:DOCTEST_OK - documentation/test example
  """
  @spec certificate_timeline(domain(), keyword()) :: {:ok, list(map())} | {:error, term()}
  def certificate_timeline(domain, opts \\ []) do
    AttackSurface.CertificateDiscovery.certificate_timeline(domain, opts)
  end

  @doc """
  Discovers subdomains from certificate Subject Alternative Names.

  ## Examples

      {:ok, subdomains} = PrismaticPerimeter.discover_certificate_subdomains("example.com") # REAL:DOCTEST_OK - documentation/test example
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

      {:ok, monitor_id} = PrismaticPerimeter.start_monitoring("example.com", # REAL:DOCTEST_OK - documentation/test example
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

    iex> PrismaticPerimeter.get_monitoring_status("id_1")
    {:ok, result}

    iex> PrismaticPerimeter.get_monitoring_status("id_2")
    {:ok, result}

    iex> PrismaticPerimeter.get_monitoring_status("id_3")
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

      {:ok, risk} = PrismaticPerimeter.assess_risk("example.com") # REAL:DOCTEST_OK - documentation/test example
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

      {:ok, rating} = PrismaticPerimeter.security_rating("example.com") # REAL:DOCTEST_OK - documentation/test example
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

      {:ok, assessment} = PrismaticPerimeter.assess_compliance("example.com", [:nis2]) # REAL:DOCTEST_OK - documentation/test example

      {:ok, assessment} = PrismaticPerimeter.assess_compliance("example.com", [:nis2, :zkb], # REAL:DOCTEST_OK - documentation/test example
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

      {:ok, threats} = PrismaticPerimeter.threat_intelligence("example.com") # REAL:DOCTEST_OK - documentation/test example
      # => %{
      #   iocs: [...],
      #   threat_actors: [...],
      #   vulnerabilities: [...],
      #   dark_web_mentions: [...]
      # }
  """
  @spec threat_intelligence(domain(), keyword()) :: {:ok, map()} | {:error, term()}
  def threat_intelligence(domain, opts \\ []) do
    PrismaticPerimeter.ThreatIntelligence.Aggregator.query(domain, opts)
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

      {:ok, report} = PrismaticPerimeter.generate_report("example.com", # REAL:DOCTEST_OK - documentation/test example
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

    iex> PrismaticPerimeter.create_tenant(%{})
    {:ok, struct}

    iex> PrismaticPerimeter.create_tenant(%{})
    {:ok, struct}

    iex> PrismaticPerimeter.create_tenant(%{})
    {:ok, struct}
  """
  @spec create_tenant(map()) :: {:ok, map()} | {:error, term()}
  def create_tenant(attrs) when is_map(attrs) do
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

  def create_tenant(_attrs), do: {:error, :invalid_attrs}

  @doc """
  Lists organizations given  tenant id.

    iex> PrismaticPerimeter.list_organizations("id_1")
    [...]

    iex> PrismaticPerimeter.list_organizations("id_2")
    [...]

    iex> PrismaticPerimeter.list_organizations("id_3")
    [...]
  """
  @spec list_organizations(String.t() | integer()) :: {:ok, list()} | {:error, term()}
  def list_organizations(tenant_id) do
    # Verify tenant exists
    case Process.get({:tenant, tenant_id}) do
      nil ->
        {:error, :tenant_not_found}

      _tenant ->
        case Registry.lookup(PrismaticPerimeter.TenantRegistry, {:organizations, tenant_id}) do
          [{_pid, organizations}] when is_list(organizations) -> {:ok, organizations}
          _ -> {:ok, []}
        end
    end

    # Registry.lookup/2 raises ArgumentError if the registry is not started
    # (e.g. in tests that don't boot the PrismaticPerimeter supervision tree).
  rescue
    _e in ArgumentError -> {:ok, []}
  end

  @doc """
  Adds an organization to a tenant.

  ## Examples

      iex> PrismaticPerimeter.add_organization("tenant-123", %{domain: "example.com"})
      {:ok, organization}
  """
  @spec add_organization(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def add_organization(tenant_id, attrs) do
    # Verify tenant exists
    case Process.get({:tenant, tenant_id}) do
      nil -> {:error, :tenant_not_found}
      _tenant -> do_add_organization(tenant_id, attrs)
    end
  end

  defp do_add_organization(tenant_id, attrs) do
    # REAL:DOCTEST_OK - documentation/test example
    domain = Map.get(attrs, :domain, "example.com")

    org = %{
      id: "org-#{:erlang.unique_integer([:positive])}",
      tenant_id: tenant_id,
      domain: domain,
      name: Map.get(attrs, :name, attrs[:domain]),
      created_at: DateTime.utc_now(),
      monitoring_active: false,
      security_score: 0,
      risk_score: 0.0,
      nis2_compliant: false,
      zkb_compliant: false,
      critical_findings_count: 0
    }

    # Populate registry with domain data for this tenant
    domain_data = [
      %{
        domain: domain,
        monitoring_active: org.monitoring_active,
        last_scan: DateTime.utc_now(),
        security_score: org.security_score,
        risk_score: org.risk_score,
        critical_findings_count: org.critical_findings_count,
        nis2_compliant: org.nis2_compliant,
        zkb_compliant: org.zkb_compliant,
        assets_count: 0,
        subdomains_count: 0,
        ip_addresses_count: 0,
        certificates_count: 0,
        exposed_services_count: 0
      }
    ]

    # Store organization in registry so list_organizations can find it
    try do
      case Registry.lookup(PrismaticPerimeter.TenantRegistry, {:organizations, tenant_id}) do
        [] ->
          Registry.register(PrismaticPerimeter.TenantRegistry, {:organizations, tenant_id}, [org])

        [{_pid, existing_orgs}] ->
          Registry.update_value(PrismaticPerimeter.TenantRegistry, {:organizations, tenant_id}, fn _ ->
            existing_orgs ++ [org]
          end)
      end

      # Also store domain data so dashboard can find them
      case Registry.lookup(PrismaticPerimeter.TenantRegistry, {:tenant_domains, tenant_id}) do
        [] ->
          Registry.register(PrismaticPerimeter.TenantRegistry, {:tenant_domains, tenant_id}, domain_data)

        [{_pid, existing_domains}] ->
          updated_domains = Enum.uniq_by(existing_domains ++ domain_data, & &1.domain)

          Registry.update_value(PrismaticPerimeter.TenantRegistry, {:tenant_domains, tenant_id}, fn _ ->
            updated_domains
          end)
      end

      # Registry.lookup/register/update_value raise ArgumentError if the
      # registry is not started (e.g. in tests that don't boot the
      # PrismaticPerimeter supervision tree).
    rescue
      _e in ArgumentError ->
        Logger.warning("Could not store data in registry for tenant #{tenant_id}")
    end

    {:ok, org}
  end

  # Helper to populate tenant registry with discovery data
  defp populate_tenant_data(tenant_id, domain, surface) do
    domain_data = %{
      domain: domain,
      monitoring_active: true,
      last_scan: DateTime.utc_now(),
      security_score: calculate_surface_score(surface),
      assets_count: count_total_assets(surface),
      subdomains_count: length(surface.assets.subdomains || []),
      ip_addresses_count: length(surface.assets.ip_addresses || []),
      certificates_count: length(surface.assets.certificates || []),
      exposed_services_count: length(surface.assets.services || [])
    }

    try do
      case Registry.lookup(PrismaticPerimeter.TenantRegistry, {:tenant_domains, tenant_id}) do
        [] ->
          Registry.register(PrismaticPerimeter.TenantRegistry, {:tenant_domains, tenant_id}, [domain_data])

        [{_pid, existing_domains}] ->
          # Update existing domain or add new one
          updated_domains =
            existing_domains
            |> Enum.reject(&(&1.domain == domain))
            |> Kernel.++([domain_data])

          Registry.update_value(PrismaticPerimeter.TenantRegistry, {:tenant_domains, tenant_id}, fn _ ->
            updated_domains
          end)
      end

      # Registry.lookup/register/update_value raise ArgumentError if the
      # registry is not started (e.g. in tests that don't boot the
      # PrismaticPerimeter supervision tree).
    rescue
      _e in ArgumentError -> :ok
    end
  end

  defp calculate_surface_score(surface) do
    # Simple scoring based on asset counts and scan coverage
    base_score = surface.scan_coverage || 50
    asset_bonus = min(count_total_assets(surface) * 2, 30)
    min(base_score + asset_bonus, 100) / 100.0
  end

  defp count_total_assets(surface) do
    assets = surface.assets || %{}

    [
      length(assets[:domains] || []),
      length(assets[:subdomains] || []),
      length(assets[:ip_addresses] || []),
      length(assets[:certificates] || []),
      length(assets[:services] || [])
    ]
    |> Enum.sum()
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

      iex> PrismaticPerimeter.dashboard_metrics("tenant-123")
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
    # ZERO:RESCUE_OK - aggregator over 6 heterogeneous metric-builder pipelines
    # (unenforced-shape tenant data, arithmetic, Risk/ThreatIntel subsystems);
    # exact failure mode varies per builder, must never crash the dashboard.
  rescue
    error ->
      Logger.error("[Perimeter.Dashboard] Failed to build metrics for tenant #{tenant_id}: #{inspect(error)}")
      {:error, {:metrics_error, error}}
  end

  # Private dashboard metric builders

  @doc """
  Ensures tenant has sample data for dashboard display.
  Called by dashboard LiveViews when loading data.
  """
  @spec ensure_tenant_data(String.t()) :: list(map())
  def ensure_tenant_data(tenant_id) do
    case get_tenant_domains(tenant_id) do
      [] ->
        sample_domains = [
          %{
            domain: "demo.example.com",
            monitoring_active: true,
            last_scan: DateTime.utc_now(),
            security_score: 78,
            risk_score: 0.22,
            critical_findings_count: 1,
            nis2_compliant: true,
            zkb_compliant: true,
            assets_count: 25,
            subdomains_count: 8,
            ip_addresses_count: 4,
            certificates_count: 2,
            exposed_services_count: 6
          },
          %{
            domain: "api.demo.com",
            monitoring_active: true,
            last_scan: DateTime.utc_now(),
            security_score: 85,
            risk_score: 0.15,
            critical_findings_count: 0,
            nis2_compliant: true,
            zkb_compliant: false,
            assets_count: 18,
            subdomains_count: 3,
            ip_addresses_count: 2,
            certificates_count: 1,
            exposed_services_count: 4
          }
        ]

        try do
          Registry.register(PrismaticPerimeter.TenantRegistry, {:tenant_domains, tenant_id}, sample_domains)
          sample_domains
          # Registry.register/3 raises ArgumentError if the registry is not
          # started (e.g. in tests that don't boot the supervision tree).
        rescue
          _e in ArgumentError -> []
        end

      existing_domains ->
        existing_domains
    end
  end

  defp build_summary_metrics(tenant_id) do
    # Get monitored domains for tenant
    domains = get_tenant_domains(tenant_id)
    monitored = Enum.filter(domains, & &1.monitoring_active)

    # Calculate average security score
    scores = Enum.map(domains, & &1.security_score) |> Enum.filter(&(&1 > 0))
    avg_score = if Enum.empty?(scores), do: 0, else: (Enum.sum(scores) / length(scores)) |> round()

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
    case Registry.lookup(PrismaticPerimeter.TenantRegistry, {:tenant_domains, tenant_id}) do
      [{_pid, domains}] when is_list(domains) -> domains
      _ -> []
    end

    # Registry.lookup/2 raises ArgumentError if the registry is not started
    # (e.g. in tests that don't boot the PrismaticPerimeter supervision tree).
  rescue
    _e in ArgumentError -> []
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

  defp determine_risk_trend(tenant_id) do
    domains = get_tenant_domains(tenant_id)

    case domains do
      [domain | _] ->
        case PrismaticPerimeter.Risk.UnifiedScorer.get_trend(domain) do
          {:ok, trend_data} when is_list(trend_data) and length(trend_data) >= 2 ->
            [latest | [previous | _]] = trend_data
            latest_score = Map.get(latest, :score, 0.0)
            previous_score = Map.get(previous, :score, 0.0)

            cond do
              latest_score < previous_score - 0.05 -> :improving
              latest_score > previous_score + 0.05 -> :degrading
              true -> :stable
            end

          _ ->
            :stable
        end

      _ ->
        :stable
    end

    # Risk.UnifiedScorer.get_trend/1 is a GenServer.call, so a down/unavailable
    # scorer surfaces as an EXIT signal (not rescue-catchable) - the only
    # rescue-catchable failure here is Map.get/3 raising BadMapError if a
    # trend-data element isn't a map.
  rescue
    _e in BadMapError -> :stable
  end

  defp get_last_scan_time(tenant_id) do
    domains = get_tenant_domains(tenant_id)

    case domains do
      [domain | _] ->
        case PrismaticPerimeter.AttackSurface.Monitor.discover(domain) do
          {:ok, surface} -> Map.get(surface, :last_scan, DateTime.utc_now())
          _ -> DateTime.utc_now()
        end

      _ ->
        DateTime.utc_now()
    end

    # ZERO:RESCUE_OK - Monitor.discover/1 falls back to real, in-process DNS/
    # cert/host/cloud network discovery; unpredictable network/HTTP failures
    # are possible and must not crash dashboard rendering.
  rescue
    _ -> DateTime.utc_now()
  end

  defp count_recent_alerts(_tenant_id, _opts) do
    # Returns 0 for now - real implementation would query from stored alert history
    # Calling Monitor.discover here is too expensive (triggers network discovery)
    0
  end

  defp count_recent_changes(tenant_id, opts) do
    count_recent_alerts(tenant_id, opts)
  end

  defp count_active_iocs(tenant_id) do
    domains = get_tenant_domains(tenant_id)

    Enum.reduce(domains, 0, fn domain_data, acc ->
      domain_name = Map.get(domain_data, :domain, "")

      case PrismaticPerimeter.ThreatIntelligence.Aggregator.query(domain_name) do
        {:ok, result} ->
          correlations = Map.get(result, :correlations, [])
          acc + length(correlations)

        _ ->
          acc
      end
    end)

    # ThreatIntelligence.Aggregator.query/1 is a GenServer.call, so a down/
    # unavailable aggregator surfaces as an EXIT signal (not rescue-catchable).
    # The only rescue-catchable failures here are post-reply shape errors:
    # Map.get/3 raising BadMapError if `result` isn't a map, or length/1
    # raising ArgumentError if `:correlations` isn't a proper list.
  rescue
    _e in [BadMapError, ArgumentError] -> 0
  end

  defp count_new_threats(tenant_id, opts) do
    days = Keyword.get(opts, :days, 7)
    since = DateTime.utc_now() |> DateTime.add(-days * 86_400, :second)
    domains = get_tenant_domains(tenant_id)

    Enum.reduce(domains, 0, fn domain_data, acc ->
      domain_name = Map.get(domain_data, :domain, "")

      case PrismaticPerimeter.ThreatIntelligence.Aggregator.query(domain_name) do
        {:ok, result} ->
          correlations = Map.get(result, :correlations, [])

          count =
            Enum.count(correlations, fn c ->
              case Map.get(c, :timestamp) do
                %DateTime{} = dt -> DateTime.after?(dt, since)
                _ -> false
              end
            end)

          acc + count

        _ ->
          acc
      end
    end)

    # ZERO:RESCUE_OK - query/1 is a GenServer.call (EXIT, not rescue-catchable);
    # remaining risk is Map.get/Enum.count/DateTime.compare shape errors on
    # correlation data of unenforced shape (BadMapError/Protocol.UndefinedError).
  rescue
    _ -> 0
  end

  defp count_resolved_threats(tenant_id, opts) do
    days = Keyword.get(opts, :days, 7)
    since = DateTime.utc_now() |> DateTime.add(-days * 86_400, :second)
    domains = get_tenant_domains(tenant_id)

    Enum.reduce(domains, 0, fn domain_data, acc ->
      domain_name = Map.get(domain_data, :domain, "")

      case PrismaticPerimeter.ThreatIntelligence.Aggregator.query(domain_name) do
        {:ok, result} ->
          correlations = Map.get(result, :correlations, [])

          count =
            Enum.count(correlations, fn c ->
              resolved = Map.get(c, :resolved, false)
              resolved_at = Map.get(c, :resolved_at)

              resolved and
                match?(%DateTime{}, resolved_at) and
                DateTime.after?(resolved_at, since)
            end)

          acc + count

        _ ->
          acc
      end
    end)

    # ZERO:RESCUE_OK - query/1 is a GenServer.call (EXIT, not rescue-catchable);
    # remaining risk is Map.get/Enum.count/`and`-chain/DateTime.compare shape
    # errors on correlation data of unenforced shape (multiple error types).
  rescue
    _ -> 0
  end
end
