defmodule PrismaticOsintBusinessFinancial do
  @moduledoc """
  Business and Financial OSINT Domain Layer.

  Provides unified access to global business intelligence sources for due diligence,
  sanctions screening, ownership analysis, and financial risk assessment.

  ## Sources Integrated

  - OpenCorporates - Global business registry (200M+ companies)
  - GLEIF - Legal Entity Identifier (LEI) database
  - Companies House UK - UK company filings and officers
  - SEC EDGAR USA - US public company filings
  - OFAC/UN/EU Sanctions - Consolidated sanctions screening
  - UBO Registries - Ultimate beneficial ownership data

  ## Primary Use Cases

  ### Company Due Diligence
      {:ok, profile} = PrismaticOsintBusinessFinancial.get_company_profile(
        lei: "529900T8BM49AURSDO55"
      )

  ### Sanctions Screening
      {:ok, result} = PrismaticOsintBusinessFinancial.screen_entity(%{
        name: "ACME Holdings LLC",
        country: "IR"
      })

  ### Ownership Analysis
      {:ok, chain} = PrismaticOsintBusinessFinancial.get_ownership_chain(
        lei: "529900T8BM49AURSDO55",
        depth: 3
      )

  ## Authority

  Built for global business intelligence and compliance (AML/KYC) requirements.

  **Revenue Potential**: €100K-500K per deal engagement
  """

  alias PrismaticOsintBusinessFinancial.Domain

  @doc """
  Get comprehensive company profile by LEI.
  """
  @spec get_company_profile(keyword()) :: {:ok, map()} | {:error, term()}
  defdelegate get_company_profile(opts), to: Domain

  @doc """
  Search for company by name across all jurisdictions.
  """
  @spec search_company(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  defdelegate search_company(name, opts \\ []), to: Domain

  @doc """
  Screen entity against sanctions lists.
  """
  @spec screen_entity(map()) :: {:ok, map()} | {:error, term()}
  defdelegate screen_entity(entity), to: Domain

  @doc """
  Get ultimate beneficial ownership chain.
  """
  @spec get_ownership_chain(keyword()) :: {:ok, map()} | {:error, term()}
  defdelegate get_ownership_chain(opts), to: Domain

  @doc """
  Search for officer/director across jurisdictions.
  """
  @spec search_officer(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  defdelegate search_officer(name, opts \\ []), to: Domain

  @doc """
  Calculate comprehensive risk score for entity.
  """
  @spec calculate_risk(keyword()) :: {:ok, map()} | {:error, term()}
  defdelegate calculate_risk(opts), to: Domain

  @doc """
  Get health status of all business intelligence sources.
  """
  @spec health_check() :: map()
  defdelegate health_check(), to: Domain
end
