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

  ## Sources that do not answer

  A source whose search fails is never dropped from an answer (GitLab #2123). Every search
  names it in `:sources_not_checked`, with its reason in `:source_errors`, and its data is
  `nil`, never `[]` (which reads as "searched, nothing found"). A risk score that would need an
  unread source is `nil` and its level is `:unassessed`; `:score_floor` is what the sources
  that were read reach on their own. When no source answers, `search_company_by_ico/2` and
  `search_person/2` fail with `{:error, {:no_source_answered, source_errors}}`;
  `search_all/2` still answers `{:ok, _}`, with every source listed in `:sources_not_checked`.

  The shapes changed with #2123: `search_person/2` answers a map, not a list; a risk `:score`
  or `:risk_score` can be `nil`, which a caller must check before comparing it (in Elixir
  `nil >= 0.5` is true); and `:level` can be `:unassessed`. When this changed, `git grep
  PrismaticOsintCzechLegal -- apps` found no lib caller of these functions in another app;
  the umbrella integration test `test/integration/osint_e2e_integration_test.exs` is updated
  with it, and the docs that name `get_company_profile/1` (court_cases.ex, executors.ex) still
  hold.

  ## Usage

      # Search for company by IČO
      {:ok, profile} = Domain.search_company_by_ico("12345678")

      # Search for person by name
      {:ok, %{matches: matches, sources_not_checked: unread}} = Domain.search_person("Jan Novák")

      # Get comprehensive company profile
      {:ok, profile} = Domain.get_company_profile("12345678")

      # Calculate legal risk score
      {:ok, risk} = Domain.calculate_risk("12345678")

  Every search takes `opts`; `sources: %{source => module}` replaces the adapter of a source
  (`:commercial_register`, `:isir`, `:court_cases`, `:executors`), which is how the offline
  tests stub them.
  """

  alias PrismaticOsintSources.Adapters.Czech.{
    CommercialRegister,
    CourtCases,
    Executors,
    Isir
  }

  alias PrismaticOsintCzechLegal.{
    Correlation,
    EntityResolver,
    ProfileBuilder
  }

  require Logger

  @default_sources %{
    commercial_register: CommercialRegister,
    isir: Isir,
    court_cases: CourtCases,
    executors: Executors
  }

  # The search each source runs per kind of query, as `{source, function}` on its adapter.
  @ico_searches [
    commercial_register: :search_by_ico,
    isir: :search,
    court_cases: :search,
    executors: :search
  ]

  # ISIR is searched by debtor name too: the adapter has `search_by_name/1`, and leaving it out
  # dropped the insolvency register from every person search without saying so.
  @name_searches [
    commercial_register: :search_by_name,
    isir: :search_by_name,
    court_cases: :search,
    executors: :search
  ]

  @query_searches [
    commercial_register: :search,
    isir: :search,
    court_cases: :search,
    executors: :search
  ]

  @typedoc "The result of one source's search."
  @type source_result :: {:ok, term()} | {:error, term()}

  @typedoc """
  Each source's search result, keyed by source. A value that is not a `t:source_result/0`
  counts as a failure.
  """
  @type searched :: %{atom() => term()}

  # ===== PUBLIC API =====

  @doc """
  Search for company by IČO (Czech company ID) across all sources.

  Every source is searched by the IČO. The profile carries each source's answer under
  `:sources` (`nil` for a source that did not answer) and the correlation strength of the
  records that repeat the IČO. A source that did not answer is listed in
  `:sources_not_checked`; while one of ISIR, court cases or executors is unread, `:risk_score`
  is `nil` and `:risk_score_floor` holds the score of the sources that were read.

  ## Examples

      Domain.search_company_by_ico("12345678")
      #=> {:ok, %{
      #=>   ico: "12345678",
      #=>   entity_type: :company,
      #=>   sources: %{commercial_register: [...], isir: [...], court_cases: nil, executors: nil},
      #=>   correlation_strength: 0.5,
      #=>   risk_score: nil,
      #=>   risk_score_floor: 0.3,
      #=>   flags: [:active_insolvency],
      #=>   sources_not_checked: [:court_cases, :executors],
      #=>   source_errors: %{court_cases: :not_implemented, executors: :not_implemented}
      #=> }}
  """
  @spec search_company_by_ico(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def search_company_by_ico(ico, opts \\ []) when is_binary(ico) do
    Logger.info("Searching company by IČO: #{ico}")

    case company_result(ico, run_searches(@ico_searches, ico, opts)) do
      {:ok, _profile} = ok ->
        ok

      {:error, reason} = error ->
        Logger.error("Failed to search company by IČO #{ico}: #{inspect(reason)}")
        error
    end
  end

  @doc false
  # Builds the `search_company_by_ico/2` answer from each source's search result
  # (GitLab #2123). Public for offline tests.
  @spec company_result(String.t(), searched()) :: {:ok, map()} | {:error, term()}
  def company_result(ico, searched) when is_binary(ico) and is_map(searched) do
    {answered, failed} = split_answers(searched)

    if answered == %{} do
      {:error, {:no_source_answered, failed}}
    else
      # correlate_results/1 always returns {:ok, entities}: one per IČO found in the records.
      {:ok, correlated} = Correlation.correlate_results(answered)

      entity =
        Enum.find(correlated, &(&1.ico == ico)) ||
          %{ico: ico, entity_type: :company, correlation_strength: 0.0}

      # Each source was searched by this IČO, so its whole answer belongs to the profile;
      # the correlated entity would drop the records that do not repeat the IČO.
      sources = Map.new(searched, fn {source, _result} -> {source, Map.get(answered, source)} end)

      # build_company_profile/1 always returns {:ok, profile}.
      {:ok, profile} =
        entity
        |> Map.put(:sources, sources)
        |> Map.put(:sources_not_checked, not_checked(failed))
        |> ProfileBuilder.build_company_profile()

      {:ok, Map.put(profile, :source_errors, failed)}
    end
  end

  @doc """
  Search for person by name across all Czech legal sources.

  Returns the resolved matches with the sources that did not answer: the Commercial Register,
  ISIR, court cases and executors are each searched by the name.

  ## Examples

      Domain.search_person("Jan Novák")
      #=> {:ok, %{
      #=>   matches: [%{name: "jan novák", role: "debtor", sources: %{...}, confidence: 0.4}],
      #=>   sources_not_checked: [:court_cases, :executors],
      #=>   source_errors: %{court_cases: :not_implemented, executors: :not_implemented}
      #=> }}
  """
  @spec search_person(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def search_person(name, opts \\ []) when is_binary(name) do
    Logger.info("Searching person: #{name}")

    case person_result(run_searches(@name_searches, name, opts)) do
      {:ok, _result} = ok ->
        ok

      {:error, reason} = error ->
        Logger.error("Failed to search person #{name}: #{inspect(reason)}")
        error
    end
  end

  @doc false
  # Builds the `search_person/2` answer from each source's search result (GitLab #2123).
  # Public for offline tests.
  @spec person_result(searched()) :: {:ok, map()} | {:error, term()}
  def person_result(searched) when is_map(searched) do
    {answered, failed} = split_answers(searched)

    if answered == %{} do
      {:error, {:no_source_answered, failed}}
    else
      # resolve_person_entities/1 always returns {:ok, entities}.
      {:ok, matches} = EntityResolver.resolve_person_entities(answered)

      {:ok, %{matches: matches, sources_not_checked: not_checked(failed), source_errors: failed}}
    end
  end

  @doc """
  Get comprehensive company profile from Commercial Register with enrichment.

  Includes basic company data plus related proceedings, cases, and executions.

  The Commercial Register and ISIR are required: if either fails, the profile fails with
  `{:error, {:source_failed, source, reason}}`. If the Commercial Register answers without a
  record, no company has the IČO and the profile fails with `{:error, {:not_in_register, ico}}`
  (GitLab #2123): an empty answer used to build a profile with no name that scored as an
  active company with no proceedings. The court-cases and enforcement sources are
  optional (GitLab #2105): their adapters answer `{:error, :not_implemented}`, and a failure of
  either no longer fails the profile for every IČO. The profile is built from the sources that
  answered; a source that did not is listed in `:sources_not_checked` with its reason in
  `:source_errors`, its entry under `:legal_proceedings` is `nil` (never `[]`, which would read
  as "none found"), and `:risk_assessment` carries the same `:not_checked` list, a `nil`
  score and the level `:unassessed` (GitLab #2123).

  ## Examples

      Domain.get_company_profile("12345678")
      #=> {:ok, %{
      #=>   basic_info: %{...},
      #=>   legal_proceedings: %{insolvency: [...], court_cases: nil, executions: nil},
      #=>   risk_assessment: %{score: nil, level: :unassessed, score_floor: 0.4,
      #=>                      level_floor: :medium, not_checked: [:court_cases, :executors]},
      #=>   sources_not_checked: [:court_cases, :executors],
      #=>   source_errors: %{court_cases: :not_implemented, executors: :not_implemented},
      #=>   timeline: [...]
      #=> }}
  """
  @spec get_company_profile(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_company_profile(ico, opts \\ []) when is_binary(ico) do
    Logger.info("Building comprehensive profile for IČO: #{ico}")
    modules = source_modules(opts)
    optional = optional_source_specs(modules)

    with {:ok, commercial} <- required(:commercial_register, modules, :search_by_ico, ico),
         :ok <- in_register(commercial, ico),
         {:ok, isir_results} <- required(:isir, modules, :search, ico),
         {:ok, profile} <- build_profile(ico, commercial, isir_results, optional) do
      {:ok, profile}
    else
      {:error, reason} = error ->
        Logger.error("Failed to build profile for IČO #{ico}: #{inspect(reason)}")
        error
    end
  end

  @doc false
  # Queries the optional court-cases and enforcement sources for `ico` and builds the profile
  # from what answered (GitLab #2105). Split from `get_company_profile/2` so the degraded
  # path runs without the two required network sources. `optional_sources` is
  # `[{source, module, profile_key}]`; tests pass modules that answer. Public for offline
  # tests.
  @spec build_profile(String.t(), term(), term(), [{atom(), module(), atom()}]) ::
          {:ok, map()} | {:error, term()}
  def build_profile(
        ico,
        commercial,
        isir_results,
        optional_sources \\ optional_source_specs(@default_sources)
      )
      when is_binary(ico) do
    searched =
      Map.new(optional_sources, fn {source, module, _key} -> {source, module.search(ico)} end)

    {answered, failed} = split_answers(searched)

    Enum.each(failed, fn {source, reason} ->
      Logger.warning("#{source} not checked for IČO #{ico}: #{inspect(reason)}")
    end)

    # An unread source is absent from the data and listed: the profile builder and the risk
    # assessment leave it out of the proceedings and the score.
    source_data =
      %{commercial_register: commercial, isir: isir_results}
      |> Map.merge(answered)
      |> Map.put(:not_checked, not_checked(failed))

    with {:ok, profile} <- ProfileBuilder.build_comprehensive_profile(source_data) do
      {:ok, Map.put(profile, :source_errors, failed)}
    end
  end

  @doc """
  Calculate legal risk score for company based on all available data.

  Risk score ranges from 0.0 (no risk) to 1.0 (maximum risk).

  ## Risk Factors

  - Active insolvency proceedings: +0.4
  - An ISIR proceeding in a state that is not recognised: +0.4, review required
  - Past insolvency: +0.2
  - Court cases (civil): +0.1 per case
  - Active executions: +0.3
  - Past executions: +0.1
  - Company status (inactive): +0.2; a status that is not recognised: review required

  ## Examples

      Domain.calculate_risk("12345678")
      #=> {:ok, %{
      #=>   score: nil,
      #=>   level: :unassessed,
      #=>   score_floor: 0.2,
      #=>   level_floor: :low,
      #=>   factors: [{:past_insolvency, 0.2}, {:active_status, 0.0}],
      #=>   not_checked: [:court_cases, :executors],
      #=>   review_required: true
      #=> }}

  The assessment is the profile's (`get_company_profile/2`): a court-cases or enforcement
  source that could not be read contributes no factor, is listed in `:not_checked`, and makes
  the score `nil` and the level `:unassessed`, never a low-risk level (GitLab #2123).
  """
  @spec calculate_risk(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def calculate_risk(ico, opts \\ []) when is_binary(ico) do
    Logger.info("Calculating risk for IČO: #{ico}")

    # The profile's own assessment: it was calculated from the source data, which the built
    # profile no longer carries under the keys `RiskAssessment.calculate/1` reads (scoring the
    # profile again gave `:minimal` for every IČO and dropped `:not_checked`, GitLab #2105).
    case get_company_profile(ico, opts) do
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
  `nil` in the result, listed in `:sources_not_checked` and given its reason in
  `:source_errors` (GitLab #2105, #2123); it used to be `[]`, which reads as "searched,
  nothing found". Only the sources that answered are correlated. Unlike the other searches it
  answers `{:ok, _}` even when no source answered: `:correlated` is then `[]` and every source
  is listed in `:sources_not_checked`, so check that list before reading `:correlated`.

  ## Examples

      Domain.search_all("ACME s.r.o.")
      #=> {:ok, %{
      #=>   commercial_register: [...],
      #=>   isir: [...],
      #=>   court_cases: nil,
      #=>   executors: nil,
      #=>   correlated: [...],
      #=>   sources_not_checked: [:court_cases, :executors],
      #=>   source_errors: %{court_cases: :not_implemented, executors: :not_implemented}
      #=> }}
  """
  @spec search_all(String.t(), keyword()) :: {:ok, map()}
  def search_all(query, opts \\ []) when is_binary(query) do
    Logger.info("Searching all sources for: #{query}")

    search_results(run_searches(@query_searches, query, opts))
  end

  @doc false
  # Builds the `search_all/2` answer from each source's search result (GitLab #2105). No lib
  # module calls `search_all/2`; its documented shape is the contract. Public for offline
  # tests.
  @spec search_results(searched()) :: {:ok, map()}
  def search_results(searched) when is_map(searched) do
    {answered, failed} = split_answers(searched)

    # correlate_all/1 always returns {:ok, correlated}, no error case
    {:ok, correlated} = Correlation.correlate_all(answered)

    results =
      searched
      |> Map.new(fn {source, _result} -> {source, Map.get(answered, source)} end)
      |> Map.put(:correlated, correlated)
      |> Map.put(:sources_not_checked, not_checked(failed))
      |> Map.put(:source_errors, failed)

    {:ok, results}
  end

  @doc """
  Get health status of all Czech legal sources.

  Returns map with health status for each source.

  ## Examples

      Domain.health_check()
      #=> %{
      #=>   commercial_register: :ok,
      #=>   isir: :ok,
      #=>   court_cases: {:error, :not_implemented},
      #=>   executors: {:error, :not_implemented}
      #=> }
  """
  @spec health_check() :: %{atom() => :ok | {:error, term()}}
  def health_check do
    %{
      commercial_register: CommercialRegister.health_check(),
      isir: Isir.health_check(),
      court_cases: CourtCases.health_check(),
      executors: Executors.health_check()
    }
  end

  # ===== PRIVATE FUNCTIONS =====

  # A key that names no source would be ignored, and the caller would hit the live adapter
  # it meant to replace.
  defp source_modules(opts) do
    overrides = Map.new(Keyword.get(opts, :sources, %{}))

    case Map.keys(overrides) -- Map.keys(@default_sources) do
      [] -> Map.merge(@default_sources, overrides)
      unknown -> raise ArgumentError, "unknown sources: #{inspect(unknown)}"
    end
  end

  defp optional_source_specs(modules) do
    [
      {:court_cases, Map.fetch!(modules, :court_cases), :court_cases},
      {:executors, Map.fetch!(modules, :executors), :executions}
    ]
  end

  defp run_searches(plan, term, opts) do
    modules = source_modules(opts)

    Map.new(plan, fn {source, function} ->
      {source, search(Map.fetch!(modules, source), function, term)}
    end)
  end

  defp search(module, :search, term), do: module.search(term)
  defp search(module, :search_by_ico, term), do: module.search_by_ico(term)
  defp search(module, :search_by_name, term), do: module.search_by_name(term)

  defp required(source, modules, function, ico) do
    case split_answers(%{source => search(Map.fetch!(modules, source), function, ico)}) do
      {%{^source => data}, _failed} -> {:ok, data}
      {_answered, %{^source => reason}} -> {:error, {:source_failed, source, reason}}
    end
  end

  defp in_register(commercial, ico) when commercial in [nil, [], %{}],
    do: {:error, {:not_in_register, ico}}

  defp in_register(_commercial, _ico), do: :ok

  # Splits the search results into `{answered, failed}`: the data of each source that
  # answered, and the reason of each that did not. A result that is neither `{:ok, _}` nor
  # `{:error, _}` is a failure, never an answer.
  defp split_answers(searched) do
    Enum.reduce(searched, {%{}, %{}}, fn
      {source, {:ok, data}}, {answered, failed} ->
        {Map.put(answered, source, data), failed}

      {source, {:error, reason}}, {answered, failed} ->
        {answered, Map.put(failed, source, reason)}

      {source, other}, {answered, failed} ->
        {answered, Map.put(failed, source, {:unexpected_result, other})}
    end)
  end

  defp not_checked(failed), do: failed |> Map.keys() |> Enum.sort()
end
