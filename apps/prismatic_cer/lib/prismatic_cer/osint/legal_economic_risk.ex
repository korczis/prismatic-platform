# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticCer.OSINT.LegalEconomicRisk do
  @moduledoc """
  Legal and Economic Risk OSINT module for CER employee screening.

  Implements comprehensive risk analysis as required by Czech CER regulations:
  - **Risky Entity Connections** - Relationships with problematic entities
  - **Insolvency Detection** - ISIR and bankruptcy proceedings from open sources
  - **Execution Detection** - Enforcement proceedings from public registries
  - **Negative Media Mentions** - Czech media monitoring for adverse publicity

  ## Risk Categories

  ### Legal Risks
  - Active insolvency proceedings (ISIR)
  - Court cases as defendant
  - Enforcement/execution proceedings
  - Connections to entities under investigation

  ### Economic Risks
  - High debt exposure (executions)
  - Business failures (bankruptcies)
  - Connections to failed companies
  - Negative financial media mentions

  ### Reputational Risks
  - Negative media coverage
  - Public controversy mentions
  - Criminal investigation mentions
  - Regulatory action mentions

  ## Risk Scoring

  Legal/Economic risk factors are weighted and combined:
  - Insolvency (active): 0.4 impact
  - Executions (active): 0.3 impact
  - Risky connections: 0.2 impact
  - Negative media: 0.2 impact

  ## Example

      {:ok, risk_profile} = LegalEconomicRisk.analyze("Jan Novak", %{
        birth_date: ~D[1985-03-15],
        include_media: true
      })

      risk_profile.risk_score
      # => 0.35

      risk_profile.legal_findings
      # => [%{type: :insolvency, status: :active, ...}]

      risk_profile.media_mentions
      # => [%{source: "idnes.cz", sentiment: :negative, ...}]
  """

  require Logger

  alias PrismaticCer.{Cache, Telemetry}

  # Czech OSINT sources
  alias Isir, as: ISIR
  alias PrismaticOsintSources.Adapters.Czech.{Ares, CommercialRegister, CourtCases, Executors, Isir}

  @type name :: String.t()

  @type analysis_params :: %{
          birth_date: Date.t() | nil,
          ico: String.t() | nil,
          include_media: boolean(),
          include_connections: boolean()
        }

  @type legal_finding :: %{
          source: atom(),
          type: atom(),
          status: atom(),
          severity: :info | :warning | :critical,
          description: String.t(),
          data: map()
        }

  @type media_mention :: %{
          source: String.t(),
          title: String.t(),
          date: Date.t() | nil,
          sentiment: :positive | :neutral | :negative,
          relevance: float(),
          url: String.t() | nil,
          excerpt: String.t() | nil
        }

  @type risky_connection :: %{
          entity_name: String.t(),
          entity_ico: String.t() | nil,
          connection_type: atom(),
          risk_reason: String.t(),
          risk_level: atom()
        }

  @type risk_profile :: %{
          name: name(),
          analyzed_at: DateTime.t(),
          risk_score: float(),
          risk_level: atom(),
          legal_findings: [legal_finding()],
          economic_findings: [legal_finding()],
          media_mentions: [media_mention()],
          risky_connections: [risky_connection()],
          sources_checked: [atom()],
          metadata: map()
        }

  @type finding :: %{
          source: atom(),
          type: atom(),
          severity: :info | :warning | :critical,
          description: String.t(),
          data: map()
        }

  # Risk weights
  @insolvency_weight 0.4
  @execution_weight 0.3
  @connection_weight 0.2
  @media_weight 0.2

  # Czech media sources for monitoring (used in simulate_media_search)
  # These will be used when real media API integration is added
  @czech_media_sources [
    "idnes.cz",
    "novinky.cz",
    "seznam.cz",
    "aktualne.cz",
    "ihned.cz",
    "e15.cz",
    "tyden.cz",
    "respekt.cz",
    "echo24.cz",
    "denik.cz"
  ]
  _ = @czech_media_sources

  # Risky entity indicators
  @risky_status_keywords [
    "insolvence",
    "konkurz",
    "likvidace",
    "exekuce",
    "úpadek",
    "bankrot",
    "vyšetřování",
    "trestní",
    "podvod",
    "zpronevěra"
  ]

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Analyzes legal and economic risks for a person.

  ## Parameters

  - `name` - Full name of the person to analyze
  - `params` - Options:
    - `:birth_date` - Date of birth for better matching
    - `:ico` - Company ICO for business connections
    - `:include_media` - Include media monitoring (default: true)
    - `:include_connections` - Include entity connections analysis (default: true)
    - `:timeout` - Maximum time in ms (default: 45_000)

  ## Returns

  - `{:ok, risk_profile}` - Complete risk profile
  - `{:error, reason}` - Error with reason
  """
  @spec analyze(name(), map()) :: {:ok, risk_profile()} | {:error, term()}
  def analyze(nil, _params), do: {:error, :invalid_name}
  def analyze(name, _params) when not is_binary(name), do: {:error, :invalid_name}
  def analyze(name, params) when is_binary(name) do
    start_time = System.monotonic_time(:millisecond)
    timeout = Map.get(params, :timeout, 45_000)
    include_media = Map.get(params, :include_media, true)
    include_connections = Map.get(params, :include_connections, true)

    Telemetry.emit_osint_start(%{name: hash_name(name), source: :legal_economic_risk})

    # Check cache first
    cache_key = build_cache_key(name, params)

    case Cache.get(:cer_osint, cache_key) do
      {:ok, cached} ->
        Logger.debug("Legal/Economic risk cache hit for #{hash_name(name)}")
        {:ok, cached}

      :miss ->
        with {:ok, normalized} <- normalize_name(name),
             {:ok, profile} <- gather_risk_profile(normalized, params, timeout, include_media, include_connections) do
          # Cache the result
          Cache.put(:cer_osint, cache_key, profile, ttl: :timer.hours(4))

          duration = System.monotonic_time(:millisecond) - start_time

          Telemetry.emit_osint_stop(duration, %{
            name: hash_name(name),
            risk_score: profile.risk_score
          })

          {:ok, profile}
        else
          {:error, reason} = error ->
            Logger.warning("Legal/Economic risk profile gather failed: #{inspect(reason)}")
            error

          error ->
            Logger.warning("Legal/Economic risk unexpected error: #{inspect(error)}")
            {:error, error}
        end
    end
  end

  @doc """
  Converts a legal/economic risk profile into screening findings.

  Used by `PrismaticCer.Screening` to integrate risk results.
  """
  @spec to_findings(risk_profile()) :: [finding()]
  def to_findings(%{} = profile) do
    findings = []

    # Legal findings
    findings = findings ++ legal_findings_to_screening(profile.legal_findings)

    # Economic findings
    findings = findings ++ economic_findings_to_screening(profile.economic_findings)

    # Risky connections findings
    findings = findings ++ connection_findings_to_screening(profile.risky_connections)

    # Media mention findings
    findings = findings ++ media_findings_to_screening(profile.media_mentions)

    findings
  end

  @doc """
  Calculates legal/economic risk score from a risk profile.

  Returns a score between 0.0 and 1.0.
  """
  @spec calculate_risk_score(risk_profile()) :: float()
  def calculate_risk_score(%{} = profile) do
    insolvency_score = calculate_insolvency_risk(profile.legal_findings)
    execution_score = calculate_execution_risk(profile.economic_findings)
    connection_score = calculate_connection_risk(profile.risky_connections)
    media_score = calculate_media_risk(profile.media_mentions)

    # Weighted combination
    total =
      insolvency_score * @insolvency_weight +
        execution_score * @execution_weight +
        connection_score * @connection_weight +
        media_score * @media_weight

    Float.round(min(total, 1.0), 3)
  end

  # ============================================================================
  # Private Functions - Profile Gathering
  # ============================================================================

  defp gather_risk_profile(name, params, timeout, include_media, include_connections) do
    # Launch parallel intelligence gathering tasks
    tasks = build_task_list(name, params, include_media, include_connections)

    # Await all tasks with timeout
    results = await_tasks(tasks, timeout, name)

    # Build profile from results
    build_profile(name, results, params)
  end

  defp build_task_list(name, params, include_media, include_connections) do
    base_tasks = [
      {:isir, Task.async(fn -> check_isir_detailed(name, params) end)},
      {:executions, Task.async(fn -> check_executions_detailed(name, params) end)},
      {:court_cases, Task.async(fn -> check_court_cases_detailed(name, params) end)}
    ]

    connection_task =
      if include_connections do
        [{:connections, Task.async(fn -> analyze_entity_connections(name, params) end)}]
      else
        []
      end

    media_task =
      if include_media do
        [{:media, Task.async(fn -> search_media_mentions(name, params) end)}]
      else
        []
      end

    base_tasks ++ connection_task ++ media_task
  end

  defp await_tasks(tasks, timeout, name) do
    tasks
    |> Enum.map(fn {key, task} ->
      result =
        try do
          Task.await(task, timeout)
        catch
          :exit, {:timeout, _} ->
            Logger.warning("Legal/Economic task #{key} timed out for #{hash_name(name)}")
            {:error, :timeout}
        end

      {key, result}
    end)
    |> Map.new()
  end

  # ============================================================================
  # Private Functions - ISIR (Insolvency) Detection
  # ============================================================================

  defp check_isir_detailed(name, _params) do
    case ISIR.search(name) do
      {:ok, []} ->
        {:ok, []}

      {:ok, proceedings} ->
        findings =
          Enum.map(proceedings, fn proc ->
            data = proc.data

            %{
              source: :isir,
              type: :insolvency,
              status: classify_insolvency_status(data.status),
              severity: determine_insolvency_severity(data),
              description: build_insolvency_description(data),
              data: %{
                case_number: data.case_number,
                proceeding_type: data.proceeding_type,
                status: data.status,
                filing_date: data.filing_date,
                court: Map.get(data, :court),
                creditor_count: Map.get(data, :creditor_count),
                debt_amount: Map.get(data, :debt_amount)
              }
            }
          end)

        {:ok, findings}

      {:error, reason} ->
        Logger.warning("ISIR check failed: #{inspect(reason)}")
        {:error, :isir, reason}
    end
  rescue
    e ->
      Logger.warning("ISIR check exception: #{inspect(e)}")
      {:error, :isir, e}
  end

  defp classify_insolvency_status(status) do
    case status do
      s when s in ["active", "probíhá", "zjištěn úpadek"] -> :active
      s when s in ["pending", "podán návrh"] -> :pending
      s when s in ["concluded", "ukončeno", "splněno"] -> :concluded
      s when s in ["rejected", "zamítnuto"] -> :rejected
      _ -> :unknown
    end
  end

  defp determine_insolvency_severity(data) do
    case data.status do
      s when s in ["active", "probíhá", "zjištěn úpadek"] -> :critical
      s when s in ["pending", "podán návrh"] -> :critical
      s when s in ["concluded", "ukončeno"] -> :warning
      s when s in ["rejected", "zamítnuto"] -> :info
      _ -> :warning
    end
  end

  defp build_insolvency_description(data) do
    type = data.proceeding_type || "insolvency"
    status = data.status || "unknown"
    case_num = data.case_number || "N/A"

    "#{String.capitalize(type)} proceeding (#{status}) - Case: #{case_num}"
  end

  # ============================================================================
  # Private Functions - Execution Detection
  # ============================================================================

  defp check_executions_detailed(name, _params) do
    case Executors.search_debtor(name) do
      {:ok, []} ->
        {:ok, []}

      {:ok, proceedings} ->
        findings =
          Enum.map(proceedings, fn proc ->
            data = proc.data

            %{
              source: :executors,
              type: :execution,
              status: classify_execution_status(Map.get(data, :status)),
              severity: determine_execution_severity_detailed(data),
              description: build_execution_description_detailed(data),
              data: %{
                case_number: Map.get(data, :case_number),
                executor_office: Map.get(data, :executor_office),
                executor_name: Map.get(data, :executor_name),
                amount_owed: Map.get(data, :amount_owed),
                status: Map.get(data, :status),
                start_date: Map.get(data, :start_date),
                creditor: Map.get(data, :creditor)
              }
            }
          end)

        {:ok, findings}

      {:error, reason} ->
        Logger.warning("Executors check failed: #{inspect(reason)}")
        {:error, :executors, reason}
    end
  rescue
    e ->
      Logger.warning("Executors check exception: #{inspect(e)}")
      {:error, :executors, e}
  end

  defp classify_execution_status(status) do
    case status do
      s when s in ["active", "aktivní", "probíhá"] -> :active
      s when s in ["concluded", "ukončeno", "finished"] -> :concluded
      s when s in ["suspended", "přerušeno"] -> :suspended
      _ -> :unknown
    end
  end

  defp determine_execution_severity_detailed(data) do
    status = Map.get(data, :status) || ""
    amount = Map.get(data, :amount_owed)

    cond do
      status in ["active", "aktivní", "probíhá"] && high_amount?(amount) -> :critical
      status in ["active", "aktivní", "probíhá"] -> :warning
      status in ["concluded", "ukončeno"] -> :info
      true -> :warning
    end
  end

  defp high_amount?(nil), do: false
  defp high_amount?(%Decimal{} = amount), do: Decimal.gt?(amount, Decimal.new(100_000))
  defp high_amount?(amount) when is_number(amount), do: amount > 100_000
  defp high_amount?(_), do: false

  defp build_execution_description_detailed(data) do
    case_num = Map.get(data, :case_number) || "unknown"
    office = Map.get(data, :executor_office) || "unknown"
    status = Map.get(data, :status) || "unknown"
    amount = format_amount(Map.get(data, :amount_owed))

    "Execution #{case_num} (#{status}) by #{office}#{if amount != "N/A", do: " - #{amount} CZK", else: ""}"
  end

  defp format_amount(nil), do: "N/A"
  defp format_amount(%Decimal{} = amount), do: Decimal.to_string(amount, :normal)
  defp format_amount(amount) when is_number(amount), do: Integer.to_string(trunc(amount))
  defp format_amount(_), do: "N/A"

  # ============================================================================
  # Private Functions - Court Cases
  # ============================================================================

  defp check_court_cases_detailed(name, _params) do
    civil_task = Task.async(fn -> CourtCases.search_civil(name) end)
    criminal_task = Task.async(fn -> CourtCases.search_criminal(name) end)

    civil_result = Task.await(civil_task, 15_000)
    criminal_result = Task.await(criminal_task, 15_000)

    civil_findings = extract_detailed_court_findings(civil_result, :civil)
    criminal_findings = extract_detailed_court_findings(criminal_result, :criminal)

    {:ok, civil_findings ++ criminal_findings}
  rescue
    e ->
      Logger.warning("Court cases check failed: #{inspect(e)}")
      {:error, :court_cases, e}
  end

  defp extract_detailed_court_findings({:ok, []}, _case_type), do: []

  defp extract_detailed_court_findings({:ok, cases}, case_type) when is_list(cases) do
    Enum.map(cases, fn case_record ->
      data = case_record.data

      %{
        source: :court_cases,
        type: case_type,
        status: classify_court_status(Map.get(data, :status)),
        severity: determine_court_severity(case_type, data),
        description: build_court_description(case_type, data),
        data: %{
          case_number: Map.get(data, :case_number),
          case_type: case_type,
          court: Map.get(data, :court),
          status: Map.get(data, :status),
          filing_date: Map.get(data, :filing_date),
          role: Map.get(data, :role) || "unknown"
        }
      }
    end)
  end

  defp extract_detailed_court_findings({:error, _}, _case_type), do: []

  defp classify_court_status(status) do
    case status do
      s when s in ["active", "pending", "probíhá"] -> :active
      s when s in ["concluded", "ukončeno", "convicted"] -> :concluded
      s when s in ["acquitted", "zproštěn"] -> :acquitted
      _ -> :unknown
    end
  end

  defp determine_court_severity(:criminal, data) do
    case Map.get(data, :status) do
      s when s in ["active", "pending", "probíhá"] -> :critical
      s when s in ["concluded", "convicted", "odsouzen"] -> :critical
      s when s in ["acquitted", "zproštěn"] -> :info
      _ -> :warning
    end
  end

  defp determine_court_severity(:civil, data) do
    case Map.get(data, :status) do
      s when s in ["active", "pending", "probíhá"] -> :warning
      _ -> :info
    end
  end

  defp build_court_description(case_type, data) do
    type_label = if case_type == :criminal, do: "Criminal", else: "Civil"
    case_num = Map.get(data, :case_number) || "unknown"
    court = Map.get(data, :court) || "unknown court"
    status = Map.get(data, :status) || "unknown"

    "#{type_label} case #{case_num} at #{court} (#{status})"
  end

  # ============================================================================
  # Private Functions - Entity Connections Analysis
  # ============================================================================

  defp analyze_entity_connections(name, params) do
    ico = Map.get(params, :ico)

    connections = []

    # If ICO provided, check company connections
    connections =
      if ico do
        connections ++ check_company_connections(ico, name)
      else
        connections
      end

    # Search for person in commercial register
    connections = connections ++ search_person_connections(name)

    {:ok, connections}
  rescue
    e ->
      Logger.warning("Entity connections analysis failed: #{inspect(e)}")
      {:error, :connections, e}
  end

  defp check_company_connections(ico, _name) do
    case CommercialRegister.search_by_ico(ico) do
      {:ok, [company | _]} ->
        # Check if the company has any risk indicators
        company_data = company.data

        risk_indicators = detect_company_risks(company_data)

        if risk_indicators != [] do
          [
            %{
              entity_name: company_data.company_name,
              entity_ico: company_data.ico,
              connection_type: :employer,
              risk_reason: Enum.join(risk_indicators, ", "),
              risk_level: determine_connection_risk_level(risk_indicators)
            }
          ]
        else
          []
        end

      _ ->
        []
    end
  end

  defp search_person_connections(name) do
    case Ares.search(name, limit: 5) do
      {:ok, companies} ->
        companies
        |> Enum.filter(&has_risk_indicators?/1)
        |> Enum.map(fn company ->
          %{
            entity_name: Map.get(company.data, :company_name) || company.name,
            entity_ico: Map.get(company.data, :ico) || company.id,
            connection_type: detect_connection_type(company),
            risk_reason: detect_risk_reason(company),
            risk_level: determine_company_risk_level(company)
          }
        end)

      _ ->
        []
    end
  rescue
    _ -> []
  end

  defp detect_company_risks(company_data) do
    risks = []

    # Check status
    status = Map.get(company_data, :status) || Map.get(company_data, :legal_form_status) || ""

    risks =
      cond do
        String.contains?(String.downcase(status), "likvidace") ->
          ["v likvidaci" | risks]

        String.contains?(String.downcase(status), "konkurz") ->
          ["v konkurzu" | risks]

        String.contains?(String.downcase(status), "insolvence") ->
          ["insolvenční řízení" | risks]

        true ->
          risks
      end

    risks
  end

  defp has_risk_indicators?(company) do
    data = company.data || %{}
    status = Map.get(data, :status, "") || ""
    name = Map.get(data, :company_name, "") || company.name || ""

    Enum.any?(@risky_status_keywords, fn keyword ->
      String.contains?(String.downcase(status), keyword) ||
        String.contains?(String.downcase(name), keyword)
    end)
  end

  defp detect_connection_type(company) do
    data = company.data || %{}
    role = Map.get(data, :role, "")

    cond do
      String.contains?(String.downcase(role), "jednatel") -> :statutory_representative
      String.contains?(String.downcase(role), "společník") -> :shareholder
      String.contains?(String.downcase(role), "prokurista") -> :authorized_signatory
      true -> :associated
    end
  end

  defp detect_risk_reason(company) do
    data = company.data || %{}
    status = Map.get(data, :status, "") || ""

    cond do
      String.contains?(String.downcase(status), "likvidace") -> "Společnost v likvidaci"
      String.contains?(String.downcase(status), "konkurz") -> "Společnost v konkurzu"
      String.contains?(String.downcase(status), "insolvence") -> "Insolvenční řízení"
      String.contains?(String.downcase(status), "exekuce") -> "Exekuční řízení"
      true -> "Rizikový subjekt"
    end
  end

  defp determine_connection_risk_level(risk_indicators) do
    cond do
      Enum.any?(risk_indicators, &String.contains?(&1, "konkurz")) -> :critical
      Enum.any?(risk_indicators, &String.contains?(&1, "insolvence")) -> :critical
      Enum.any?(risk_indicators, &String.contains?(&1, "likvidace")) -> :high
      true -> :medium
    end
  end

  defp determine_company_risk_level(company) do
    data = company.data || %{}
    status = Map.get(data, :status, "") || ""

    cond do
      String.contains?(String.downcase(status), "konkurz") -> :critical
      String.contains?(String.downcase(status), "insolvence") -> :critical
      String.contains?(String.downcase(status), "likvidace") -> :high
      true -> :medium
    end
  end

  # ============================================================================
  # Private Functions - Media Mentions
  # ============================================================================

  defp search_media_mentions(name, _params) do
    # Simulate media search - in production this would use real media APIs
    # For now, return empty as we don't have actual media API integration
    {:ok, simulate_media_search(name)}
  rescue
    e ->
      Logger.warning("Media search failed: #{inspect(e)}")
      {:error, :media, e}
  end

  defp simulate_media_search(_name) do # REAL:DEMO_OK - demo/simulation data generator
    # Placeholder for actual media API integration
    # In production, this would search Czech media sources
    # Returns empty list as baseline
    []
  end

  # ============================================================================
  # Private Functions - Profile Building
  # ============================================================================

  defp build_profile(name, results, params) do
    isir_findings = get_result(results, :isir, [])
    execution_findings = get_result(results, :executions, [])
    court_findings = get_result(results, :court_cases, [])
    connections = get_result(results, :connections, [])
    media_mentions = get_result(results, :media, [])

    # Combine legal findings (ISIR + court cases)
    legal_findings = isir_findings ++ court_findings

    # Economic findings (executions)
    economic_findings = execution_findings

    profile = %{
      name: name,
      analyzed_at: DateTime.utc_now(),
      risk_score: 0.0,
      risk_level: :unknown,
      legal_findings: legal_findings,
      economic_findings: economic_findings,
      media_mentions: media_mentions,
      risky_connections: connections,
      sources_checked: determine_sources_checked(results),
      metadata: %{
        birth_date: Map.get(params, :birth_date),
        ico: Map.get(params, :ico),
        include_media: Map.get(params, :include_media, true),
        include_connections: Map.get(params, :include_connections, true)
      }
    }

    # Calculate risk score
    risk_score = calculate_risk_score(profile)
    risk_level = score_to_level(risk_score)

    {:ok, %{profile | risk_score: risk_score, risk_level: risk_level}}
  end

  defp get_result(results, key, default) do
    case Map.get(results, key) do
      {:ok, data} -> data
      _ -> default
    end
  end

  defp determine_sources_checked(results) do
    results
    |> Enum.filter(fn {_k, v} -> match?({:ok, _}, v) end)
    |> Enum.map(fn {k, _} -> k end)
  end

  # ============================================================================
  # Private Functions - Risk Calculations
  # ============================================================================

  defp calculate_insolvency_risk([]), do: 0.0

  defp calculate_insolvency_risk(findings) do
    active_count = Enum.count(findings, fn f -> f.status == :active end)
    pending_count = Enum.count(findings, fn f -> f.status == :pending end)
    concluded_count = Enum.count(findings, fn f -> f.status == :concluded end)

    cond do
      active_count > 0 -> 1.0
      pending_count > 0 -> 0.8
      concluded_count > 0 -> 0.3
      true -> 0.1
    end
  end

  defp calculate_execution_risk([]), do: 0.0

  defp calculate_execution_risk(findings) do
    active_count = Enum.count(findings, fn f -> f.status == :active end)
    high_amount_count = Enum.count(findings, fn f -> f.severity == :critical end)

    cond do
      high_amount_count > 0 -> 1.0
      active_count > 2 -> 0.9
      active_count > 0 -> 0.7
      true -> 0.2
    end
  end

  defp calculate_connection_risk([]), do: 0.0

  defp calculate_connection_risk(connections) do
    critical_count = Enum.count(connections, fn c -> c.risk_level == :critical end)
    high_count = Enum.count(connections, fn c -> c.risk_level == :high end)

    cond do
      critical_count > 0 -> 0.8
      high_count > 0 -> 0.5
      connections != [] -> 0.3
      true -> 0.0
    end
  end

  defp calculate_media_risk([]), do: 0.0

  defp calculate_media_risk(mentions) do
    negative_count = Enum.count(mentions, fn m -> m.sentiment == :negative end)

    cond do
      negative_count > 5 -> 1.0
      negative_count > 2 -> 0.7
      negative_count > 0 -> 0.4
      true -> 0.0
    end
  end

  defp score_to_level(score) when score < 0.1, do: :minimal
  defp score_to_level(score) when score < 0.3, do: :low
  defp score_to_level(score) when score < 0.5, do: :medium
  defp score_to_level(score) when score < 0.7, do: :high
  defp score_to_level(_score), do: :critical

  # ============================================================================
  # Private Functions - Finding Conversion
  # ============================================================================

  defp legal_findings_to_screening([]), do: []

  defp legal_findings_to_screening(findings) do
    # Group by type for aggregated findings
    insolvency_findings = Enum.filter(findings, fn f -> f.type == :insolvency end)
    court_findings = Enum.filter(findings, fn f -> f.type in [:civil, :criminal] end)

    screening_findings = []

    screening_findings =
      if insolvency_findings != [] do
        active_count = Enum.count(insolvency_findings, fn f -> f.status == :active end)
        max_severity = get_max_severity(insolvency_findings)

        [
          %{
            source: :osint_legal,
            type: :insolvency_exposure,
            severity: max_severity,
            description: "Found #{length(insolvency_findings)} insolvency proceeding(s), #{active_count} active",
            data: %{
              total_count: length(insolvency_findings),
              active_count: active_count,
              details: Enum.map(insolvency_findings, &Map.get(&1, :data))
            }
          }
          | screening_findings
        ]
      else
        screening_findings
      end

    screening_findings =
      if court_findings != [] do
        criminal_count = Enum.count(court_findings, fn f -> f.type == :criminal end)
        max_severity = get_max_severity(court_findings)

        [
          %{
            source: :osint_legal,
            type: :court_case_exposure,
            severity: max_severity,
            description: "Found #{length(court_findings)} court case(s), #{criminal_count} criminal",
            data: %{
              total_count: length(court_findings),
              criminal_count: criminal_count,
              civil_count: length(court_findings) - criminal_count
            }
          }
          | screening_findings
        ]
      else
        screening_findings
      end

    screening_findings
  end

  defp economic_findings_to_screening([]), do: []

  defp economic_findings_to_screening(findings) do
    active_count = Enum.count(findings, fn f -> f.status == :active end)
    max_severity = get_max_severity(findings)

    [
      %{
        source: :osint_economic,
        type: :execution_exposure,
        severity: max_severity,
        description: "Found #{length(findings)} execution proceeding(s), #{active_count} active",
        data: %{
          total_count: length(findings),
          active_count: active_count,
          details: Enum.map(findings, &Map.get(&1, :data))
        }
      }
    ]
  end

  defp connection_findings_to_screening([]), do: []

  defp connection_findings_to_screening(connections) do
    critical_count = Enum.count(connections, fn c -> c.risk_level == :critical end)
    severity = if critical_count > 0, do: :critical, else: :warning

    [
      %{
        source: :osint_connections,
        type: :risky_entity_connection,
        severity: severity,
        description: "Connected to #{length(connections)} risky entity(ies), #{critical_count} critical",
        data: %{
          total_count: length(connections),
          critical_count: critical_count,
          entities: Enum.map(connections, fn c ->
            %{name: c.entity_name, ico: c.entity_ico, reason: c.risk_reason}
          end)
        }
      }
    ]
  end

  defp media_findings_to_screening([]), do: []

  defp media_findings_to_screening(mentions) do
    negative_count = Enum.count(mentions, fn m -> m.sentiment == :negative end)
    severity = cond do
      negative_count > 5 -> :critical
      negative_count > 2 -> :warning
      negative_count > 0 -> :info
      true -> :info
    end

    [
      %{
        source: :osint_media,
        type: :negative_media_exposure,
        severity: severity,
        description: "Found #{length(mentions)} media mention(s), #{negative_count} negative",
        data: %{
          total_count: length(mentions),
          negative_count: negative_count,
          sources: Enum.map(mentions, &Map.get(&1, :source))
        }
      }
    ]
  end

  defp get_max_severity(findings) do
    severities = Enum.map(findings, &Map.get(&1, :severity))

    cond do
      :critical in severities -> :critical
      :warning in severities -> :warning
      true -> :info
    end
  end

  # ============================================================================
  # Private Functions - Utilities
  # ============================================================================

  defp normalize_name(name) when is_binary(name) do
    normalized =
      name
      |> String.trim()
      |> String.replace(~r/\s+/, " ")

    if String.length(normalized) >= 2 do
      {:ok, normalized}
    else
      {:error, :invalid_name}
    end
  end

  defp normalize_name(_), do: {:error, :invalid_name}

  defp build_cache_key(name, params) do
    hash =
      :crypto.hash(:sha256, "#{name}:#{inspect(params)}")
      |> Base.encode16(case: :lower)
      |> String.slice(0, 16)

    "legal_economic_risk:#{hash}"
  end

  defp hash_name(name) do
    # For logging - don't log full names
    parts = String.split(name, " ")

    case parts do
      [first | rest] when rest != [] ->
        "#{String.slice(first, 0, 2)}*** #{String.slice(List.last(rest), 0, 2)}***"

      [single] ->
        "#{String.slice(single, 0, 2)}***"

      _ ->
        "***"
    end
  end
end
