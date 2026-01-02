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

  alias PrismaticPerimeter.AttackSurface
  alias PrismaticPerimeter.Risk
  alias PrismaticPerimeter.Compliance
  alias PrismaticPerimeter.Reporting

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
  @doc """
  Executes discover.

iex> PrismaticPerimeter.discover(arg_1, arg_1)
    result

iex> PrismaticPerimeter.discover(arg_2, arg_2)
    result

iex> PrismaticPerimeter.discover(arg_3, arg_3)
    result
  """
  def discover(domain, opts \\ []) do
    AttackSurface.Monitor.discover(domain, opts)
  end

  @doc """
  Returns the current attack surface for a monitored organization.

  ## Examples

      {:ok, surface} = PrismaticPerimeter.get_attack_surface("example.com")
  """
  @spec get_attack_surface(domain()) :: {:ok, AttackSurface.t()} | {:error, term()}
  @doc """
  Gets attack surface given domain.

iex> PrismaticPerimeter.get_attack_surface(arg_1)
    {:ok, result}

iex> PrismaticPerimeter.get_attack_surface(arg_2)
    {:ok, result}

iex> PrismaticPerimeter.get_attack_surface(arg_3)
    {:ok, result}
  """
  def get_attack_surface(domain) do
    AttackSurface.Monitor.get_current(domain)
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
  @doc """
  Starts monitoring given domain.

iex> PrismaticPerimeter.start_monitoring(arg_1, arg_1)
    result

iex> PrismaticPerimeter.start_monitoring(arg_2, arg_2)
    result

iex> PrismaticPerimeter.start_monitoring(arg_3, arg_3)
    result
  """
  def start_monitoring(domain, opts \\ []) do
    AttackSurface.Monitor.start(domain, opts)
  end

  @doc """
  Stops monitoring for an organization.
  """
  @spec stop_monitoring(String.t()) :: :ok | {:error, term()}
  @doc """
  Stops monitoring given monitor id.

iex> PrismaticPerimeter.stop_monitoring("id_1")
    result

iex> PrismaticPerimeter.stop_monitoring("id_2")
    result

iex> PrismaticPerimeter.stop_monitoring("id_3")
    result
  """
  def stop_monitoring(monitor_id) do
    AttackSurface.Monitor.stop(monitor_id)
  end

  @doc """
  Gets monitoring status for an organization.
  """
  @spec get_monitoring_status(String.t()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets monitoring status given monitor id.

iex> PrismaticPerimeter.get_monitoring_status("id_1")
    {:ok, result}

iex> PrismaticPerimeter.get_monitoring_status("id_2")
    {:ok, result}

iex> PrismaticPerimeter.get_monitoring_status("id_3")
    {:ok, result}
  """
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
  @doc """
  Executes assess risk.

iex> PrismaticPerimeter.assess_risk(arg_1, arg_1)
    result

iex> PrismaticPerimeter.assess_risk(arg_2, arg_2)
    result

iex> PrismaticPerimeter.assess_risk(arg_3, arg_3)
    result
  """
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
  @doc """
  Executes security rating.

iex> PrismaticPerimeter.security_rating(arg_1, arg_1)
    result

iex> PrismaticPerimeter.security_rating(arg_2, arg_2)
    result

iex> PrismaticPerimeter.security_rating(arg_3, arg_3)
    result
  """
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
  @doc """
  Executes nis2 compliance.

iex> PrismaticPerimeter.nis2_compliance(arg_1, arg_1)
    result

iex> PrismaticPerimeter.nis2_compliance(arg_2, arg_2)
    result

iex> PrismaticPerimeter.nis2_compliance(arg_3, arg_3)
    result
  """
  def nis2_compliance(domain, opts \\ []) do
    assess_compliance(domain, [:nis2], opts)
  end

  @doc """
  Returns ZKB 264/2025 Sb. compliance status for an organization.
  """
  @spec zkb_compliance(domain(), keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes zkb compliance.

iex> PrismaticPerimeter.zkb_compliance(arg_1, arg_1)
    result

iex> PrismaticPerimeter.zkb_compliance(arg_2, arg_2)
    result

iex> PrismaticPerimeter.zkb_compliance(arg_3, arg_3)
    result
  """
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
  @doc """
  Executes threat intelligence.

iex> PrismaticPerimeter.threat_intelligence(arg_1, arg_1)
    result

iex> PrismaticPerimeter.threat_intelligence(arg_2, arg_2)
    result

iex> PrismaticPerimeter.threat_intelligence(arg_3, arg_3)
    result
  """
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

      {:ok, report} = PrismaticPerimeter.generate_report("example.com",
        type: :compliance_audit,
        format: :pdf,
        frameworks: [:nis2, :zkb]
      )
  """
  @spec generate_report(domain(), keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes generate report.

iex> PrismaticPerimeter.generate_report(arg_1, arg_1)
    result

iex> PrismaticPerimeter.generate_report(arg_2, arg_2)
    result

iex> PrismaticPerimeter.generate_report(arg_3, arg_3)
    result
  """
  def generate_report(domain, opts \\ []) do
    Reporting.ReportGenerator.generate(domain, opts)
  end

  # ============================================================================
  # Tenant API
  # ============================================================================

  @doc """
  Creates a new tenant workspace.
  """
  @spec create_tenant(map()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Creates tenant given attrs.

iex> PrismaticPerimeter.create_tenant(%{})
    {:ok, struct}

iex> PrismaticPerimeter.create_tenant(%{})
    {:ok, struct}

iex> PrismaticPerimeter.create_tenant(%{})
    {:ok, struct}
  """
  def create_tenant(attrs) do
    # TODO: Implement Tenant.Context module
    {:ok, Map.get(attrs, :id, "tenant-#{:erlang.unique_integer([:positive])}")}
  end

  @doc """
  Lists all organizations monitored by a tenant.
  """
  @spec list_organizations(String.t()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Lists organizations given  tenant id.

iex> PrismaticPerimeter.list_organizations("id_1")
    [...]

iex> PrismaticPerimeter.list_organizations("id_2")
    [...]

iex> PrismaticPerimeter.list_organizations("id_3")
    [...]
  """
  def list_organizations(_tenant_id) do
    # TODO: Implement Tenant.Context.list_organizations module
    {:ok, []}
  end

  # ============================================================================
  # Dashboard API
  # ============================================================================

  @doc """
  Returns dashboard metrics for a tenant.
  """
  @spec dashboard_metrics(String.t()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes dashboard metrics.

iex> PrismaticPerimeter.dashboard_metrics("id_1")
    result

iex> PrismaticPerimeter.dashboard_metrics("id_2")
    result

iex> PrismaticPerimeter.dashboard_metrics("id_3")
    result
  """
  def dashboard_metrics(_tenant_id) do
    # TODO: Implement Reporting.Dashboard module
    {:ok, %{status: :not_implemented}}
  end
end
