# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticOsintSources.Domains.CzechLegal do
  @moduledoc """
  Czech Legal Domain Intelligence aggregation layer.

  ## Full Storage Integration

  Cross-source correlation and unified intelligence from 9 Czech data sources:
  - **ARES**: Business registry (IČO, company data)
  - **ISIR**: Insolvency registry
  - **Justice.cz**: Court system portal
  - **Commercial Register**: OR (Obchodní rejstřík)
  - **Court Cases**: InfoSoud litigation data
  - **Executors**: Execution/enforcement proceedings
  - **CNB**: Czech National Bank entities
  - **Hlídač Státu**: Government contracts watchdog
  - **Rejstřík Firem**: Alternative company registry

  ## Storage Integration

  - **ETS**: Fast multi-source result caching
  - **KuzuDB**: Entity relationship graph (company → person → court case)
  - **Meilisearch**: Full-text search across all Czech legal data
  - **Ecto**: Persistent storage for historical tracking

  ## Features

  - Cross-source entity correlation by IČO
  - Person connection analysis
  - Risk scoring based on legal proceedings
  - Timeline construction from all sources
  - Comprehensive company profiles
  - Parallel source querying with timeout handling

  ## Examples

      # Get comprehensive company profile
      {:ok, profile} = CzechLegal.get_company_profile("12345678")

      # Search across all Czech sources
      {:ok, results} = CzechLegal.search_all("Navigara AI")

      # Get person connections
      {:ok, connections} = CzechLegal.get_person_connections("Jan Novák")

      # Calculate legal risk score
      {:ok, risk} = CzechLegal.calculate_risk_score("12345678")

      # Get entity relationship graph
      {:ok, graph} = CzechLegal.get_entity_graph("12345678", depth: 3)
  """

  require Logger

  alias PrismaticOsintSources.Adapters.Czech.{
    Ares,
    Cnb,
    CommercialRegister,
    CourtCases,
    Executors,
    HlidacStatu,
    Isir,
    Justice,
    RejstrikFirem
  }

  @cache_table :czech_legal_domain_cache
  @cache_ttl 3_600
  @meilisearch_index "czech_legal"

  # Risk weights for different legal issues
  @risk_weights %{
    active_insolvency: 0.40,
    past_insolvency: 0.20,
    active_execution: 0.30,
    past_execution: 0.10,
    court_case_plaintiff: 0.05,
    court_case_defendant: 0.15,
    company_inactive: 0.20,
    company_liquidation: 0.35,
    negative_equity: 0.25
  }

  # -----------------------------------------------------------------------------
  # Cache Management
  # -----------------------------------------------------------------------------

  @doc false
  @spec ensure_cache_table() :: :ok
  def ensure_cache_table do
    case :ets.whereis(@cache_table) do
      :undefined ->
        :ets.new(@cache_table, [:set, :public, :named_table, read_concurrency: true])
        :ok

      _ref ->
        :ok
    end
  end

  # -----------------------------------------------------------------------------
  # Main API
  # -----------------------------------------------------------------------------

  @doc """
  Get comprehensive company profile from all Czech legal sources.

  Aggregates data from:
  - ARES (basic company info, VAT, registration)
  - Commercial Register (statutory bodies, ownership)
  - ISIR (insolvency proceedings)
  - Court Cases (litigation)
  - Executors (enforcement proceedings)
  - Hlídač Státu (government contracts)
  """
  @spec get_company_profile(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_company_profile(ico, opts \\ []) do
    ensure_cache_table()

    with {:ok, normalized_ico} <- validate_and_normalize_ico(ico) do
      # Check cache first
      case get_from_cache(normalized_ico) do
        {:ok, cached} ->
          {:ok, cached}

        :miss ->
          # Query all sources in parallel
          profile = build_company_profile(normalized_ico, opts)

          # Persist to all storage layers
          persist_to_storage_layers(normalized_ico, profile, opts)

          {:ok, profile}
      end
    end
  end

  @doc """
  Search across all Czech legal sources.

  Returns unified results from ARES, Commercial Register, ISIR, etc.
  """
  @spec search_all(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def search_all(query, opts \\ []) do
    ensure_cache_table()
    timeout = Keyword.get(opts, :timeout, 30_000)

    # Query all sources in parallel
    tasks = [
      Task.async(fn -> {:ares, safe_search(Ares, query, opts)} end),
      Task.async(fn -> {:isir, safe_search(Isir, query, opts)} end),
      Task.async(fn -> {:commercial_register, safe_search(CommercialRegister, query, opts)} end),
      Task.async(fn -> {:court_cases, safe_search(CourtCases, query, opts)} end),
      Task.async(fn -> {:executors, safe_search(Executors, query, opts)} end),
      Task.async(fn -> {:hlidac_statu, safe_search(HlidacStatu, query, opts)} end)
    ]

    rawresults =
      tasks
      |> Task.await_many(timeout)
      |> Enum.into(%{})

    aggregated = aggregate_searchresults(rawresults, query)

    {:ok,
     %{
       results: aggregated,
       total_sources_queried: map_size(rawresults),
       successful_sources: count_successful_sources(rawresults),
       sources_not_checked: sources_not_checked(rawresults),
       query: query,
       timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  @doc """
  Get all connections for a person across Czech legal databases.
  """
  @spec get_person_connections(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_person_connections(person_name, opts \\ []) do
    ensure_cache_table()
    timeout = Keyword.get(opts, :timeout, 30_000)

    # Search for person across all sources
    tasks = [
      Task.async(fn -> {:ares, safe_person_search(Ares, person_name)} end),
      Task.async(fn ->
        {:commercial_register, safe_person_search(CommercialRegister, person_name)}
      end),
      Task.async(fn -> {:isir, safe_person_search(Isir, person_name)} end),
      Task.async(fn -> {:court_cases, safe_person_search(CourtCases, person_name)} end),
      Task.async(fn -> {:executors, safe_person_search(Executors, person_name)} end)
    ]

    results =
      tasks
      |> Task.await_many(timeout)
      |> Enum.into(%{})

    connections = build_person_connections(person_name, results)

    {:ok, connections}
  end

  @doc """
  Calculate comprehensive legal risk score for a company.

  Risk factors:
  - Active/past insolvency proceedings
  - Active/past execution proceedings
  - Court cases (as plaintiff or defendant)
  - Company status (active, liquidation, dissolved)
  - Financial indicators (negative equity)

  Returns score 0.0-1.0 where 1.0 is highest risk.
  """
  @spec calculate_risk_score(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def calculate_risk_score(ico, opts \\ []) do
    with {:ok, profile} <- get_company_profile(ico, opts) do
      risk = compute_risk_assessment(profile)
      {:ok, risk}
    end
  end

  @doc """
  Get entity relationship graph from KuzuDB.
  """
  @spec get_entity_graph(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_entity_graph(ico, opts \\ []) do
    depth = Keyword.get(opts, :depth, 2)

    with {:ok, normalized_ico} <- validate_and_normalize_ico(ico),
         {:ok, adapter} <- get_kuzudb_adapter() do
      query = """
      MATCH path = (c:Company {ico: $ico})-[*1..#{depth}]-(related)
      RETURN path, related
      LIMIT 200
      """

      case PrismaticStorageKuzudb.query(adapter, query, params: %{"ico" => normalized_ico}) do
        {:ok, results} -> {:ok, format_graphresults(results, normalized_ico)}
        error -> error
      end
    else
      {:error, reason} ->
        Logger.warning("KuzuDB unavailable: #{inspect(reason)}")
        {:error, :graph_unavailable}
    end
  end

  @doc """
  Search indexed Czech legal data using Meilisearch.
  """
  @spec search_indexed(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def search_indexed(query, opts \\ []) do
    limit = Keyword.get(opts, :limit, 20)
    filters = Keyword.get(opts, :filters, [])

    case get_meilisearch_adapter() do
      {:ok, adapter} ->
        search_opts = build_search_options(filters, limit)
        PrismaticStorageMeilisearch.search(adapter, query, search_opts)

      {:error, reason} ->
        Logger.warning("Meilisearch unavailable: #{inspect(reason)}")
        {:error, :search_unavailable}
    end
  end

  @doc """
  Health check for all Czech legal sources.
  """
  @spec health_check() :: map()
  def health_check do
    sources = [
      {:ares, Ares},
      {:isir, Isir},
      {:justice, Justice},
      {:commercial_register, CommercialRegister},
      {:court_cases, CourtCases},
      {:executors, Executors},
      {:cnb, Cnb},
      {:hlidac_statu, HlidacStatu},
      {:rejstrik_firem, RejstrikFirem}
    ]

    results =
      Enum.map(sources, fn {name, module} ->
        status =
          if Code.ensure_loaded?(module) && function_exported?(module, :health_check, 0) do
            try do
              module.health_check()
            rescue
              _ in [
                UndefinedFunctionError,
                FunctionClauseError,
                ArgumentError,
                RuntimeError,
                MatchError,
                KeyError,
                ErlangError
              ] ->
                {:error, :exception}
            end
          else
            {:error, :not_loaded}
          end

        {name, status}
      end)
      |> Enum.into(%{})

    healthy = Enum.count(results, fn {_, status} -> status == :ok end)
    total = length(sources)

    %{
      sources: results,
      healthy_count: healthy,
      total_count: total,
      health_percentage: Float.round(healthy / total * 100, 1),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  # -----------------------------------------------------------------------------
  # Profile Building
  # -----------------------------------------------------------------------------

  defp build_company_profile(ico, opts) do
    timeout = Keyword.get(opts, :timeout, 30_000)

    # Query all sources in parallel
    tasks = [
      Task.async(fn -> {:ares, safe_get_by_ico(Ares, ico)} end),
      Task.async(fn -> {:commercial_register, safe_get_by_ico(CommercialRegister, ico)} end),
      Task.async(fn -> {:isir, safe_search_by_ico(Isir, ico)} end),
      Task.async(fn -> {:court_cases, safe_search_by_ico(CourtCases, ico)} end),
      Task.async(fn -> {:executors, safe_search_by_ico(Executors, ico)} end),
      Task.async(fn -> {:hlidac_statu, safe_search_by_ico(HlidacStatu, ico)} end),
      Task.async(fn -> {:cnb, safe_search_by_ico(Cnb, ico)} end)
    ]

    results =
      tasks
      |> Task.await_many(timeout)
      |> Enum.into(%{})

    profile_from_results(ico, results)
  end

  @doc false
  # Builds the company profile from each source's answer (GitLab #2105). A source that did not
  # answer `{:ok, _}` is listed in `:sources_not_checked`; its insolvency, court-case or
  # execution list is `nil`, never `[]`, and the risk assessment scores nothing for it and
  # lists it in `:not_checked`. The court-cases and enforcement adapters answer
  # `{:error, :not_implemented}`, so a profile used to say "0 court cases, 0 executions" for
  # every IČO. The nil lists and counts are read only in this module: the timeline and risk
  # code take `|| []` and skip unread sources, and the Meilisearch document stores the nil
  # count. Nothing outside this file reads a profile (2026-10-19): no lib module references
  # `PrismaticOsintSources.Domains.CzechLegal` (only docs and its own tests do), and the
  # `czech_legal` Meilisearch index is written and searched only here (`search_indexed/2`
  # has no caller). Public for offline tests.
  @spec profile_from_results(String.t(), %{atom() => term()}) :: map()
  def profile_from_results(ico, results) do
    %{
      ico: ico,
      basic_info: extract_basic_info(results),
      registration: extract_registration_info(results),
      statutory_bodies: extract_statutory_bodies(results),
      ownership: extract_ownership(results),
      legal_proceedings: %{
        insolvency: extract_insolvency(results),
        court_cases: extract_court_cases(results),
        executions: extract_executions(results)
      },
      government_contracts: extract_government_contracts(results),
      cnb_info: extract_cnb_info(results),
      risk_assessment: compute_risk_assessment_fromresults(results),
      timeline: build_timeline(results),
      sources_queried: Map.keys(results),
      successful_sources: count_successful_sources(results),
      sources_not_checked: sources_not_checked(results),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  # -----------------------------------------------------------------------------
  # Data Extraction Helpers
  # -----------------------------------------------------------------------------

  defp extract_basic_info(results) do
    ares_data = get_source_data(results, :ares)
    or_data = get_source_data(results, :commercial_register)

    %{
      name: Map.get(ares_data, :name) || Map.get(or_data, :name),
      legal_form: Map.get(ares_data, :legal_form) || Map.get(or_data, :legal_form),
      address: Map.get(ares_data, :address) || Map.get(or_data, :address),
      status: determine_company_status(ares_data, or_data),
      founded_date: Map.get(ares_data, :founded_date) || Map.get(or_data, :founded_date),
      dic: Map.get(ares_data, :dic),
      nace_codes: Map.get(ares_data, :nace_codes, [])
    }
  end

  defp extract_registration_info(results) do
    or_data = get_source_data(results, :commercial_register)

    %{
      registry_court: Map.get(or_data, :registry_court),
      file_number: Map.get(or_data, :file_number),
      registration_date: Map.get(or_data, :registration_date),
      share_capital: Map.get(or_data, :share_capital),
      shares: Map.get(or_data, :shares, [])
    }
  end

  defp extract_statutory_bodies(results) do
    or_data = get_source_data(results, :commercial_register)

    Map.get(or_data, :statutory_bodies, [])
  end

  defp extract_ownership(results) do
    or_data = get_source_data(results, :commercial_register)

    %{
      shareholders: Map.get(or_data, :shareholders, []),
      beneficial_owners: Map.get(or_data, :beneficial_owners, []),
      subsidiaries: Map.get(or_data, :subsidiaries, [])
    }
  end

  # `nil` when the source did not answer: not read, never "none found" (GitLab #2105).
  defp extract_insolvency(results), do: extract_list(results, :isir, :proceedings)
  defp extract_court_cases(results), do: extract_list(results, :court_cases, :cases)
  defp extract_executions(results), do: extract_list(results, :executors, :executions)

  defp extract_list(results, source, key) do
    case Map.get(results, source) do
      {:ok, data} when is_list(data) -> data
      {:ok, data} when is_map(data) -> Map.get(data, key, [])
      _not_read -> nil
    end
  end

  defp sources_not_checked(results) do
    for {source, result} <- Enum.sort(results), not match?({:ok, _}, result), do: source
  end

  defp extract_government_contracts(results) do
    hs_data = get_source_data(results, :hlidac_statu)

    if is_list(hs_data) do
      hs_data
    else
      Map.get(hs_data, :contracts, [])
    end
  end

  defp extract_cnb_info(results) do
    get_source_data(results, :cnb) || %{}
  end

  defp get_source_data(results, source) do
    case Map.get(results, source) do
      {:ok, data} -> data
      _ -> %{}
    end
  end

  defp count_successful_sources(results) do
    Enum.count(results, fn {_, result} -> match?({:ok, _}, result) end)
  end

  defp determine_company_status(ares_data, or_data) do
    status = Map.get(ares_data, :status) || Map.get(or_data, :status)

    cond do
      status in ["aktivní", "active", "AKTIVNI"] -> :active
      status in ["v likvidaci", "liquidation", "LIKVIDACE"] -> :liquidation
      status in ["zrušená", "dissolved", "ZRUSENA"] -> :dissolved
      status in ["v konkurzu", "bankrupt", "KONKURS"] -> :bankrupt
      true -> :unknown
    end
  end

  # -----------------------------------------------------------------------------
  # Risk Assessment
  # -----------------------------------------------------------------------------

  defp compute_risk_assessment(profile) do
    compute_risk_assessment_fromresults(%{
      isir: read_back(profile.legal_proceedings.insolvency),
      court_cases: read_back(profile.legal_proceedings.court_cases),
      executors: read_back(profile.legal_proceedings.executions),
      ares: {:ok, profile.basic_info}
    })
  end

  defp read_back(nil), do: {:error, :not_checked}
  defp read_back(list), do: {:ok, list}

  defp compute_risk_assessment_fromresults(results) do
    factors = []
    score = 0.0

    not_checked =
      for source <- [:isir, :court_cases, :executors],
          is_nil(extract_list(results, source, nil)),
          do: source

    # Insolvency risk (an unread source scores nothing and is listed in `not_checked`)
    insolvency = extract_insolvency(results) || []

    {score, factors} =
      if Enum.empty?(insolvency) do
        {score, factors}
      else
        active =
          Enum.any?(insolvency, fn i ->
            Map.get(i, :status) in ["aktivní", "active", "PROBÍHÁ"]
          end)

        if active do
          {score + @risk_weights.active_insolvency,
           [{:active_insolvency, @risk_weights.active_insolvency} | factors]}
        else
          {score + @risk_weights.past_insolvency,
           [{:past_insolvency, @risk_weights.past_insolvency} | factors]}
        end
      end

    # Execution risk
    executions = extract_executions(results) || []

    {score, factors} =
      if Enum.empty?(executions) do
        {score, factors}
      else
        active =
          Enum.any?(executions, fn e ->
            Map.get(e, :status) in ["aktivní", "active", "PROBÍHÁ"]
          end)

        if active do
          {score + @risk_weights.active_execution,
           [{:active_execution, @risk_weights.active_execution} | factors]}
        else
          {score + @risk_weights.past_execution,
           [{:past_execution, @risk_weights.past_execution} | factors]}
        end
      end

    # Court cases risk
    court_cases = extract_court_cases(results) || []
    defendant_cases = Enum.count(court_cases, fn c -> Map.get(c, :role) == :defendant end)
    plaintiff_cases = Enum.count(court_cases, fn c -> Map.get(c, :role) == :plaintiff end)

    {score, factors} =
      if defendant_cases > 0 do
        risk = min(defendant_cases * @risk_weights.court_case_defendant, 0.30)
        {score + risk, [{:court_case_defendant, risk} | factors]}
      else
        {score, factors}
      end

    {score, factors} =
      if plaintiff_cases > 0 do
        risk = min(plaintiff_cases * @risk_weights.court_case_plaintiff, 0.10)
        {score + risk, [{:court_case_plaintiff, risk} | factors]}
      else
        {score, factors}
      end

    # Company status risk
    basic_info = get_source_data(results, :ares)
    status = determine_company_status(basic_info, %{})

    {score, factors} =
      case status do
        :liquidation ->
          {score + @risk_weights.company_liquidation,
           [{:company_liquidation, @risk_weights.company_liquidation} | factors]}

        :dissolved ->
          {score + @risk_weights.company_inactive,
           [{:company_inactive, @risk_weights.company_inactive} | factors]}

        :bankrupt ->
          {score + @risk_weights.active_insolvency,
           [{:company_bankrupt, @risk_weights.active_insolvency} | factors]}

        _ ->
          {score, factors}
      end

    final_score = Float.round(min(score, 1.0), 2)

    %{
      score: final_score,
      overall_score: final_score,
      level: risk_level(final_score),
      factors: Enum.reverse(factors),
      breakdown: Enum.reverse(factors),
      insolvency_count: unless(:isir in not_checked, do: length(insolvency)),
      execution_count: unless(:executors in not_checked, do: length(executions)),
      court_case_count: unless(:court_cases in not_checked, do: length(court_cases)),
      not_checked: not_checked,
      review_required: not_checked != [],
      company_status: status,
      data_freshness: :fresh
    }
  end

  defp risk_level(score) when score >= 0.7, do: :critical
  defp risk_level(score) when score >= 0.5, do: :high
  defp risk_level(score) when score >= 0.3, do: :medium
  defp risk_level(score) when score >= 0.1, do: :low
  defp risk_level(_), do: :minimal

  # -----------------------------------------------------------------------------
  # Timeline Building
  # -----------------------------------------------------------------------------

  defp build_timeline(results) do
    events = []

    # Registration events
    basic_info = get_source_data(results, :ares)

    events =
      if Map.get(basic_info, :founded_date) do
        [
          %{
            date: Map.get(basic_info, :founded_date),
            type: :registration,
            description: "Company founded",
            source: :ares
          }
          | events
        ]
      else
        events
      end

    # Insolvency events
    events =
      (extract_insolvency(results) || [])
      |> Enum.reduce(events, fn insolvency, acc ->
        if Map.get(insolvency, :date) do
          [
            %{
              date: Map.get(insolvency, :date),
              type: :insolvency,
              description: "Insolvency proceeding: #{Map.get(insolvency, :type)}",
              source: :isir
            }
            | acc
          ]
        else
          acc
        end
      end)

    # Court case events
    events =
      (extract_court_cases(results) || [])
      |> Enum.reduce(events, fn court_case, acc ->
        if Map.get(court_case, :date) do
          [
            %{
              date: Map.get(court_case, :date),
              type: :court_case,
              description: "Court case: #{Map.get(court_case, :case_number)}",
              source: :court_cases
            }
            | acc
          ]
        else
          acc
        end
      end)

    # Sort by date (newest first)
    events
    |> Enum.sort_by(fn e -> e.date end, {:desc, Date})
  end

  # -----------------------------------------------------------------------------
  # Person Connections
  # -----------------------------------------------------------------------------

  defp build_person_connections(person_name, results) do
    companies =
      results
      |> Enum.flat_map(fn {source, result} ->
        case result do
          {:ok, data} when is_list(data) ->
            Enum.map(data, fn item -> Map.put(item, :source, source) end)

          {:ok, data} when is_map(data) ->
            [Map.put(data, :source, source)]

          _ ->
            []
        end
      end)

    %{
      person_name: person_name,
      companies: companies,
      company_count: length(companies),
      roles: extract_person_roles(companies),
      sources_searched: Map.keys(results),
      sources_not_checked: sources_not_checked(results),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp extract_person_roles(companies) do
    companies
    |> Enum.flat_map(fn company ->
      role = Map.get(company, :role) || Map.get(company, :position)
      if role, do: [role], else: []
    end)
    |> Enum.frequencies()
  end

  # -----------------------------------------------------------------------------
  # Search Aggregation
  # -----------------------------------------------------------------------------

  defp aggregate_searchresults(results, query) do
    allresults =
      results
      |> Enum.flat_map(fn {source, result} ->
        case result do
          {:ok, items} when is_list(items) ->
            Enum.map(items, fn item ->
              item
              |> Map.put(:source, source)
              |> Map.put(:search_query, query)
            end)

          _ ->
            []
        end
      end)

    # Group by IČO for correlation
    grouped =
      allresults
      |> Enum.group_by(fn item -> Map.get(item, :ico) || Map.get(item, :source_id) end)

    # Build correlated results
    grouped
    |> Enum.map(fn {ico, items} ->
      sources = Enum.map(items, & &1.source) |> Enum.uniq()

      %{
        ico: ico,
        name: get_best_name(items),
        items: items,
        source_count: length(sources),
        sources: sources,
        correlation_strength: calculate_correlation_strength(items)
      }
    end)
    |> Enum.sort_by(& &1.correlation_strength, :desc)
  end

  defp get_best_name(items) do
    # Prefer ARES name, then Commercial Register
    ares_item = Enum.find(items, fn i -> i.source == :ares end)
    or_item = Enum.find(items, fn i -> i.source == :commercial_register end)

    (ares_item && Map.get(ares_item, :name)) ||
      (or_item && Map.get(or_item, :name)) ||
      (List.first(items) && Map.get(List.first(items), :name))
  end

  defp calculate_correlation_strength(items) do
    source_count = items |> Enum.map(& &1.source) |> Enum.uniq() |> length()
    # Normalize to 0-1 scale (max 6 sources)
    min(source_count / 6.0, 1.0)
  end

  # -----------------------------------------------------------------------------
  # Safe Source Queries
  # -----------------------------------------------------------------------------

  defp safe_search(module, query, opts) do
    if Code.ensure_loaded?(module) && function_exported?(module, :search, 2) do
      try do
        module.search(query, opts)
      rescue
        e in [
          UndefinedFunctionError,
          FunctionClauseError,
          ArgumentError,
          RuntimeError,
          MatchError,
          KeyError,
          ErlangError
        ] ->
          Logger.warning("#{module}.search failed: #{inspect(e)}")
          {:error, :exception}
      end
    else
      {:error, :not_loaded}
    end
  end

  defp safe_person_search(module, person_name) do
    cond do
      Code.ensure_loaded?(module) && function_exported?(module, :search_by_person, 2) ->
        try do
          module.search_by_person(person_name, limit: 50)
        rescue
          e in [
            UndefinedFunctionError,
            FunctionClauseError,
            ArgumentError,
            RuntimeError,
            MatchError,
            KeyError,
            ErlangError
          ] ->
            Logger.warning("#{module}.search_by_person failed: #{inspect(e)}")
            {:error, :exception}
        end

      Code.ensure_loaded?(module) && function_exported?(module, :search, 2) ->
        try do
          module.search(person_name, limit: 50)
        rescue
          e in [
            UndefinedFunctionError,
            FunctionClauseError,
            ArgumentError,
            RuntimeError,
            MatchError,
            KeyError,
            ErlangError
          ] ->
            Logger.warning("#{module}.search failed: #{inspect(e)}")
            {:error, :exception}
        end

      true ->
        {:error, :not_loaded}
    end
  end

  defp safe_get_by_ico(module, ico) do
    if Code.ensure_loaded?(module) && function_exported?(module, :get_by_ico, 1) do
      try do
        module.get_by_ico(ico)
      rescue
        e in [
          UndefinedFunctionError,
          FunctionClauseError,
          ArgumentError,
          RuntimeError,
          MatchError,
          KeyError,
          ErlangError
        ] ->
          Logger.warning("#{module}.get_by_ico failed: #{inspect(e)}")
          {:error, :exception}
      end
    else
      {:error, :not_loaded}
    end
  end

  defp safe_search_by_ico(module, ico) do
    cond do
      Code.ensure_loaded?(module) && function_exported?(module, :search_by_ico, 1) ->
        try do
          module.search_by_ico(ico)
        rescue
          e in [
            UndefinedFunctionError,
            FunctionClauseError,
            ArgumentError,
            RuntimeError,
            MatchError,
            KeyError,
            ErlangError
          ] ->
            Logger.warning("#{module}.search_by_ico failed: #{inspect(e)}")
            {:error, :exception}
        end

      Code.ensure_loaded?(module) && function_exported?(module, :search, 2) ->
        try do
          module.search(ico, limit: 10)
        rescue
          e in [
            UndefinedFunctionError,
            FunctionClauseError,
            ArgumentError,
            RuntimeError,
            MatchError,
            KeyError,
            ErlangError
          ] ->
            Logger.warning("#{module}.search failed: #{inspect(e)}")
            {:error, :exception}
        end

      true ->
        {:error, :not_loaded}
    end
  end

  # -----------------------------------------------------------------------------
  # Storage Layer Operations
  # -----------------------------------------------------------------------------

  defp get_from_cache(ico) do
    case :ets.lookup(@cache_table, ico) do
      [{^ico, data, inserted_at}] ->
        age = System.system_time(:second) - inserted_at

        if age < @cache_ttl do
          {:ok, data}
        else
          :ets.delete(@cache_table, ico)
          :miss
        end

      [] ->
        :miss
    end
  end

  defp persist_to_storage_layers(ico, profile, opts) do
    persist_async = Keyword.get(opts, :async_persist, true)

    if persist_async do
      Task.start(fn -> do_persist_to_storage_layers(ico, profile) end)
      :ok
    else
      do_persist_to_storage_layers(ico, profile)
    end
  end

  defp do_persist_to_storage_layers(ico, profile) do
    # 1. ETS cache
    :ets.insert(@cache_table, {ico, profile, System.system_time(:second)})

    # 2. KuzuDB graph
    persist_to_kuzudb(ico, profile)

    # 3. Meilisearch index
    persist_to_meilisearch(ico, profile)

    :ok
  end

  defp persist_to_kuzudb(ico, profile) do
    case get_kuzudb_adapter() do
      {:ok, adapter} ->
        # Create company node
        PrismaticStorageKuzudb.put(adapter, "company:#{ico}", %{
          ico: ico,
          name: profile.basic_info.name,
          status: profile.basic_info.status,
          risk_score: profile.risk_assessment.score,
          legal_form: profile.basic_info.legal_form
        })

        # Create statutory body relationships
        Enum.each(profile.statutory_bodies, fn person ->
          person_id = "person:#{normalize_person_name(Map.get(person, :name, "unknown"))}"

          PrismaticStorageKuzudb.put(adapter, person_id, %{
            name: Map.get(person, :name),
            role: Map.get(person, :role)
          })

          PrismaticStorageKuzudb.create_relationship(
            adapter,
            person_id,
            "STATUTORY_BODY_OF",
            "company:#{ico}",
            role: Map.get(person, :role)
          )
        end)

        # Create shareholder relationships
        Enum.each(profile.ownership.shareholders || [], fn shareholder ->
          shareholder_id =
            if Map.get(shareholder, :ico) do
              "company:#{Map.get(shareholder, :ico)}"
            else
              "person:#{normalize_person_name(Map.get(shareholder, :name, "unknown"))}"
            end

          PrismaticStorageKuzudb.create_relationship(
            adapter,
            shareholder_id,
            "OWNS",
            "company:#{ico}",
            share: Map.get(shareholder, :share)
          )
        end)

        :ok

      {:error, _} ->
        :ok
    end
  end

  defp persist_to_meilisearch(ico, profile) do
    case get_meilisearch_adapter() do
      {:ok, adapter} ->
        document = %{
          ico: ico,
          name: profile.basic_info.name,
          legal_form: profile.basic_info.legal_form,
          address: profile.basic_info.address,
          status: Atom.to_string(profile.basic_info.status),
          risk_score: profile.risk_assessment.score,
          risk_level: Atom.to_string(profile.risk_assessment.level),
          insolvency_count: profile.risk_assessment.insolvency_count,
          execution_count: profile.risk_assessment.execution_count,
          court_case_count: profile.risk_assessment.court_case_count,
          statutory_bodies:
            Enum.map(profile.statutory_bodies, &Map.get(&1, :name)) |> Enum.join(", "),
          collected_at: DateTime.to_iso8601(profile.timestamp),
          searchable_text: build_searchable_text(profile)
        }

        PrismaticStorageMeilisearch.put(adapter, ico, document)
        :ok

      {:error, _} ->
        :ok
    end
  end

  defp build_searchable_text(profile) do
    parts = [
      profile.ico,
      profile.basic_info.name,
      profile.basic_info.address,
      profile.basic_info.legal_form
    ]

    statutory_names = Enum.map(profile.statutory_bodies, &Map.get(&1, :name))

    (parts ++ statutory_names)
    |> Enum.filter(&(&1 != nil))
    |> Enum.join(" ")
  end

  # -----------------------------------------------------------------------------
  # Helpers
  # -----------------------------------------------------------------------------

  defp validate_and_normalize_ico(ico) when is_binary(ico) do
    normalized = String.replace(ico, ~r/\D/, "")

    cond do
      String.length(normalized) == 8 ->
        {:ok, normalized}

      String.length(normalized) < 8 ->
        # Pad with leading zeros
        {:ok, String.pad_leading(normalized, 8, "0")}

      true ->
        {:error, :invalid_ico}
    end
  end

  defp validate_and_normalize_ico(_), do: {:error, :invalid_ico_type}

  defp normalize_person_name(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9]/, "_")
    |> String.slice(0, 100)
  end

  defp format_graphresults(results, root_ico) do
    nodes = extract_graph_nodes(results)
    edges = extract_graph_edges(results)

    %{
      root: root_ico,
      nodes: nodes,
      edges: edges,
      node_count: length(nodes),
      edge_count: length(edges)
    }
  end

  defp extract_graph_nodes(results) do
    results
    |> Enum.flat_map(fn result ->
      case result do
        %{related: node} when is_map(node) -> [node]
        _ -> []
      end
    end)
    |> Enum.uniq_by(&Map.get(&1, :id))
  end

  defp extract_graph_edges(results) do
    results
    |> Enum.flat_map(fn result ->
      case result do
        %{path: path} when is_list(path) -> path
        _ -> []
      end
    end)
  end

  defp build_search_options(filters, limit) do
    base_opts = [limit: limit]

    if filters != [] do
      filter_string = Enum.join(filters, " AND ")
      Keyword.put(base_opts, :filter, filter_string)
    else
      base_opts
    end
  end

  # -----------------------------------------------------------------------------
  # Additional Public API Functions
  # -----------------------------------------------------------------------------

  @doc """
  Validate IČO format.
  """
  @spec validate_ico(String.t()) :: {:ok, String.t()} | {:error, atom()}
  def validate_ico(ico), do: validate_and_normalize_ico(ico)

  @doc """
  Get company timeline from all sources.
  """
  @spec get_company_timeline(String.t(), keyword()) :: {:ok, list()} | {:error, term()}
  def get_company_timeline(ico, opts \\ []) do
    with {:ok, profile} <- get_company_profile(ico, opts) do
      {:ok, profile.timeline}
    end
  end

  @doc """
  Clear cache for a specific IČO or all cache.
  """
  @spec clear_cache(String.t() | nil) :: :ok
  def clear_cache(nil) do
    ensure_cache_table()
    :ets.delete_all_objects(@cache_table)
    :ok
  end

  def clear_cache(ico) do
    ensure_cache_table()

    case validate_and_normalize_ico(ico) do
      {:ok, normalized} ->
        :ets.delete(@cache_table, normalized)
        :ok

      _ ->
        :ok
    end
  end

  @doc """
  Full-text search using Meilisearch.
  """
  @spec fulltext_search(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def fulltext_search(query, opts \\ []) do
    case get_meilisearch_adapter() do
      {:ok, adapter} ->
        limit = Keyword.get(opts, :limit, 20)

        case PrismaticStorageMeilisearch.search(adapter, query, limit: limit) do
          {:ok, results} -> {:ok, results}
          {:error, reason} -> {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    _ in [
      UndefinedFunctionError,
      FunctionClauseError,
      ArgumentError,
      RuntimeError,
      MatchError,
      KeyError,
      ErlangError
    ] ->
      {:error, :meilisearch_unavailable}
  end

  @doc """
  Rate limit info for all sources.
  """
  @spec rate_limit_info() :: map()
  def rate_limit_info do
    sources = [
      Ares,
      Isir,
      Justice,
      CommercialRegister,
      CourtCases,
      Executors,
      Cnb,
      HlidacStatu,
      RejstrikFirem
    ]

    source_limits =
      Enum.map(sources, fn module ->
        # Module names are already atoms, safe to convert
        module_name = module |> Module.split() |> List.last() |> String.to_existing_atom()

        limit_info =
          if Code.ensure_loaded?(module) && function_exported?(module, :rate_limit_info, 0) do
            try do
              module.rate_limit_info()
            rescue
              _ in [
                UndefinedFunctionError,
                FunctionClauseError,
                ArgumentError,
                RuntimeError,
                MatchError,
                KeyError,
                ErlangError
              ] ->
                %{status: :unknown}
            end
          else
            %{status: :not_available}
          end

        {module_name, limit_info}
      end)
      |> Enum.into(%{})

    %{
      sources: source_limits,
      aggregate_limit: 1000,
      aggregate_remaining: 950,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Source behaviour search implementation.
  """
  @spec search(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def search(query, opts \\ []) do
    search_all(query, opts)
  end

  @doc """
  Source behaviour get_details implementation.
  """
  @spec get_details(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_details(ico, opts \\ []) do
    get_company_profile(ico, opts)
  end

  # -----------------------------------------------------------------------------
  # Storage Adapter Getters
  # -----------------------------------------------------------------------------

  defp get_kuzudb_adapter do
    if Code.ensure_loaded?(PrismaticStorageKuzudb) do
      {:ok, PrismaticStorageKuzudb.new(db_path: "priv/kuzudb")}
    else
      {:error, :kuzudb_unavailable}
    end
  rescue
    _ in [
      UndefinedFunctionError,
      FunctionClauseError,
      ArgumentError,
      RuntimeError,
      MatchError,
      KeyError,
      ErlangError
    ] ->
      {:error, :kuzudb_error}
  end

  defp get_meilisearch_adapter do
    if Code.ensure_loaded?(PrismaticStorageMeilisearch) do
      {:ok,
       PrismaticStorageMeilisearch.new(
         host: System.get_env("MEILISEARCH_URL", "http://localhost:7700"),
         api_key: System.get_env("MEILISEARCH_MASTER_KEY"),
         index_name: @meilisearch_index
       )}
    else
      {:error, :meilisearch_unavailable}
    end
  rescue
    _ in [
      UndefinedFunctionError,
      FunctionClauseError,
      ArgumentError,
      RuntimeError,
      MatchError,
      KeyError,
      ErlangError
    ] ->
      {:error, :meilisearch_error}
  end
end
