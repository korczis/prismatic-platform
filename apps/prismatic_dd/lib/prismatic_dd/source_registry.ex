defmodule PrismaticDd.SourceRegistry do
  @moduledoc """
  Dynamic OSINT source registry for investigation target types.

  Centralizes the mapping between target types and available OSINT sources,
  providing source discovery, filtering, and metadata for the investigation UI.

  ## Architecture

  Sources are organized by:
  - **Region**: Geographic applicability (`:czech`, `:global`, `:eu`)
  - **Category**: Functional classification (e.g., "Business Registry", "Legal")
  - **Target Types**: Which investigation targets they support

  ## Usage

      # Get all sources for a company investigation
      sources = SourceRegistry.sources_for(:company)

      # Get sources grouped by category
      grouped = SourceRegistry.sources_grouped_by_category(:company)

      # Get all registered sources
      all = SourceRegistry.all_sources()
  """

  @type source_entry :: %{
          module: module(),
          id: String.t(),
          name: String.t(),
          category: String.t(),
          region: atom(),
          target_types: [PrismaticDd.TargetResolver.target_type()],
          description: String.t()
        }

  # Czech OSINT sources with target type mappings
  @czech_sources [
    %{
      module: PrismaticOsintSources.Adapters.Czech.Ares,
      id: "ares",
      name: "ARES",
      category: "Business Registry",
      region: :czech,
      target_types: [:company],
      description: "Czech business registry (ICO, company data, addresses)"
    },
    %{
      module: PrismaticOsintSources.Adapters.Czech.OrRegistry,
      id: "or_registry",
      name: "Obchodni Rejstrik",
      category: "Business Registry",
      region: :czech,
      target_types: [:company],
      description: "Czech commercial register (ownership, directors, filings)"
    },
    %{
      module: PrismaticOsintSources.Adapters.Czech.Isir,
      id: "isir",
      name: "ISIR",
      category: "Insolvency",
      region: :czech,
      target_types: [:company, :person],
      description: "Insolvency register (bankruptcies, restructuring)"
    },
    %{
      module: PrismaticOsintSources.Adapters.Czech.InfoDeska,
      id: "infodeska",
      name: "InfoDeska",
      category: "Court Bulletins",
      region: :czech,
      target_types: [:company, :person],
      description: "Court bulletin board (official notices, summons)"
    },
    %{
      module: PrismaticOsintSources.Adapters.Czech.RegistrSmluv,
      id: "registr_smluv",
      name: "Registr Smluv",
      category: "Contracts",
      region: :czech,
      target_types: [:company],
      description: "Contract register (public sector contracts)"
    },
    %{
      module: PrismaticOsintSources.Adapters.Czech.HlidacStatu,
      id: "hlidac_statu",
      name: "Hlidac Statu",
      category: "Government Watch",
      region: :czech,
      target_types: [:company],
      description: "Government watchdog (procurement, subsidies, political ties)"
    },
    %{
      module: PrismaticOsintSources.Adapters.Czech.Rzp,
      id: "rzp",
      name: "RZP",
      category: "Trade Register",
      region: :czech,
      target_types: [:company],
      description: "Trade licensing register (business licenses)"
    },
    %{
      module: PrismaticOsintSources.Adapters.Czech.Cnb,
      id: "cnb",
      name: "CNB",
      category: "Financial",
      region: :czech,
      target_types: [:company],
      description: "Czech National Bank (financial licenses, sanctions)"
    },
    %{
      module: PrismaticOsintSources.Adapters.Czech.Dph,
      id: "dph",
      name: "DPH Registry",
      category: "Tax",
      region: :czech,
      target_types: [:company],
      description: "VAT payer registry (tax registration status)"
    },
    %{
      module: PrismaticOsintSources.Adapters.Czech.Cedr,
      id: "cedr",
      name: "CEDR",
      category: "Subsidies",
      region: :czech,
      target_types: [:company],
      description: "Central subsidy register (grants, EU funds)"
    },
    %{
      module: PrismaticOsintSources.Adapters.Czech.VerejneZakazky,
      id: "verejne_zakazky",
      name: "Verejne Zakazky",
      category: "Public Procurement",
      region: :czech,
      target_types: [:company],
      description: "Public procurement register (tenders, awards)"
    },
    %{
      module: PrismaticOsintSources.Adapters.Czech.CourtCases,
      id: "court_cases",
      name: "Court Cases",
      category: "Legal",
      region: :czech,
      target_types: [:person, :company],
      description: "Court case database (civil, criminal, administrative)"
    },
    %{
      module: PrismaticOsintSources.Adapters.Czech.Executors,
      id: "executors",
      name: "Executors",
      category: "Legal",
      region: :czech,
      target_types: [:person],
      description: "Executor (exekutor) database (enforcement proceedings)"
    }
  ]

  @all_sources @czech_sources

  @doc """
  Returns all registered OSINT sources.
  """
  @spec all_sources() :: [source_entry()]
  def all_sources, do: @all_sources

  @doc """
  Returns sources applicable to a given target type.

  ## Examples

      iex> SourceRegistry.sources_for(:company)
      [%{id: "ares", name: "ARES", ...}, ...]

      iex> SourceRegistry.sources_for(:person)
      [%{id: "court_cases", ...}, %{id: "executors", ...}, ...]
  """
  @spec sources_for(PrismaticDd.TargetResolver.target_type()) :: [source_entry()]
  def sources_for(target_type) do
    Enum.filter(@all_sources, fn source ->
      target_type in source.target_types
    end)
  end

  @doc """
  Returns source modules applicable to a given target type.

  This is the list of modules to pass to the Orchestrator.
  """
  @spec source_modules_for(PrismaticDd.TargetResolver.target_type()) :: [module()]
  def source_modules_for(target_type) do
    target_type
    |> sources_for()
    |> Enum.map(& &1.module)
  end

  @doc """
  Returns sources grouped by category for UI display.

  ## Examples

      iex> SourceRegistry.sources_grouped_by_category(:company)
      %{
        "Business Registry" => [%{id: "ares", ...}, %{id: "or_registry", ...}],
        "Financial" => [%{id: "cnb", ...}],
        ...
      }
  """
  @spec sources_grouped_by_category(PrismaticDd.TargetResolver.target_type()) :: %{
          String.t() => [source_entry()]
        }
  def sources_grouped_by_category(target_type) do
    target_type
    |> sources_for()
    |> Enum.group_by(& &1.category)
  end

  @doc """
  Finds a source entry by its string ID.

  ## Examples

      iex> SourceRegistry.find_by_id("ares")
      {:ok, %{module: PrismaticOsintSources.Adapters.Czech.Ares, ...}}
  """
  @spec find_by_id(String.t()) :: {:ok, source_entry()} | {:error, :not_found}
  def find_by_id(source_id) do
    case Enum.find(@all_sources, fn s -> s.id == source_id end) do
      nil -> {:error, :not_found}
      source -> {:ok, source}
    end
  end

  @doc """
  Converts a list of source IDs to their module atoms.

  Filters out any unknown source IDs silently.
  """
  @spec ids_to_modules([String.t()]) :: [module()]
  def ids_to_modules(source_ids) when is_list(source_ids) do
    source_ids
    |> Enum.map(&find_by_id/1)
    |> Enum.filter(&match?({:ok, _}, &1))
    |> Enum.map(fn {:ok, source} -> source.module end)
  end

  @doc """
  Returns the number of registered sources.
  """
  @spec count() :: non_neg_integer()
  def count, do: length(@all_sources)

  @doc """
  Returns the number of sources for a given target type.
  """
  @spec count_for(PrismaticDd.TargetResolver.target_type()) :: non_neg_integer()
  def count_for(target_type), do: length(sources_for(target_type))
end
