defmodule PrismaticDd.Investigation do
  @moduledoc """
  Bridge between DD entities/cases and the OSINT investigation pipeline.

  Maps entity types to relevant OSINT sources and executes investigations
  via the PrismaticOsintCore.Investigation.Orchestrator.
  """

  alias PrismaticOsintCore.Investigation.Orchestrator
  alias PrismaticOsintCore.Schemas.Finding

  # Source mappings by entity type - which adapters apply to each type
  @company_sources [
    PrismaticOsintSources.Adapters.Czech.Ares,
    PrismaticOsintSources.Adapters.Czech.OrRegistry,
    PrismaticOsintSources.Adapters.Czech.Isir,
    PrismaticOsintSources.Adapters.Czech.InfoDeska,
    PrismaticOsintSources.Adapters.Czech.RegistrSmluv,
    PrismaticOsintSources.Adapters.Czech.HlidacStatu,
    PrismaticOsintSources.Adapters.Czech.Rzp,
    PrismaticOsintSources.Adapters.Czech.Cnb,
    PrismaticOsintSources.Adapters.Czech.Dph,
    PrismaticOsintSources.Adapters.Czech.Cedr,
    PrismaticOsintSources.Adapters.Czech.VerejneZakazky
  ]

  # Person sources expanded based on REDACTED investigation (2026-03):
  # ARES search by surname finds family businesses, OrRegistry finds director roles,
  # Rzp finds trade licenses, HlidacStatu/RegistrSmluv find state contract involvement
  @person_sources [
    PrismaticOsintSources.Adapters.Czech.Ares,
    PrismaticOsintSources.Adapters.Czech.OrRegistry,
    PrismaticOsintSources.Adapters.Czech.Isir,
    PrismaticOsintSources.Adapters.Czech.Rzp,
    PrismaticOsintSources.Adapters.Czech.CourtCases,
    PrismaticOsintSources.Adapters.Czech.Executors,
    PrismaticOsintSources.Adapters.Czech.InfoDeska,
    PrismaticOsintSources.Adapters.Czech.HlidacStatu,
    PrismaticOsintSources.Adapters.Czech.RegistrSmluv,
    PrismaticOsintSources.Adapters.Czech.Cedr
  ]

  @type investigation_result :: %{
          investigation_id: String.t(),
          entity_id: String.t(),
          entity_name: String.t(),
          status: :completed | :partial | :failed,
          findings: [Finding.t()],
          sources_queried: non_neg_integer(),
          successful_sources: [module()],
          failed_sources: [{module(), term()}]
        }

  @doc """
  Returns available OSINT sources for a given entity type.
  If specific source_ids are provided (as module atoms), filter to only those.
  """
  @spec available_sources(atom()) :: [module()]
  def available_sources(:company), do: @company_sources
  def available_sources(:person), do: @person_sources
  def available_sources(_other), do: []

  @doc """
  Returns all known source modules with their display metadata.
  """
  @spec all_sources() :: [%{module: module(), id: String.t(), name: String.t(), category: String.t()}]
  def all_sources do
    [
      %{module: PrismaticOsintSources.Adapters.Czech.Ares, id: "ares", name: "ARES", category: "Business Registry", entity_types: [:company, :person]},
      %{module: PrismaticOsintSources.Adapters.Czech.OrRegistry, id: "or_registry", name: "Obchodni Rejstrik", category: "Business Registry", entity_types: [:company, :person]},
      %{module: PrismaticOsintSources.Adapters.Czech.Isir, id: "isir", name: "ISIR", category: "Insolvency"},
      %{module: PrismaticOsintSources.Adapters.Czech.InfoDeska, id: "infodeska", name: "InfoDeska", category: "Court Bulletins"},
      %{module: PrismaticOsintSources.Adapters.Czech.RegistrSmluv, id: "registr_smluv", name: "Registr Smluv", category: "Contracts"},
      %{module: PrismaticOsintSources.Adapters.Czech.HlidacStatu, id: "hlidac_statu", name: "Hlidac Statu", category: "Government Watch"},
      %{module: PrismaticOsintSources.Adapters.Czech.Rzp, id: "rzp", name: "RZP", category: "Trade Register"},
      %{module: PrismaticOsintSources.Adapters.Czech.Cnb, id: "cnb", name: "CNB", category: "Financial"},
      %{module: PrismaticOsintSources.Adapters.Czech.Dph, id: "dph", name: "DPH Registry", category: "Tax"},
      %{module: PrismaticOsintSources.Adapters.Czech.Cedr, id: "cedr", name: "CEDR", category: "Subsidies"},
      %{module: PrismaticOsintSources.Adapters.Czech.VerejneZakazky, id: "verejne_zakazky", name: "Verejne Zakazky", category: "Public Procurement"},
      %{module: PrismaticOsintSources.Adapters.Czech.CourtCases, id: "court_cases", name: "Court Cases", category: "Legal"},
      %{module: PrismaticOsintSources.Adapters.Czech.Executors, id: "executors", name: "Executors", category: "Legal"}
    ]
  end

  @doc """
  Run OSINT investigation for a single entity.

  Takes entity_id, list of source modules to use, and options.
  Returns investigation result with findings.
  """
  @spec run_for_entity(String.t(), [module()], keyword()) :: {:ok, investigation_result()} | {:error, term()}
  def run_for_entity(entity_id, source_modules, opts \\ []) do
    with {:ok, entity} <- PrismaticDd.get_entity(entity_id) do
      target = build_target(entity)
      target_type = map_entity_type(entity.type)
      strategy = Keyword.get(opts, :strategy, :standard)

      # Filter sources to only those applicable for this entity type
      applicable = MapSet.new(available_sources(entity.type))
      sources = Enum.filter(source_modules, &MapSet.member?(applicable, &1))

      # If no specific sources requested, use all applicable
      sources = if sources == [], do: available_sources(entity.type), else: sources

      investigation =
        Orchestrator.new(target,
          target_type: target_type,
          strategy: strategy,
          metadata: %{entity_id: entity_id, entity_type: entity.type}
        )
        |> Orchestrator.add_sources(sources)

      case Orchestrator.execute(investigation) do
        {:ok, result} ->
          # Store findings as analysis on the entity
          store_findings(entity_id, result.findings)

          {:ok, %{
            investigation_id: result.investigation_id,
            entity_id: entity_id,
            entity_name: entity.name,
            status: result.status,
            findings: result.findings,
            sources_queried: result.sources_queried,
            successful_sources: result.successful_sources,
            failed_sources: result.failed_sources
          }}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @doc """
  Run OSINT investigation for all entities in a case.

  Returns map of entity_id => investigation_result.
  Also updates case risk level based on worst finding.
  """
  @spec run_for_case(String.t(), [module()], keyword()) :: {:ok, %{String.t() => investigation_result()}} | {:error, term()}
  def run_for_case(case_id, source_modules, opts \\ []) do
    with {:ok, _case_data} <- PrismaticDd.get_case(case_id),
         {:ok, entities} <- PrismaticDd.case_entities(case_id) do
      results =
        entities
        |> Enum.map(fn entity ->
          case run_for_entity(entity.id, source_modules, opts) do
            {:ok, result} -> {entity.id, result}
            {:error, reason} -> {entity.id, %{status: :failed, error: reason, findings: []}}
          end
        end)
        |> Enum.into(%{})

      # Calculate worst risk level from all findings
      all_findings =
        results
        |> Enum.flat_map(fn {_id, result} -> Map.get(result, :findings, []) end)

      worst_risk = calculate_worst_risk(all_findings)

      # Update case risk level if findings warrant it
      if worst_risk != :unknown do
        PrismaticDd.set_case_risk(case_id, worst_risk)
      end

      {:ok, results}
    end
  end

  @doc """
  Store OSINT findings as analysis data on an entity.
  """
  @spec store_findings(String.t(), [Finding.t()]) :: :ok
  def store_findings(entity_id, findings) when is_list(findings) do
    # Group findings by category
    grouped = Enum.group_by(findings, & &1.category)

    Enum.each(grouped, fn {category, category_findings} ->
      results = %{
        findings: Enum.map(category_findings, &Finding.to_map/1),
        count: length(category_findings),
        worst_risk: category_findings |> Enum.map(& &1.risk_level) |> worst_risk_level(),
        investigated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }

      PrismaticDd.add_analysis(entity_id, "osint_#{category}", results)
    end)

    :ok
  end

  # Private helpers

  @spec build_target(PrismaticDd.Entity.t()) :: String.t()
  defp build_target(%{identifiers: %{"ico" => ico}}) when is_binary(ico), do: ico
  defp build_target(%{name: name}), do: name

  @spec map_entity_type(atom()) :: atom()
  defp map_entity_type(:company), do: :ico
  defp map_entity_type(:person), do: :person
  defp map_entity_type(:domain), do: :domain
  defp map_entity_type(_), do: :unknown

  @risk_order [:low, :medium, :high, :critical]

  @spec calculate_worst_risk([Finding.t()]) :: atom()
  defp calculate_worst_risk([]), do: :unknown

  defp calculate_worst_risk(findings) do
    findings
    |> Enum.map(& &1.risk_level)
    |> worst_risk_level()
  end

  @spec worst_risk_level([atom()]) :: atom()
  defp worst_risk_level(levels) do
    levels
    |> Enum.max_by(fn level -> Enum.find_index(@risk_order, &(&1 == level)) || -1 end, fn -> :unknown end)
  end
end
