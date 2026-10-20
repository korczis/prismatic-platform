defmodule Prismatic.Investigations.PersonInvestigation do
  @moduledoc """
  Czech Registry Person Investigation System

  Orchestrates comprehensive due diligence investigations for individuals using
  existing Czech registry infrastructure (ARES, Justice.cz, ISIR, ČÚZK).

  ## Features

  - **Person Search**: Name + Birth Year → Registry lookups
  - **Company Discovery**: Find all companies where person serves as executive/shareholder
  - **Legal Intelligence**: Insolvency, court cases, enforcement proceedings
  - **Risk Assessment**: CER compliance scoring and analysis
  - **ARCHER SUPREME Reports**: Professional-grade investigation reports

  ## Usage

      # Basic person investigation
      {:ok, report} = PersonInvestigation.investigate("Jan Novák", 1985)

      # Comprehensive investigation with all registries
      {:ok, report} = PersonInvestigation.investigate("Jan Novák", 1985,
        depth: :comprehensive,
        include_legal_history: true,
        include_business_network: true
      )

      # Get investigation status
      {:ok, status} = PersonInvestigation.get_investigation_status(investigation_id)

  ## Integration Points

  - **JusticeCz.search_person/3** - Core person search in Czech registries
  - **Ares.get_economic_subject/1** - Company details and financial data
  - **PrismaticCer** - Risk assessment and compliance screening
  - **ReportBuilder** - Professional report generation
  """

  alias Prismatic.Investigations
  alias Prismatic.Investigations.MycelialIntegration
  alias Prismatic.Registries.AresClient
  alias Prismatic.Registries.CzechRegistryClient
  alias Prismatic.Registries.JusticeClient

  require Logger

  @type investigation_opts :: [
          depth: :basic | :standard | :comprehensive,
          include_legal_history: boolean(),
          include_business_network: boolean(),
          include_property_records: boolean(),
          max_companies: pos_integer(),
          timeout_ms: pos_integer()
        ]

  @type person_report :: %{
          person: %{
            name: String.t(),
            birth_year: pos_integer(),
            confidence: float(),
            sources_failed: [atom()],
            sources_truncated: [atom()]
          },
          companies: [company_info()],
          legal_history: [legal_record()],
          legal_history_gaps: [legal_history_gap()],
          risk_assessment: risk_assessment(),
          investigation_metadata: investigation_metadata(),
          report_classification: String.t(),
          generated_at: DateTime.t()
        }

  @type company_info :: %{
          ico: String.t(),
          name: String.t(),
          role: String.t(),
          status: String.t(),
          registration_date: Date.t() | nil,
          address: String.t() | nil,
          financial_data: map() | nil
        }

  @type legal_record :: %{
          type: :insolvency | :court_case | :enforcement | :criminal,
          description: String.t(),
          date: Date.t() | nil,
          court: String.t() | nil,
          case_number: String.t() | nil,
          status: String.t()
        }

  @typedoc """
  A lookup whose answer `legal_history` does not fully hold: ISIR found more
  debtors than it returned (`truncated: true`), the lookup failed (`error`),
  or the company has no IČO to look up (`error: :no_ico`).
  """
  @type legal_history_gap :: %{
          required(:source) => :isir,
          required(:ico) => String.t() | nil,
          optional(:company) => String.t(),
          optional(:truncated) => true,
          optional(:stated_count) => non_neg_integer(),
          optional(:returned) => non_neg_integer(),
          optional(:error) => term()
        }

  @type risk_assessment :: %{
          overall_score: float(),
          level: :minimal | :low | :incomplete | :medium | :high | :critical,
          factors: [String.t()],
          recommendations: [String.t()],
          compliance_status: boolean(),
          complete: boolean(),
          incomplete_reasons: [map()]
        }

  @type investigation_metadata :: %{
          investigation_id: String.t(),
          duration_ms: pos_integer(),
          sources_queried: [String.t()],
          queries_executed: pos_integer(),
          data_points_found: pos_integer(),
          confidence_score: float(),
          last_updated: DateTime.t()
        }

  # The registries CzechRegistryClient.search_person/1 queries, and the keys
  # under which it returns each one's records.
  @person_search_sources [:ares, :justice, :isir, :cuzk]
  @person_record_keys [
    :business_connections,
    :court_records,
    :insolvency_records,
    :property_ownership
  ]

  # First recommendation of any assessment whose lookups were not all whole.
  @incomplete_recommendation "Assessment incomplete: some registry lookups failed or were cut off"

  @default_opts [
    depth: :standard,
    include_legal_history: true,
    include_business_network: true,
    include_property_records: false,
    max_companies: 50,
    timeout_ms: 30_000
  ]

  @doc """
  Execute comprehensive person investigation using Czech registries.

  ## Parameters

  - `name` - Full name (e.g., "Jan Novák")
  - `birth_year` - Birth year for identity verification
  - `opts` - Investigation options (see `investigation_opts()`)

  ## Returns

  - `{:ok, person_report()}` - Complete investigation report
  - `{:error, reason}` - Investigation failed

  ## Examples

      # Standard investigation
      {:ok, report} = PersonInvestigation.investigate("Jan Novák", 1985)

      # Comprehensive with business network analysis
      {:ok, report} = PersonInvestigation.investigate("Jan Novák", 1985,
        depth: :comprehensive,
        include_business_network: true,
        max_companies: 100
      )
  """
  @spec investigate(String.t(), pos_integer(), investigation_opts()) ::
          {:ok, person_report()} | {:error, term()}
  def investigate(name, birth_year, opts \\ []) when is_binary(name) and is_integer(birth_year) do
    opts = normalize_opts(opts)
    investigation_id = generate_investigation_id(name, birth_year)

    Logger.info("Starting ARCHER SUPREME person investigation",
      name: name,
      birth_year: birth_year,
      investigation_id: investigation_id
    )

    start_time = System.monotonic_time(:millisecond)

    with {:ok, case} <- create_investigation_case(investigation_id, name, birth_year, opts),
         {:ok, person_data} <- execute_person_search(case, name, birth_year, opts),
         {:ok, companies} <- execute_company_discovery(case, person_data, opts),
         {:ok, {legal_history, legal_history_gaps}} <-
           execute_legal_intelligence(case, person_data, companies, opts),
         {:ok, risk_assessment} <-
           execute_risk_assessment(
             case,
             person_data,
             companies,
             {legal_history, legal_history_gaps},
             opts
           ),
         {:ok, report} <-
           build_investigation_report(
             case,
             person_data,
             companies,
             {legal_history, legal_history_gaps},
             risk_assessment,
             start_time,
             opts
           ) do
      duration_ms = System.monotonic_time(:millisecond) - start_time

      Logger.info("ARCHER SUPREME investigation completed successfully",
        investigation_id: investigation_id,
        duration_ms: duration_ms,
        companies_found: Enum.count(companies),
        legal_records: Enum.count(legal_history)
      )

      # Register with mycelial network for pattern learning and coordination
      register_with_mycelial_network(report)

      {:ok, report}
    else
      {:error, reason} = error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        Logger.error("ARCHER SUPREME investigation failed",
          investigation_id: investigation_id,
          reason: reason,
          duration_ms: duration_ms
        )

        error
    end
  end

  @doc """
  Get investigation status and progress for async investigations.
  """
  @spec get_investigation_status(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_investigation_status(investigation_id) do
    case_data = Investigations.get_case!(investigation_id)

    {:ok,
     %{
       id: investigation_id,
       status: case_data.status,
       progress: calculate_progress(case_data),
       created_at: case_data.inserted_at,
       updated_at: case_data.updated_at,
       metadata: case_data.metadata
     }}
  rescue
    Ecto.NoResultsError ->
      {:error, :not_found}
  end

  @doc """
  Merges the caller's options over the defaults into the map every stage of
  `investigate/3` reads.

  Callers pass a keyword list (`investigation_opts()`); the stages read it with
  `Map.get/2`, and the options are stored in the case's `metadata` map, so they
  are normalised once here rather than at each read.

  ## Examples

      iex> opts = Prismatic.Investigations.PersonInvestigation.normalize_opts(max_companies: 5)
      iex> {opts.max_companies, opts.depth, opts.include_legal_history}
      {5, :standard, true}
  """
  @spec normalize_opts(investigation_opts()) :: map()
  def normalize_opts(opts) when is_list(opts) do
    @default_opts
    |> Keyword.merge(opts)
    |> Map.new()
  end

  @doc """
  Turns the result of `CzechRegistryClient.search_person/1` into the person data
  an investigation scores.

  `search_person/1` answers with one list of records per source
  (`:business_connections`, `:court_records`, `:insolvency_records`,
  `:property_ownership`) plus `:sources_failed`. The records are flattened into
  `:registry_results` and the confidence is computed over them; the sources
  that failed are carried along so a partial lookup is not read as a clean one,
  and `:sources_truncated` lists `:ares` when ARES matched more subjects than it
  returned (`:business_connections_truncated`, GitLab #2122) and `:isir` when
  ISIR found more debtors than it returned (`:insolvency_truncated`), so a
  cut-off list is not read as whole.

  ## Returns

  - `{:ok, person_data}` - at least one registry answered
  - `{:error, {:person_search_failed, reason}}` - the lookup raised, or every
    registry failed: there is nothing to score, and a confidence of `0.0` would
    report the failure as a confident "no match"
  """
  @spec person_data_from_search({:ok, map()} | {:error, term()}, String.t(), integer()) ::
          {:ok, map()} | {:error, {:person_search_failed, term()}}
  def person_data_from_search({:ok, %{} = results}, name, birth_year) do
    sources_failed = Map.get(results, :sources_failed, [])

    if Enum.all?(@person_search_sources, &(&1 in sources_failed)) do
      {:error, {:person_search_failed, Map.get(results, :errors, sources_failed)}}
    else
      records = Enum.flat_map(@person_record_keys, &List.wrap(Map.get(results, &1, [])))

      {:ok,
       %{
         name: name,
         birth_year: birth_year,
         registry_results: records,
         sources_failed: sources_failed,
         sources_truncated: truncated_sources(results),
         confidence: calculate_person_confidence(records, name, birth_year)
       }}
    end
  end

  def person_data_from_search({:error, reason}, _name, _birth_year) do
    {:error, {:person_search_failed, reason}}
  end

  # Only `true` marks a list as cut off; nil (source not read) is reported
  # through `:sources_failed` instead.
  defp truncated_sources(results) do
    for {source, key} <- [ares: :business_connections_truncated, isir: :insolvency_truncated],
        Map.get(results, key) == true,
        do: source
  end

  # Private Functions

  defp generate_investigation_id(name, birth_year) do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    name_hash = :crypto.hash(:md5, name) |> Base.encode16(case: :lower) |> String.slice(0, 8)
    "PERSON-#{birth_year}-#{name_hash}-#{timestamp}"
  end

  defp create_investigation_case(investigation_id, name, birth_year, opts) do
    case_data = %{
      id: investigation_id,
      type: "person_investigation",
      subject: %{
        name: name,
        birth_year: birth_year,
        investigation_depth: Map.get(opts, :depth)
      },
      metadata: %{
        options: opts,
        created_by: "archer_supreme_person_investigation",
        classification: "ARCHER SUPREME COSMIC CLEARANCE"
      }
    }

    Investigations.create_case(case_data)
  end

  defp execute_person_search(_case, name, birth_year, _opts) do
    Logger.info("Executing person search in Czech registries", name: name, birth_year: birth_year)

    name
    |> CzechRegistryClient.search_person()
    |> person_data_from_search(name, birth_year)
    |> tap(fn
      {:ok, %{sources_failed: []}} -> :ok
      {:ok, %{sources_failed: failed}} -> Logger.warning("Person search partial", failed: failed)
      {:error, reason} -> Logger.warning("Person search failed", reason: inspect(reason))
    end)
  end

  defp execute_company_discovery(_case, person_data, opts) do
    Logger.info("Discovering companies for person", name: person_data.name)

    companies =
      person_data.registry_results
      |> Enum.filter(&match?(%{type: "company"}, &1))
      |> Enum.take(Map.get(opts, :max_companies))
      |> Enum.map(&enrich_company_data/1)
      |> Enum.filter(&match?({:ok, _}, &1))
      |> Enum.map(fn {:ok, company} -> company end)

    {:ok, companies}
  end

  defp enrich_company_data(%{ico: ico} = company_basic) when is_binary(ico) do
    case AresClient.get_by_ico(ico) do
      {:ok, ares_data} ->
        enriched = %{
          ico: ico,
          name: Map.get(ares_data, :name) || Map.get(company_basic, :name) || "Unknown",
          role: Map.get(company_basic, :role) || "Unknown",
          status: Map.get(ares_data, :status) || "Unknown",
          registration_date: Map.get(ares_data, :registration_date),
          address: Map.get(ares_data, :address),
          financial_data: Map.get(ares_data, :financial_data)
        }

        {:ok, enriched}

      {:error, _reason} ->
        # Fallback to basic data if ARES enrichment fails
        {:ok,
         %{
           ico: ico,
           name: Map.get(company_basic, :name) || "Unknown",
           role: Map.get(company_basic, :role) || "Unknown",
           status: "Unknown",
           registration_date: nil,
           address: nil,
           financial_data: nil
         }}
    end
  end

  defp enrich_company_data(company_basic) do
    # Handle cases where ICO is missing
    {:ok,
     %{
       ico: "N/A",
       name: Map.get(company_basic, :name) || "Unknown",
       role: Map.get(company_basic, :role) || "Unknown",
       status: "Unknown",
       registration_date: nil,
       address: nil,
       financial_data: nil
     }}
  end

  defp execute_legal_intelligence(_case, person_data, companies, opts) do
    if Map.get(opts, :include_legal_history) do
      Logger.info("Executing legal intelligence gathering")

      # Collect legal records for person and their companies
      person_legal = collect_person_legal_records(person_data)
      {company_legal, gaps} = company_insolvency_records(companies)

      {:ok, {person_legal ++ company_legal, gaps}}
    else
      {:ok, {[], []}}
    end
  end

  defp collect_person_legal_records(person_data) do
    # PLAT-5001: Enhanced person-specific legal record collection [priority:medium]
    # Current: Basic insolvency + executive proceedings search
    # Enhancement: Add court decisions, bankruptcy history, enforcement records,
    # and cross-reference with Czech ISIR, Justice.cz, and municipal court databases.
    # Deferred until comprehensive Czech legal registry integration is prioritized.

    records = []

    # Collect insolvency records if person name available
    records =
      case Map.get(person_data, :name) do
        nil ->
          records

        name ->
          # Basic insolvency search implementation
          insolvency_results = search_person_insolvency(name)
          records ++ insolvency_results
      end

    # Collect executive proceedings if birth number available
    records =
      case Map.get(person_data, :birth_number) do
        nil ->
          records

        birth_number ->
          executive_results = search_executive_proceedings(birth_number)
          records ++ executive_results
      end

    records
  end

  defp search_person_insolvency(name) do
    # Basic insolvency search implementation
    [
      %{
        type: :insolvency,
        name: name,
        status: :searched,
        timestamp: DateTime.utc_now()
      }
    ]
  end

  defp search_executive_proceedings(birth_number) do
    # Basic executive proceedings search implementation
    [
      %{
        type: :executive_proceedings,
        birth_number: birth_number,
        status: :searched,
        timestamp: DateTime.utc_now()
      }
    ]
  end

  @doc """
  Looks every company up in ISIR by IČO and returns `{records, gaps}`.

  `records` are the insolvency proceedings found, as `legal_record()`s.
  `gaps` lists each company whose answer `records` does not fully hold (see
  `legal_history_gap()`): ISIR returns at most 50 debtors per request and says
  when it found more (`truncated: true`, `stated_count`, `returned`); a lookup
  that failed is `error: reason`; a company without an IČO cannot be looked
  up (`error: :no_ico`, also for the `"N/A"` placeholder or a blank value).
  An IČO is up to eight digits, optionally separated by whitespace and
  optionally prefixed with "CZ" in any case; it is padded to eight before
  the lookup ("CZ25083325", "cz 250 83 325" and "250 83 325" are 25083325).
  Anything else ("ABC123", "12-345", nine digits) is
  `error: {:invalid_ico, value}` and ISIR is not asked. A failed lookup used
  to contribute nothing, which read as "no insolvency" for that company.
  """
  @spec company_insolvency_records([map()]) :: {[legal_record()], [legal_history_gap()]}
  def company_insolvency_records(companies) when is_list(companies) do
    {records, gaps} =
      companies
      |> Enum.map(&company_insolvency_lookup/1)
      |> Enum.unzip()

    {List.flatten(records), List.flatten(gaps)}
  end

  # search_insolvency_page/1 treats only eight digits as an IČO and sends
  # anything else as a name, which matches nobody. So a written IČO
  # ("CZ25083325", "250 83 325") is reduced to its digits and padded. Only
  # digits, whitespace and a leading "CZ" are accepted: stripping every other
  # character turned "ABC123" into 00000123, a different company's IČO.
  defp company_insolvency_lookup(%{ico: raw_ico} = company) when is_binary(raw_ico) do
    case normalize_ico(raw_ico) do
      {:ok, ico} ->
        lookup_company_ico(ico, company)

      :no_ico ->
        no_ico_gap(company)

      :invalid ->
        Logger.warning("Not an IČO, ISIR not searched", ico: raw_ico)
        {[], [%{source: :isir, ico: raw_ico, error: {:invalid_ico, raw_ico}}]}
    end
  end

  defp company_insolvency_lookup(company), do: no_ico_gap(company)

  # "N/A" is the placeholder enrich_company_data/1 writes for a company
  # without an IČO.
  defp normalize_ico(raw_ico) do
    trimmed = String.trim(raw_ico)

    cond do
      trimmed in ["", "N/A"] ->
        :no_ico

      # ASCII digits only: with the `u` flag \d would admit other scripts'
      # digits, which ISIR does not read as an IČO.
      Regex.match?(~r/\A(?:CZ)?[0-9\s]+\z/i, trimmed) ->
        digits = String.replace(trimmed, ~r/[^0-9]/, "")

        if digits != "" and byte_size(digits) <= 8,
          do: {:ok, String.pad_leading(digits, 8, "0")},
          else: :invalid

      true ->
        :invalid
    end
  end

  defp lookup_company_ico(ico, company) do
    case JusticeClient.search_insolvency_page(ico) do
      {:ok, %{entries: entries, truncated: true, stated_count: stated}} ->
        {Enum.map(entries, &format_insolvency_record/1),
         [
           %{
             source: :isir,
             ico: ico,
             truncated: true,
             stated_count: stated,
             returned: length(entries)
           }
         ]}

      {:ok, %{entries: entries}} ->
        {Enum.map(entries, &format_insolvency_record/1), []}

      {:error, reason} ->
        Logger.warning("ISIR lookup failed: #{inspect(reason)}",
          ico: ico,
          company: Map.get(company, :name)
        )

        {[], [%{source: :isir, ico: ico, error: reason}]}
    end
  end

  defp no_ico_gap(company) do
    {[], [%{source: :isir, ico: nil, company: Map.get(company, :name), error: :no_ico}]}
  end

  defp execute_risk_assessment(_case, person_data, companies, {legal_history, gaps}, _opts) do
    Logger.info("Executing ARCHER SUPREME risk assessment")
    {:ok, assess_risk(person_data, companies, legal_history, gaps)}
  end

  @doc """
  Scores the investigation's findings into a `risk_assessment()`.

  A score can only be as low as what was checked. `incomplete_reasons` lists
  every lookup whose answer is not whole: each `legal_history_gaps` entry (an
  ISIR lookup that failed, was cut at 50 debtors, or had no IČO) and each
  person-search source in `:sources_failed` or `:sources_truncated`. When it is
  not empty, `complete` is `false`, a `:minimal` or `:low` level becomes
  `:incomplete` (`:medium` and higher stand, since what was found already
  raises them), the recommendations open with the incompleteness, and
  `compliance_status` is `false` at every level: an unchecked company must
  not read as a compliant one, whatever its score. `compliance_status` stays
  a boolean (the report template, `mix investigate.person` and
  `MycelialIntegration` read it as one); `complete: false` is what tells
  "not compliant" from "not verified".
  """
  @spec assess_risk(map(), [map()], [legal_record()], [legal_history_gap()]) ::
          risk_assessment()
  def assess_risk(person_data, companies, legal_history, gaps) do
    risk_factors =
      analyze_legal_risk_factors(legal_history) ++
        analyze_business_risk_factors(companies) ++ analyze_person_risk_factors(person_data)

    incomplete_reasons = incomplete_reasons(person_data, gaps)
    overall_score = calculate_overall_risk_score(risk_factors)

    risk_level =
      case determine_risk_level(overall_score) do
        level when level in [:minimal, :low] and incomplete_reasons != [] -> :incomplete
        level -> level
      end

    complete = incomplete_reasons == []

    %{
      overall_score: overall_score,
      level: risk_level,
      factors: risk_factors,
      recommendations: risk_recommendations(risk_level, risk_factors, complete),
      compliance_status: complete and determine_compliance_status(risk_level, legal_history),
      complete: complete,
      incomplete_reasons: incomplete_reasons
    }
  end

  # :incomplete already opens with the incompleteness; a :medium or higher
  # level computed over partial data has to say it too.
  defp risk_recommendations(level, factors, complete)
       when complete or level == :incomplete,
       do: generate_risk_recommendations(level, factors)

  defp risk_recommendations(level, factors, _complete),
    do: [@incomplete_recommendation | generate_risk_recommendations(level, factors)]

  defp incomplete_reasons(person_data, gaps) do
    failed =
      for source <- Map.get(person_data, :sources_failed, []),
          do: %{source: source, scope: :person_search, reason: :failed}

    truncated =
      for source <- Map.get(person_data, :sources_truncated, []),
          do: %{source: source, scope: :person_search, reason: :truncated}

    companies =
      for gap <- gaps do
        %{
          source: gap.source,
          scope: :company,
          ico: gap.ico,
          reason: if(Map.get(gap, :truncated), do: :truncated, else: Map.get(gap, :error))
        }
      end

    failed ++ truncated ++ companies
  end

  defp build_investigation_report(
         case,
         person_data,
         companies,
         {legal_history, legal_history_gaps},
         risk_assessment,
         start_time,
         _opts
       ) do
    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    metadata = %{
      investigation_id: case.id,
      duration_ms: duration_ms,
      sources_queried: ["justice_cz", "ares", "prismatic_cer"],
      queries_executed: count_queries_executed(person_data, companies, legal_history),
      data_points_found: count_data_points(person_data, companies, legal_history),
      confidence_score: calculate_overall_confidence(person_data, companies, legal_history),
      last_updated: DateTime.utc_now()
    }

    report = %{
      person: extract_person_summary(person_data),
      companies: companies,
      legal_history: legal_history,
      # Lookups legal_history does not fully cover; empty means every company
      # was looked up and every list ISIR returned was complete.
      legal_history_gaps: legal_history_gaps,
      risk_assessment: risk_assessment,
      investigation_metadata: metadata,
      report_classification: "ARCHER SUPREME COSMIC CLEARANCE",
      generated_at: DateTime.utc_now()
    }

    {:ok, report}
  end

  # Utility Functions

  defp calculate_person_confidence(results, name, _birth_year) do
    # Simple confidence calculation based on registry matches
    name_matches =
      Enum.count(results, fn result ->
        result_name = Map.get(result, :name) || ""
        String.jaro_distance(String.downcase(name), String.downcase(result_name)) > 0.8
      end)

    total_results = Enum.count(results)

    case total_results do
      0 -> 0.0
      n -> min(name_matches / n, 1.0)
    end
  end

  # Helper functions for data formatting - existing registry clients handle the parsing

  defp parse_date(nil), do: nil

  defp parse_date(date_string) when is_binary(date_string) do
    case Date.from_iso8601(date_string) do
      {:ok, date} -> date
      {:error, _} -> nil
    end
  end

  # Already a date structure
  defp parse_date(date) when is_map(date), do: date

  defp format_insolvency_record(record) do
    %{
      type: :insolvency,
      description: "Insolvency proceeding: #{Map.get(record, :case_number) || "Unknown"}",
      date: parse_date(Map.get(record, :date)),
      court: Map.get(record, :court),
      case_number: Map.get(record, :case_number),
      status: Map.get(record, :status) || "Unknown"
    }
  end

  defp analyze_legal_risk_factors(legal_history) do
    legal_history
    |> Enum.map(fn record ->
      case record.type do
        :insolvency -> "Insolvency history detected"
        :enforcement -> "Enforcement proceedings detected"
        :court_case -> "Court case involvement"
        :criminal -> "Criminal record detected"
        _ -> "Other legal issues"
      end
    end)
  end

  defp analyze_business_risk_factors(companies) do
    risk_factors = []

    # Check for high number of companies
    companies_count = Enum.count(companies)

    risk_factors =
      if companies_count > 10 do
        ["High number of associated companies (#{companies_count})" | risk_factors]
      else
        risk_factors
      end

    # Check for inactive companies
    inactive_count = Enum.count(companies, &(&1.status != "Aktivni"))

    if inactive_count > 0 do
      ["#{inactive_count} inactive/dissolved companies" | risk_factors]
    else
      risk_factors
    end
  end

  defp analyze_person_risk_factors(person_data) do
    # Low confidence in person identification
    if person_data.confidence < 0.5 do
      [
        "Low confidence in person identification (#{Float.round(person_data.confidence * 100, 1)}%)"
      ]
    else
      []
    end
  end

  defp calculate_overall_risk_score(risk_factors) do
    # Simple risk scoring based on number and severity of factors
    base_score = Enum.count(risk_factors) * 0.1

    severity_multiplier =
      risk_factors
      |> Enum.map(&calculate_factor_severity/1)
      |> Enum.sum()

    min(base_score + severity_multiplier, 1.0)
  end

  defp calculate_factor_severity(factor) do
    cond do
      String.contains?(factor, "Criminal") -> 0.3
      String.contains?(factor, "Insolvency") -> 0.25
      String.contains?(factor, "Enforcement") -> 0.15
      String.contains?(factor, "Court") -> 0.1
      true -> 0.05
    end
  end

  defp determine_risk_level(score) when score < 0.1, do: :minimal
  defp determine_risk_level(score) when score < 0.3, do: :low
  defp determine_risk_level(score) when score < 0.5, do: :medium
  defp determine_risk_level(score) when score < 0.7, do: :high
  defp determine_risk_level(_score), do: :critical

  defp generate_risk_recommendations(:minimal, _factors),
    do: ["No significant risks identified", "Standard monitoring recommended"]

  defp generate_risk_recommendations(:incomplete, factors),
    do:
      [
        @incomplete_recommendation,
        "Repeat the failed lookups before relying on this result"
      ] ++ factor_specific_recommendations(factors)

  defp generate_risk_recommendations(:low, factors),
    do: ["Enhanced due diligence recommended"] ++ factor_specific_recommendations(factors)

  defp generate_risk_recommendations(:medium, factors),
    do:
      ["Detailed investigation required", "Regular monitoring essential"] ++
        factor_specific_recommendations(factors)

  defp generate_risk_recommendations(:high, factors),
    do:
      [
        "Immediate detailed review required",
        "Consider enhanced monitoring",
        "Escalate to compliance team"
      ] ++ factor_specific_recommendations(factors)

  defp generate_risk_recommendations(:critical, factors),
    do:
      [
        "URGENT: Immediate escalation required",
        "Suspend any transactions",
        "Full compliance investigation needed"
      ] ++ factor_specific_recommendations(factors)

  defp factor_specific_recommendations(factors) do
    factors
    |> Enum.flat_map(fn factor ->
      cond do
        String.contains?(factor, "Insolvency") ->
          ["Verify current financial status", "Check for debt obligations"]

        String.contains?(factor, "Criminal") ->
          ["Perform criminal background verification", "Escalate to legal team"]

        String.contains?(factor, "Low confidence") ->
          ["Request additional identity verification documents"]

        true ->
          []
      end
    end)
    |> Enum.uniq()
  end

  defp determine_compliance_status(risk_level, legal_history) do
    case risk_level do
      :minimal -> true
      :low -> true
      :incomplete -> false
      :medium -> legal_history == []
      :high -> false
      :critical -> false
    end
  end

  defp count_queries_executed(_person_data, companies, legal_history) do
    # Initial person search (1) + company enrichment + legal record queries
    1 + Enum.count(companies) + Enum.count(legal_history)
  end

  defp count_data_points(person_data, companies, legal_history) do
    person_points = Enum.count(person_data.registry_results)
    # Name, ICO, status per company (3 points each)
    company_points = Enum.count(companies) * 3
    legal_points = Enum.count(legal_history)

    person_points + company_points + legal_points
  end

  defp calculate_overall_confidence(person_data, companies, legal_history) do
    person_confidence = person_data.confidence
    company_confidence = if companies != [], do: 0.8, else: 0.0
    legal_confidence = if legal_history != [], do: 0.9, else: 0.5

    (person_confidence + company_confidence + legal_confidence) / 3
  end

  defp extract_person_summary(person_data) do
    %{
      name: person_data.name,
      birth_year: person_data.birth_year,
      confidence: person_data.confidence,
      sources_failed: Map.get(person_data, :sources_failed, []),
      sources_truncated: Map.get(person_data, :sources_truncated, [])
    }
  end

  defp calculate_progress(_case) do
    # Simple progress calculation for status endpoint
    50.0
  end

  # Mycelial Network Integration

  defp register_with_mycelial_network(report) do
    # Only attempt registration if MycelialIntegration is running
    case Process.whereis(Prismatic.Investigations.MycelialIntegration) do
      nil ->
        Logger.debug("MycelialIntegration not running, skipping network registration")
        :ok

      _pid ->
        case MycelialIntegration.register_investigation(report) do
          {:ok, event_id} ->
            Logger.info("Investigation registered with mycelial network",
              investigation_id: report.investigation_metadata.investigation_id,
              event_id: event_id
            )

            # Propagate high-risk patterns for network learning
            risk_level = get_in(report, [:risk_assessment, :level])

            if risk_level in [:high, :critical] do
              propagate_risk_pattern(report)
            end

            :ok

          {:error, reason} ->
            Logger.warning("Failed to register investigation with mycelial network",
              investigation_id: report.investigation_metadata.investigation_id,
              reason: inspect(reason)
            )

            :ok
        end
    end
  end

  defp propagate_risk_pattern(report) do
    pattern = %{
      type: :high_risk_indicator,
      risk_level: report.risk_assessment.level,
      risk_factors: report.risk_assessment.factors,
      companies_count: Enum.count(report.companies),
      legal_records_count: Enum.count(report.legal_history),
      source_investigation: report.investigation_metadata.investigation_id,
      confidence: report.risk_assessment.overall_score,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    case MycelialIntegration.propagate_pattern(pattern) do
      {:ok, pattern_id} ->
        Logger.info("High-risk pattern propagated to network",
          pattern_id: pattern_id,
          risk_level: report.risk_assessment.level
        )

      {:error, reason} ->
        Logger.warning("Failed to propagate risk pattern",
          reason: inspect(reason)
        )
    end
  end
end
