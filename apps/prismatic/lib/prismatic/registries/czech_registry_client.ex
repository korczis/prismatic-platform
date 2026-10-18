defmodule Prismatic.Registries.CzechRegistryClient do
  @moduledoc """
  Unified client for all Czech registry systems.

  Reads:
  - ARES (Business Registry)
  - Justice.cz: the public register (or.justice.cz) in `comprehensive_search/2`
    and `search_business/1`; court decisions (InfoSoud) in `search_person/1`
  - ISIR (Insolvency Registry)
  - ČÚZK (Property/Land Registry): not publicly searchable, so always reported
    as not read (see `Prismatic.Registries.CuzkClient`)

  This module coordinates searches across these registries.

  ## Removed in #2094

    * The `:additional` entry of `comprehensive_search/1` and everything
      behind it: guessed professional-chamber lookups (cak.cz, lkcr.cz,
      cka.cz, ckait.cz, with invented `/search` parameters), guessed endpoints
      on eight city websites, and a VAT lookup that sent a bare `"CZ"` for a
      name query. The bundle was `status: :success` whatever happened, every
      failed lookup became `%{status: :not_found, data: []}`, and nothing read
      it: the summary, `mix prismatic.registry.search` and
      `czech_registries_live.ex` read only the four main registries. A
      VAT or chamber lookup has to come back as its own registry, read from a
      verified source, before it is shown.

  ## Removed in #2093

    * `get_entity_report/2` and `check_legal_status/1`, with their helpers.
      Their content came from placeholders (`merge_business_info/2 -> %{}`,
      `calculate_overall_risk_level/1 -> :medium`, `calculate_risk_score/1 ->
      5.0`, `check_business_violations/1` and others).
    * `summary.risk_level` of `comprehensive_search/1`: computed from four
      functions that returned `false`, so it was `:low` for every query.
    * `summary.confidence_score`: `count_successful_searches/1` returned `0`,
      so it was `0.0` for every query.
    * `:risk_indicators` of `search_person/1`: four functions returning `:low`.

  The summary now carries `:registries_answered` and `:registries_failed`
  instead; no risk level is stated because nothing computes one.

  ## Changed in #2094

    * `search_person/1` asks ISIR for the person with the first name and the
      surname in their own form fields
      (`JusticeClient.search_person_insolvency_page/1`). The whole name used to
      go into the surname field, which matches nobody, so every person lookup
      answered a stated zero for a query ISIR was never asked.
    * ISIR returns at most 50 debtors per request. `search_person/1` adds
      `:insolvency_stated_count` and `:insolvency_truncated` (both `nil` when
      ISIR could not be read), and the `:isir` entry of
      `comprehensive_search/1` carries `:stated_count` and `:truncated` when it
      succeeded, so a list ISIR cut off is not read as complete.
    * `comprehensive_search/2` and `search_person/2` run each registry in its
      own unlinked task. `Task.async/1` linked them to the caller, so one
      registry that crashed killed the caller before the `rescue` (which never
      sees an exit) could run, and one that hung past the timeout discarded
      the answers of the others. A crashed registry is now `%{status: :error,
      reason: {:registry_crashed, summary}}` and a slow one `%{status: :error,
      reason: :timeout}` (in `search_person/2`, an entry of `errors` with that
      reason); the others keep what they read.
    * `comprehensive_search/2` takes `:registries` (a subset of
      `[:ares, :justice, :isir, :cuzk]`) and `:timeout`; the result and
      `summary.registries_searched` cover the selected registries only.

  Caller audit (2026-10-08). `git grep -E` does not honour `\\b` — a pattern
  written with it matches nothing and reads as "no reader" — so use `-w`:

      git grep -nwE 'get_entity_report|check_legal_status' -- .
      git grep -nwE 'risk_indicators' -- apps e2e-playwright ':!apps/prismatic/test'

  The first finds only an unrelated private `check_legal_status/1` in
  `prismatic_cer/vetting.ex`. The second has many hits, all of them other
  modules' own `risk_indicators` data; none is fed by `search_person/1`. This
  module's results are read by `prismatic_web/…/live/czech_registries_live.ex`
  (`summary.registries_searched`, `summary.total_matches`),
  `prismatic/investigations/person_investigation.ex` (the `search_person/1`
  result as a whole) and `mix prismatic.registry.search`; what they read is
  pinned in `test/prismatic/registries/consumer_contract_test.exs`.
  """

  require Logger

  @main_registries [:ares, :justice, :isir, :cuzk]
  @default_timeout 60_000
  @person_timeout 45_000

  alias Prismatic.Registries.AresClient
  alias Prismatic.Registries.CuzkClient
  alias Prismatic.Registries.JusticeClient

  @typedoc "One of the registries `comprehensive_search/2` reads."
  @type registry :: :ares | :justice | :isir | :cuzk

  @doc """
  Search the main Czech registries for `query`, each in parallel.

  The result has one entry per selected registry, keyed `:ares`, `:justice`
  (the public register), `:isir` and `:cuzk`, plus `:summary`. Each entry is
  `%{status: :success, data: [...], source: registry}` or
  `%{status: :error, reason: reason, source: registry}`; a registry that
  crashed or did not answer in time is an error, never an empty list.

  ## Options

    * `:registries` - the registries to read, a non-empty subset of
      `[:ares, :justice, :isir, :cuzk]` (default: all four). Anything else is
      `{:error, {:invalid_registries, given}}` before any request is made.
    * `:timeout` - milliseconds every registry gets (default: 60_000).

  ## Example (live registry call, not a doctest)

      CzechRegistryClient.comprehensive_search("REDACTED HOLDING", registries: [:ares, :justice])
      #=> {:ok, %{ares: %{status: :success, data: [...]},
      #=>         justice: %{status: :success, data: [...]},
      #=>         summary: %{registries_searched: 2, ...}}}
  """
  @spec comprehensive_search(String.t(), [{:registries, [registry()]} | {:timeout, timeout()}]) ::
          {:ok, map()} | {:error, term()}
  def comprehensive_search(query, opts \\ []) when is_binary(query) and is_list(opts) do
    selected = Keyword.get(opts, :registries, @main_registries)
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    with {:ok, registries} <- selected_registries(selected),
         {:ok, results} <- search_registries(registries, query, timeout) do
      {:ok, Map.put(results, :summary, generate_summary(results, registries, query))}
    end
  end

  # Kept in @main_registries order so the summary lists them the same way
  # whatever order the caller named them in.
  defp selected_registries([_ | _] = registries) do
    case Enum.reject(registries, &(&1 in @main_registries)) do
      [] -> {:ok, Enum.filter(@main_registries, &(&1 in registries))}
      _unknown -> {:error, {:invalid_registries, registries}}
    end
  end

  defp selected_registries(registries), do: {:error, {:invalid_registries, registries}}

  defp search_registries(registries, query, timeout) do
    Logger.info("Comprehensive Czech registry search: #{inspect(registries)}")

    jobs =
      Enum.map(registries, fn registry ->
        {registry, fn -> search_registry(registry, query) end}
      end)

    with {:ok, outcomes} <- run_isolated(jobs, timeout) do
      {:ok,
       Map.new(outcomes, fn {registry, outcome} ->
         {registry, registry_entry(registry, outcome)}
       end)}
    end
  end

  defp registry_entry(_registry, {:ok, result}), do: result

  defp registry_entry(registry, {:crashed, summary}) do
    %{status: :error, reason: {:registry_crashed, summary}, source: registry}
  end

  defp registry_entry(registry, :timeout),
    do: %{status: :error, reason: :timeout, source: registry}

  # Runs each `{key, fun}` in its own unlinked task under a supervisor owned by
  # this call, so neither a crash nor a timeout in one of them reaches the
  # caller or the others. Returns `{key, {:ok, result} | {:crashed, summary} |
  # :timeout}` in the order of `jobs`. The supervisor is started here rather
  # than taken from the application, because `mix prismatic.registry.search`
  # runs without the application tree.
  defp run_isolated(jobs, timeout) do
    case Task.Supervisor.start_link() do
      {:ok, supervisor} ->
        try do
          {:ok, collect_isolated(supervisor, jobs, timeout)}
        after
          # Unlinked first, so a caller that traps exits gets no stray
          # {:EXIT, supervisor, :normal} message from the stop.
          Process.unlink(supervisor)
          Supervisor.stop(supervisor)
        end

      {:error, reason} ->
        {:error, {:search_failed, reason}}
    end
  end

  defp collect_isolated(supervisor, jobs, timeout) do
    jobs
    |> Enum.map(fn {_key, fun} -> Task.Supervisor.async_nolink(supervisor, fun) end)
    |> Task.yield_many(timeout)
    |> Enum.zip_with(jobs, fn {task, outcome}, {key, _fun} ->
      {key, settle(key, task, outcome)}
    end)
  end

  defp settle(_key, _task, {:ok, result}), do: {:ok, result}
  defp settle(key, _task, {:exit, reason}), do: crashed(key, reason)

  defp settle(key, task, nil) do
    case Task.shutdown(task, :brutal_kill) do
      {:ok, result} ->
        {:ok, result}

      {:exit, reason} ->
        crashed(key, reason)

      nil ->
        Logger.error("#{key} did not answer in time; reported as not read")
        :timeout
    end
  end

  defp crashed(key, reason) do
    summary = crash_summary(reason)
    Logger.error("#{key} search crashed (#{summary}); reported as not read")
    {:crashed, summary}
  end

  # The summary is logged, returned and shown in the LiveView, so it names
  # the kind of failure only. An exception message or an exit term can carry
  # the query, and a person search's query is a name: personal data.
  defp crash_summary({%{__exception__: true} = exception, _stacktrace}),
    do: inspect(exception.__struct__)

  defp crash_summary(reason) when is_atom(reason), do: inspect(reason)
  defp crash_summary({reason, _detail}) when is_atom(reason), do: inspect(reason)
  defp crash_summary(_reason), do: "unexpected exit"

  defp search_registry(:ares, query), do: search_ares(query)
  defp search_registry(:justice, query), do: search_justice(query)
  defp search_registry(:isir, query), do: search_isir(query)
  defp search_registry(:cuzk, query), do: search_cuzk(query)

  @doc """
  Search specifically for business entities.
  """
  @spec search_business(term()) :: term()
  def search_business(business_name) when is_binary(business_name) do
    Logger.info("Searching for business: #{business_name}")

    with {:ok, ares_results} <- AresClient.search_by_name(business_name),
         {:ok, justice_results} <- JusticeClient.search_commercial_register(business_name) do
      consolidated = consolidate_business_results(ares_results, justice_results, business_name)
      {:ok, consolidated}
    else
      {:error, reason} ->
        Logger.error("Business search failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Search the registries for a person, each in parallel.

  Every source runs in its own unlinked task (see `comprehensive_search/2`):
  a source that crashed is listed in `errors` as `{:registry_crashed,
  summary}`, one that did not answer within `:timeout` milliseconds (default
  45_000) as `:timeout`, and the other sources keep what they read.
  """
  @spec search_person(String.t(), [{:timeout, timeout()}]) :: {:ok, map()} | {:error, term()}
  def search_person(person_name, opts \\ []) when is_binary(person_name) and is_list(opts) do
    # The person's name is personal data and is not logged.
    Logger.debug("Searching for person")

    jobs = [
      ares: fn -> search_person_ares(person_name) end,
      justice: fn -> search_person_justice(person_name) end,
      isir: fn -> search_person_isir(person_name) end,
      cuzk: fn -> search_person_cuzk(person_name) end
    ]

    with {:ok, outcomes} <- run_isolated(jobs, Keyword.get(opts, :timeout, @person_timeout)) do
      results =
        Enum.map(outcomes, fn {source, outcome} -> person_source_result(source, outcome) end)

      {:ok, consolidate_person_results(results, person_name)}
    end
  end

  defp person_source_result(_source, {:ok, result}), do: result

  defp person_source_result(source, {:crashed, summary}),
    do: {:error, source, {:registry_crashed, summary}}

  defp person_source_result(source, :timeout), do: {:error, source, :timeout}

  @doc """
  Search property records.
  """
  @spec search_property(term()) :: term()
  def search_property(address_or_owner) when is_binary(address_or_owner) do
    Logger.info("Searching property records for: #{address_or_owner}")

    # Try both address and owner searches
    with {:ok, by_address} <- search_property_by_address(address_or_owner),
         {:ok, by_owner} <- search_property_by_owner(address_or_owner) do
      consolidated = consolidate_property_results(by_address, by_owner)
      {:ok, consolidated}
    else
      {:error, reason} ->
        Logger.error("Property search failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # Private functions for individual registry searches

  defp search_ares(query) do
    case AresClient.search_by_name(query) do
      {:ok, results} -> %{status: :success, data: results, source: :ares}
      {:error, reason} -> %{status: :error, reason: reason, source: :ares}
    end
  end

  defp search_justice(query) do
    case JusticeClient.search_commercial_register(query) do
      {:ok, results} -> %{status: :success, data: results, source: :justice}
      {:error, reason} -> %{status: :error, reason: reason, source: :justice}
    end
  end

  defp search_isir(query) do
    case search_insolvency_registry(query) do
      {:ok, page} ->
        %{
          status: :success,
          data: page.entries,
          stated_count: page.stated_count,
          truncated: page.truncated,
          source: :isir
        }

      {:error, reason} ->
        %{status: :error, reason: reason, source: :isir}
    end
  end

  # ČÚZK has no public owner search: CuzkClient.search_by_owner/1 answers
  # {:error, :not_publicly_searchable} without a request, so ČÚZK is always
  # reported as not read. A success clause here could never match.
  defp search_cuzk(query) do
    {:error, reason} = CuzkClient.search_by_owner(query)
    %{status: :error, reason: reason, source: :cuzk}
  end

  # ISIR (Insolvency Registry) Implementation
  #
  # Delegates to JusticeClient.search_insolvency_page/1 instead of duplicating a
  # second, independently-broken ISIR client here. Historically this module
  # had its own copy hitting "https://isir.justice.cz/isir/public/search.do"
  # (a 500 on the real server) while JusticeClient hit a different, also-wrong
  # "https://isir.justice.cz/public/search.do" (a 404) -- two divergent wrong
  # URLs for the same lookup. JusticeClient now hits the
  # real, verified ISIR search endpoint
  # (https://isir.justice.cz/isir/ueu/vysledek_lustrace.do), so this module
  # reuses that single implementation. The page form, not the bare list, so
  # the callers can say when ISIR found more debtors than it returned.
  defp search_insolvency_registry(query) do
    query |> JusticeClient.search_insolvency_page() |> tag_isir_entries()
  end

  defp tag_isir_entries({:ok, page}) do
    {:ok, %{page | entries: Enum.map(page.entries, &Map.put(&1, :registry, "ISIR"))}}
  end

  defp tag_isir_entries({:error, reason}), do: {:error, reason}

  # Person-specific searches

  # NOTE: these return {:ok, results} | {:error, source, reason} (rather than
  # silently collapsing an error into an empty list) so that
  # consolidate_person_results/2 can tell "we checked and found nothing"
  # apart from "the underlying registry call failed" -- see the `errors` /
  # `sources_failed` fields on the consolidated result.
  defp search_person_ares(name) do
    case AresClient.search_by_person(name) do
      {:ok, results} -> {:ok, results}
      {:error, reason} -> {:error, :ares, reason}
    end
  end

  defp search_person_justice(name) do
    case JusticeClient.search_court_decisions(name) do
      {:ok, results} -> {:ok, results}
      {:error, reason} -> {:error, :justice, reason}
    end
  end

  # A person is looked up by first name and surname in their own ISIR fields;
  # search_insolvency_registry/1 would put the whole name in the surname field.
  defp search_person_isir(name) do
    case name |> JusticeClient.search_person_insolvency_page() |> tag_isir_entries() do
      {:ok, page} -> {:ok, page}
      {:error, reason} -> {:error, :isir, reason}
    end
  end

  # Always a source failure; see search_cuzk/1.
  defp search_person_cuzk(name) do
    {:error, reason} = CuzkClient.search_by_owner(name)
    {:error, :cuzk, reason}
  end

  # Property-specific searches

  defp search_property_by_address(address) do
    parts = String.split(address, [",", " "], trim: true)

    case parts do
      [street | rest] ->
        city = Enum.find(rest, &(String.length(&1) > 2))
        CuzkClient.search_by_address(street, city || "Brno")

      _ ->
        {:error, :invalid_address}
    end
  end

  defp search_property_by_owner(owner) do
    CuzkClient.search_by_owner(owner)
  end

  # Consolidation and reporting functions

  defp consolidate_business_results(ares_results, justice_results, business_name) do
    %{
      search_term: business_name,
      ares_matches: ares_results,
      justice_matches: justice_results,
      consolidated_entities: merge_business_entities(ares_results, justice_results),
      search_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp consolidate_person_results(results, person_name) do
    [ares, justice, isir, cuzk] = results

    {business_connections, ares_error} = unwrap_person_search_result(ares)
    {court_records, justice_error} = unwrap_person_search_result(justice)
    {isir_page, isir_error} = unwrap_isir_page(isir)
    {property_ownership, cuzk_error} = unwrap_person_search_result(cuzk)

    errors = Enum.reject([ares_error, justice_error, isir_error, cuzk_error], &is_nil/1)

    %{
      search_term: person_name,
      business_connections: business_connections,
      court_records: court_records,
      insolvency_records: isir_page.entries,
      # How many debtors ISIR stated and whether `insolvency_records` holds
      # only the first page of them; both nil when ISIR could not be read.
      insolvency_stated_count: isir_page.stated_count,
      insolvency_truncated: isir_page.truncated,
      property_ownership: property_ownership,
      # Explicit failure surfacing: an empty list above means "checked, no
      # matches" ONLY when the corresponding source is absent from `errors`.
      # If a source appears here, that field is empty because the lookup
      # itself failed, not because nothing was found -- callers must not
      # treat an errored source as a clean negative result.
      errors: errors,
      sources_failed: Enum.map(errors, & &1.source),
      search_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp unwrap_person_search_result({:ok, results}), do: {results, nil}

  defp unwrap_person_search_result({:error, source, reason}) do
    {[], %{source: source, reason: reason}}
  end

  defp unwrap_isir_page({:ok, page}), do: {page, nil}

  defp unwrap_isir_page({:error, source, reason}) do
    {%{entries: [], stated_count: nil, truncated: nil}, %{source: source, reason: reason}}
  end

  defp consolidate_property_results(by_address, by_owner) do
    %{
      address_search: by_address,
      owner_search: by_owner,
      consolidated_properties: merge_property_results(by_address, by_owner),
      search_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  # `registries` is what the caller selected: a registry left out was not
  # searched and is neither answered nor failed.
  defp generate_summary(results, registries, query) do
    %{
      search_query: query,
      registries_searched: length(registries),
      # Which registries answered and which did not. No risk level is
      # stated: nothing in this module computes one.
      registries_answered: registries_with_status(results, registries, :success),
      registries_failed: registries_with_status(results, registries, :error),
      total_matches: count_total_matches(results, registries),
      key_findings: extract_key_findings(results),
      search_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp merge_business_entities(ares_results, justice_results) do
    # Merge business entities from different sources by IČO
    ares_by_ico = Map.new(ares_results, fn entity -> {entity.ico, entity} end)

    Enum.map(justice_results, fn justice_entity ->
      case Map.get(ares_by_ico, justice_entity.ico) do
        nil -> %{source: :justice_only, data: justice_entity}
        ares_entity -> %{source: :both, ares: ares_entity, justice: justice_entity}
      end
    end)
  end

  defp merge_property_results(by_address, by_owner) do
    # Merge property results, avoiding duplicates
    by_address_ids = MapSet.new(by_address, & &1.parcel_number)

    additional_from_owner =
      by_owner
      |> Enum.reject(fn prop -> MapSet.member?(by_address_ids, prop.parcel_number) end)

    by_address ++ additional_from_owner
  end

  defp registries_with_status(results, registries, status) do
    for registry <- registries,
        match?(%{status: ^status}, Map.get(results, registry)),
        do: registry
  end

  # Matches in the selected registries that answered.
  defp count_total_matches(results, registries) do
    for registry <- registries,
        %{status: :success, data: data} when is_list(data) <- [Map.get(results, registry)],
        reduce: 0 do
      total -> total + length(data)
    end
  end

  # One line per registry that answered with at least one match.
  defp extract_key_findings(results) do
    labels = [
      ares: "Business registrations found in ARES",
      justice: "Subjects found in the public register",
      isir: "Insolvency records found",
      cuzk: "Property ownership found"
    ]

    for {registry, label} <- labels,
        %{status: :success, data: [_ | _] = data} = entry <- [Map.get(results, registry)] do
      "#{label} (#{finding_count(entry, length(data))})"
    end
  end

  # ISIR cuts its list at 50 debtors; the finding says so instead of reading
  # as a complete count.
  defp finding_count(%{truncated: true, stated_count: stated}, returned) when is_integer(stated),
    do: "#{returned} returned of #{stated} stated; incomplete"

  defp finding_count(%{truncated: true}, returned), do: "#{returned} returned; incomplete"
  defp finding_count(_entry, returned), do: "#{returned}"
end
