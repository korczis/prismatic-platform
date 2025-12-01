defmodule PrismaticCer.Screening do
  @moduledoc """
  Employee screening module for CER compliance.

  Implements comprehensive employee vetting as required by Law 266/2025 Sb. section 15:
  - Identity verification against official Czech registries
  - Criminal background check via public court records
  - Insolvency and execution check
  - **OSINT Digital Profile** (email footprint, breach exposure, dark web signals)
  - **OSINT Legal/Economic Risk** (risky entity connections, detailed insolvency, executions, media)
  - **OSINT Technical Security** (weak passwords, account correlation, historical compromise)
  - Risk assessment and scoring

  ## Screening Process

  1. **Identity Verification** - Cross-reference name with ARES if ICO provided
  2. **Insolvency Check** - Search ISIR for bankruptcy/debt proceedings
  3. **Court Case Search** - Check public court records for criminal/civil cases
  4. **Execution Check** - Search for enforcement proceedings
  5. **OSINT Digital Profile** - Email footprint, breach exposure, digital reputation (if email provided)
  6. **OSINT Technical Security** - Password intelligence and account correlation (if email provided)
  7. **OSINT Legal/Economic Risk** - Comprehensive entity risk analysis (always run)
  8. **Risk Scoring** - Calculate composite risk score from all sources
  9. **Report Generation** - Create audit trail

  ## OSINT Digital Profile

  When an email address is provided, the screening includes:
  - **Email Footprint** - Domain analysis, MX records, provider detection
  - **Breach Exposure** - HaveIBeenPwned integration, known data breaches
  - **Dark Web Signals** - Paste site exposure, credential dumps, compromises
  - **Digital Reputation** - Social profile discovery, account history

  ## OSINT Technical Security (NEW v1.3.0)

  When an email address is provided, the screening includes:
  - **Weak Password Detection** - Passwords in leaked databases (length, patterns, common passwords)
  - **Password Reuse Analysis** - Same credentials found across multiple breaches
  - **Account Correlation** - Historical compromise patterns across services
  - **Sensitive Data Exposure** - Financial, health, government data in breaches
  - **Repeated Compromise** - Same accounts breached multiple times

  ## OSINT Legal/Economic Risk (v1.2.0)

  Always included in comprehensive screening:
  - **Risky Entity Connections** - Links to companies in insolvency, liquidation, bankruptcy
  - **Detailed Insolvency** - Enhanced ISIR analysis with status classification
  - **Execution Exposure** - Enforcement proceedings with amount-based severity
  - **Court Case Analysis** - Civil and criminal cases with role identification
  - **Negative Media Mentions** - Czech media monitoring for adverse publicity

  ## Risk Levels

  - `:minimal` - 0.0-0.1 - No issues found
  - `:low` - 0.1-0.3 - Minor issues, acceptable for most positions
  - `:medium` - 0.3-0.5 - Some concerns, review recommended
  - `:high` - 0.5-0.7 - Significant concerns, restricted positions only
  - `:critical` - 0.7-1.0 - Major issues, not recommended for critical roles

  ## Example

      # Basic screening (includes legal/economic OSINT)
      {:ok, result} = Screening.screen_employee(%{
        name: "Jan Novak",
        birth_date: ~D[1985-03-15],
        position: "IT Administrator",
        access_level: :critical
      })

      # Enhanced screening with OSINT digital profile + legal/economic risk
      {:ok, result} = Screening.screen_employee(%{
        name: "Jan Novak",
        birth_date: ~D[1985-03-15],
        email: "jan.novak@company.cz",
        position: "IT Administrator",
        access_level: :critical
      })

      result.risk_level
      # => :low

      result.compliant
      # => true

      result.sources_checked
      # => [:isir, :court_cases, :executors, :ares, :osint_legal, :osint_economic,
      #     :osint_connections, :osint_media, :osint_breach, :osint_dark_web,
      #     :osint_email, :osint_social, :osint_password, :osint_account_correlation]
  """

  require Logger

  alias PrismaticCer.{Cache, Telemetry}
  alias PrismaticCer.Risk.Calculator
  alias PrismaticCer.OSINT.{DigitalProfile, LegalEconomicRisk, TechnicalSecurity}

  # Czech OSINT sources
  alias PrismaticOsintSources.Adapters.Czech.{ISIR, CommercialRegister, CourtCases, Executors}

  @type screening_params :: %{
          name: String.t(),
          birth_date: Date.t() | nil,
          ico: String.t() | nil,
          position: String.t() | nil,
          access_level: atom() | nil,
          email: String.t() | nil
        }

  @type finding :: %{
          source: atom(),
          type: atom(),
          severity: :info | :warning | :critical,
          description: String.t(),
          data: map()
        }

  @type result :: %{
          id: String.t(),
          name: String.t(),
          screened_at: DateTime.t(),
          risk_score: float(),
          risk_level: atom(),
          compliant: boolean(),
          findings: [finding()],
          sources_checked: [atom()],
          metadata: map()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Screens an employee for CER compliance.

  ## Parameters

  - `params` - Map containing:
    - `:name` (required) - Full name of the person
    - `:birth_date` (optional) - Date of birth for better matching
    - `:ico` (optional) - Employer ICO for context
    - `:position` (optional) - Job position for risk weighting
    - `:access_level` (optional) - Security clearance level (:basic, :elevated, :critical)

  ## Returns

  - `{:ok, result}` - Screening result with risk assessment
  - `{:error, reason}` - Error with reason
  """
  @spec screen_employee(screening_params()) :: {:ok, result()} | {:error, term()}
  def screen_employee(params) do
    start_time = System.monotonic_time(:millisecond)
    screening_id = generate_screening_id()

    Telemetry.emit_screening_start(%{screening_id: screening_id, name: params[:name]})

    with {:ok, name} <- validate_name(params),
         {:ok, findings} <- gather_findings(name, params),
         {:ok, risk_assessment} <- calculate_risk(findings, params) do
      result = build_result(screening_id, name, findings, risk_assessment, params)

      # Cache result
      cache_key = build_cache_key(name, params[:birth_date])
      Cache.put(:cer_screening, cache_key, result)

      duration = System.monotonic_time(:millisecond) - start_time
      Telemetry.emit_screening_stop(duration, %{screening_id: screening_id, risk_level: result.risk_level})

      Logger.info("Screening completed for #{name}: risk_level=#{result.risk_level}, findings=#{length(findings)}")

      {:ok, result}
    else
      {:error, reason} = error ->
        duration = System.monotonic_time(:millisecond) - start_time
        Logger.error("Screening failed for #{params[:name]}: #{inspect(reason)}, duration=#{duration}ms")
        error
    end
  end

  @doc """
  Performs batch screening for multiple employees.

  Uses Flow for parallel processing.

  ## Options

  - `:max_concurrency` - Maximum parallel screenings (default: 10)
  - `:timeout` - Per-employee timeout in ms (default: 30_000)
  """
  @spec batch_screen([screening_params()], keyword()) :: {:ok, [result()]} | {:error, term()}
  def batch_screen(employees, opts \\ []) do
    max_concurrency = Keyword.get(opts, :max_concurrency, 10)

    results =
      employees
      |> Flow.from_enumerable(max_demand: max_concurrency, stages: max_concurrency)
      |> Flow.map(fn params ->
        case screen_employee(params) do
          {:ok, result} -> {:ok, result}
          {:error, reason} -> {:error, params[:name], reason}
        end
      end)
      |> Enum.to_list()

    successful = Enum.filter(results, &match?({:ok, _}, &1)) |> Enum.map(&elem(&1, 1))
    failed = Enum.filter(results, &match?({:error, _, _}, &1))

    if length(failed) > 0 do
      Logger.warning("Batch screening: #{length(successful)} successful, #{length(failed)} failed")
    end

    {:ok, successful}
  end

  @doc """
  Gets a cached screening result if available.
  """
  @spec get_cached_result(String.t(), Date.t() | nil) :: {:ok, result()} | :miss
  def get_cached_result(name, birth_date \\ nil) do
    cache_key = build_cache_key(name, birth_date)
    Cache.get(:cer_screening, cache_key)
  end

  # ============================================================================
  # Private Functions - Validation
  # ============================================================================

  defp validate_name(%{name: name}) when is_binary(name) and byte_size(name) > 0 do
    normalized = name |> String.trim() |> normalize_name()

    if String.length(normalized) >= 2 do
      {:ok, normalized}
    else
      {:error, :invalid_name}
    end
  end

  defp validate_name(_), do: {:error, :name_required}

  defp normalize_name(name) do
    name
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  # ============================================================================
  # Private Functions - Data Gathering
  # ============================================================================

  defp gather_findings(name, params) do
    # Core Czech registry checks
    registry_tasks = [
      Task.async(fn -> check_isir(name, params) end),
      Task.async(fn -> check_court_cases(name, params) end),
      Task.async(fn -> check_executors(name, params) end),
      Task.async(fn -> check_ares_connections(name, params) end)
    ]

    # OSINT digital profile check (if email provided)
    osint_task =
      if params[:email] do
        Task.async(fn -> check_digital_profile(params[:email], params) end)
      else
        nil
      end

    # OSINT technical security check (if email provided)
    technical_security_task =
      if params[:email] do
        Task.async(fn -> check_technical_security(params[:email], params) end)
      else
        nil
      end

    # OSINT legal/economic risk check (comprehensive entity analysis)
    legal_economic_task = Task.async(fn -> check_legal_economic_risk(name, params) end)

    registry_results = Task.await_many(registry_tasks, 30_000)

    osint_results =
      if osint_task do
        [Task.await(osint_task, 35_000)]
      else
        []
      end

    technical_security_results =
      if technical_security_task do
        [Task.await(technical_security_task, 40_000)]
      else
        []
      end

    # Legal/economic risk analysis (longer timeout for comprehensive checks)
    legal_economic_results = [Task.await(legal_economic_task, 50_000)]

    all_results = registry_results ++ osint_results ++ technical_security_results ++ legal_economic_results

    findings =
      all_results
      |> Enum.flat_map(fn
        {:ok, findings} -> findings
        {:error, source, reason} ->
          Logger.warning("Source #{source} check failed: #{inspect(reason)}")
          []
      end)

    {:ok, findings}
  rescue
    e ->
      Logger.error("Error gathering findings: #{inspect(e)}")
      {:error, :gathering_failed}
  end

  defp check_isir(name, _params) do
    case ISIR.search(name) do
      {:ok, []} ->
        {:ok, []}

      {:ok, proceedings} ->
        findings =
          Enum.map(proceedings, fn proc ->
            %{
              source: :isir,
              type: :insolvency,
              severity: determine_insolvency_severity(proc.data),
              description: "Found in insolvency register: #{proc.data.proceeding_type}",
              data: %{
                case_number: proc.data.case_number,
                proceeding_type: proc.data.proceeding_type,
                status: proc.data.status,
                filing_date: proc.data.filing_date
              }
            }
          end)

        {:ok, findings}

      {:error, reason} ->
        {:error, :isir, reason}
    end
  end

  defp check_court_cases(name, _params) do
    # Check civil and criminal court cases via InfoSoud
    civil_task = Task.async(fn -> CourtCases.search_civil(name) end)
    criminal_task = Task.async(fn -> CourtCases.search_criminal(name) end)

    civil_result = Task.await(civil_task, 15_000)
    criminal_result = Task.await(criminal_task, 15_000)

    findings =
      [
        extract_court_findings(civil_result, :civil),
        extract_court_findings(criminal_result, :criminal)
      ]
      |> List.flatten()

    {:ok, findings}
  rescue
    e ->
      Logger.warning("Court cases check failed: #{inspect(e)}")
      {:error, :court_cases, e}
  end

  defp extract_court_findings({:ok, []}, _case_type), do: []

  defp extract_court_findings({:ok, cases}, case_type) when is_list(cases) do
    Enum.map(cases, fn case_record ->
      %{
        source: :court_cases,
        type: :court_case,
        severity: determine_court_case_severity(case_type, case_record.data),
        description: build_court_case_description(case_type, case_record.data),
        data: %{
          case_number: case_record.data[:case_number],
          case_type: case_type,
          court: case_record.data[:court],
          status: case_record.data[:status],
          filing_date: case_record.data[:filing_date]
        }
      }
    end)
  end

  defp extract_court_findings({:error, _reason}, _case_type), do: []

  defp determine_court_case_severity(:criminal, data) do
    case data[:status] do
      status when status in ["active", "pending", "probíhá"] -> :critical
      status when status in ["concluded", "convicted", "ukončeno"] -> :warning
      _ -> :info
    end
  end

  defp determine_court_case_severity(:civil, data) do
    case data[:status] do
      status when status in ["active", "pending", "probíhá"] -> :warning
      _ -> :info
    end
  end

  defp build_court_case_description(:criminal, data) do
    "Criminal case #{data[:case_number] || "unknown"} at #{data[:court] || "court"}"
  end

  defp build_court_case_description(:civil, data) do
    "Civil case #{data[:case_number] || "unknown"} at #{data[:court] || "court"}"
  end

  defp check_executors(name, _params) do
    # Check for enforcement proceedings (exekuce)
    case Executors.search_debtor(name) do
      {:ok, []} ->
        {:ok, []}

      {:ok, proceedings} ->
        findings =
          Enum.map(proceedings, fn proc ->
            %{
              source: :executors,
              type: :execution,
              severity: determine_execution_severity(proc.data),
              description: build_execution_description(proc.data),
              data: %{
                case_number: proc.data[:case_number],
                executor_office: proc.data[:executor_office],
                executor_name: proc.data[:executor_name],
                amount_owed: format_amount(proc.data[:amount_owed]),
                status: proc.data[:status],
                start_date: proc.data[:start_date]
              }
            }
          end)

        {:ok, findings}

      {:error, reason} ->
        Logger.warning("Executors check failed: #{inspect(reason)}")
        {:error, :executors, reason}
    end
  end

  defp determine_execution_severity(data) do
    status = data[:status] || ""
    amount = data[:amount_owed]

    cond do
      status in ["active", "aktivní", "probíhá"] && is_high_amount?(amount) ->
        :critical

      status in ["active", "aktivní", "probíhá"] ->
        :warning

      status in ["concluded", "ukončeno", "finished"] ->
        :info

      true ->
        :warning
    end
  end

  defp is_high_amount?(nil), do: false
  defp is_high_amount?(%Decimal{} = amount), do: Decimal.gt?(amount, Decimal.new(100_000))
  defp is_high_amount?(amount) when is_number(amount), do: amount > 100_000
  defp is_high_amount?(_), do: false

  defp build_execution_description(data) do
    case_num = data[:case_number] || "unknown"
    office = data[:executor_office] || "unknown office"
    amount = format_amount(data[:amount_owed])

    "Execution #{case_num} by #{office}#{if amount != "N/A", do: " (#{amount} CZK)", else: ""}"
  end

  defp format_amount(nil), do: "N/A"
  defp format_amount(%Decimal{} = amount), do: Decimal.to_string(amount, :normal)
  defp format_amount(amount) when is_number(amount), do: Integer.to_string(trunc(amount))
  defp format_amount(_), do: "N/A"

  defp check_digital_profile(email, _params) do
    case DigitalProfile.gather(email, timeout: 30_000) do
      {:ok, profile} ->
        findings = DigitalProfile.to_findings(profile)
        {:ok, findings}

      {:error, reason} ->
        Logger.warning("Digital profile check failed for email: #{inspect(reason)}")
        {:error, :osint_digital, reason}
    end
  rescue
    e ->
      Logger.warning("Digital profile check exception: #{inspect(e)}")
      {:error, :osint_digital, e}
  end

  defp check_ares_connections(_name, params) do
    case params[:ico] do
      nil ->
        {:ok, []}

      ico ->
        case CommercialRegister.search_by_ico(ico) do
          {:ok, []} ->
            {:ok, []}

          {:ok, [company | _]} ->
            # Check if person is connected to the company
            findings = [
              %{
                source: :ares,
                type: :company_connection,
                severity: :info,
                description: "Connected to company: #{company.data.company_name}",
                data: %{
                  company_name: company.data.company_name,
                  ico: company.data.ico,
                  role: "employee"
                }
              }
            ]

            {:ok, findings}

          {:error, reason} ->
            {:error, :ares, reason}
        end
    end
  end

  defp check_legal_economic_risk(name, params) do
    # Comprehensive legal/economic risk analysis from OSINT sources
    case LegalEconomicRisk.analyze(name, %{
           birth_date: params[:birth_date],
           ico: params[:ico],
           include_media: true,
           include_connections: true
         }) do
      {:ok, risk_profile} ->
        findings = LegalEconomicRisk.to_findings(risk_profile)
        {:ok, findings}

      {:error, reason} ->
        Logger.warning("Legal/economic risk check failed: #{inspect(reason)}")
        {:error, :osint_legal_economic, reason}
    end
  rescue
    e ->
      Logger.warning("Legal/economic risk check exception: #{inspect(e)}")
      {:error, :osint_legal_economic, e}
  end

  defp check_technical_security(email, _params) do
    # Technical security analysis - password intelligence and account correlation
    case TechnicalSecurity.analyze(email, %{timeout: 35_000}) do
      {:ok, security_profile} ->
        findings = TechnicalSecurity.to_findings(security_profile)
        {:ok, findings}

      {:error, reason} ->
        Logger.warning("Technical security check failed for email: #{inspect(reason)}")
        {:error, :osint_technical_security, reason}
    end
  rescue
    e ->
      Logger.warning("Technical security check exception: #{inspect(e)}")
      {:error, :osint_technical_security, e}
  end

  defp determine_insolvency_severity(data) do
    case data.status do
      "active" -> :critical
      "pending" -> :critical
      "concluded" -> :warning
      "rejected" -> :info
      _ -> :warning
    end
  end

  # ============================================================================
  # Private Functions - Risk Calculation
  # ============================================================================

  defp calculate_risk(findings, params) do
    access_level = params[:access_level] || :basic

    # Calculate base risk from findings
    base_risk =
      findings
      |> Enum.map(&finding_risk_score/1)
      |> Enum.sum()
      |> min(1.0)

    # Apply access level multiplier
    risk_score =
      case access_level do
        :critical -> min(base_risk * 1.5, 1.0)
        :elevated -> min(base_risk * 1.2, 1.0)
        :basic -> base_risk
        _ -> base_risk
      end

    risk_level = Calculator.score_to_level(risk_score)
    compliant = risk_level in [:minimal, :low, :medium]

    {:ok, %{score: risk_score, level: risk_level, compliant: compliant}}
  end

  # Czech registry findings
  defp finding_risk_score(%{type: :insolvency, severity: :critical}), do: 0.4
  defp finding_risk_score(%{type: :insolvency, severity: :warning}), do: 0.2
  defp finding_risk_score(%{type: :insolvency, severity: :info}), do: 0.05
  defp finding_risk_score(%{type: :court_case, severity: :critical}), do: 0.3
  defp finding_risk_score(%{type: :court_case, severity: :warning}), do: 0.15
  defp finding_risk_score(%{type: :court_case, severity: :info}), do: 0.05
  defp finding_risk_score(%{type: :execution, severity: :critical}), do: 0.35
  defp finding_risk_score(%{type: :execution, severity: :warning}), do: 0.15
  defp finding_risk_score(%{type: :execution, severity: :info}), do: 0.05
  defp finding_risk_score(%{type: :company_connection, severity: _}), do: 0.0

  # OSINT digital profile findings
  defp finding_risk_score(%{type: :breach_exposure, severity: :critical}), do: 0.25
  defp finding_risk_score(%{type: :breach_exposure, severity: :warning}), do: 0.15
  defp finding_risk_score(%{type: :breach_exposure, severity: :info}), do: 0.05
  defp finding_risk_score(%{type: :dark_web_exposure, severity: :critical}), do: 0.3
  defp finding_risk_score(%{type: :dark_web_exposure, severity: :warning}), do: 0.15
  defp finding_risk_score(%{type: :dark_web_exposure, severity: :info}), do: 0.05
  defp finding_risk_score(%{type: :email_risk, severity: :critical}), do: 0.2
  defp finding_risk_score(%{type: :email_risk, severity: :warning}), do: 0.1
  defp finding_risk_score(%{type: :email_risk, severity: :info}), do: 0.02
  defp finding_risk_score(%{type: :social_profile, severity: _}), do: 0.0

  # OSINT legal/economic risk findings (v1.2.0)
  defp finding_risk_score(%{type: :insolvency_exposure, severity: :critical}), do: 0.40
  defp finding_risk_score(%{type: :insolvency_exposure, severity: :warning}), do: 0.20
  defp finding_risk_score(%{type: :insolvency_exposure, severity: :info}), do: 0.05
  defp finding_risk_score(%{type: :court_case_exposure, severity: :critical}), do: 0.30
  defp finding_risk_score(%{type: :court_case_exposure, severity: :warning}), do: 0.15
  defp finding_risk_score(%{type: :court_case_exposure, severity: :info}), do: 0.05
  defp finding_risk_score(%{type: :execution_exposure, severity: :critical}), do: 0.35
  defp finding_risk_score(%{type: :execution_exposure, severity: :warning}), do: 0.18
  defp finding_risk_score(%{type: :execution_exposure, severity: :info}), do: 0.05
  defp finding_risk_score(%{type: :risky_entity_connection, severity: :critical}), do: 0.25
  defp finding_risk_score(%{type: :risky_entity_connection, severity: :warning}), do: 0.12
  defp finding_risk_score(%{type: :risky_entity_connection, severity: :info}), do: 0.03
  defp finding_risk_score(%{type: :negative_media_exposure, severity: :critical}), do: 0.20
  defp finding_risk_score(%{type: :negative_media_exposure, severity: :warning}), do: 0.10
  defp finding_risk_score(%{type: :negative_media_exposure, severity: :info}), do: 0.02

  # OSINT technical security findings (v1.3.0)
  # Password intelligence - weak passwords and reuse indicate security risk
  defp finding_risk_score(%{type: :weak_password_exposure, severity: :critical}), do: 0.35
  defp finding_risk_score(%{type: :weak_password_exposure, severity: :warning}), do: 0.20
  defp finding_risk_score(%{type: :weak_password_exposure, severity: :info}), do: 0.08
  defp finding_risk_score(%{type: :password_reuse, severity: :critical}), do: 0.30
  defp finding_risk_score(%{type: :password_reuse, severity: :warning}), do: 0.18
  defp finding_risk_score(%{type: :password_reuse, severity: :info}), do: 0.06
  # Account correlation - historical compromise patterns
  defp finding_risk_score(%{type: :account_compromise, severity: :critical}), do: 0.25
  defp finding_risk_score(%{type: :account_compromise, severity: :warning}), do: 0.15
  defp finding_risk_score(%{type: :account_compromise, severity: :info}), do: 0.05
  defp finding_risk_score(%{type: :repeated_compromise, severity: :critical}), do: 0.40
  defp finding_risk_score(%{type: :repeated_compromise, severity: :warning}), do: 0.22
  defp finding_risk_score(%{type: :repeated_compromise, severity: :info}), do: 0.08
  # Sensitive data exposure (financial, health, government)
  defp finding_risk_score(%{type: :sensitive_data_exposure, severity: :critical}), do: 0.45
  defp finding_risk_score(%{type: :sensitive_data_exposure, severity: :warning}), do: 0.25
  defp finding_risk_score(%{type: :sensitive_data_exposure, severity: :info}), do: 0.10

  defp finding_risk_score(_), do: 0.0

  # ============================================================================
  # Private Functions - Result Building
  # ============================================================================

  defp build_result(screening_id, name, findings, risk_assessment, params) do
    # Determine which sources were checked based on params
    base_sources = [:isir, :court_cases, :executors, :ares]

    # OSINT legal/economic risk sources (always checked for comprehensive screening)
    legal_economic_sources = [:osint_legal, :osint_economic, :osint_connections, :osint_media]

    # OSINT digital profile sources (if email provided)
    digital_profile_sources =
      if params[:email] do
        [:osint_breach, :osint_dark_web, :osint_email, :osint_social]
      else
        []
      end

    # OSINT technical security sources (if email provided)
    technical_security_sources =
      if params[:email] do
        [:osint_password, :osint_account_correlation]
      else
        []
      end

    sources_checked =
      base_sources ++ legal_economic_sources ++ digital_profile_sources ++ technical_security_sources

    %{
      id: screening_id,
      name: name,
      screened_at: DateTime.utc_now(),
      risk_score: Float.round(risk_assessment.score / 1, 3),
      risk_level: risk_assessment.level,
      compliant: risk_assessment.compliant,
      findings: findings,
      sources_checked: sources_checked,
      metadata: %{
        position: params[:position],
        access_level: params[:access_level],
        birth_date: params[:birth_date],
        employer_ico: params[:ico],
        email_checked: not is_nil(params[:email]),
        legal_economic_checked: true,
        technical_security_checked: not is_nil(params[:email])
      }
    }
  end

  defp generate_screening_id do
    "SCR-#{Date.utc_today() |> Date.to_iso8601(:basic)}-#{:rand.uniform(999_999) |> Integer.to_string() |> String.pad_leading(6, "0")}"
  end

  defp build_cache_key(name, nil) do
    "screening:#{String.downcase(name) |> String.replace(" ", "_")}"
  end

  defp build_cache_key(name, birth_date) do
    "screening:#{String.downcase(name) |> String.replace(" ", "_")}:#{Date.to_iso8601(birth_date)}"
  end
end
