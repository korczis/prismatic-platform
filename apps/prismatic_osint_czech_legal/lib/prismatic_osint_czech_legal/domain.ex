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
    ProfileBuilder
  }

  require Logger

  # The optional sources of a company profile, keyed as `ProfileBuilder` reads them, with the
  # `:legal_proceedings` key each one fills (GitLab #2105).
  @optional_sources [
    {:court_cases, CourtCases, :court_cases},
    {:executors, Executors, :executions}
  ]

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

  The Commercial Register and ISIR are required: if either fails, the profile fails. The
  court-cases and enforcement sources are optional (GitLab #2105): their adapters answer
  `{:error, :not_implemented}`, and a failure of either no longer fails the profile for every
  IČO. The profile is built from the sources that answered; a source that did not is listed
  in `:sources_not_checked` with its reason in `:source_errors`, its entry under
  `:legal_proceedings` is `nil` (never `[]`, which would read as "none found"), and
  `:risk_assessment` carries the same `:not_checked` list.

  ## Examples

      iex> Domain.get_company_profile("12345678")
      {:ok, %{
        basic_info: %{...},
        legal_proceedings: %{insolvency: [...], court_cases: nil, executions: nil},
        risk_assessment: %{score: 0.35, factors: [...], not_checked: [:court_cases, :executors]},
        sources_not_checked: [:court_cases, :executors],
        source_errors: %{court_cases: :not_implemented, executors: :not_implemented},
        timeline: [...]
      }}
  """
  @spec get_company_profile(term()) :: {:ok, term()} | {:error, term()}
  def get_company_profile(ico) when is_binary(ico) do
    Logger.info("Building comprehensive profile for IČO: #{ico}")

    with {:ok, commercial} <- CommercialRegister.search_by_ico(ico),
         {:ok, isir_results} <- ISIR.search(ico),
         {:ok, profile} <- build_profile(ico, commercial, isir_results) do
      {:ok, profile}
    else
      {:error, reason} = error ->
        Logger.error("Failed to build profile for IČO #{ico}: #{inspect(reason)}")
        error
    end
  end

  @doc false
  # Queries the optional court-cases and enforcement sources for `ico` and builds the profile
  # from what answered (GitLab #2105). Split from `get_company_profile/1` so the degraded
  # path runs without the two required network sources. `optional_sources` is
  # `[{source, module, profile_key}]`; tests pass modules that answer. Public for offline
  # tests.
  @spec build_profile(String.t(), term(), term(), [{atom(), module(), atom()}]) ::
          {:ok, map()} | {:error, term()}
  def build_profile(ico, commercial, isir_results, optional_sources \\ @optional_sources)
      when is_binary(ico) do
    {answered, failed} =
      Enum.reduce(optional_sources, {%{}, %{}}, fn {source, module, _key}, {ok, errors} ->
        case module.search(ico) do
          {:ok, results} ->
            {Map.put(ok, source, results), errors}

          {:error, reason} ->
            Logger.warning("#{source} not checked for IČO #{ico}: #{inspect(reason)}")
            {ok, Map.put(errors, source, reason)}
        end
      end)

    not_checked =
      for {source, _module, _key} <- optional_sources, Map.has_key?(failed, source), do: source

    source_data =
      %{commercial_register: commercial, isir: isir_results}
      |> Map.merge(answered)
      |> Map.put(:not_checked, not_checked)

    with {:ok, profile} <- ProfileBuilder.build_comprehensive_profile(source_data) do
      {:ok, mark_not_checked(profile, not_checked, failed, optional_sources)}
    end
  end

  # The risk assessment already left the unread sources out of its factors and lists them in
  # its `:not_checked`; the profile says the same.
  defp mark_not_checked(profile, not_checked, failed, optional_sources) do
    proceedings =
      Enum.reduce(optional_sources, profile.legal_proceedings, fn {source, _module, key}, acc ->
        if Map.has_key?(failed, source), do: Map.put(acc, key, nil), else: acc
      end)

    profile
    |> Map.put(:legal_proceedings, proceedings)
    |> Map.put(:sources_not_checked, not_checked)
    |> Map.put(:source_errors, failed)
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
        score: 0.2,
        level: :low,
        factors: [{:past_insolvency, 0.2}, {:active_status, 0.0}],
        not_checked: [:court_cases, :executors],
        review_required: true
      }}

  The assessment is the profile's (`get_company_profile/1`): a court-cases or enforcement
  source that could not be read contributes no factor and is listed in `:not_checked`.
  """
  @spec calculate_risk(String.t()) :: {:ok, map()} | {:error, term()}
  def calculate_risk(ico) when is_binary(ico) do
    Logger.info("Calculating risk for IČO: #{ico}")

    # The profile's own assessment: it was calculated from the source data, which the built
    # profile no longer carries under the keys `RiskAssessment.calculate/1` reads (scoring the
    # profile again gave `:minimal` for every IČO and dropped `:not_checked`, GitLab #2105).
    case get_company_profile(ico) do
      {:ok, profile} ->
        {:ok, profile.risk_assessment}

      {:error, reason} = error ->
        Logger.error("Failed to calculate risk for IČO #{ico}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Search across all Czech legal sources simultaneously.

  Returns aggregated results with cross-source correlation. A source whose search fails is
  `nil` in the result and listed in `:sources_not_checked` (GitLab #2105); it used to be
  `[]`, which reads as "searched, nothing found". Only the sources that answered are
  correlated.

  ## Examples

      iex> Domain.search_all("ACME s.r.o.")
      {:ok, %{
        commercial_register: [...],
        isir: [...],
        court_cases: nil,
        executors: nil,
        correlated: [...],
        sources_not_checked: [:court_cases, :executors]
      }}
  """
  @spec search_all(String.t()) :: {:ok, map()}
  def search_all(query) when is_binary(query) do
    Logger.info("Searching all sources for: #{query}")

    search_results(%{
      commercial_register: CommercialRegister.search(query),
      isir: ISIR.search(query),
      court_cases: CourtCases.search(query),
      executors: Executors.search(query)
    })
  end

  @doc false
  # Builds the `search_all/1` answer from each source's search result (GitLab #2105). No lib
  # module calls `search_all/1`; its documented shape is the contract. Public for offline
  # tests.
  @spec search_results(%{atom() => {:ok, term()} | {:error, term()}}) :: {:ok, map()}
  def search_results(searched) do
    answered = for {source, {:ok, data}} <- searched, into: %{}, do: {source, data}

    not_checked =
      searched |> Map.keys() |> Enum.reject(&Map.has_key?(answered, &1)) |> Enum.sort()

    # correlate_all/1 always returns {:ok, correlated}, no error case
    {:ok, correlated} = Correlation.correlate_all(answered)

    results =
      searched
      |> Map.new(fn {source, _result} -> {source, Map.get(answered, source)} end)
      |> Map.put(:correlated, correlated)
      |> Map.put(:sources_not_checked, not_checked)

    {:ok, results}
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
end
