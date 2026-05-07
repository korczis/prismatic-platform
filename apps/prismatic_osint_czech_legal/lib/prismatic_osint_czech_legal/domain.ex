defmodule PrismaticOsintCzechLegal.Domain do
  @moduledoc """
  Czech Legal Intelligence Domain - High-level aggregation layer.

  This module provides unified access to 4 Czech legal OSINT sources:
  - ISIR (Insolvency Register)
  - Commercial Register (OR)
  - Court Cases (InfoSoud)
  - Executors (Exekuce.cz)

  ## Features

  - **Unified Search**: Query all Czech legal sources simultaneously
  - **Cross-Source Correlation**: Link related entities across sources
  - **Entity Resolution**: Deduplicate and merge related records
  - **Risk Assessment**: Calculate legal risk scores
  - **Comprehensive Profiles**: Build complete company/person profiles

  ## Usage

      # Search for company by IČO
      {:ok, profile} = Domain.search_company_by_ico("12345678")

      # Search for person by name
      {:ok, results} = Domain.search_person("Jan Novák")

      # Get comprehensive company profile
      {:ok, profile} = Domain.get_company_profile("12345678")

      # Calculate legal risk score
      {:ok, risk} = Domain.calculate_risk("12345678")
  """

  alias PrismaticOsintSources.Adapters.Czech.{
    CommercialRegister,
    CourtCases,
    Executors,
    Isir
  }

  # Keep the historical ISIR alias so callers that reference `ISIR.search/1`
  # continue to resolve; the real module name is `Isir` (Elixir module-case
  # convention), but calling code across domain/profile builder still uses
  # the all-caps acronym form.
  alias Isir, as: ISIR

  alias PrismaticOsintCzechLegal.{
    Correlation,
    EntityResolver,
    ProfileBuilder,
    RiskAssessment
  }

  require Logger

  # ===== PUBLIC API =====

  @doc """
  Search for company by IČO (Czech company ID) across all sources.

  Returns comprehensive profile with data from all 4 sources.

  ## Examples

      iex> Domain.search_company_by_ico("12345678")
      {:ok, %{
        ico: "12345678",
        name: "ACME s.r.o.",
        sources: %{
          commercial_register: %{...},
          isir: [...],
          court_cases: [...],
          executors: [...]
        },
        risk_score: 0.35,
        flags: [:active_proceedings, :past_insolvency]
      }}
  """
  @spec search_company_by_ico(term()) :: term()
  def search_company_by_ico(ico) when is_binary(ico) do
    Logger.info("Searching company by IČO: #{ico}")

    with {:ok, results} <- fetch_all_sources_by_ico(ico),
         {:ok, correlated} <- Correlation.correlate_results(results),
         {:ok, profile} <- ProfileBuilder.build_company_profile(correlated) do
      {:ok, profile}
    else
      {:error, reason} = error ->
        Logger.error("Failed to search company by IČO #{ico}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Search for person by name across all Czech legal sources.

  Returns list of matches with data from court cases, ISIR, and executors.

  ## Examples

      iex> Domain.search_person("Jan Novák")
      {:ok, [
        %{
          name: "Jan Novák",
          role: "debtor",
          sources: [...],
          confidence: 0.85
        },
        ...
      ]}
  """
  @spec search_person(String.t()) :: term()
  def search_person(name) when is_binary(name) do
    Logger.info("Searching person: #{name}")

    with {:ok, results} <- fetch_all_sources_by_name(name),
         {:ok, resolved} <- EntityResolver.resolve_person_entities(results) do
      {:ok, resolved}
    else
      {:error, reason} = error ->
        Logger.error("Failed to search person #{name}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Get comprehensive company profile from Commercial Register with enrichment.

  Includes basic company data plus related proceedings, cases, and executions.

  ## Examples

      iex> Domain.get_company_profile("12345678")
      {:ok, %{
        basic_info: %{...},
        legal_proceedings: [...],
        risk_assessment: %{score: 0.35, factors: [...]},
        timeline: [...]
      }}
  """
  @spec get_company_profile(term()) :: {:ok, term()} | {:error, term()}
  def get_company_profile(ico) when is_binary(ico) do
    Logger.info("Building comprehensive profile for IČO: #{ico}")

    with {:ok, commercial} <- CommercialRegister.search_by_ico(ico),
         {:ok, isir_results} <- ISIR.search(ico),
         {:ok, court_results} <- CourtCases.search(ico),
         {:ok, executor_results} <- Executors.search(ico),
         {:ok, profile} <-
           ProfileBuilder.build_comprehensive_profile(%{
             commercial_register: commercial,
             isir: isir_results,
             court_cases: court_results,
             executors: executor_results
           }) do
      {:ok, profile}
    else
      {:error, reason} = error ->
        Logger.error("Failed to build profile for IČO #{ico}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Calculate legal risk score for company based on all available data.

  Risk score ranges from 0.0 (no risk) to 1.0 (maximum risk).

  ## Risk Factors

  - Active insolvency proceedings: +0.4
  - Past insolvency: +0.2
  - Court cases (civil): +0.1 per case
  - Active executions: +0.3
  - Past executions: +0.1
  - Company status (inactive): +0.2

  ## Examples

      iex> Domain.calculate_risk("12345678")
      {:ok, %{
        score: 0.65,
        level: :high,
        factors: [
          {:active_execution, 0.3},
          {:past_insolvency, 0.2},
          {:court_cases, 0.15}
        ]
      }}
  """
  @spec calculate_risk(term()) :: number()
  def calculate_risk(ico) when is_binary(ico) do
    Logger.info("Calculating risk for IČO: #{ico}")

    with {:ok, profile} <- get_company_profile(ico),
         {:ok, risk} <- RiskAssessment.calculate(profile) do
      {:ok, risk}
    else
      {:error, reason} = error ->
        Logger.error("Failed to calculate risk for IČO #{ico}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Search across all Czech legal sources simultaneously.

  Returns aggregated results with cross-source correlation.

  ## Examples

      iex> Domain.search_all("ACME s.r.o.")
      {:ok, %{
        commercial_register: [...],
        isir: [...],
        court_cases: [...],
        executors: [...],
        correlated: [...]
      }}
  """
  @spec search_all(Ecto.Query.t()) :: term()
  def search_all(query) when is_binary(query) do
    Logger.info("Searching all sources for: #{query}")

    results = %{
      commercial_register: safe_search(CommercialRegister, query),
      isir: safe_search(ISIR, query),
      court_cases: safe_search(CourtCases, query),
      executors: safe_search(Executors, query)
    }

    # correlate_all/1 always returns {:ok, correlated}, no error case
    {:ok, correlated} = Correlation.correlate_all(results)
    {:ok, Map.put(results, :correlated, correlated)}
  end

  @doc """
  Get health status of all Czech legal sources.

  Returns map with health status for each source.

  ## Examples

      iex> Domain.health_check()
      {:ok, %{
        commercial_register: :ok,
        isir: :ok,
        court_cases: {:error, :circuit_open},
        executors: :ok
      }}
  """
  def health_check do
    %{
      commercial_register: CommercialRegister.health_check(),
      isir: ISIR.health_check(),
      court_cases: CourtCases.health_check(),
      executors: Executors.health_check()
    }
  end

  # ===== PRIVATE FUNCTIONS =====

  defp fetch_all_sources_by_ico(ico) do
    results = %{
      commercial_register: CommercialRegister.search_by_ico(ico),
      isir: ISIR.search(ico),
      court_cases: CourtCases.search(ico),
      executors: Executors.search(ico)
    }

    # Filter successful results
    successful_results =
      results
      |> Enum.filter(fn {_source, result} ->
        match?({:ok, _}, result)
      end)
      |> Enum.into(%{}, fn {source, {:ok, data}} -> {source, data} end)

    if map_size(successful_results) > 0 do
      {:ok, successful_results}
    else
      {:error, :no_results_from_any_source}
    end
  end

  defp fetch_all_sources_by_name(name) do
    results = %{
      # Commercial register search by name
      commercial_register: CommercialRegister.search_by_name(name),
      # ISIR doesn't have name search - skip
      # Court cases can search by party name
      court_cases: CourtCases.search(name),
      # Executors can search by debtor name
      executors: Executors.search(name)
    }

    # Filter successful results
    successful_results =
      results
      |> Enum.filter(fn {_source, result} ->
        match?({:ok, _}, result)
      end)
      |> Enum.into(%{}, fn {source, {:ok, data}} -> {source, data} end)

    if map_size(successful_results) > 0 do
      {:ok, successful_results}
    else
      {:error, :no_results_from_any_source}
    end
  end

  defp safe_search(module, query) do
    case module.search(query) do
      {:ok, results} -> results
      {:error, _reason} -> []
    end
  end
end
