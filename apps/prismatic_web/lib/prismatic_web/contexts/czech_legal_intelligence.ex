defmodule PrismaticWeb.Contexts.CzechLegalIntelligence do
  @moduledoc """
  Czech Legal OSINT Intelligence Context.

  Provides comprehensive legal intelligence gathering for Czech entities and individuals
  through integration with official Czech government databases and legal registers.

  ## Data Sources

  - **Justice.cz** - Commercial Register (Obchodní rejstřík) and Sbírka listin
  - **ARES** - Access to Registers of Economic Subjects
  - **ČÚZK** - Czech Office for Surveying, Mapping and Cadastre
  - **RŽP** - Trade Licensing Register (Živnostenský rejstřík)
  - **InfoSoud.cz** - Legal proceedings database
  - **ISIR** - Insolvency Register

  ## Investigation Types

  - `:company` - Complete company investigation
  - `:person` - Individual person investigation
  - `:property` - Property ownership investigation
  - `:legal_proceedings` - Court cases and proceedings
  - `:insolvency` - Insolvency and bankruptcy status
  - `:comprehensive` - Full cross-referenced investigation

  ## Usage Examples

      # Company investigation
      {:ok, result} = CzechLegalIntelligence.investigate_company("21893641")

      # Person investigation
      {:ok, result} = CzechLegalIntelligence.investigate_person(
        first_name: "Ondřej",
        last_name: "Žáruba",
        dob: "1986-04-30"
      )

      # Property investigation
      {:ok, result} = CzechLegalIntelligence.investigate_property(
        ico: "21893641"
      )

      # Comprehensive investigation
      {:ok, result} = CzechLegalIntelligence.comprehensive_investigation(
        type: :company,
        identifier: "21893641"
      )
  """

  alias Prismatic.Runtime.Adapter, as: RuntimeAdapter
  alias PrismaticWeb.Contexts.Osint
  alias PrismaticWeb.CzechLegal.Clients.Ares
  alias PrismaticWeb.CzechLegal.Clients.Cuzk
  alias PrismaticWeb.CzechLegal.Clients.InfoSoud
  alias PrismaticWeb.CzechLegal.Clients.Isir
  alias PrismaticWeb.CzechLegal.Clients.JusticeCz
  alias PrismaticWeb.CzechLegal.Clients.Rzp

  require Logger

  @type investigation_type :: :company | :person | :property | :legal_proceedings | :insolvency | :comprehensive
  @type ico :: String.t()
  @type result :: {:ok, map()} | {:error, term()}

  @doc """
  Investigate a company by IČO.

  Returns comprehensive company information including:
  - Commercial register data (Justice.cz)
  - Economic subject data (ARES)
  - Trade licenses (RŽP)
  - Property ownership (ČÚZK)
  - Legal proceedings (InfoSoud.cz)
  - Insolvency status (ISIR)

  ## Options

  - `:include_financial` - Include financial statements (default: true)
  - `:include_properties` - Include property ownership (default: true)
  - `:include_proceedings` - Include legal proceedings (default: true)
  - `:cache_ttl` - Cache TTL in seconds (default: 21600)

  ## Examples

      CzechLegalIntelligence.investigate_company("21893641")
      CzechLegalIntelligence.investigate_company("21893641", include_financial: false)
  """
  @spec investigate_company(ico(), keyword()) :: result()
  def investigate_company(ico, opts \\ []) do
    Logger.info("Starting company investigation for IČO: #{ico}")

    # Define variables before with block so they're available in rescue
    start_time = System.monotonic_time(:millisecond)
    investigation_id = "czech-legal-company-#{ico}-#{System.unique_integer([:positive])}"

    try do
      with {:ok, report} <- create_investigation_report(:company, ico, opts),
           :ok <- emit_investigation_enqueued(investigation_id, :company, ico, opts),
           {:ok, _} <- Osint.start_investigation(report.id) do
        # Determine data sources
        data_sources = determine_data_sources(:company, opts)

        # Emit sources started
        emit_sources_started(investigation_id, :company, ico, data_sources)

        consolidated = collect_company_sources(ico, opts)

        # Update investigation progress
        Osint.complete_investigation(report.analysis_id, consolidated)

        duration_ms = System.monotonic_time(:millisecond) - start_time
        emit_investigation_finished(investigation_id, :company, ico, consolidated, duration_ms)

        {:ok, consolidated}
      end
    rescue
      error in [RuntimeError, ArgumentError, FunctionClauseError, KeyError, ErlangError] ->
        duration_ms = System.monotonic_time(:millisecond) - start_time
        emit_investigation_failed(investigation_id, :company, ico, error, duration_ms)
        Logger.error("Company investigation failed: #{inspect(error)}")
        {:error, error}
    end
  end

  @doc """
  Investigate a person by name and optional date of birth.

  Returns comprehensive person information including:
  - Companies where person is director/shareholder (Justice.cz)
  - Property ownership (ČÚZK)
  - Legal proceedings (InfoSoud.cz)
  - Trade licenses (RŽP)
  - Insolvency status (ISIR)

  ## Options

  - `:first_name` - Person's first name (required)
  - `:last_name` - Person's last name (required)
  - `:dob` - Date of birth (format: "YYYY-MM-DD" or "DD.MM.YYYY")
  - `:address` - Person's address for disambiguation
  - `:include_properties` - Include property ownership (default: true)
  - `:include_proceedings` - Include legal proceedings (default: true)

  ## Examples

      CzechLegalIntelligence.investigate_person(
        first_name: "Ondřej",
        last_name: "Žáruba",
        dob: "1986-04-30"
      )
  """
  @spec investigate_person(keyword()) :: result()
  def investigate_person(opts) do
    first_name = Keyword.fetch!(opts, :first_name)
    last_name = Keyword.fetch!(opts, :last_name)
    dob = Keyword.get(opts, :dob)

    Logger.info("Starting person investigation for: #{first_name} #{last_name}")

    # Define variables before with block so they're available in rescue
    start_time = System.monotonic_time(:millisecond)
    identifier = "#{first_name}_#{last_name}_#{dob || "unknown"}"
    investigation_id = "czech-legal-person-#{identifier}-#{System.unique_integer([:positive])}"

    try do
      with {:ok, report} <- create_investigation_report(:person, identifier, opts),
           :ok <- emit_investigation_enqueued(investigation_id, :person, identifier, opts),
           {:ok, _} <- Osint.start_investigation(report.id) do
        # Determine data sources
        data_sources = determine_data_sources(:person, opts)

        # Emit sources started
        emit_sources_started(investigation_id, :person, identifier, data_sources)

        consolidated = collect_person_sources(opts)

        Osint.complete_investigation(report.analysis_id, consolidated)

        duration_ms = System.monotonic_time(:millisecond) - start_time
        emit_investigation_finished(investigation_id, :person, identifier, consolidated, duration_ms)

        {:ok, consolidated}
      end
    rescue
      error in [RuntimeError, ArgumentError, FunctionClauseError, KeyError, ErlangError] ->
        duration_ms = System.monotonic_time(:millisecond) - start_time
        emit_investigation_failed(investigation_id, :person, identifier, error, duration_ms)
        Logger.error("Person investigation failed: #{inspect(error)}")
        {:error, error}
    end
  end

  @doc """
  Investigate property ownership.

  ## Options

  - `:ico` - Company IČO
  - `:person_name` - Person full name
  - `:dob` - Person date of birth
  - `:lv_number` - List vlastnictví (ownership sheet) number
  - `:cadastral_area` - Cadastral area name
  - `:include_history` - Include historical ownership (default: false)

  ## Examples

      CzechLegalIntelligence.investigate_property(ico: "21893641")
      CzechLegalIntelligence.investigate_property(
        person_name: "Ondřej Žáruba",
        dob: "1986-04-30"
      )
  """
  @spec investigate_property(keyword()) :: result()
  def investigate_property(opts) do
    Logger.info("Starting property investigation: #{inspect(opts)}")

    identifier = build_property_identifier(opts)

    with {:ok, report} <- create_investigation_report(:property, identifier, opts),
         {:ok, _} <- Osint.start_investigation(report.id) do
      cuzk_entry = fetch_cuzk_data(determine_cuzk_search_type(opts), opts)

      case property_investigation_result(cuzk_entry, opts) do
        {:ok, consolidated} ->
          Osint.complete_investigation(report.analysis_id, consolidated)
          {:ok, consolidated}

        {:error, reason} = error ->
          # Close the started report as failed, not left running.
          Osint.fail_investigation(report.analysis_id, reason)
          error
      end
    end
  end

  @doc """
  The result of a property investigation for its ČÚZK source entry.

  A list of properties is consolidated. A failed lookup (`%{error: reason}`,
  see `source_entry/2`) is `{:error, {:cuzk, reason}}`, never a property list
  of zero, and so is an answer of any other shape (GitLab #2124).

      iex> {:ok, result} =
      ...>   PrismaticWeb.Contexts.CzechLegalIntelligence.property_investigation_result(
      ...>     {:cuzk, [%{lv: "123"}]},
      ...>     ico: "25725882"
      ...>   )
      iex> {result.total_count, result.properties}
      {1, [%{lv: "123"}]}

      iex> PrismaticWeb.Contexts.CzechLegalIntelligence.property_investigation_result(
      ...>   {:cuzk, %{error: :api_error}},
      ...>   []
      ...> )
      {:error, {:cuzk, :api_error}}

      iex> PrismaticWeb.Contexts.CzechLegalIntelligence.property_investigation_result(
      ...>   {:cuzk, %{lv: "123"}},
      ...>   []
      ...> )
      {:error, {:cuzk, {:unexpected_result, %{lv: "123"}}}}
  """
  @spec property_investigation_result({:cuzk, term()}, keyword()) ::
          {:ok, map()} | {:error, {:cuzk, term()}}
  def property_investigation_result({:cuzk, properties}, opts) when is_list(properties) do
    enriched_properties = Enum.map(properties, &enrich_property_data(&1, opts))

    {:ok,
     %{
       search_criteria: opts,
       properties: enriched_properties,
       total_count: length(enriched_properties),
       investigated_at: DateTime.truncate(DateTime.utc_now(), :second)
     }}
  end

  def property_investigation_result({:cuzk, %{error: reason}}, _opts), do: {:error, {:cuzk, reason}}

  def property_investigation_result({:cuzk, other}, _opts), do: {:error, {:cuzk, {:unexpected_result, other}}}

  @doc """
  Comprehensive cross-referenced investigation.

  Performs a complete investigation across all data sources with
  cross-referencing and relationship mapping.

  ## Options

  - `:type` - Investigation type (:company or :person)
  - `:identifier` - IČO for company, name/dob for person
  - `:depth` - Investigation depth (:basic, :standard, :comprehensive)
  - `:include_network` - Include related entities network (default: true)

  ## Examples

      CzechLegalIntelligence.comprehensive_investigation(
        type: :company,
        identifier: "21893641",
        depth: :comprehensive
      )
  """
  @spec comprehensive_investigation(keyword()) :: result()
  def comprehensive_investigation(opts) do
    type = Keyword.fetch!(opts, :type)
    identifier = Keyword.fetch!(opts, :identifier)
    depth = Keyword.get(opts, :depth, :standard)

    Logger.info("Starting comprehensive #{type} investigation: #{identifier} (depth: #{depth})")

    case type do
      :company ->
        comprehensive_company_investigation(identifier, depth, opts)

      :person ->
        comprehensive_person_investigation(identifier, depth, opts)

      _ ->
        {:error, :invalid_investigation_type}
    end
  end

  ## Private Functions

  defp create_investigation_report(type, identifier, opts) do
    Osint.create_report(%{
      target: identifier,
      report_type: "czech_legal_#{type}",
      operation_profile: "czech_legal_intelligence",
      selected_modules: [:justice_cz, :ares, :cuzk, :rzp, :infosoud, :isir],
      investigation_metadata: %{
        investigation_type: type,
        identifier: identifier,
        options: opts,
        data_sources: determine_data_sources(type, opts)
      }
    })
  end

  @doc """
  Whether an optional source is asked for: it is, unless `opts` sets the
  option to `false`.

  `opts` is the keyword list `investigate_company/2` and `investigate_person/1`
  take. Both read it with `Map.get/2`, which raises `BadMapError` on a list,
  so every investigation crashed before its tasks ran (GitLab #2124).

      iex> PrismaticWeb.Contexts.CzechLegalIntelligence.include_source?([], :include_proceedings)
      true

      iex> PrismaticWeb.Contexts.CzechLegalIntelligence.include_source?(
      ...>   [include_proceedings: false],
      ...>   :include_proceedings
      ...> )
      false
  """
  @spec include_source?(keyword(), :include_properties | :include_proceedings) :: boolean()
  def include_source?(opts, option) when is_list(opts) and is_atom(option) do
    Keyword.get(opts, option) != false
  end

  @doc """
  Queries the sources of a company investigation and consolidates them.

  This is the part of `investigate_company/2` after its report is created:
  the source tasks, chosen by `include_source?/2`, and the consolidated map.
  Legal proceedings that were not checked are
  `%{status: :not_checked, error: reason}` (GitLab #2124).
  """
  @spec collect_company_sources(String.t(), keyword()) :: map()
  def collect_company_sources(ico, opts) when is_list(opts) do
    tasks =
      [
        fn -> fetch_ares_data(ico) end,
        fn -> fetch_justice_cz_data(:company, ico) end,
        fn -> fetch_rzp_data(ico) end,
        fn -> fetch_isir_data(:company, ico) end
      ] ++
        optional_task(opts, :include_properties, fn -> fetch_cuzk_data(:ico, ico) end) ++
        optional_task(opts, :include_proceedings, fn -> fetch_infosoud_data(:ico, ico) end)

    results = tasks |> Enum.map(&Task.async/1) |> Task.await_many(30_000)
    consolidate_company_results(ico, results, opts)
  end

  @doc """
  Queries the sources of a person investigation and consolidates them.

  This is the part of `investigate_person/1` after its report is created; see
  `collect_company_sources/2`.
  """
  @spec collect_person_sources(keyword()) :: map()
  def collect_person_sources(opts) when is_list(opts) do
    tasks =
      [
        fn -> fetch_justice_cz_data(:person, opts) end,
        fn -> fetch_isir_data(:person, opts) end
      ] ++
        optional_task(opts, :include_properties, fn -> fetch_cuzk_data(:person, opts) end) ++
        optional_task(opts, :include_proceedings, fn -> fetch_infosoud_data(:person, opts) end)

    results = tasks |> Enum.map(&Task.async/1) |> Task.await_many(30_000)
    consolidate_person_results(opts, results)
  end

  defp optional_task(opts, option, fun) do
    if include_source?(opts, option), do: [fun], else: []
  end

  defp determine_data_sources(type, opts) do
    base =
      case type do
        :company -> [:ares, :justice_cz, :rzp, :isir]
        :person -> [:justice_cz, :isir]
        :property -> [:cuzk]
        _ -> []
      end

    base = if include_source?(opts, :include_properties), do: base ++ [:cuzk], else: base
    base = if include_source?(opts, :include_proceedings), do: base ++ [:infosoud], else: base

    Enum.uniq(base)
  end

  # ARES API Integration
  defp fetch_ares_data(ico) do
    case Ares.get_economic_subject(ico) do
      {:ok, data} ->
        {:ares, data}

      {:error, reason} ->
        Logger.warning("ARES fetch failed for #{ico}: #{inspect(reason)}")
        {:ares, %{error: reason, ico: ico}}
    end
  end

  # Justice.cz Integration
  defp fetch_justice_cz_data(:company, ico) do
    source_entry(:justice_cz, JusticeCz.search_company_by_ico(ico))
  end

  defp fetch_justice_cz_data(:person, opts) do
    first_name = Keyword.get(opts, :first_name)
    last_name = Keyword.get(opts, :last_name)
    # The third argument is the birth date; the whole opts list used to go
    # there and raised ArgumentError when the client interpolated it.
    source_entry(:justice_cz, JusticeCz.search_person(first_name, last_name, Keyword.get(opts, :dob)))
  end

  # ČÚZK Integration
  defp fetch_cuzk_data(:ico, ico), do: source_entry(:cuzk, Cuzk.search_by_ico(ico))
  defp fetch_cuzk_data(:person, opts), do: source_entry(:cuzk, Cuzk.search_by_person(opts))

  # RŽP Integration
  defp fetch_rzp_data(ico), do: source_entry(:rzp, Rzp.get_trade_licenses(ico))

  # The source tasks are linked to the investigation. They used bare
  # `{:ok, data} =` / `{:error, reason} =` matches ("always returns ..."), and
  # an answer of the other shape (Cuzk's {:error, :api_error}, Justice.cz's
  # {:ok, company}) raised MatchError in the task and killed the caller. A
  # failed source is now `%{error: reason}`, which the completeness count
  # leaves out (GitLab #2124).
  defp source_entry(source, {:ok, data}), do: {source, data}

  defp source_entry(source, {:error, reason}) do
    Logger.warning("#{source} fetch failed: #{inspect(reason)}")
    {source, %{error: reason}}
  end

  # Any other answer is not data either; a missing clause would raise in the
  # linked task, the crash this replaces.
  defp source_entry(source, other) do
    # The answer may carry personal data; only its presence is logged.
    Logger.warning("#{source} fetch returned a result of an unexpected shape")
    {source, %{error: {:unexpected_result, other}}}
  end

  # InfoSoud.cz Integration. The client answers {:error, :not_implemented}
  # (GitLab #2124); a `{:ok, data} =` match here would raise in the linked task
  # and take the investigation down with it.
  defp fetch_infosoud_data(:ico, ico) do
    {:infosoud, ico |> InfoSoud.search_by_ico() |> legal_proceedings_entry()}
  end

  defp fetch_infosoud_data(:person, opts) do
    {:infosoud, opts |> InfoSoud.search_by_person() |> legal_proceedings_entry()}
  end

  @doc """
  The `:legal_proceedings` entry of an investigation for an InfoSoud answer.

  A list is what the source returned. A failed lookup is
  `%{status: :not_checked, error: reason}`, never `[]`: InfoSoud is not
  implemented (`PrismaticWeb.CzechLegal.Clients.InfoSoud`), and an empty list
  read as "no court proceedings" for a source that was never read (GitLab
  #2124). The map carries `:error`, so `data_completeness` and the processed
  source count leave it out.

      iex> PrismaticWeb.Contexts.CzechLegalIntelligence.legal_proceedings_entry(
      ...>   {:error, :not_implemented}
      ...> )
      %{status: :not_checked, error: :not_implemented}

      iex> PrismaticWeb.Contexts.CzechLegalIntelligence.legal_proceedings_entry({:ok, []})
      []

      iex> PrismaticWeb.Contexts.CzechLegalIntelligence.legal_proceedings_entry({:ok, %{items: []}})
      %{status: :not_checked, error: {:unexpected_result, {:ok, %{items: []}}}}
  """
  @spec legal_proceedings_entry(term()) ::
          [map()] | %{status: :not_checked, error: term()}
  def legal_proceedings_entry({:ok, proceedings}) when is_list(proceedings), do: proceedings
  def legal_proceedings_entry({:error, reason}), do: %{status: :not_checked, error: reason}

  # Any other answer is not a list of proceedings either.
  def legal_proceedings_entry(other), do: %{status: :not_checked, error: {:unexpected_result, other}}

  # ISIR Integration
  defp fetch_isir_data(:company, ico), do: source_entry(:isir, Isir.search_by_ico(ico))
  defp fetch_isir_data(:person, opts), do: source_entry(:isir, Isir.search_by_person(opts))

  # Result Consolidation

  # A source that was left out (`include_properties: false`,
  # `include_proceedings: false`) was not read either; `[]` would read as "no
  # properties" or "no court proceedings". A source that failed keeps its
  # `%{error: reason}` (source_entry/2) for the same reason.
  @source_not_requested %{status: :not_checked, error: :not_requested}
  defp consolidate_company_results(ico, results, _opts) do
    results_map = Map.new(results)

    %{
      ico: ico,
      investigation_type: :company,
      ares_data: results_map |> Map.get(:ares, %{}) |> ensure_map(),
      commercial_register: results_map |> Map.get(:justice_cz, %{}) |> ensure_map(),
      trade_licenses: results_map |> Map.get(:rzp, %{}) |> ensure_map(),
      properties: Map.get(results_map, :cuzk, @source_not_requested),
      # A list, or %{status: :not_checked, error: _} (legal_proceedings_entry/1).
      legal_proceedings: Map.get(results_map, :infosoud, @source_not_requested),
      insolvency_status: results_map |> Map.get(:isir, %{}) |> ensure_map(),
      consolidated_at: DateTime.truncate(DateTime.utc_now(), :second),
      data_completeness: calculate_data_completeness(results_map)
    }
  end

  defp ensure_map(value) when is_map(value), do: value
  defp ensure_map(_), do: %{}

  defp consolidate_person_results(opts, results) do
    results_map = Map.new(results)

    %{
      person: %{
        first_name: Keyword.get(opts, :first_name),
        last_name: Keyword.get(opts, :last_name),
        dob: Keyword.get(opts, :dob)
      },
      investigation_type: :person,
      # The Justice.cz answer, or %{error: reason} (source_entry/2); before
      # #2124 this was always %{error: reason}.
      companies: Map.get(results_map, :justice_cz, []),
      properties: Map.get(results_map, :cuzk, @source_not_requested),
      legal_proceedings: Map.get(results_map, :infosoud, @source_not_requested),
      insolvency_status: Map.get(results_map, :isir, %{}),
      consolidated_at: DateTime.truncate(DateTime.utc_now(), :second),
      data_completeness: calculate_data_completeness(results_map)
    }
  end

  defp enrich_property_data(property, _opts) do
    # Add cross-referenced data to property
    # For now, return as-is, can be enhanced later
    property
  end

  @doc """
  Percentage of the sources in `results_map` that answered.

  A source whose value is a map with `:error` (an unread source, such as
  `legal_proceedings_entry/1`'s `%{status: :not_checked}`) did not answer. A
  list is an answer; `Map.has_key?/2` used to raise `BadMapError` on it
  (GitLab #2124).

      iex> PrismaticWeb.Contexts.CzechLegalIntelligence.calculate_data_completeness(%{
      ...>   cuzk: [],
      ...>   infosoud: %{status: :not_checked, error: :not_implemented}
      ...> })
      50.0
  """
  @spec calculate_data_completeness(map()) :: float()
  def calculate_data_completeness(results_map) do
    total_sources = map_size(results_map)

    successful_sources =
      Enum.count(results_map, fn {_k, v} ->
        not (is_map(v) and Map.has_key?(v, :error))
      end)

    if total_sources > 0 do
      Float.round(successful_sources / total_sources * 100, 1)
    else
      0.0
    end
  end

  defp build_property_identifier(opts) do
    ico = Keyword.get(opts, :ico)
    person_name = Keyword.get(opts, :person_name)
    lv_number = Keyword.get(opts, :lv_number)

    cond do
      ico -> "ico_#{ico}"
      person_name -> "person_#{person_name}"
      lv_number -> "lv_#{lv_number}"
      true -> "unknown"
    end
  end

  defp determine_cuzk_search_type(opts) do
    cond do
      Keyword.get(opts, :ico) -> :ico
      Keyword.get(opts, :person_name) -> :person
      Keyword.get(opts, :lv_number) -> :lv
      true -> :unknown
    end
  end

  defp comprehensive_company_investigation(ico, depth, opts) do
    # Phase 1: Core company data
    {:ok, core_data} =
      investigate_company(
        ico,
        Keyword.merge(opts,
          include_financial: depth in [:standard, :comprehensive],
          include_properties: depth in [:standard, :comprehensive],
          include_proceedings: depth in [:standard, :comprehensive]
        )
      )

    # Phase 2: Related entities (if comprehensive)
    related_entities =
      if depth == :comprehensive and Keyword.get(opts, :include_network) != false do
        discover_related_entities(core_data)
      else
        %{}
      end

    # Phase 3: Risk assessment
    risk_assessment = assess_company_risk(core_data)

    Map.merge(core_data, %{
      depth: depth,
      related_entities: related_entities,
      risk_assessment: risk_assessment
    })
  end

  defp comprehensive_person_investigation(identifier, depth, _opts) do
    # Parse identifier and investigate
    # For now, simplified implementation
    {:ok,
     %{
       identifier: identifier,
       depth: depth,
       investigation_type: :person_comprehensive,
       note: "Comprehensive person investigation - implementation pending"
     }}
  end

  @doc """
  Related entities named by a consolidated company investigation.

  `:properties` is a list of read properties, or a map with `:error` for a
  ČÚZK lookup that failed or was left out (GitLab #2124). Co-owners come
  only from read properties; an unread source names nobody.

      iex> PrismaticWeb.Contexts.CzechLegalIntelligence.discover_related_entities(%{
      ...>   properties: [%{co_owners: ["Jan Novák"]}, %{co_owners: ["Jan Novák", "Eva Malá"]}]
      ...> }).co_owners
      ["Jan Novák", "Eva Malá"]

      iex> PrismaticWeb.Contexts.CzechLegalIntelligence.discover_related_entities(%{
      ...>   properties: %{error: :api_error},
      ...>   legal_proceedings: %{status: :not_checked, error: :not_implemented}
      ...> })
      %{shareholders: [], directors: [], related_companies: [], co_owners: []}
  """
  @spec discover_related_entities(map()) :: %{
          shareholders: list(),
          directors: list(),
          related_companies: list(),
          co_owners: list()
        }
  def discover_related_entities(core_data) do
    # Extract related entities from:
    # - Shareholders/directors from commercial register
    # - Related companies from ARES
    # - Co-owners from property data
    %{
      shareholders: extract_shareholders(core_data),
      directors: extract_directors(core_data),
      related_companies: extract_related_companies(core_data),
      co_owners: extract_co_owners(core_data)
    }
  end

  defp extract_shareholders(data) do
    data
    |> get_in([:commercial_register, :shareholders])
    |> List.wrap()
  end

  defp extract_directors(data) do
    data
    |> get_in([:commercial_register, :directors])
    |> List.wrap()
  end

  defp extract_related_companies(data) do
    data
    |> get_in([:ares_data, :related_entities])
    |> List.wrap()
  end

  # Read properties are a list (property_investigation_result/2,
  # consolidate_company_results/3). This read `[:properties, :items]`, which
  # is nil on a list, so no co-owner was ever reported.
  defp extract_co_owners(%{properties: properties}) when is_list(properties) do
    for %{co_owners: co_owners} <- properties, owner <- List.wrap(co_owners), uniq: true, do: owner
  end

  # A ČÚZK source that failed or was left out (`%{error: _}`) names nobody.
  defp extract_co_owners(_data), do: []

  @doc """
  Risk assessment over a consolidated company investigation.

  Legal proceedings that were not checked (`legal_proceedings_entry/1`) are
  `:not_assessed`, never `:low` (GitLab #2124).

      iex> risk =
      ...>   PrismaticWeb.Contexts.CzechLegalIntelligence.assess_company_risk(%{
      ...>     legal_proceedings: %{status: :not_checked, error: :not_implemented}
      ...>   })
      iex> risk.legal_risk
      :not_assessed
  """
  @spec assess_company_risk(map()) :: map()
  def assess_company_risk(data) do
    %{
      insolvency_risk: assess_insolvency_risk(data),
      legal_risk: assess_legal_risk(data),
      financial_risk: assess_financial_risk(data),
      # Will be calculated
      overall_score: 0.0,
      assessed_at: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  defp assess_insolvency_risk(data) do
    case get_in(data, [:insolvency_status, :status]) do
      "active_insolvency" -> :high
      "past_insolvency" -> :medium
      _ -> :low
    end
  end

  # Proceedings that were not checked score nothing: "low" would read as a
  # clean record (GitLab #2124).
  defp assess_legal_risk(%{legal_proceedings: %{status: :not_checked}}), do: :not_assessed

  # The proceedings that were read are a list (legal_proceedings_entry/1).
  # This read `[:legal_proceedings, :items]`, which is nil on a list, so any
  # number of proceedings scored :low.
  defp assess_legal_risk(%{legal_proceedings: proceedings}) when is_list(proceedings) do
    proceedings_count = length(proceedings)

    cond do
      proceedings_count > 10 -> :high
      proceedings_count > 3 -> :medium
      true -> :low
    end
  end

  # No proceedings entry at all: nothing was read.
  defp assess_legal_risk(_data), do: :not_assessed

  defp assess_financial_risk(data) do
    # Simplified - would analyze financial statements
    case get_in(data, [:ares_data, :status]) do
      "active" -> :low
      _ -> :medium
    end
  end

  # ============================================================================
  # MYCELIAL EVENT EMISSION FUNCTIONS
  # ============================================================================

  defp emit_investigation_enqueued(investigation_id, type, identifier, opts) do
    RuntimeAdapter.step_enqueued(
      investigation_id,
      investigation_id,
      :czech_legal_intelligence_orchestrator,
      "czech-legal-intelligence",
      %{
        investigation_type: type,
        identifier: identifier,
        options: sanitize_opts(opts)
      }
    )

    :ok
  end

  defp emit_sources_started(investigation_id, type, identifier, data_sources) do
    RuntimeAdapter.step_started(
      investigation_id,
      "#{investigation_id}-sources",
      :czech_legal_intelligence_orchestrator,
      "czech-legal-intelligence",
      %{
        investigation_type: type,
        identifier: identifier,
        data_sources: data_sources,
        source_count: length(data_sources)
      }
    )

    :ok
  end

  defp emit_investigation_finished(investigation_id, type, identifier, consolidated, duration_ms) do
    RuntimeAdapter.step_finished(
      investigation_id,
      investigation_id,
      :success,
      %{
        investigation_type: type,
        identifier: identifier,
        data_completeness: Map.get(consolidated, :data_completeness, 0.0),
        sources_processed: count_sources_processed(consolidated)
      },
      duration_ms,
      :czech_legal_intelligence_orchestrator,
      "czech-legal-intelligence"
    )

    :ok
  end

  defp emit_investigation_failed(investigation_id, type, identifier, error, _duration_ms) do
    RuntimeAdapter.step_failed(
      investigation_id,
      investigation_id,
      inspect(error),
      %{
        investigation_type: type,
        identifier: identifier,
        error: inspect(error)
      },
      :czech_legal_intelligence_orchestrator,
      "czech-legal-intelligence"
    )

    :ok
  end

  # Helper to sanitize opts for event metadata
  defp sanitize_opts(opts) do
    opts
    |> Keyword.take([:include_properties, :include_proceedings, :include_financial, :depth])
    |> Map.new()
  end

  @doc """
  Number of sources of a consolidated investigation that answered.

  A source whose value is a map with `:error` (a failed lookup, or
  `%{status: :not_checked}`) is not counted; a list is (GitLab #2124).

      iex> PrismaticWeb.Contexts.CzechLegalIntelligence.count_sources_processed(%{
      ...>   ares_data: %{ico: "25725882"},
      ...>   properties: %{error: :api_error},
      ...>   legal_proceedings: %{status: :not_checked, error: :not_implemented},
      ...>   insolvency_status: %{proceedings: []}
      ...> })
      2
  """
  @spec count_sources_processed(map()) :: non_neg_integer()
  def count_sources_processed(consolidated) do
    consolidated
    |> Map.take([
      :ares_data,
      :commercial_register,
      :trade_licenses,
      :properties,
      :legal_proceedings,
      :insolvency_status
    ])
    |> Enum.count(fn {_k, v} ->
      not is_map(v) or not Map.has_key?(v, :error)
    end)
  end
end
