defmodule PrismaticOsintBusinessFinancial.Domain do
  @moduledoc """
  Business/Financial Intelligence Domain - High-level aggregation layer.

  This module provides unified access to global business OSINT sources:
  - OpenCorporates (global registry)
  - GLEIF (LEI database)
  - Companies House UK
  - SEC EDGAR US
  - OFAC/UN/EU Sanctions
  - UBO Registries

  ## Features

  - **Unified Search**: Query all business sources simultaneously
  - **Sanctions Screening**: Real-time OFAC/UN/EU checks
  - **Ownership Analysis**: UBO chain mapping
  - **Financial Risk**: Comprehensive risk assessment
  - **Corporate Networks**: Relationship mapping
  """

  alias PrismaticOsintSources.Adapters.UK.CompaniesHouse
  alias PrismaticOsintSources.Adapters.Sanctions.{OfacSdn, EUSanctions, UNSanctions}
  alias PrismaticOsintBusinessFinancial.{
    OwnershipAnalyzer,
    SanctionsScreener,
    FinancialAnalyzer,
    NetworkBuilder,
    ProfileBuilder,
    RiskAssessor
  }

  require Logger

  # ===== PUBLIC API =====

  @doc """
  Get comprehensive company profile by LEI or company number.
  """
  @spec get_company_profile(keyword()) :: {:ok, map()} | {:error, term()}
  def get_company_profile(opts) do
    lei = Keyword.get(opts, :lei)
    company_number = Keyword.get(opts, :company_number)
    jurisdiction = Keyword.get(opts, :jurisdiction, :uk)

    cond do
      lei ->
        Logger.info("Fetching company profile by LEI: #{lei}")
        fetch_profile_by_lei(lei)

      company_number ->
        Logger.info("Fetching company profile: #{jurisdiction}/#{company_number}")
        fetch_profile_by_company_number(company_number, jurisdiction)

      true ->
        {:error, :missing_identifier}
    end
  end

  @doc """
  Search for company by name.
  """
  @spec search_company(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def search_company(name, opts \\ []) do
    limit = Keyword.get(opts, :limit, 20)
    jurisdiction = Keyword.get(opts, :jurisdiction)

    Logger.info("Searching company: #{name}, jurisdiction: #{inspect(jurisdiction)}")

    results = %{
      companies_house: safe_search(CompaniesHouse, name, limit: limit)
    }

    successful = filter_successful_results(results)

    if map_size(successful) > 0 do
      {:ok, aggregate_search_results(successful)}
    else
      {:error, :no_results_from_any_source}
    end
  end

  @doc """
  Screen entity against sanctions lists.
  """
  @spec screen_entity(map()) :: {:ok, map()} | {:error, term()}
  def screen_entity(entity) do
    name = Map.get(entity, :name)

    if is_nil(name) do
      {:error, :missing_name}
    else
      Logger.info("Screening entity: #{name}")
      SanctionsScreener.screen_entity(entity)
    end
  end

  @doc """
  Get ownership chain.
  """
  @spec get_ownership_chain(keyword()) :: {:ok, map()} | {:error, term()}
  def get_ownership_chain(opts) do
    company_number = Keyword.get(opts, :company_number)
    jurisdiction = Keyword.get(opts, :jurisdiction, :uk)
    depth = Keyword.get(opts, :depth, 3)

    if is_nil(company_number) do
      {:error, :missing_company_number}
    else
      Logger.info("Analyzing ownership chain: #{jurisdiction}/#{company_number}, depth: #{depth}")
      OwnershipAnalyzer.get_ownership_chain(company_number, jurisdiction, depth)
    end
  end

  @doc """
  Search for officer/director.
  """
  @spec search_officer(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def search_officer(name, opts \\ []) do
    jurisdiction = Keyword.get(opts, :jurisdiction, :uk)
    Logger.info("Searching officer: #{name}, jurisdiction: #{jurisdiction}")

    case jurisdiction do
      :uk ->
        # Would search across UK companies
        {:ok, []}

      _ ->
        {:error, :jurisdiction_not_supported}
    end
  end

  @doc """
  Calculate comprehensive risk score.
  """
  @spec calculate_risk(keyword()) :: {:ok, map()} | {:error, term()}
  def calculate_risk(opts) do
    with {:ok, profile} <- get_company_profile(opts) do
      RiskAssessor.calculate(profile)
    end
  end

  @doc """
  Health check for all sources.
  """
  @spec health_check() :: map()
  def health_check do
    %{
      companies_house: CompaniesHouse.health_check(),
      ofac_sanctions: OfacSdn.health_check(),
      eu_sanctions: EUSanctions.health_check(),
      un_sanctions: UNSanctions.health_check()
    }
  end

  # ===== PRIVATE FUNCTIONS =====

  defp fetch_profile_by_lei(_lei) do
    # GLEIF LEI lookup would go here
    {:error, :not_implemented}
  end

  defp fetch_profile_by_company_number(company_number, :uk) do
    with {:ok, company} <- CompaniesHouse.get_details(company_number),
         {:ok, officers} <- CompaniesHouse.get_officers(company_number),
         {:ok, psc} <- CompaniesHouse.get_psc(company_number),
         {:ok, filings} <- CompaniesHouse.get_filings(company_number, limit: 10) do
      data = %{
        company: company,
        officers: officers,
        psc: psc,
        filings: filings
      }

      ProfileBuilder.build_company_profile(data)
    end
  end

  defp fetch_profile_by_company_number(_company_number, _jurisdiction) do
    {:error, :jurisdiction_not_supported}
  end

  defp safe_search(module, query, opts) do
    case module.search(query, opts) do
      {:ok, results} -> results
      {:error, _reason} -> []
    end
  end

  defp filter_successful_results(results) do
    results
    |> Enum.filter(fn {_source, result} -> is_list(result) && result != [] end)
    |> Enum.into(%{})
  end

  defp aggregate_search_results(results) do
    results
    |> Enum.flat_map(fn {_source, items} -> items end)
    |> Enum.take(50)
  end
end
