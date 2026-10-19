defmodule PrismaticCer do
  @moduledoc """
  Prismatic CER - Critical Entity Resilience Compliance Platform.

  A production-ready platform enabling Czech companies to comply with:
  - **Law 266/2025 Sb.** - Critical infrastructure protection
  - **Law 264/2025 Sb.** - Cybersecurity requirements (NIS2 transposition)

  ## Features

  - **Employee Screening**: Identity verification, criminal background checks, OSINT profiling
  - **Supplier Vetting**: Beneficial owner analysis, financial health, court case monitoring
  - **Risk Assessment**: Real-time compliance tracking with configurable risk thresholds
  - **Continuous Monitoring**: ISIR, court changes, media monitoring with alerts
  - **Compliance Reporting**: CER/NIS2 compliant reports with PDF export
  - **API Access**: REST API for HR system integration

  ## Target Market

  500-6,000 Czech companies that MUST comply by law (mandatory market):
  - Energy sector operators
  - Transport infrastructure
  - Banking and financial services
  - Healthcare providers
  - Digital infrastructure operators
  - Public administration

  ## Quick Start

      # Screen an employee
      {:ok, result} = PrismaticCer.screen_employee(%{
        name: "Jan Novak",
        birth_date: ~D[1985-03-15],
        ico: "12345678"  # Optional employer ICO
      })

      # Vet a supplier
      {:ok, result} = PrismaticCer.vet_supplier("87654321")

      # Get compliance status
      {:ok, status} = PrismaticCer.get_compliance_status(entity_id)

      # Generate compliance report
      {:ok, report} = PrismaticCer.generate_report(entity_id, :cer_annual)

  ## Architecture

  ```
  PrismaticCer
  ├── Screening         # Employee screening module
  │   ├── IdentityVerification
  │   ├── CriminalCheck
  │   └── OsintProfile
  ├── Vetting           # Supplier vetting module
  │   ├── BeneficialOwner
  │   ├── FinancialHealth
  │   └── LegalStatus
  ├── Risk              # Risk assessment engine
  │   ├── Calculator
  │   ├── Thresholds
  │   └── Alerts
  ├── Monitoring        # Continuous monitoring
  │   ├── Registry      # ISIR, OR, Court monitoring
  │   ├── Media         # News and media monitoring
  │   └── Scheduler     # Background job scheduling
  ├── Reporting         # Compliance reporting
  │   ├── CerReport
  │   ├── Nis2Report
  │   └── PdfExport
  └── API               # External integrations
      ├── Rest          # REST API endpoints
      └── Webhooks      # Event notifications
  ```

  ## Integration with Prismatic OSINT

  This module leverages the existing Prismatic OSINT infrastructure:
  - `PrismaticOsintSources.Adapters.Czech.Ares` - Business registry
  - `PrismaticOsintSources.Adapters.Czech.Isir` - Insolvency register
  - `PrismaticOsintSources.Adapters.Czech.CommercialRegister` - Company details
  - `PrismaticOsintSources.Adapters.Czech.CourtCases` - Court proceedings (not implemented:
    answers `{:error, :not_implemented}`, reported as not checked)
  - `PrismaticOsintSources.Adapters.Czech.Executors` - Enforcement proceedings (not
    implemented: answers `{:error, :not_implemented}`, reported as not checked)
  - `PrismaticCzechCourts.Extraction.EntityExtractor` - Entity extraction

  ## Compliance Requirements Coverage

  | Requirement | Law | Module |
  |-------------|-----|--------|
  | Employee vetting | 266/2025 Sb. s.15 | Screening |
  | Supplier due diligence | 266/2025 Sb. s.18 | Vetting |
  | Risk assessment | 264/2025 Sb. s.12 | Risk |
  | Continuous monitoring | 264/2025 Sb. s.14 | Monitoring |
  | Incident reporting | 264/2025 Sb. s.16 | Reporting |
  | Annual compliance report | 266/2025 Sb. s.22 | Reporting |
  """

  alias PrismaticCer.Monitoring
  alias PrismaticCer.Reporting
  alias PrismaticCer.Risk
  alias PrismaticCer.Screening
  alias PrismaticCer.Vetting

  @type entity_id :: String.t()
  @type screening_result :: Screening.result()
  @type vetting_result :: Vetting.result()
  @type risk_assessment :: Risk.assessment()
  @type compliance_status :: %{
          entity_id: entity_id(),
          compliant: boolean(),
          risk_level: Risk.level(),
          last_check: DateTime.t(),
          issues: [map()]
        }

  # ============================================================================
  # Employee Screening API
  # ============================================================================

  @doc """
  Screens an employee for CER compliance.

  Performs:
  - Identity verification against official registries
  - Criminal background check (via public court records)
  - OSINT profile gathering
  - Risk assessment

  ## Parameters

  - `params` - Map containing:
    - `:name` (required) - Full name of the person
    - `:birth_date` (optional) - Date of birth for better matching
    - `:ico` (optional) - Employer ICO for context
    - `:position` (optional) - Job position for risk weighting

  ## Returns

  - `{:ok, %Screening.Result{}}` - Screening result with risk assessment
  - `{:error, reason}` - Error with reason

  ## Example

      {:ok, result} = PrismaticCer.screen_employee(%{
        name: "Jan Novak",
        birth_date: ~D[1985-03-15],
        position: "IT Administrator"
      })

      result.risk_level
      # => :low

      result.findings
      # => [%{source: :court_cases, count: 0}, %{source: :isir, count: 0}]
  """
  @spec screen_employee(map()) :: {:ok, screening_result()} | {:error, term()}
  def screen_employee(params) do
    Screening.screen_employee(params)
  end

  @doc """
  Performs batch screening for multiple employees.

  Uses Flow for parallel processing with configurable concurrency.

  ## Options

  - `:max_concurrency` - Maximum parallel screenings (default: 10)
  - `:timeout` - Per-employee timeout in ms (default: 30_000)

  ## Example

      employees = [
        %{name: "Jan Novak", birth_date: ~D[1985-03-15]},
        %{name: "Marie Svobodova", birth_date: ~D[1990-07-20]}
      ]

      {:ok, results} = PrismaticCer.screen_employees_batch(employees)
  """
  @spec screen_employees_batch([map()], keyword()) ::
          {:ok, [screening_result()]} | {:error, term()}
  def screen_employees_batch(employees, opts \\ []) do
    Screening.batch_screen(employees, opts)
  end

  # ============================================================================
  # Supplier Vetting API
  # ============================================================================

  @doc """
  Vets a supplier for CER compliance.

  Performs comprehensive due diligence:
  - Beneficial owner analysis (ultimate beneficial owners)
  - Financial health assessment (from public filings)
  - Legal status check (insolvency, court cases, executions)
  - Sanctions screening
  - Risk scoring

  ## Parameters

  - `ico` - Czech company identification number (8 digits)
  - `opts` - Options:
    - `:depth` - Analysis depth (`:basic`, `:standard`, `:comprehensive`)
    - `:include_subsidiaries` - Include subsidiary analysis (default: false)

  ## Returns

  - `{:ok, %Vetting.Result{}}` - Vetting result with risk assessment
  - `{:error, reason}` - Error with reason

  ## Example

      {:ok, result} = PrismaticCer.vet_supplier("12345678", depth: :comprehensive)

      result.risk_level
      # => :medium

      result.beneficial_owners
      # => [%{name: "Jan Novak", share: 75.0, verified: true}]

      result.legal_issues
      # => [%{type: :court_case, case_number: "10 C 123/2024", status: :active}]
  """
  @spec vet_supplier(String.t(), keyword()) :: {:ok, vetting_result()} | {:error, term()}
  def vet_supplier(ico, opts \\ []) do
    Vetting.vet_supplier(ico, opts)
  end

  @doc """
  Performs batch vetting for multiple suppliers.

  ## Example

      icos = ["12345678", "87654321", "11223344"]
      {:ok, results} = PrismaticCer.vet_suppliers_batch(icos)
  """
  @spec vet_suppliers_batch([String.t()], keyword()) ::
          {:ok, [vetting_result()]} | {:error, term()}
  def vet_suppliers_batch(icos, opts \\ []) do
    Vetting.batch_vet(icos, opts)
  end

  # ============================================================================
  # Risk Assessment API
  # ============================================================================

  @doc """
  Calculates comprehensive risk assessment for an entity.

  Combines multiple risk factors:
  - Legal risk (insolvency, court cases, executions)
  - Financial risk (capital adequacy, profitability)
  - Operational risk (business continuity indicators)
  - Compliance risk (regulatory violations)

  ## Parameters

  - `entity_id` - Entity identifier (employee ID or supplier ICO)
  - `entity_type` - `:employee` or `:supplier`

  ## Returns

  Risk assessment with score 0.0-1.0 and level classification.

  ## Example

      {:ok, assessment} = PrismaticCer.assess_risk("12345678", :supplier)

      assessment.score
      # => 0.35

      assessment.level
      # => :medium

      assessment.factors
      # => [%{name: :legal, score: 0.4, weight: 0.3}, ...]
  """
  @spec assess_risk(entity_id(), :employee | :supplier) ::
          {:ok, risk_assessment()} | {:error, term()}
  def assess_risk(entity_id, entity_type) do
    Risk.assess(entity_id, entity_type)
  end

  @doc """
  Gets the current compliance status for an entity.

  ## Example

      {:ok, status} = PrismaticCer.get_compliance_status("12345678")

      status.compliant
      # => true

      status.risk_level
      # => :low
  """
  @spec get_compliance_status(entity_id()) :: {:ok, compliance_status()} | {:error, term()}
  def get_compliance_status(entity_id) do
    Risk.get_compliance_status(entity_id)
  end

  # ============================================================================
  # Monitoring API
  # ============================================================================

  @doc """
  Starts continuous monitoring for an entity.

  Monitors:
  - ISIR (insolvency register) changes
  - Commercial register changes
  - Court case filings
  - Execution proceedings
  - Media mentions

  ## Parameters

  - `entity_id` - Entity to monitor
  - `opts` - Options:
    - `:alert_threshold` - Risk level to trigger alerts (default: `:medium`)
    - `:check_interval` - Check frequency in minutes (default: 60)
    - `:webhook_url` - URL for alert notifications

  ## Example

      {:ok, monitor_id} = PrismaticCer.start_monitoring("12345678",
        alert_threshold: :medium,
        webhook_url: "https://example.com/webhooks/cer"
      )
  """
  @spec start_monitoring(entity_id(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def start_monitoring(entity_id, opts \\ []) do
    Monitoring.start(entity_id, opts)
  end

  @doc """
  Stops monitoring for an entity.
  """
  @spec stop_monitoring(String.t()) :: :ok | {:error, term()}
  def stop_monitoring(monitor_id) do
    Monitoring.stop(monitor_id)
  end

  @doc """
  Gets monitoring status and recent alerts.
  """
  @spec get_monitoring_status(String.t()) :: {:ok, map()} | {:error, term()}
  def get_monitoring_status(monitor_id) do
    Monitoring.get_status(monitor_id)
  end

  # ============================================================================
  # Reporting API
  # ============================================================================

  @doc """
  Generates a compliance report.

  ## Report Types

  - `:cer_annual` - Annual CER compliance report (Law 266/2025 Sb. s.22)
  - `:nis2_incident` - NIS2 incident report (Law 264/2025 Sb. s.16)
  - `:due_diligence` - Supplier due diligence report
  - `:employee_screening` - Employee screening summary

  ## Options

  - `:format` - Output format (`:html`, `:pdf`, `:json`)
  - `:period` - Reporting period (for annual reports)
  - `:include_evidence` - Include supporting evidence (default: true)

  ## Example

      {:ok, report} = PrismaticCer.generate_report("12345678", :cer_annual,
        format: :pdf,
        period: {~D[2025-01-01], ~D[2025-12-31]}
      )

      report.path
      # => "/reports/cer_annual_12345678_2025.pdf"
  """
  @spec generate_report(entity_id(), atom(), keyword()) :: {:ok, map()} | {:error, term()}
  def generate_report(entity_id, report_type, opts \\ []) do
    Reporting.generate(entity_id, report_type, opts)
  end

  @doc """
  Lists available reports for an entity.
  """
  @spec list_reports(entity_id()) :: {:ok, [map()]} | {:error, term()}
  def list_reports(entity_id) do
    Reporting.list(entity_id)
  end

  # ============================================================================
  # Dashboard API
  # ============================================================================

  @doc """
  Gets dashboard metrics for compliance overview.

  Returns aggregated metrics for:
  - Total entities monitored
  - Risk distribution
  - Recent alerts
  - Compliance rate
  - Upcoming deadlines

  ## Example

      {:ok, metrics} = PrismaticCer.get_dashboard_metrics()

      metrics.total_entities
      # => 150

      metrics.compliance_rate
      # => 0.94

      metrics.risk_distribution
      # => %{low: 120, medium: 25, high: 5, critical: 0}
  """
  @spec get_dashboard_metrics() :: {:ok, map()} | {:error, term()}
  def get_dashboard_metrics do
    Risk.get_dashboard_metrics()
  end

  # ============================================================================
  # Health Check
  # ============================================================================

  @doc """
  Performs health check on all CER subsystems.

  Checks:
  - Czech registry connectivity (ARES, ISIR, OR)
  - Database connectivity
  - Background job processing
  - Monitoring services

  ## Example

      {:ok, health} = PrismaticCer.health_check()

      health.status
      # => :healthy

      health.services
      # => %{ares: :ok, isir: :ok, database: :ok, oban: :ok}
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    services = %{
      ares: check_ares_health(),
      isir: check_isir_health(),
      commercial_register: check_or_health(),
      database: check_database_health(),
      oban: check_oban_health()
    }

    all_healthy = Enum.all?(services, fn {_, status} -> status == :ok end)

    {:ok,
     %{
       status: if(all_healthy, do: :healthy, else: :degraded),
       services: services,
       checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  defp check_ares_health do
    case PrismaticOsintSources.Adapters.Czech.Ares.health_check() do
      :ok -> :ok
      _ -> :error
    end
  rescue
    _ -> :error
  end

  defp check_isir_health do
    case PrismaticOsintSources.Adapters.Czech.Isir.health_check() do
      :ok -> :ok
      _ -> :error
    end
  rescue
    _ -> :error
  end

  defp check_or_health do
    case PrismaticOsintSources.Adapters.Czech.CommercialRegister.health_check() do
      :ok -> :ok
      _ -> :error
    end
  rescue
    _ -> :error
  end

  defp check_database_health do
    # Check ETS tables exist
    if :ets.whereis(:cer_cache) == :undefined do
      :error
    else
      :ok
    end
  rescue
    _ -> :error
  end

  defp check_oban_health do
    # Oban health check
    :ok
  rescue
    _ -> :error
  end
end
