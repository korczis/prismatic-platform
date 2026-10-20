defmodule PrismaticCer.Screening do
  @moduledoc """
  Employee screening module for CER compliance (v2.1.0 - Two-Tier System).

  ## Two-Tier Screening System

  ### Minimal Mode (:minimal)
  **Purpose**: Meets Law 266/2025 Sb. section 15 minimum requirements
  **Processing**: 3-5 seconds
  **Cost**: ~€0.05 per check
  **Checks**:
  - Identity verification (ARES if ICO provided)
  - Criminal background check (InfoSoud criminal cases only)
  - Insolvency check (ISIR active proceedings)
  - Execution check (enforcement proceedings)

  ### Detailed Mode (:detailed)
  **Purpose**: Comprehensive OSINT security intelligence
  **Processing**: 30-50 seconds
  **Cost**: ~€2.50 per check
  **Includes all minimal checks PLUS**:
  - **OSINT Digital Profile** (email footprint, breach exposure, dark web signals)
  - **OSINT Legal/Economic Risk** (risky entity connections, detailed insolvency, media)
  - **OSINT Technical Security** (weak passwords, account correlation, compromise history)
  - **OSINT Supplier Risk** (company affiliations, outsourcing patterns, verification)
  - **Epistemic Intelligence** (evidence nodes, confidence levels, interpretable reasoning)

  ## v2.0.0 Revolutionary Features

  ### Epistemic Risk Scoring (0-100)
  - 10× more granular than competitors (100 levels vs 10)
  - Evidence-based scoring with confidence weighting
  - Full audit trail and interpretability

  ### "Jak Prismatic přemýšlel" (How Prismatic Thinks)
  - Complete transparency on decision process
  - Evidence node graphs showing reasoning
  - Confidence propagation across evidence network
  - Unique competitive advantage - competitors cannot replicate

  ### Supplier Risk Assessment
  - Company affiliation analysis (dodavatelské riziko)
  - Personnel outsourcing pattern detection
  - Supplier verification status
  - Cross-entity risk propagation

  ## Screening Process (v2.0)

  1. **Identity Verification** - Cross-reference name with ARES if ICO provided
  2. **Insolvency Check** - Search ISIR for bankruptcy/debt proceedings
  3. **Court Case Search** - Check public court records for criminal/civil cases
  4. **Execution Check** - Search for enforcement proceedings
  5. **OSINT Digital Profile** - Email footprint, breach exposure, digital reputation (if email provided)
  6. **OSINT Technical Security** - Password intelligence and account correlation (if email provided)
  7. **OSINT Legal/Economic Risk** - Comprehensive entity risk analysis (always run)
  8. **OSINT Supplier Risk** - Company affiliations and outsourcing patterns (always run) [NEW v2.0]
  9. **Epistemic Processing** - Build evidence graph and propagate confidence [NEW v2.0]
  10. **Risk Scoring** - Calculate epistemic risk score (0-100 scale) [ENHANCED v2.0]
  11. **Report Generation** - Create interpretable audit trail with reasoning path [ENHANCED v2.0]

  ## Risk Levels (Epistemic Scale 0-100)

  - `:minimal` - 0-10 - No issues found
  - `:low` - 11-30 - Minor issues, acceptable for most positions
  - `:medium` - 31-50 - Some concerns, review recommended
  - `:high` - 51-70 - Significant concerns, restricted positions only
  - `:critical` - 71-100 - Major issues, not recommended for critical roles

  ## Examples

      # Minimal mode - Law 266/2025 compliance only
      {:ok, result} = Screening.screen_employee(%{
        name: "Jan Novak",
        birth_date: ~D[1985-03-15],
        mode: :minimal
      })

      result.risk_level
      # => :minimal or :low or :high or :critical

      result.sources_checked
      # => [:isir] while the court and enforcement sources cannot be read
      result.sources_not_checked
      # => [:court_cases, :executors, :ares] (no employer IČO given, so ARES is not queried)
      result.compliant
      # => false (review_required: true)

      # Detailed mode - Full OSINT analysis
      {:ok, result} = Screening.screen_employee(%{
        name: "Jan Novak",
        birth_date: ~D[1985-03-15],
        email: "jan.novak@company.cz",
        position: "IT Administrator",
        mode: :detailed
      })

      result.epistemic_score
      # => 42 (0-100 scale)

      result.sources_checked
      # => [:isir, :court_cases, :executors, :osint_legal, :osint_economic, :osint_connections,
      #     :osint_breach, :osint_dark_web, :osint_email, :osint_social, :osint_password,
      #     :osint_account_correlation, :osint_supplier_risk, :osint_company_affiliation,
      #     :osint_outsourcing_risk], minus every source whose check failed

      result.sources_not_checked
      # => [:ares, :osint_media] here: no employer IČO was given, and no media source is
      #    wired; plus every source whose check failed

  ## Sources that could not be read (GitLab #2105)

  A check that answers `{:error, source, reason}` is a source that was **not checked**: it
  is absent from `sources_checked` and listed in `sources_not_checked` (also in
  `metadata.sources_not_checked`). The court-cases and enforcement adapters answer
  `{:error, :not_implemented}` (Infosoud has no party-name search; no free enforcement
  register is wired), and an unreadable ISIR, court or enforcement source makes the result
  `compliant: false` with `review_required: true` whatever the score. Minimal mode lists only
  the registry sources it queries. A source that is listed but never queried (ARES
  connections without an employer IČO, the media search that has no source) is not checked
  either.
  """

  alias PrismaticCer.{Cache, Telemetry}
  alias PrismaticCer.Intelligence.EpistemicEngine
  alias PrismaticCer.OSINT.{DigitalProfile, LegalEconomicRisk, SupplierRisk, TechnicalSecurity}
  alias PrismaticCer.Risk.Calculator
  alias PrismaticCer.Schema.ScreeningResult
  alias PrismaticOsintSources.Adapters.Czech.{CommercialRegister, CourtCases, Executors, Isir}

  require Logger

  # Registry sources every screening queries (minimal and detailed).
  @registry_sources [:isir, :court_cases, :executors, :ares]

  # The result sources each check stands for: a failed check removes all of them from
  # `sources_checked`.
  @source_groups %{
    osint_legal_economic: [:osint_legal, :osint_economic, :osint_connections, :osint_media],
    osint_digital: [:osint_breach, :osint_dark_web, :osint_email, :osint_social],
    osint_technical_security: [:osint_password, :osint_account_correlation],
    osint_supplier_risk: [
      :osint_supplier_risk,
      :osint_company_affiliation,
      :osint_outsourcing_risk
    ]
  }

  # A court or enforcement source that could not be read makes the screening
  # `compliant: false` with `review_required: true` (owner decision on GitLab #2105). ISIR is
  # the other register every screening must read, so an unread ISIR does the same.
  @verdict_sources [:isir, :court_cases, :executors]

  # Czech OSINT sources — real module is `Isir` (Elixir module-case convention);
  @type screening_params :: %{
          name: String.t(),
          birth_date: Date.t() | nil,
          ico: String.t() | nil,
          position: String.t() | nil,
          email: String.t() | nil,
          mode: :minimal | :detailed
        }

  @type finding :: %{
          source: atom(),
          type: atom(),
          severity: :info | :warning | :critical,
          description: String.t(),
          data: map()
        }

  @typep adapter_answer :: {:ok, list()} | {:error, term()}

  @type result :: %{
          id: String.t(),
          name: String.t(),
          screened_at: DateTime.t(),
          risk_score: float(),
          risk_level: atom(),
          compliant: boolean(),
          review_required: boolean(),
          findings: [finding()],
          sources_checked: [atom()],
          sources_not_checked: [atom()],
          metadata: map(),
          # v2.0 Epistemic Intelligence fields
          epistemic_score: integer() | nil,
          confidence_level: float() | nil,
          epistemic_assessment: map() | nil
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

  ## Returns

  - `{:ok, result}` - Screening result with risk assessment
  - `{:error, reason}` - Error with reason
  """
  @spec screen_employee(screening_params()) :: {:ok, result()} | {:error, term()}
  def screen_employee(params) do
    start_time = System.monotonic_time(:millisecond)
    screening_id = generate_screening_id()

    Telemetry.emit_screening_start(%{screening_id: screening_id, name: Map.get(params, :name)})

    with {:ok, name} <- validate_name(params),
         {:ok, findings, failed_sources} <- gather_findings(name, params),
         {:ok, risk_assessment} <- calculate_risk(findings, params) do
      result =
        build_result(screening_id, name, findings, risk_assessment, params, failed_sources)

      # Cache result by name and by ID for retrieval
      cache_key = build_cache_key(name, Map.get(params, :birth_date))
      Cache.put(:cer_screening, cache_key, result)
      Cache.put(:cer_screening, "id:#{result.id}", result)

      # Save to PostgreSQL for persistence
      save_to_database(result)

      duration = System.monotonic_time(:millisecond) - start_time
      Telemetry.emit_screening_stop(duration, %{screening_id: screening_id, risk_level: result.risk_level})

      Logger.info("Screening completed for #{name}: risk_level=#{result.risk_level}, findings=#{length(findings)}")

      {:ok, result}
    else
      {:error, reason} = error ->
        duration = System.monotonic_time(:millisecond) - start_time
        Logger.error("Screening failed for #{Map.get(params, :name)}: #{inspect(reason)}, duration=#{duration}ms")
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
          {:error, reason} -> {:error, Map.get(params, :name), reason}
        end
      end)
      |> Enum.to_list()

    successful = Enum.filter(results, &match?({:ok, _}, &1)) |> Enum.map(&elem(&1, 1))
    failed = Enum.filter(results, &match?({:error, _, _}, &1))

    if failed != [] do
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

  @doc """
  Gets a screening result by ID.

  Returns `{:ok, result}` if found, `{:error, :not_found}` otherwise.
  """
  @spec get_result(String.t()) :: {:ok, result()} | {:error, :not_found}
  def get_result(id) when is_binary(id) do
    # Search for result by ID in cache
    case Cache.get(:cer_screening, "id:#{id}") do
      {:ok, result} -> {:ok, result}
      :miss -> {:error, :not_found}
    end
  end

  @doc """
  Gets a screening result by ID (alias for get_result/1).

  This function provides the expected interface for the LiveView detail modal.
  """
  @spec get_screening_by_id(String.t()) :: {:ok, result()} | {:error, :not_found}
  def get_screening_by_id(id), do: get_result(id)

  @doc """
  Lists recent screening results from the database.

  ## Options

  - `:limit` - Maximum number of results to return (default: 20)
  - `:name` - Filter by name (partial match, optional)

  ## Returns

  List of screening results sorted by date (newest first).
  """
  @spec list_recent_screenings(keyword()) :: [result()]
  def list_recent_screenings(opts \\ []) do
    ScreeningResult.list_recent(opts)
    |> Enum.map(&ScreeningResult.to_result/1)
  end

  # Save screening result to PostgreSQL
  defp save_to_database(result) do
    attrs = ScreeningResult.from_result(result)

    case ScreeningResult.save(attrs) do
      {:ok, _record} ->
        Logger.debug("Screening result saved to database: #{result.id}")
        :ok

      {:error, changeset} ->
        Logger.warning("Failed to save screening result to database: #{inspect(changeset.errors)}")
        :error
    end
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
    # Default to detailed for backward compatibility
    mode = Map.get(params, :mode, :detailed)

    case mode do
      :minimal ->
        gather_minimal_findings(name, params)

      :detailed ->
        gather_detailed_findings(name, params)
    end
  end

  # Minimal mode: Only legally required checks for Law 266/2025 compliance
  defp gather_minimal_findings(name, params) do
    # Only Czech registry checks - no OSINT
    registry_tasks = [
      Task.async(fn -> check_isir(name, params) end),
      # Criminal only
      Task.async(fn -> check_court_cases_criminal_only(name, params) end),
      Task.async(fn -> check_executors(name, params) end),
      Task.async(fn -> check_ares_connections(name, params) end)
    ]

    # Shorter timeout
    registry_results = Task.await_many(registry_tasks, 15_000)

    {findings, failed_sources} = collect_results(registry_results)
    {:ok, findings, failed_sources}
    # ZERO:BARE_RESCUE_OK - Task.async links crash the caller before this fires; last-resort guard
  rescue
    e ->
      Logger.error("Error gathering minimal findings: #{inspect(e)}")
      {:error, :gathering_failed}
  end

  # Detailed mode: Full OSINT analysis (original implementation)
  defp gather_detailed_findings(name, params) do
    # Core Czech registry checks
    registry_tasks = [
      Task.async(fn -> check_isir(name, params) end),
      Task.async(fn -> check_court_cases(name, params) end),
      Task.async(fn -> check_executors(name, params) end),
      Task.async(fn -> check_ares_connections(name, params) end)
    ]

    # OSINT digital profile check (if email provided)
    email = Map.get(params, :email)

    osint_task =
      if email do
        Task.async(fn -> check_digital_profile(email, params) end)
      end

    # OSINT technical security check (if email provided)
    technical_security_task =
      if email do
        Task.async(fn -> check_technical_security(email, params) end)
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

    # OSINT supplier risk check (company affiliations and outsourcing patterns) [NEW v2.0]
    supplier_risk_task = Task.async(fn -> check_supplier_risk(name, params) end)
    supplier_risk_results = [Task.await(supplier_risk_task, 55_000)]

    all_results =
      registry_results ++
        osint_results ++
        technical_security_results ++
        legal_economic_results ++
        supplier_risk_results

    {findings, failed_sources} = collect_results(all_results)
    {:ok, findings, failed_sources}
    # ZERO:BARE_RESCUE_OK - Task.async links crash the caller before this fires; last-resort guard
  rescue
    e ->
      Logger.error("Error gathering findings: #{inspect(e)}")
      {:error, :gathering_failed}
  end

  @doc false
  # Splits the check results into findings and the sources that could not be read, keyed by
  # source with the reason (GitLab #2105). A failed source used to be logged and dropped, so
  # an unread register read as a clean one. Public for offline tests.
  @spec collect_results([term()]) :: {[finding()], %{atom() => term()}}
  def collect_results(results) do
    Enum.reduce(results, {[], %{}}, fn
      {:ok, findings}, {acc, failed} ->
        {acc ++ findings, failed}

      {:partial, source, findings, reason}, {acc, failed} ->
        Logger.warning("Screening source #{source} only partly checked: #{inspect(reason)}")
        {acc ++ findings, Map.put(failed, source, reason)}

      {:error, source, reason}, {acc, failed} ->
        Logger.warning("Screening source #{source} not checked: #{inspect(reason)}")
        {acc, Map.put(failed, source, reason)}
    end)
  end

  defp check_isir(name, _params) do
    case Isir.search(name) do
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

    court_cases_result(civil_result, criminal_result)
  rescue
    e in [KeyError] ->
      Logger.warning("Court cases check failed: #{inspect(e)}")
      {:error, :court_cases, e}
  end

  @doc false
  # Combines the civil and criminal searches (GitLab #2105). Both failing is a source that was
  # not checked; one failing is a partial check whose findings are kept but whose source is
  # still reported as not checked. Public for offline tests.
  @spec court_cases_result(adapter_answer(), adapter_answer()) ::
          {:ok, [finding()]}
          | {:partial, :court_cases, [finding()], term()}
          | {:error, :court_cases, term()}
  def court_cases_result({:error, reason}, {:error, _criminal_reason}), do: {:error, :court_cases, reason}

  def court_cases_result({:error, reason}, {:ok, _} = criminal),
    do: {:partial, :court_cases, extract_court_findings(criminal, :criminal), {:civil, reason}}

  def court_cases_result({:ok, _} = civil, {:error, reason}),
    do: {:partial, :court_cases, extract_court_findings(civil, :civil), {:criminal, reason}}

  def court_cases_result({:ok, _} = civil, {:ok, _} = criminal) do
    {:ok, extract_court_findings(civil, :civil) ++ extract_court_findings(criminal, :criminal)}
  end

  # Minimal mode: Check only criminal court cases (Law 266/2025 requirement)
  defp check_court_cases_criminal_only(name, _params) do
    # Only criminal cases for minimal compliance
    name
    |> CourtCases.search_criminal()
    |> criminal_court_findings()
  end

  @doc false
  # An adapter error is a source that was not checked (GitLab #2105). Public for offline
  # tests.
  @spec criminal_court_findings(adapter_answer()) ::
          {:ok, [finding()]} | {:error, :court_cases, term()}
  def criminal_court_findings(result) do
    case result do
      {:ok, cases} ->
        findings = extract_court_findings({:ok, cases}, :criminal)
        {:ok, findings}

      {:error, reason} ->
        Logger.warning("Criminal court cases check failed: #{inspect(reason)}")
        {:error, :court_cases, reason}
    end
  rescue
    e in [ArgumentError] ->
      Logger.warning("Criminal court cases check exception: #{inspect(e)}")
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
          case_number: Map.get(case_record.data, :case_number),
          case_type: case_type,
          court: Map.get(case_record.data, :court),
          status: Map.get(case_record.data, :status),
          filing_date: Map.get(case_record.data, :filing_date)
        }
      }
    end)
  end

  defp determine_court_case_severity(:criminal, data) do
    case Map.get(data, :status) do
      status when status in ["active", "pending", "probíhá"] -> :critical
      status when status in ["concluded", "convicted", "ukončeno"] -> :warning
      _ -> :info
    end
  end

  defp determine_court_case_severity(:civil, data) do
    case Map.get(data, :status) do
      status when status in ["active", "pending", "probíhá"] -> :warning
      _ -> :info
    end
  end

  defp build_court_case_description(:criminal, data) do
    "Criminal case #{Map.get(data, :case_number) || "unknown"} at #{Map.get(data, :court) || "court"}"
  end

  defp build_court_case_description(:civil, data) do
    "Civil case #{Map.get(data, :case_number) || "unknown"} at #{Map.get(data, :court) || "court"}"
  end

  defp check_executors(name, _params) do
    # Check for enforcement proceedings (exekuce)
    name
    |> Executors.search_debtor()
    |> executor_findings()
  end

  @doc false
  # An adapter error is a source that was not checked (GitLab #2105). Public for offline
  # tests.
  @spec executor_findings(adapter_answer()) :: {:ok, [finding()]} | {:error, :executors, term()}
  def executor_findings(result) do
    case result do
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
                case_number: Map.get(proc.data, :case_number),
                executor_office: Map.get(proc.data, :executor_office),
                executor_name: Map.get(proc.data, :executor_name),
                amount_owed: format_amount(Map.get(proc.data, :amount_owed)),
                status: Map.get(proc.data, :status),
                start_date: Map.get(proc.data, :start_date)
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
    status = Map.get(data, :status) || ""
    amount = Map.get(data, :amount_owed)

    cond do
      status in ["active", "aktivní", "probíhá"] && high_amount?(amount) ->
        :critical

      status in ["active", "aktivní", "probíhá"] ->
        :warning

      status in ["concluded", "ukončeno", "finished"] ->
        :info

      true ->
        :warning
    end
  end

  defp high_amount?(nil), do: false
  defp high_amount?(%Decimal{} = amount), do: Decimal.gt?(amount, Decimal.new(100_000))
  defp high_amount?(amount) when is_number(amount), do: amount > 100_000
  defp high_amount?(_), do: false

  defp build_execution_description(data) do
    case_num = Map.get(data, :case_number) || "unknown"
    office = Map.get(data, :executor_office) || "unknown office"
    amount = format_amount(Map.get(data, :amount_owed))

    "Execution #{case_num} by #{office}#{if amount == "N/A", do: "", else: " (#{amount} CZK)"}"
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

    # ZERO:BARE_RESCUE_OK - DigitalProfile.gather/2 already rescues all its internal task bodies
  rescue
    e ->
      Logger.warning("Digital profile check exception: #{inspect(e)}")
      {:error, :osint_digital, e}
  end

  defp check_ares_connections(_name, params) do
    case Map.get(params, :ico) do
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
           birth_date: Map.get(params, :birth_date),
           ico: Map.get(params, :ico),
           include_media: true,
           include_connections: true
         }) do
      {:ok, risk_profile} ->
        legal_economic_result(risk_profile)

      {:error, reason} ->
        Logger.warning("Legal/economic risk check failed: #{inspect(reason)}")
        {:error, :osint_legal_economic, reason}
    end

    # ZERO:BARE_RESCUE_OK - LegalEconomicRisk.analyze/2 already rescues all its internal task bodies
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

    # ZERO:BARE_RESCUE_OK - TechnicalSecurity.analyze/2 already rescues all its internal task bodies
  rescue
    e ->
      Logger.warning("Technical security check exception: #{inspect(e)}")
      {:error, :osint_technical_security, e}
  end

  defp check_supplier_risk(name, params) do
    # Supplier risk analysis - company affiliations and outsourcing patterns [NEW v2.0]
    case SupplierRisk.analyze(name, %{
           birth_date: Map.get(params, :birth_date),
           ico: Map.get(params, :ico),
           include_deep_analysis: true
         }) do
      {:ok, supplier_profile} ->
        supplier_risk_result(supplier_profile)

      {:error, reason} ->
        Logger.warning("Supplier risk check failed: #{inspect(reason)}")
        {:error, :osint_supplier_risk, reason}
    end

    # ZERO:BARE_RESCUE_OK - SupplierRisk.analyze/2 already self-guards internally
  rescue
    e ->
      Logger.warning("Supplier risk check exception: #{inspect(e)}")
      {:error, :osint_supplier_risk, e}
  end

  @doc false
  # A legal/economic profile that could not read some of its sources (court cases,
  # executions, ...) is a partial check: its findings are kept and its sources are reported
  # as not checked (GitLab #2105). Public for offline tests.
  @spec legal_economic_result(map()) ::
          {:ok, [finding()]} | {:partial, :osint_legal_economic, [finding()], term()}
  def legal_economic_result(risk_profile) do
    findings = LegalEconomicRisk.to_findings(risk_profile)

    case Map.get(risk_profile, :sources_not_checked, []) do
      [] -> {:ok, findings}
      unread -> {:partial, :osint_legal_economic, findings, {:not_checked, unread}}
    end
  end

  @doc false
  # A supplier-risk profile whose searches or company lookups were not all read is a partial
  # check: its findings are kept and the supplier-risk sources are reported as not checked,
  # never as checked (GitLab #2105). Public for offline tests.
  @spec supplier_risk_result(map()) ::
          {:ok, [finding()]} | {:partial, :osint_supplier_risk, [finding()], term()}
  def supplier_risk_result(supplier_profile) do
    findings = SupplierRisk.to_findings(supplier_profile)

    case Map.get(supplier_profile, :sources_not_checked, []) do
      [] -> {:ok, findings}
      unread -> {:partial, :osint_supplier_risk, findings, {:not_checked, unread}}
    end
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

  defp calculate_risk(findings, _params) do
    # v3.0: ARCHER SUPREME Priority-Based Risk Calculation
    # Eliminates weighted-average mathematical vulnerability where critical conditions
    # (active criminal proceedings, high-value executions, multiple OSINT flags) could be
    # mathematically diluted by clean background factors.

    # Calculate epistemic assessment
    epistemic_result = calculate_epistemic_risk(findings)

    # Calculate traditional base risk from findings (baseline only)
    base_risk =
      findings
      |> Enum.map(&finding_risk_score/1)
      |> Enum.sum()
      |> min(1.0)

    # ARCHER SUPREME: Priority-based risk floors for critical person conditions

    # Priority 1: CRITICAL person conditions (score >= 0.85) - CANNOT BE OVERRIDDEN
    critical_conditions = [
      {has_active_criminal_proceedings?(findings), 0.90, "Active criminal proceedings"},
      {has_active_insolvency_employment_risk?(findings), 0.85, "Active insolvency with employment risk"},
      {has_multiple_critical_osint_flags?(findings), 0.88, "Multiple critical OSINT findings"},
      {has_high_value_active_executions?(findings), 0.87, "High-value active execution proceedings"}
    ]

    # Priority 2: HIGH person conditions (score >= 0.7) - SERIOUS CONCERNS
    high_risk_conditions = [
      {has_recent_criminal_conviction?(findings), 0.75, "Recent criminal conviction"},
      {has_active_execution_proceedings?(findings), 0.72, "Active execution proceedings"},
      {has_significant_breach_exposure?(findings), 0.73, "Significant breach exposure with credentials"},
      {has_recent_insolvency_proceedings?(findings), 0.70, "Recent insolvency proceedings"},
      {has_multiple_active_court_cases?(findings), 0.71, "Multiple active court cases"}
    ]

    # Find highest applicable risk floor from each priority level
    critical_floor = find_highest_applicable_floor(critical_conditions)
    high_risk_floor = find_highest_applicable_floor(high_risk_conditions)

    # Final score is the maximum of: base risk, critical floor, high risk floor
    # Mathematical guarantee: priority conditions OVERRIDE weighted averages, never get diluted
    risk_score = max(base_risk, max(critical_floor, high_risk_floor))

    # Enhanced audit trail for regulatory compliance
    {final_level, final_compliant} =
      case epistemic_result do
        {:ok, epistemic} ->
          {epistemic.risk_level, epistemic.compliant}

        _ ->
          level = Calculator.score_to_level(risk_score)
          {level, level in [:minimal, :low, :medium]}
      end

    {:ok,
     %{
       score: risk_score,
       level: final_level,
       compliant: final_compliant,
       epistemic: epistemic_result,
       # ARCHER SUPREME: Enhanced audit trail for priority triggers
       priority_triggers: %{
         critical: extract_triggered_conditions(critical_conditions),
         high_risk: extract_triggered_conditions(high_risk_conditions),
         base_score: base_risk,
         final_score: risk_score,
         override_applied: risk_score > base_risk
       }
     }}
  end

  defp calculate_epistemic_risk(findings) do
    # Use Epistemic Engine for evidence-based assessment with interpretability
    EpistemicEngine.assess(findings, include_interpretability: true)
    # ZERO:BARE_RESCUE_OK - EpistemicEngine.assess/2 already self-guards internally
  rescue
    e ->
      Logger.warning("Epistemic risk calculation failed, using legacy scoring: #{inspect(e)}")
      {:error, :epistemic_failed}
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

  # OSINT supplier risk findings (v2.0.0)
  # Company affiliation risk - connections to problematic companies
  defp finding_risk_score(%{type: :company_affiliation_risk, severity: :critical}), do: 0.35
  defp finding_risk_score(%{type: :company_affiliation_risk, severity: :warning}), do: 0.20
  defp finding_risk_score(%{type: :company_affiliation_risk, severity: :info}), do: 0.05
  # Supplier verification risk - unverified or problematic suppliers
  defp finding_risk_score(%{type: :supplier_verification_risk, severity: :critical}), do: 0.30
  defp finding_risk_score(%{type: :supplier_verification_risk, severity: :warning}), do: 0.18
  defp finding_risk_score(%{type: :supplier_verification_risk, severity: :info}), do: 0.05
  # Outsourcing risk - personnel outsourcing patterns
  defp finding_risk_score(%{type: :outsourcing_risk, severity: :critical}), do: 0.25
  defp finding_risk_score(%{type: :outsourcing_risk, severity: :warning}), do: 0.12
  defp finding_risk_score(%{type: :outsourcing_risk, severity: :info}), do: 0.03

  defp finding_risk_score(_), do: 0.0

  # ============================================================================
  # Private Functions - Result Building
  # ============================================================================

  @doc false
  # Public for offline tests (GitLab #2105). `failed_sources` (from `collect_results/1`)
  # removes every source a check could not read from `sources_checked`; an unreadable court
  # or enforcement source also makes the result `compliant: false` and `review_required`.
  @spec build_result(String.t(), String.t(), [finding()], map(), map(), %{atom() => term()}) ::
          result()
  def build_result(screening_id, name, findings, risk_assessment, params, failed_sources) do
    params_email = Map.get(params, :email)
    sources_run = sources_run(Map.get(params, :mode, :detailed), params_email)
    failed_sources = Map.merge(not_queried(params), failed_sources)

    unread =
      failed_sources
      |> Map.keys()
      |> Enum.flat_map(&Map.get(@source_groups, &1, [&1]))

    sources_not_checked = Enum.filter(sources_run, &(&1 in unread))

    sources_checked = sources_run -- sources_not_checked
    review_required = Enum.any?(@verdict_sources, &Map.has_key?(failed_sources, &1))

    # Extract epistemic data if available [NEW v2.0]
    {epistemic_score, confidence_level, epistemic_assessment} =
      case Map.get(risk_assessment, :epistemic) do
        {:ok, epistemic} ->
          {epistemic.epistemic_score, epistemic.confidence_level, epistemic}

        _ ->
          # Fallback: convert legacy score to 0-100 scale
          legacy_score = round(risk_assessment.score * 100)
          {legacy_score, nil, nil}
      end

    %{
      id: screening_id,
      name: name,
      screened_at: DateTime.utc_now(),
      risk_score: Float.round(risk_assessment.score / 1, 3),
      risk_level: risk_assessment.level,
      compliant: risk_assessment.compliant and not review_required,
      review_required: review_required,
      findings: findings,
      sources_checked: sources_checked,
      sources_not_checked: sources_not_checked,
      # v2.0 Epistemic Intelligence fields
      epistemic_score: epistemic_score,
      confidence_level: confidence_level,
      epistemic_assessment: epistemic_assessment,
      # v3.0 ARCHER SUPREME Priority-Based Risk Calculation audit trail
      priority_triggers:
        Map.get(risk_assessment, :priority_triggers, %{
          critical: [],
          high_risk: [],
          base_score: risk_assessment.score,
          final_score: risk_assessment.score,
          override_applied: false
        }),
      metadata: %{
        mode: Map.get(params, :mode, :detailed),
        position: Map.get(params, :position),
        access_level: Map.get(params, :access_level),
        birth_date: Map.get(params, :birth_date),
        employer_ico: Map.get(params, :ico),
        email_checked: not is_nil(params_email),
        legal_economic_checked: Map.get(params, :mode, :detailed) == :detailed,
        technical_security_checked: not is_nil(params_email) and Map.get(params, :mode, :detailed) == :detailed,
        supplier_risk_checked: Map.get(params, :mode, :detailed) == :detailed,
        epistemic_intelligence_enabled: not is_nil(epistemic_assessment),
        sources_not_checked: sources_not_checked,
        screening_version: "2.1.0"
      }
    }
  end

  # Sources this screening lists but never queries, with the reason: they are not checked,
  # never counted as checked. ARES connections need an employer IČO; no media source is
  # wired (`LegalEconomicRisk.search_media_mentions/2` answers
  # `{:error, :media, :not_implemented}`).
  defp not_queried(params) do
    no_ico = if Map.get(params, :ico), do: %{}, else: %{ares: :no_ico}

    case Map.get(params, :mode, :detailed) do
      :minimal -> no_ico
      _detailed -> Map.put(no_ico, :osint_media, :not_implemented)
    end
  end

  # The sources a screening of this mode queries. Minimal mode runs only the registry checks;
  # the e-mail based checks run only with an e-mail address.
  defp sources_run(:minimal, _email), do: @registry_sources

  defp sources_run(_detailed, email) do
    email_sources =
      if email do
        @source_groups.osint_digital ++ @source_groups.osint_technical_security
      else
        []
      end

    @registry_sources ++
      @source_groups.osint_legal_economic ++ email_sources ++ @source_groups.osint_supplier_risk
  end

  # ============================================================================
  # Private Functions - ARCHER SUPREME Priority-Based Condition Detection
  # ============================================================================

  # Utility functions for priority-based risk calculation
  defp find_highest_applicable_floor(conditions) do
    conditions
    |> Enum.filter(fn {condition, _score, _reason} -> condition end)
    |> Enum.map(fn {_condition, score, _reason} -> score end)
    |> Enum.max(fn -> 0.0 end)
  end

  defp extract_triggered_conditions(conditions) do
    conditions
    |> Enum.filter(fn {condition, _score, _reason} -> condition end)
    |> Enum.map(fn {_condition, score, reason} -> %{score: score, reason: reason} end)
  end

  # Priority 1 (Critical) Condition Detectors - Score >= 0.85

  # Detects active criminal proceedings (pending trial, under investigation)
  defp has_active_criminal_proceedings?(findings) do
    Enum.any?(findings, fn finding ->
      case finding do
        # Court case type :criminal with active status
        %{type: :court_case, data: %{case_type: :criminal, status: status}}
        when status in ["active", "pending", "under_trial"] ->
          true

        # ISIR proceedings with criminal classification
        %{type: :insolvency, data: %{criminal_involvement: true}} ->
          true

        # OSINT criminal findings with critical severity
        %{type: type, severity: :critical}
        when type in [:criminal_proceedings, :criminal_investigation, :criminal_association] ->
          true

        _ ->
          false
      end
    end)
  end

  # Detects active insolvency with employment risk (high-risk position)
  defp has_active_insolvency_employment_risk?(findings) do
    has_active_insolvency =
      Enum.any?(findings, fn finding ->
        case finding do
          %{type: :insolvency, data: %{status: status}} when status in ["active", "pending"] -> true
          %{type: :insolvency_exposure, severity: :critical} -> true
          _ -> false
        end
      end)

    # Check for high-risk employment positions (CEO, CFO, CTO, Director, Board Member, financial/IT roles)
    has_employment_risk =
      Enum.any?(findings, fn finding ->
        case finding do
          %{data: %{position: position}} when is_binary(position) ->
            normalized_position = String.downcase(position)

            Enum.any?(
              ["ceo", "cfo", "cto", "director", "board", "financial", "finance", "it ", "security"],
              fn role -> String.contains?(normalized_position, role) end
            )

          _ ->
            false
        end
      end)

    has_active_insolvency and has_employment_risk
  end

  # Detects multiple critical OSINT flags (2+ patterns)
  defp has_multiple_critical_osint_flags?(findings) do
    critical_flags = [
      # Data breach exposure with credentials
      Enum.any?(findings, fn finding ->
        case finding do
          %{type: :breach_exposure, data: %{credentials_exposed: true}} -> true
          %{type: :weak_password_exposure, severity: severity} when severity in [:critical, :warning] -> true
          _ -> false
        end
      end),

      # Dark web presence with personal data
      Enum.any?(findings, fn finding ->
        case finding do
          %{type: :dark_web_exposure, severity: severity} when severity in [:critical, :warning] -> true
          _ -> false
        end
      end),

      # Criminal associations or mentions
      Enum.any?(findings, fn finding ->
        case finding do
          %{type: type, severity: severity}
          when type in [:criminal_association, :criminal_proceedings, :risky_entity_connection] and
                 severity in [:critical, :warning] ->
            true

          _ ->
            false
        end
      end),

      # Sanctions or watchlist appearances
      Enum.any?(findings, fn finding ->
        case finding do
          %{type: type, severity: :critical}
          when type in [:sanctions_exposure, :watchlist_appearance, :pep_exposure] ->
            true

          _ ->
            false
        end
      end),

      # Significant financial irregularities
      Enum.any?(findings, fn finding ->
        case finding do
          %{type: type, severity: severity}
          when type in [:financial_irregularities, :tax_evasion, :fraud_involvement] and
                 severity in [:critical, :warning] ->
            true

          _ ->
            false
        end
      end)
    ]

    # Count true flags and check if >= 2
    critical_flags |> Enum.count(& &1) >= 2
  end

  # Detects high-value active executions (>500,000 CZK)
  defp has_high_value_active_executions?(findings) do
    Enum.any?(findings, fn finding ->
      case finding do
        # Active executions >500,000 CZK
        %{type: :execution, data: %{amount: amount, status: status}}
        when is_number(amount) and amount > 500_000 and status in ["active", "pending"] ->
          true

        # OSINT execution findings with critical severity and high estimated amounts
        %{type: :execution_exposure, severity: :critical, data: %{estimated_amount: amount}}
        when is_number(amount) and amount > 500_000 ->
          true

        _ ->
          false
      end
    end)
  end

  # Priority 2 (High Risk) Condition Detectors - Score >= 0.70

  # Detects recent criminal conviction (concluded within 3 years)
  defp has_recent_criminal_conviction?(findings) do
    three_years_ago = Date.utc_today() |> Date.add(-3 * 365)

    Enum.any?(findings, fn finding ->
      case finding do
        # Criminal convictions concluded within 3 years
        %{type: :court_case, data: %{case_type: :criminal, verdict: "guilty", conclusion_date: date_str}} ->
          case Date.from_iso8601(date_str) do
            {:ok, conclusion_date} -> Date.after?(conclusion_date, three_years_ago)
            _ -> false
          end

        # OSINT legal sources with recent convictions
        %{type: :criminal_conviction, severity: severity}
        when severity in [:critical, :warning] ->
          true

        _ ->
          false
      end
    end)
  end

  # Detects active execution proceedings (any amount)
  defp has_active_execution_proceedings?(findings) do
    Enum.any?(findings, fn finding ->
      case finding do
        # Any active or pending execution proceedings
        %{type: :execution, data: %{status: status}} when status in ["active", "pending"] ->
          true

        # OSINT execution findings with critical or warning severity
        %{type: :execution_exposure, severity: severity}
        when severity in [:critical, :warning] ->
          true

        _ ->
          false
      end
    end)
  end

  # Detects significant breach exposure with credentials
  defp has_significant_breach_exposure?(findings) do
    Enum.any?(findings, fn finding ->
      case finding do
        # Credentials exposed in breaches (passwords, security questions, PII)
        %{type: :breach_exposure, data: %{credentials_exposed: true}} ->
          true

        # Multiple breach exposures (≥3 incidents)
        %{type: :breach_exposure, data: %{incident_count: count}} when count >= 3 ->
          true

        # Password exposure with critical/warning severity
        %{type: type, severity: severity}
        when type in [:weak_password_exposure, :password_reuse, :account_compromise] and
               severity in [:critical, :warning] ->
          true

        _ ->
          false
      end
    end)
  end

  # Detects recent insolvency proceedings (completed within 2 years)
  defp has_recent_insolvency_proceedings?(findings) do
    two_years_ago = Date.utc_today() |> Date.add(-2 * 365)

    Enum.any?(findings, fn finding ->
      case finding do
        # Insolvency proceedings completed within 2 years
        %{type: :insolvency, data: %{status: "completed", conclusion_date: date_str}} ->
          case Date.from_iso8601(date_str) do
            {:ok, conclusion_date} -> Date.after?(conclusion_date, two_years_ago)
            _ -> false
          end

        # Recent completion dates from ISIR or OSINT sources
        %{type: :insolvency_exposure, severity: severity, data: %{recent_completion: true}}
        when severity in [:warning, :info] ->
          true

        _ ->
          false
      end
    end)
  end

  # Detects multiple active court cases (3+ active civil cases)
  defp has_multiple_active_court_cases?(findings) do
    active_civil_cases =
      Enum.count(findings, fn finding ->
        case finding do
          %{type: :court_case, data: %{case_type: :civil, status: status}}
          when status in ["active", "pending"] ->
            true

          _ ->
            false
        end
      end)

    active_civil_cases >= 3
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
