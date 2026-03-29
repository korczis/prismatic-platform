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

        # Run parallel investigations
        tasks = [
          Task.async(fn -> fetch_ares_data(ico) end),
          Task.async(fn -> fetch_justice_cz_data(:company, ico) end),
          Task.async(fn -> fetch_rzp_data(ico) end),
          Task.async(fn -> fetch_isir_data(:company, ico) end)
        ]

        # Add conditional tasks
        tasks =
          if Map.get(opts, :include_properties) == false do
            tasks
          else
            tasks ++ [Task.async(fn -> fetch_cuzk_data(:ico, ico) end)]
          end

        tasks =
          if Map.get(opts, :include_proceedings) == false do
            tasks
          else
            tasks ++ [Task.async(fn -> fetch_infosoud_data(:ico, ico) end)]
          end

        # Wait for all results
        results = Task.await_many(tasks, 30_000)

        # Consolidate results
        consolidated = consolidate_company_results(ico, results, opts)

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

        # Run parallel investigations
        tasks = [
          Task.async(fn -> fetch_justice_cz_data(:person, opts) end),
          Task.async(fn -> fetch_isir_data(:person, opts) end)
        ]

        tasks =
          if Map.get(opts, :include_properties) == false do
            tasks
          else
            tasks ++ [Task.async(fn -> fetch_cuzk_data(:person, opts) end)]
          end

        tasks =
          if Map.get(opts, :include_proceedings) == false do
            tasks
          else
            tasks ++ [Task.async(fn -> fetch_infosoud_data(:person, opts) end)]
          end

        results = Task.await_many(tasks, 30_000)

        consolidated = consolidate_person_results(opts, results)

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
      {:cuzk, properties} = fetch_cuzk_data(determine_cuzk_search_type(opts), opts)

      # For each property, get cross-referenced data
      enriched_properties =
        Enum.map(properties, fn property ->
          enrich_property_data(property, opts)
        end)

      consolidated = %{
        search_criteria: opts,
        properties: enriched_properties,
        total_count: length(enriched_properties),
        investigated_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      Osint.complete_investigation(report.analysis_id, consolidated)

      {:ok, consolidated}
    end
  end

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

  defp determine_data_sources(type, opts) do
    base =
      case type do
        :company -> [:ares, :justice_cz, :rzp, :isir]
        :person -> [:justice_cz, :isir]
        :property -> [:cuzk]
        _ -> []
      end

    base = if Keyword.get(opts, :include_properties) == false, do: base, else: base ++ [:cuzk]
    base = if Keyword.get(opts, :include_proceedings) == false, do: base, else: base ++ [:infosoud]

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
    {:error, reason} = JusticeCz.search_company_by_ico(ico)
    Logger.warning("Justice.cz company fetch failed for #{ico}: #{inspect(reason)}")
    {:justice_cz, %{error: reason, ico: ico}}
  end

  defp fetch_justice_cz_data(:person, opts) do
    first_name = Keyword.get(opts, :first_name)
    last_name = Keyword.get(opts, :last_name)
    {:error, reason} = JusticeCz.search_person(first_name, last_name, opts)
    Logger.warning("Justice.cz person fetch failed: #{inspect(reason)}")
    {:justice_cz, %{error: reason}}
  end

  # ČÚZK Integration
  defp fetch_cuzk_data(:ico, ico) do
    # Cuzk.search_by_ico always returns {:ok, data}
    {:ok, data} = Cuzk.search_by_ico(ico)
    {:cuzk, data}
  end

  defp fetch_cuzk_data(:person, opts) do
    # Cuzk.search_by_person always returns {:ok, data}
    {:ok, data} = Cuzk.search_by_person(opts)
    {:cuzk, data}
  end

  # RŽP Integration
  defp fetch_rzp_data(ico) do
    # Rzp.get_trade_licenses always returns {:ok, data}
    {:ok, data} = Rzp.get_trade_licenses(ico)
    {:rzp, data}
  end

  # InfoSoud.cz Integration
  defp fetch_infosoud_data(:ico, ico) do
    # InfoSoud.search_by_ico always returns {:ok, data}
    {:ok, data} = InfoSoud.search_by_ico(ico)
    {:infosoud, data}
  end

  defp fetch_infosoud_data(:person, opts) do
    # InfoSoud.search_by_person always returns {:ok, data}
    {:ok, data} = InfoSoud.search_by_person(opts)
    {:infosoud, data}
  end

  # ISIR Integration
  defp fetch_isir_data(:company, ico) do
    # Isir.search_by_ico always returns {:ok, data}
    {:ok, data} = Isir.search_by_ico(ico)
    {:isir, data}
  end

  defp fetch_isir_data(:person, opts) do
    # Isir.search_by_person always returns {:ok, data}
    {:ok, data} = Isir.search_by_person(opts)
    {:isir, data}
  end

  # Result Consolidation
  defp consolidate_company_results(ico, results, _opts) do
    results_map = Map.new(results)

    %{
      ico: ico,
      investigation_type: :company,
      ares_data: results_map |> Map.get(:ares, %{}) |> ensure_map(),
      commercial_register: results_map |> Map.get(:justice_cz, %{}) |> ensure_map(),
      trade_licenses: results_map |> Map.get(:rzp, %{}) |> ensure_map(),
      properties: results_map |> Map.get(:cuzk, []) |> ensure_list(),
      legal_proceedings: results_map |> Map.get(:infosoud, []) |> ensure_list(),
      insolvency_status: results_map |> Map.get(:isir, %{}) |> ensure_map(),
      consolidated_at: DateTime.truncate(DateTime.utc_now(), :second),
      data_completeness: calculate_data_completeness(results_map)
    }
  end

  defp ensure_map(value) when is_map(value), do: value
  defp ensure_map(_), do: %{}

  defp ensure_list(value) when is_list(value), do: value
  defp ensure_list(_), do: []

  defp consolidate_person_results(opts, results) do
    results_map = Map.new(results)

    %{
      person: %{
        first_name: Keyword.get(opts, :first_name),
        last_name: Keyword.get(opts, :last_name),
        dob: Keyword.get(opts, :dob)
      },
      investigation_type: :person,
      companies: Map.get(results_map, :justice_cz, []),
      properties: Map.get(results_map, :cuzk, []),
      legal_proceedings: Map.get(results_map, :infosoud, []),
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

  defp calculate_data_completeness(results_map) do
    total_sources = map_size(results_map)

    successful_sources =
      Enum.count(results_map, fn {_k, v} ->
        not Map.has_key?(v, :error)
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

  defp discover_related_entities(core_data) do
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

  defp extract_co_owners(data) do
    properties = get_in(data, [:properties, :items]) || []

    properties
    |> Enum.flat_map(fn prop ->
      List.wrap(get_in(prop, [:co_owners]))
    end)
    |> Enum.uniq()
  end

  defp assess_company_risk(data) do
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

  defp assess_legal_risk(data) do
    proceedings_count = data |> get_in([:legal_proceedings, :items]) |> List.wrap() |> length()

    cond do
      proceedings_count > 10 -> :high
      proceedings_count > 3 -> :medium
      true -> :low
    end
  end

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

  # Helper to count successfully processed sources
  defp count_sources_processed(consolidated) do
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
