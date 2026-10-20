defmodule Prismatic.Registries.JusticeClient do
  @moduledoc """
  Client for accessing Czech Justice.cz registry systems.

  Provides access to:
  - Commercial Register (Obchodní rejstřík)
  - Insolvency Register (Insolvenční rejstřík)
  - Court decisions and proceedings (InfoSoud): not implemented, see
    `search_court_decisions/1`
  - Criminal records (public portions)
  - Association and foundation registers

  ## Removed in #2093

  `get_commercial_details/1` no longer returns `:authorized_persons` and
  `:court_entries`, and a `search_commercial_register/1` entry is now built
  from the real result row (`:name`, `:ico`, `:court`, `:file_number`,
  `:registration_date`, `:address`, `:status`, `:struck_off`, `:subjekt_id`,
  `:detail_url`).

  Why: both functions requested endpoints and matched selectors that do not
  exist on or.justice.cz (`.authorized-persons tr`, `.court-entries tr`,
  `table.result-table tr`), so those keys were always `[]` and a search always
  returned `{:ok, []}`. The current extract has no such sections.

  Caller audit (2026-10-08). Note that `git grep -E` does not honour `\\b`
  (it matches nothing and so reads as "no reader"); use `-w`:

      git grep -nwE 'authorized_persons|court_entries' -- apps e2e-playwright ':!apps/prismatic/test'

  Hits: `ares_client.ex` and `prismatic_web/lib/mix/tasks/prismatic.osint.czech.business.ex`,
  each building its own `:authorized_persons` key; none reads this module's
  result. The readers of this module's commercial results are
  `prismatic_web/lib/prismatic_web/live/czech_registries_live.ex` (`:name`,
  `:ico`), `prismatic/osint/real_intelligence_sources.ex` (`[:basic_info, :name]`),
  `CzechRegistryClient` (`:ico`) and `mix prismatic.registry.search`; all are
  pinned in `test/prismatic/registries/consumer_contract_test.exs`.

  ## ISIR request spacing

  Every ISIR request this module sends, retries included, first takes a slot
  of one shared source in `Prismatic.OSINT.CzechLegal.Clients.RateLimiter`
  (`await_isir_slot/0`), so ISIR requests go at least `isir_rate_limit_ms`
  apart across every process of the VM: the due diligence pipeline
  (`Prismatic.MA.DataCollector`), `CzechRegistryClient`,
  `Prismatic.OSINT.CzechLegal.Clients.ISIR` (whose searches go through this
  module and whose detail request takes its slot here too) and everything else
  that calls the `search_*insolvency*` functions or `get_insolvency_details/1`.
  Before GitLab #2115 only `Clients.ISIR` spaced its requests, and only
  against each other; the rest were sent together.

      config :prismatic, Prismatic.Registries.JusticeClient,
        isir_rate_limit_ms: 2_000

  The default is 2 s. Without the limiter process an ISIR function returns
  `{:error, :rate_limiter_not_started}` (or
  `{:error, {:rate_limiter_unavailable, reason}}`) and sends nothing: an
  unspaced request is never the fallback. A transient
  failure (what Req's `retry: :transient` retried: 408, 429, 500, 502, 503,
  504, a timeout, a refused or closed connection) is retried at most twice by
  this module, not by Req, so that each retry waits for a slot of its own
  (after the server's `Retry-After`, if a 429 or 503 carries one). When the
  limiter refuses a retry its slot, the failure in hand is the answer.
  `[:prismatic, :osint, :justice, :request]` is emitted once per ISIR request
  sent, with the attempt number in its metadata (`:attempt`, from 1).
  """

  require Logger
  alias Prismatic.OSINT.CzechLegal.Clients.CommercialRegister
  alias Prismatic.OSINT.CzechLegal.Clients.RateLimiter
  alias Prismatic.Registries.ReqOptions

  @insolvency_url "https://isir.justice.cz"
  @isir_rows_at_once 50
  @isir_rows Integer.to_string(@isir_rows_at_once)
  # The one limiter source every ISIR request of this module reserves from.
  @isir_source {__MODULE__, :isir}
  @default_isir_rate_limit_ms 2_000
  @isir_max_retries 2

  @typedoc "Why an ISIR request was not sent: the limiter could not give it a slot."
  @type isir_slot_error :: :rate_limiter_not_started | {:rate_limiter_unavailable, term()}

  @doc """
  Search the public register (or.justice.cz) by subject name.

  Delegates to `Prismatic.OSINT.CzechLegal.Clients.CommercialRegister`, the
  one client whose parser is built against the live result markup. The search
  matches the beginning of every word of the name and includes struck-off
  subjects.

  `{:ok, []}` means the register answered and listed nothing. A register that
  could not be read is `{:error, reason}`.

  ## Example (live registry call, not a doctest)

      JusticeClient.search_commercial_register("REDACTED HOLDING")
      #=> {:ok, [%{ico: "27927822", name: "REDACTED HOLDING, SE",
      #=>          court: "Městský soud v Praze", subjekt_id: "329650", ...}]}
  """
  @spec search_commercial_register(String.t()) :: {:ok, [map()]} | {:error, term()}
  def search_commercial_register(query) when is_binary(query) do
    Logger.info("Searching commercial register for: #{query}")

    with_commercial_telemetry("/ias/ui/rejstrik-$firma", fn ->
      with {:ok, hits} <- CommercialRegister.search_by_name(query, mode: :word_prefix) do
        {:ok, Enum.map(hits, &commercial_entry/1)}
      end
    end)
  end

  @doc """
  Get the current public-register extract of a subject by IČO.

  Looks the IČO up to obtain the register's `subjektId`, then reads the
  current extract. Fields the extract does not carry are `nil` or `[]`.

    * `{:error, :not_found}` — the register answered and lists no subject
      with this IČO.
    * `{:error, :no_current_extract}` — the subject is struck off; the
      register only offers its full (historical) extract.
    * any other `{:error, reason}` — the register could not be read.
  """
  @spec get_commercial_details(String.t()) :: {:ok, map()} | {:error, term()}
  def get_commercial_details(ico) when is_binary(ico) do
    Logger.info("Fetching commercial register details for IČO: #{ico}")

    with_commercial_telemetry("/ias/ui/rejstrik-firma.vysledky", fn ->
      with {:ok, hit} <- commercial_hit(ico),
           {:ok, extract} <- CommercialRegister.get_company_details(hit.subjekt_id) do
        {:ok, commercial_details(hit, extract)}
      end
    end)
  end

  @doc """
  Search insolvency register by debtor/company name or IČO.

  Hits ISIR's real public "lustrace" search form (confirmed via live
  investigation of `https://isir.justice.cz/isir/common/index.do`'s search
  form on 2026-07-29). The previously configured paths
  (`/public/search.do`, and a second divergent copy in
  `CzechRegistryClient` at `/isir/public/search.do`) both 404/500 on the
  real server and never existed.

  Two behaviors of the real endpoint that matter for correctness:

    * It requires an explicit `aktualnost` (case-status scope) parameter.
      Without it, the endpoint silently returns zero results for every
      query — it does NOT default to "all cases" server-side despite the
      form's radio button appearing pre-checked in a browser. Omitting it
      would look exactly like a legitimate "no debtor found" answer, so we
      always send it explicitly.
    * An overly broad query (e.g. a bare common surname) is rejected with
      "Zadaný dotaz je příliš obecný..." ("query too broad") rather than a
      result list. We surface that as `{:error, :query_too_broad}` instead
      of quietly returning `{:ok, []}`, since the two are not the same
      thing (one means "not searched", the other means "searched, no
      match").
    * A real result page always states "POČET NALEZENÝCH DLUŽNÍKŮ <n>",
      also for zero. `{:ok, []}` is returned only for a page that states
      zero. A 200 page without that statement, a result cell that does not
      have the real layout, or a count that disagrees with the entries read
      is `{:error, {:unexpected_page, reason}}`.

  A name query goes into ISIR's "Příjmení/název" field whole, which is right
  for a company name. For a natural person use
  `search_person_insolvency_page/1`: a full name in the surname field matches
  no debtor.

  This function returns the entries as a bare list and drops the
  `truncated` / `stated_count` marker of `search_insolvency_page/1`, so it
  cannot tell a complete list from the first #{@isir_rows_at_once} of more. No
  caller under `lib/` uses it (#2094); a caller that reports "these are the
  proceedings" must use the page form.

  ## Example (live registry call, not a doctest)

      JusticeClient.search_insolvency("25083325")
      #=> {:ok, [%{case_number: "MSPH 95 INS 12575 / 2022",
      #=>          debtor: "Sberbank CZ, a.s. v likvidaci", ...}]}
  """
  @spec search_insolvency(String.t()) :: {:ok, [map()]} | {:error, term()}
  def search_insolvency(query) when is_binary(query) do
    with {:ok, page} <- search_insolvency_page(query), do: {:ok, page.entries}
  end

  @typedoc """
  One ISIR result page: the debtors listed, the count the page states, and
  whether the register found more debtors than one request returns.
  """
  @type insolvency_page :: %{
          entries: [map()],
          stated_count: non_neg_integer(),
          truncated: boolean()
        }

  @typedoc """
  A person search answer: an `insolvency_page()`, and for a full name the
  `{first_name, surname}` queries that were sent.
  """
  @type person_insolvency_page :: %{
          required(:entries) => [map()],
          required(:stated_count) => non_neg_integer(),
          required(:truncated) => boolean(),
          optional(:queries) => [{String.t() | nil, String.t()}]
        }

  @doc """
  Search the insolvency register and say whether the list is complete.

  Same query and errors as `search_insolvency/1`. Returns
  `%{entries: entries, stated_count: n, truncated: boolean}`. Each entry has
  `:case_number`, `:court`, `:debtor`, `:ico`, `:birth_info`, `:address`,
  `:status` (ISIR's wording), `:detail_url` and `:case_closed` (`true` /
  `false` from the register's own closed-case marking, `nil` if absent). ISIR returns at
  most #{@isir_rows_at_once} debtors per request; when it states more,
  `truncated` is `true` and `entries` holds only the first
  #{@isir_rows_at_once}. `search_insolvency/1` returns the same entries as a
  bare list and cannot show this, so a caller that reports "these are the
  proceedings" must use this function.
  """
  @spec search_insolvency_page(String.t()) :: {:ok, insolvency_page()} | {:error, term()}
  def search_insolvency_page(query) when is_binary(query) do
    # No query text in the log: a name query may be a natural person's name.
    if Regex.match?(~r/^\d{8}$/, query) do
      Logger.debug("ISIR search by IČ")
      fetch_insolvency_page(%{"ic" => query})
    else
      Logger.debug("ISIR search by name")
      fetch_insolvency_page(%{"nazev_osoby" => query})
    end
  end

  @doc """
  Search the insolvency register for a natural person.

  ISIR's search form has separate fields for the surname ("Příjmení/název",
  `nazev_osoby`) and the first name ("Jméno fyzické osoby", `jmeno_osoby`);
  field names read from the public form on 2026-10-18. A full name sent as
  the surname matches no debtor, which reads exactly like a clean answer.

  Accepts `{first_name, surname}` (`first_name` may be `nil`), searched as
  given, or a full name. A full name is turned into one or two queries by
  `person_name_candidates/1`: with three or more words the surname may be the
  last word or the last two (Czech compound surnames such as "Nováková
  Svobodová"), and guessing one would answer a stated zero for the other. Both
  are searched and the results merged: entries are deduplicated (by detail
  link, else by case number and debtor), `stated_count` is the sum of both
  stated counts less the duplicates removed, `truncated` is `true` if either
  answer was cut, and `:queries` lists each `{first_name, surname}` sent. If
  either query fails the whole search is that error: half an answer is not a
  clean one.

  Returns what `search_insolvency_page/1` returns (plus `:queries` for a
  full name); `{:error, :invalid_person_name}` when no surname remains.

  ## Example (live registry call, not a doctest)

      JusticeClient.search_person_insolvency_page("Martin Pavlík")
      # sends nazev_osoby=Pavlík&jmeno_osoby=Martin
  """
  @spec search_person_insolvency_page(String.t() | {String.t() | nil, String.t()}) ::
          {:ok, person_insolvency_page()} | {:error, term()}
  def search_person_insolvency_page({first_name, surname})
      when (is_binary(first_name) or is_nil(first_name)) and is_binary(surname) do
    surname = String.trim(surname)
    first_name = first_name && String.trim(first_name)

    cond do
      surname == "" ->
        {:error, :invalid_person_name}

      first_name in [nil, ""] ->
        # A natural person's name is personal data: never logged.
        Logger.debug("ISIR person search (surname only)")
        fetch_insolvency_page(%{"nazev_osoby" => surname})

      true ->
        Logger.debug("ISIR person search")
        fetch_insolvency_page(%{"nazev_osoby" => surname, "jmeno_osoby" => first_name})
    end
  end

  def search_person_insolvency_page(full_name) when is_binary(full_name) do
    candidates = person_name_candidates(full_name)

    candidates
    |> Enum.reduce_while([], fn candidate, pages ->
      case search_person_insolvency_page(candidate) do
        {:ok, page} -> {:cont, [page | pages]}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
    |> case do
      {:error, reason} -> {:error, reason}
      pages -> {:ok, pages |> Enum.reverse() |> merge_pages() |> Map.put(:queries, candidates)}
    end
  end

  @doc """
  The `{first_name, surname}` queries a full name needs in ISIR.

  One query from `split_person_name/1` for one or two words. For three or
  more words a second query takes the last two words as the surname, because
  Czech compound surnames ("Jana Nováková Svobodová") are common and ISIR
  matches the surname field literally. Titles and suffixes ending in a full
  stop (`Ing.`, `Jr.`, `ml.`) are already dropped by the split.

  ## Examples

      iex> Prismatic.Registries.JusticeClient.person_name_candidates("Martin Pavlík")
      [{"Martin", "Pavlík"}]

      iex> Prismatic.Registries.JusticeClient.person_name_candidates("Jana Nováková Svobodová")
      [{"Jana Nováková", "Svobodová"}, {"Jana", "Nováková Svobodová"}]

      iex> Prismatic.Registries.JusticeClient.person_name_candidates("John Smith Jr.")
      [{"John", "Smith"}]
  """
  @spec person_name_candidates(String.t()) :: [{String.t() | nil, String.t()}]
  def person_name_candidates(full_name) when is_binary(full_name) do
    case split_person_name(full_name) do
      {first, surname} when is_binary(first) ->
        case String.split(first) do
          [_, _ | _] = first_words ->
            {rest, [last_given]} = Enum.split(first_words, -1)
            [{first, surname}, {Enum.join(rest, " "), last_given <> " " <> surname}]

          _ ->
            [{first, surname}]
        end

      single ->
        [single]
    end
  end

  @doc """
  Splits a person's full name into `{first_name, surname}` for ISIR.

  The surname is the last word and the first name everything before it; a
  single word is a surname with no first name. Academic titles are dropped
  because ISIR matches the name fields literally and a title in either of
  them matches nobody: every word ending in a full stop (`Ing.`, `Ph.D.`) and
  everything after the first comma (`, MBA`).

  ## Examples

      iex> Prismatic.Registries.JusticeClient.split_person_name("Martin Pavlík")
      {"Martin", "Pavlík"}

      iex> Prismatic.Registries.JusticeClient.split_person_name("Ing. Jan Josef Novák, Ph.D.")
      {"Jan Josef", "Novák"}

      iex> Prismatic.Registries.JusticeClient.split_person_name("Dvořák")
      {nil, "Dvořák"}
  """
  @spec split_person_name(String.t()) :: {String.t() | nil, String.t()}
  def split_person_name(full_name) when is_binary(full_name) do
    words =
      full_name
      |> String.split(",", parts: 2)
      |> hd()
      |> String.split()
      |> Enum.reject(&String.ends_with?(&1, "."))

    case Enum.split(words, -1) do
      {[], [surname]} -> {nil, surname}
      {first_names, [surname]} -> {Enum.join(first_names, " "), surname}
      {[], []} -> {nil, ""}
    end
  end

  @doc """
  Get detailed insolvency case information.
  """
  @spec get_insolvency_details(term()) :: {:ok, term()} | {:error, term()}
  def get_insolvency_details(case_id) when is_binary(case_id) do
    Logger.info("Fetching insolvency details for case: #{case_id}")

    case make_insolvency_request("/isir/ueu/evidence_upadcu_detail.do", %{"id" => case_id}) do
      {:ok, html} ->
        parse_insolvency_details(html)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Waits for the next ISIR request slot; see "ISIR request spacing" above.

  Every ISIR request of this module calls it first.
  `Prismatic.OSINT.CzechLegal.Clients.ISIR` calls it before the one ISIR
  request it sends itself, so that request is spaced with the rest. Returns
  `:ok` when the request may go; on an error the caller must not send it.

  The slot comes from `Prismatic.OSINT.CzechLegal.Clients.RateLimiter.reserve/2`.
  Tests replace that function with the `:isir_reserve` key of this module's
  configuration, a function of `(source, interval_ms)` with the same results.
  """
  @spec await_isir_slot() :: :ok | {:error, isir_slot_error()}
  def await_isir_slot do
    config = Application.get_env(:prismatic, __MODULE__, [])
    reserve = Keyword.get(config, :isir_reserve, &RateLimiter.reserve/2)
    interval_ms = Keyword.get(config, :isir_rate_limit_ms, @default_isir_rate_limit_ms)

    with {:ok, wait_ms} <- reserve.(@isir_source, interval_ms) do
      wait(wait_ms)
    end
  end

  defp wait(0), do: :ok

  # Suspends only the calling process; no message is sent or awaited.
  defp wait(wait_ms) when is_integer(wait_ms) and wait_ms > 0 do
    receive do
    after
      wait_ms -> :ok
    end
  end

  @doc """
  Court proceedings (InfoSoud) by person or company name: **not implemented**.

  Returns `{:error, :not_implemented}` at once and makes no request.

  This function used to GET `https://infosoud.justice.cz/InfoSoud/public/search.do`
  with the name. Captured on 2026-10-18 (`test/fixtures/infosoud/README.md`), that
  endpoint answers `301 Moved Permanently` to `https://infosoud.gov.cz/InfoSoud`; `Req`
  followed it and received `200` with an 18,235-byte Angular application shell
  (`<app-root></app-root>`, no table, no row). The `div.result-item` selector matched
  nothing on it, so every query came back `{:ok, []}`: "no court records" for a source
  that was never read (GitLab #2124). InfoSoud looks a proceeding up by court plus case
  number (spisová značka) and has no search by party name, so this query cannot be
  answered by it at all.

  `{:error, :not_implemented}` is a source failure, not a clean result:
  `CzechRegistryClient.search_person/2` lists `:justice` in `errors` and
  `sources_failed`, and `mix prismatic.registry.search --type person` prints the
  source as NOT CHECKED. See `Prismatic.OSINT.CzechLegal.Clients.CourtCases` for the
  same finding on the other InfoSoud client.

      iex> Prismatic.Registries.JusticeClient.search_court_decisions("Jan Novák")
      {:error, :not_implemented}
  """
  @spec search_court_decisions(String.t()) :: {:error, :not_implemented}
  def search_court_decisions(query) when is_binary(query) do
    # The query is often a person's name: personal data, not logged.
    Logger.debug("InfoSoud has no party-name search; no request sent")
    {:error, :not_implemented}
  end

  @doc """
  Get criminal records extract (public portion only).
  """
  @spec get_criminal_records(term()) :: {:ok, term()} | {:error, term()}
  def get_criminal_records(person_data) when is_map(person_data) do
    Logger.info("Requesting criminal records extract")

    # Note: This would typically require official authorization
    # Only public portions of criminal records are accessible
    {:error, :requires_authorization}
  end

  # Private functions for Commercial Register

  defp commercial_hit(ico) do
    case CommercialRegister.search_by_ico(ico) do
      {:ok, []} ->
        {:error, :not_found}

      {:ok, hits} ->
        case Enum.find(hits, & &1.has_current_extract) do
          nil -> {:error, :no_current_extract}
          hit -> {:ok, hit}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp commercial_entry(hit) do
    %{
      name: hit.company_name,
      ico: hit.ico,
      court: hit.registration_court,
      file_number: hit.file_number,
      registration_date: hit.registration_date,
      address: hit.registered_office,
      status: hit.subject_state,
      struck_off: hit.struck_off,
      subjekt_id: hit.subjekt_id,
      detail_url: hit.extract_url || hit.full_extract_url
    }
  end

  defp commercial_details(hit, extract) do
    %{
      # Same top-level keys as a `search_commercial_register/1` entry, so a
      # caller listing either kind (the registries LiveView does) reads one shape.
      name: extract.company_name,
      ico: extract.ico,
      subjekt_id: hit.subjekt_id,
      basic_info: %{
        name: extract.company_name,
        ico: extract.ico,
        address: extract.registered_office,
        legal_form: extract.legal_form,
        registration_date: extract.registration_date
      },
      court_registration: %{
        court_name: extract.registration_court,
        file_mark: extract.file_number,
        registration_date: extract.registration_date
      },
      statutory_representatives: body_members(extract.statutory_body),
      supervisory_board: body_members(extract.supervisory_board),
      acting: extract.statutory_body && extract.statutory_body.acting,
      shareholders: extract.shareholders,
      business_activities: extract.business_activities,
      share_capital:
        extract.share_capital &&
          %{amount: extract.share_capital, currency: extract.share_capital_currency},
      share_capital_text: extract.share_capital_text,
      source_url: extract.source_url,
      fetched_at: extract.fetched_at
    }
  end

  defp body_members(nil), do: []

  defp body_members(%{members: members}) do
    Enum.map(members, fn member ->
      %{
        name: member.name || member.text,
        function: member.role,
        from_date: member.since,
        birth_date: member.birth_date
      }
    end)
  end

  defp with_commercial_telemetry(endpoint, fun) do
    start_time = System.monotonic_time(:millisecond)
    result = fun.()
    duration_ms = System.monotonic_time(:millisecond) - start_time

    :telemetry.execute(
      [:prismatic, :osint, :justice, :request],
      %{count: 1, duration_ms: duration_ms},
      %{
        source: :commercial_register,
        endpoint: endpoint,
        query_type: :commercial,
        status: extract_status(result),
        success: match?({:ok, _}, result)
      }
    )

    result
  end

  # Private functions for Insolvency Register

  # Merges the answers to several person queries (see
  # search_person_insolvency_page/1). A debtor found by two queries is one
  # debtor, so it is listed once and taken off the summed stated count.
  defp merge_pages([page]), do: page

  defp merge_pages(pages) do
    all = Enum.flat_map(pages, & &1.entries)
    entries = Enum.uniq_by(all, &entry_identity/1)

    %{
      entries: entries,
      stated_count:
        Enum.sum(Enum.map(pages, & &1.stated_count)) - (length(all) - length(entries)),
      truncated: Enum.any?(pages, & &1.truncated)
    }
  end

  defp entry_identity(%{detail_url: url}) when is_binary(url), do: url
  defp entry_identity(entry), do: {entry.case_number, entry.debtor}

  # Every lustrace search carries the case-status scope explicitly (without it
  # ISIR answers zero for everything, see search_insolvency/1) and the page
  # size the truncation check in check_insolvency_entries/2 counts against.
  defp fetch_insolvency_page(criteria) do
    params =
      Map.merge(criteria, %{"aktualnost" => "AKTUALNI_I_UKONCENA", "rowsAtOnce" => @isir_rows})

    with {:ok, html} <- make_insolvency_request("/isir/ueu/vysledek_lustrace.do", params) do
      parse_insolvency_results(html)
    end
  end

  # Every attempt, the first and each retry, waits for an ISIR slot of its own
  # (GitLab #2115), so this module retries itself instead of leaving it to
  # Req, whose retries would go out without one. The retry policy is the one
  # Req's `retry: :transient` applied before (see transient?/1), with at most
  # @isir_max_retries retries; `retry: false` from ReqOptions (the tests) still
  # turns retries off.
  defp make_insolvency_request(endpoint, params) do
    url = @insolvency_url <> endpoint

    options =
      ReqOptions.merge(
        url: url,
        params: params,
        headers: [
          {"Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"},
          {"User-Agent", "Mozilla/5.0 (compatible; PrismaticWeb/1.0; OSINT Research)"},
          {"Accept-Language", "cs,en;q=0.9"}
        ],
        receive_timeout: 30_000,
        retry: :transient,
        max_retries: @isir_max_retries
      )

    retries =
      if Keyword.get(options, :retry) == false,
        do: 0,
        else: Keyword.get(options, :max_retries, @isir_max_retries)

    with :ok <- await_isir_slot() do
      send_insolvency_request(endpoint, Keyword.put(options, :retry, false), 1, retries)
    end
  end

  # One attempt, in the slot the caller has just waited for. A transient
  # failure is retried in the next slot; when the limiter refuses that slot the
  # failure in hand is the answer, as it is once the retries are used up.
  defp send_insolvency_request(endpoint, options, attempt, retries_left) do
    start_time = System.monotonic_time(:millisecond)
    response = Req.get(options)

    result =
      case response do
        {:ok, %{status: 200, body: body}} ->
          {:ok, body}

        {:ok, %{status: status}} ->
          Logger.error("Insolvency register error: status=#{status}")
          {:error, {:api_error, status}}

        {:error, reason} ->
          Logger.error("Insolvency register request failed: #{inspect(reason)}")
          {:error, {:request_failed, reason}}
      end

    # One event per request sent, retries included.
    duration_ms = System.monotonic_time(:millisecond) - start_time

    :telemetry.execute(
      [:prismatic, :osint, :justice, :request],
      %{count: 1, duration_ms: duration_ms},
      %{
        source: :isir,
        endpoint: endpoint,
        query_type: :insolvency,
        status: extract_status(result),
        success: match?({:ok, _}, result),
        attempt: attempt
      }
    )

    with true <- retries_left > 0 and transient?(response),
         :ok <- wait(retry_after_ms(response)),
         :ok <- await_retry_slot() do
      send_insolvency_request(endpoint, options, attempt + 1, retries_left - 1)
    else
      _no_retry -> result
    end
  end

  # A Retry-After on a 429 or 503 is waited out before the retry asks for its
  # slot, as Req's retry did.
  defp retry_after_ms({:ok, %Req.Response{status: status} = response}) when status in [429, 503],
    do: Req.Response.get_retry_after(response) || 0

  defp retry_after_ms(_response), do: 0

  defp await_retry_slot do
    case await_isir_slot() do
      :ok ->
        :ok

      {:error, reason} = refused ->
        Logger.warning("ISIR retry not sent, no request slot: #{inspect(reason)}")
        refused
    end
  end

  # What Req's `retry: :transient` retries (Req 0.6, mix.lock): the same statuses and
  # transport errors.
  defp transient?({:ok, %Req.Response{status: status}}),
    do: status in [408, 429, 500, 502, 503, 504]

  defp transient?({:error, %Req.TransportError{reason: reason}}),
    do: reason in [:timeout, :econnrefused, :closed]

  defp transient?({:error, %Req.HTTPError{protocol: :http2, reason: reason}})
       when reason in [:unprocessed, :pool_not_available],
       do: true

  defp transient?({:error, _exception}), do: false

  # Real ISIR "lustrace" search-result markup (verified live 2026-07-29) is
  # nothing like the `table.result tr` / plain `<td>` cells this parser used
  # to assume (that shape never existed on the real server, so this always
  # returned `{:ok, []}` even for queries with real matches). Each result is
  # a `<td class="underLined">` containing several `<table class="vysledekLustrace">`
  # blocks: a header (index + detail link), a "Spisová značka" (case
  # number + court) block, a person/IČ/birth-info/address block, and a
  # "Stav řízení" (status) block. See `parse_insolvency_entry/1`.
  # Positive evidence or an error. The real result page always states
  # "POČET NALEZENÝCH DLUŽNÍKŮ <n>" above the list (also for n = 0), so:
  #
  #   * no such statement -> the page is not a result list -> error;
  #   * a result cell that does not have the real layout -> error (it used to
  #     be dropped silently, which turned a debtor into "none found");
  #   * the number of entries read must equal the stated count, or the page
  #     size when the register found more than one page holds.
  #
  # An empty `entries` list is returned only for a page that states zero.
  defp parse_insolvency_results(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        if query_too_broad?(document) do
          {:error, :query_too_broad}
        else
          with {:ok, stated} <- stated_debtor_count(document) do
            check_insolvency_entries(extract_insolvency_entries(document), stated)
          end
        end

      {:error, reason} ->
        {:error, {:parse_error, reason}}
    end
  end

  # ISIR rejects overly broad queries (e.g. a bare common surname) with
  # "Zadaný dotaz je příliš obecný..." instead of a result list. That must
  # not be reported as "no debtor found" -- see search_insolvency/1 doc.
  defp query_too_broad?(document) do
    document
    |> Floki.text()
    |> String.contains?("příliš obecný")
  end

  defp stated_debtor_count(document) do
    text = document |> Floki.text(sep: " ") |> String.replace(~r/\s+/u, " ")

    case Regex.run(~r/POČET NALEZENÝCH DLUŽNÍKŮ (\d+)/u, text) do
      [_, count] -> {:ok, String.to_integer(count)}
      nil -> {:error, {:unexpected_page, :no_result_count}}
    end
  end

  defp check_insolvency_entries(entries, stated) do
    expected = min(stated, @isir_rows_at_once)

    cond do
      Enum.any?(entries, &is_nil/1) ->
        {:error, {:unexpected_page, :unreadable_result}}

      length(entries) != expected ->
        {:error,
         {:unexpected_page, {:result_count_mismatch, stated: stated, parsed: length(entries)}}}

      stated > @isir_rows_at_once ->
        Logger.warning(
          "ISIR found #{stated} debtors and returned the first #{@isir_rows_at_once}; " <>
            "the list is incomplete"
        )

        {:ok, %{entries: entries, stated_count: stated, truncated: true}}

      true ->
        {:ok, %{entries: entries, stated_count: stated, truncated: false}}
    end
  end

  defp extract_insolvency_entries(document) do
    document
    |> Floki.find("td.underLined")
    |> Enum.filter(fn td -> Floki.find(td, "table.vysledekLustrace") != [] end)
    |> Enum.map(&parse_insolvency_entry/1)
  end

  defp parse_insolvency_entry(entry) do
    case Floki.find(entry, "table") do
      [header_table, spisova_table | rest] ->
        {case_number, court} = parse_spisova_znacka(spisova_table)
        fields = extract_labeled_isir_fields(rest)

        %{
          case_number: case_number,
          court: court,
          debtor: Map.get(fields, "Jméno/název"),
          ico: Map.get(fields, "IČ"),
          birth_info: Map.get(fields, "Rodné číslo / Datum nar."),
          address: Map.get(fields, "Sídlo společnosti") || Map.get(fields, "Bydliště"),
          status: Map.get(fields, "Stav řízení"),
          case_closed: case_closed(spisova_table),
          detail_url: extract_isir_result_detail_url(header_table)
        }

      _ ->
        nil
    end
  end

  # The "Spisová značka" (case number) table nests the case number span
  # and, inside a following <i>/<b>, the court name span. ISIR uses two
  # different span classes depending on case status -- `vysledekLustrace`
  # for active cases (e.g. "Prohlášený konkurs"), `skoncenyVysledekLustrace`
  # for closed ones (e.g. "Odškrtnutá - skončená věc") -- both confirmed via
  # live queries, so both must be matched.
  defp parse_spisova_znacka(table) do
    case Floki.find(table, "span.vysledekLustrace, span.skoncenyVysledekLustrace") do
      [case_span, court_span | _] ->
        {collapse_whitespace(case_span), collapse_whitespace(court_span)}

      [case_span] ->
        {collapse_whitespace(case_span), nil}

      [] ->
        {nil, nil}
    end
  end

  # The register's own marking of a closed case is the span class above:
  # `true` for `skoncenyVysledekLustrace`, `false` for `vysledekLustrace`
  # only, `nil` when the block carries neither (state not shown).
  defp case_closed(table) do
    cond do
      Floki.find(table, "span.skoncenyVysledekLustrace") != [] -> true
      Floki.find(table, "span.vysledekLustrace") != [] -> false
      true -> nil
    end
  end

  # Builds a "label" => "value" map from a set of `<table>`s whose rows are
  # `<th>label:</th><td>value</td>` pairs (used for the person/IČ/address
  # and status blocks).
  defp extract_labeled_isir_fields(tables) do
    tables
    |> Floki.find("tr")
    |> Enum.reduce(%{}, fn row, acc ->
      with [th | _] <- Floki.find(row, "th"),
           [td | _] <- Floki.find(row, "td") do
        label = th |> Floki.text() |> String.trim() |> String.trim_trailing(":")
        Map.put(acc, label, collapse_whitespace(td))
      else
        _ -> acc
      end
    end)
  end

  defp extract_isir_result_detail_url(header_table) do
    header_table
    |> Floki.find("a[href^='evidence_upadcu_detail.do']")
    |> Floki.attribute("href")
    |> List.first()
    |> case do
      nil -> nil
      href -> @insolvency_url <> "/isir/ueu/" <> href
    end
  end

  # Collapses the newline/indentation-heavy whitespace inside ISIR's HTML
  # (e.g. a case number rendered across several lines) into single spaces.
  defp collapse_whitespace(element) do
    element
    |> Floki.text()
    |> String.split()
    |> Enum.join(" ")
    |> case do
      "" -> nil
      text -> text
    end
  end

  defp parse_insolvency_details(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        details = %{
          case_info: extract_case_info(document),
          debtor_info: extract_debtor_info(document),
          creditors: extract_creditors(document),
          proceedings_history: extract_proceedings_history(document),
          assets: extract_assets(document),
          administrator: extract_administrator(document)
        }

        {:ok, details}

      {:error, reason} ->
        {:error, {:parse_error, reason}}
    end
  end

  # Utility parsing functions

  # Extract HTTP status code from result tuple for telemetry
  defp extract_status({:ok, _}), do: 200
  defp extract_status({:error, {:api_error, status}}), do: status
  defp extract_status({:error, {:request_failed, _}}), do: 0
  defp extract_status({:error, {:http_error, status}}), do: status
  defp extract_status({:error, {:transport_error, _}}), do: 0
  defp extract_status(_), do: nil

  defp extract_text(element) do
    element
    |> Floki.text()
    |> String.trim()
  end

  # Insolvency parsing functions

  defp extract_case_info(document) do
    %{
      case_number: extract_case_number_detail(document),
      court: extract_court_detail(document),
      date_filed: extract_date_filed(document),
      status: extract_case_status(document)
    }
  end

  defp extract_debtor_info(document) do
    %{
      name: extract_debtor_name(document),
      ico: extract_debtor_ico(document),
      address: extract_debtor_address(document),
      type: extract_debtor_type(document)
    }
  end

  defp extract_creditors(document) do
    document
    |> Floki.find(".creditors tr")
    |> Enum.drop(1)
    |> Enum.map(&parse_creditor_entry/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_creditor_entry(row) do
    cells = Floki.find(row, "td")

    case cells do
      [name_cell, amount_cell, type_cell | _] ->
        %{
          name: extract_text(name_cell),
          amount: extract_text(amount_cell),
          type: extract_text(type_cell)
        }

      _ ->
        nil
    end
  end

  defp extract_proceedings_history(document) do
    document
    |> Floki.find(".proceedings-history tr")
    |> Enum.drop(1)
    |> Enum.map(&parse_proceedings_entry/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_proceedings_entry(row) do
    cells = Floki.find(row, "td")

    case cells do
      [date_cell, event_cell, description_cell | _] ->
        %{
          date: extract_text(date_cell),
          event: extract_text(event_cell),
          description: extract_text(description_cell)
        }

      _ ->
        nil
    end
  end

  defp extract_assets(document) do
    document
    |> Floki.find(".assets tr")
    |> Enum.drop(1)
    |> Enum.map(&parse_asset_entry/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_asset_entry(row) do
    cells = Floki.find(row, "td")

    case cells do
      [description_cell, value_cell, status_cell | _] ->
        %{
          description: extract_text(description_cell),
          value: extract_text(value_cell),
          status: extract_text(status_cell)
        }

      _ ->
        nil
    end
  end

  defp extract_administrator(document) do
    %{
      name: extract_administrator_name(document),
      address: extract_administrator_address(document),
      phone: extract_administrator_phone(document),
      email: extract_administrator_email(document)
    }
  end

  # Extract case number from insolvency detail page
  # Implemented with multiple fallback selectors for robust parsing
  #
  # Implementation Strategy:
  # 1. Try common Czech legal system patterns (Spisová značka)
  # 2. Fallback to pattern matching on text content (INS prefix)
  # 3. Defensive nil handling for missing data
  #
  # Selector Priority (highest to lowest):
  # - Semantic selectors (data-field attributes) - most reliable
  # - Common Czech legal patterns (th/td combinations)
  # - Text content patterns (INS case number format)
  #
  # NOTE: HTML structure varies across justice.cz subdomains
  # This implementation provides broad compatibility with defensive fallbacks
  defp extract_case_number_detail(document) do
    selectors = [
      # Common patterns for Czech case numbers in legal documents
      "td:contains('Spisová značka:') + td",
      "th:contains('Spisová značka') + td",
      ".case-number",
      ".spisovaznacka",
      "span[data-field='case_number']",
      # Generic patterns that might contain case numbers
      # Insolvency cases often start with INS
      "td:contains('INS')",
      "*:contains('INS') + *",
      "*:text-contains('INS')"
    ]

    case extract_text_by_selectors(document, selectors) do
      nil ->
        Logger.debug("[JusticeClient] Case number not found in document")
        nil

      text ->
        # Extract case number pattern (e.g., "INS 12345/2024")
        case Regex.run(~r|INS\s+\d+/\d{4}|i, text) do
          [case_number] ->
            String.trim(case_number)

          _ ->
            # Try broader pattern for any case number format
            case Regex.run(~r|\d+\s*/\s*\d{4}|, text) do
              [case_number] -> String.trim(case_number)
              _ -> nil
            end
        end
    end
  rescue
    # ZERO:RESCUE_OK - defensive boundary around Floki/regex parsing of unpredictable external justice.cz HTML; extract_text_by_selectors already guards known Floki failures internally, this is a last-resort net
    e ->
      Logger.warning("[JusticeClient] Error extracting case number: #{inspect(e)}")
      nil
  end

  # Extract court name from insolvency detail page
  # Implemented with multiple fallback selectors for robust parsing
  defp extract_court_detail(document) do
    selectors = [
      # Common patterns for Czech court names
      "td:contains('Soud:') + td",
      "th:contains('Soud') + td",
      "td:contains('Krajský soud')",
      "td:contains('Okresní soud')",
      ".court-name",
      ".soud",
      "span[data-field='court']",
      # Generic patterns for court identification
      "*:contains('soud')",
      "*:contains('Krajský')",
      "*:contains('Okresní')"
    ]

    case extract_text_by_selectors(document, selectors) do
      nil ->
        Logger.debug("[JusticeClient] Court name not found in document")
        nil

      text ->
        # Clean and normalize court name
        text
        |> String.trim()
        |> String.replace(~r/\s+/, " ")
        |> case do
          "" -> nil
          court_name -> court_name
        end
    end
  rescue
    # ZERO:RESCUE_OK - defensive boundary around Floki/regex parsing of unpredictable external justice.cz HTML; extract_text_by_selectors already guards known Floki failures internally, this is a last-resort net
    e ->
      Logger.warning("[JusticeClient] Error extracting court name: #{inspect(e)}")
      nil
  end

  # Helper function to extract text using multiple selector fallbacks
  defp extract_text_by_selectors(document, selectors) do
    Enum.reduce_while(selectors, nil, fn selector, _acc ->
      try do
        case Floki.find(document, selector) do
          [] ->
            {:cont, nil}

          elements ->
            text =
              elements
              |> Floki.text()
              |> String.trim()

            case text do
              "" -> {:cont, nil}
              result -> {:halt, result}
            end
        end
      rescue
        # ZERO:RESCUE_OK - Floki CSS selector matching has no documented exception contract; multi-selector fallback loop must survive any internal parser failure on untrusted external HTML
        _ -> {:cont, nil}
      end
    end)
  end

  # Extract filing date from insolvency detail page
  # Implemented with multiple fallback selectors and date parsing
  defp extract_date_filed(document) do
    selectors = [
      # Common patterns for Czech date fields
      "td:contains('Datum podání:') + td",
      "th:contains('Datum podání') + td",
      "td:contains('Podáno dne:') + td",
      "td:contains('Datum zahájení:') + td",
      ".date-filed",
      ".datum-podani",
      "span[data-field='date_filed']",
      # Generic date patterns
      "*:contains('datum')",
      "time",
      ".date"
    ]

    case extract_text_by_selectors(document, selectors) do
      nil ->
        Logger.debug("[JusticeClient] Filing date not found in document")
        nil

      text ->
        parse_czech_date(text)
    end
  rescue
    # ZERO:RESCUE_OK - defensive boundary around Floki/regex parsing of unpredictable external justice.cz HTML; extract_text_by_selectors already guards known Floki failures internally, this is a last-resort net
    e ->
      Logger.warning("[JusticeClient] Error extracting filing date: #{inspect(e)}")
      nil
  end

  # Helper function to parse Czech date formats
  defp parse_czech_date(text) do
    # Common Czech date formats: "1.1.2024", "01.01.2024", etc.
    # Try DD.MM.YYYY format first
    case Regex.run(~r/(\d{1,2})\.(\d{1,2})\.(\d{4})/, text) do
      [_, day, month, year] ->
        try do
          date =
            Date.new!(String.to_integer(year), String.to_integer(month), String.to_integer(day))

          Date.to_string(date)
        rescue
          _ in [ArgumentError] -> nil
        end

      nil ->
        # Try YYYY-MM-DD (ISO) format
        case Regex.run(~r/(\d{4})-(\d{1,2})-(\d{1,2})/, text) do
          [_, year, month, day] ->
            try do
              date =
                Date.new!(
                  String.to_integer(year),
                  String.to_integer(month),
                  String.to_integer(day)
                )

              Date.to_string(date)
            rescue
              _ in [ArgumentError] -> nil
            end

          nil ->
            # Try DD/MM/YYYY format
            case Regex.run(~r|(\d{1,2})/(\d{1,2})/(\d{4})|, text) do
              [_, day, month, year] ->
                try do
                  date =
                    Date.new!(
                      String.to_integer(year),
                      String.to_integer(month),
                      String.to_integer(day)
                    )

                  Date.to_string(date)
                rescue
                  _ in [ArgumentError] -> nil
                end

              nil ->
                nil
            end
        end
    end
  end

  # Extract case status from insolvency detail page
  # Implemented with multiple fallback selectors for Czech insolvency statuses
  defp extract_case_status(document) do
    selectors = [
      # Common patterns for Czech case status
      "td:contains('Stav řízení:') + td",
      "th:contains('Stav') + td",
      "td:contains('Status:') + td",
      "td:contains('Fáze řízení:') + td",
      ".case-status",
      ".stav-rizeni",
      "span[data-field='status']",
      # Generic status patterns
      "*:contains('stav')",
      "*:contains('fáze')",
      ".status"
    ]

    case extract_text_by_selectors(document, selectors) do
      nil ->
        Logger.debug("[JusticeClient] Case status not found in document")
        nil

      text ->
        normalize_case_status(text)
    end
  rescue
    # ZERO:RESCUE_OK - defensive boundary around Floki/regex parsing of unpredictable external justice.cz HTML; extract_text_by_selectors already guards known Floki failures internally, this is a last-resort net
    e ->
      Logger.warning("[JusticeClient] Error extracting case status: #{inspect(e)}")
      nil
  end

  # Helper function to normalize Czech insolvency case statuses
  defp normalize_case_status(text) do
    cleaned = text |> String.trim() |> String.downcase()

    cond do
      String.contains?(cleaned, ["zahájeno", "zahájen"]) -> "zahájeno"
      String.contains?(cleaned, ["ukončeno", "ukončen", "skončeno"]) -> "ukončeno"
      String.contains?(cleaned, ["oddlužení", "oddlužen"]) -> "oddlužení"
      String.contains?(cleaned, ["konkurs", "konkurz"]) -> "konkurs"
      String.contains?(cleaned, ["reorganizace"]) -> "reorganizace"
      String.contains?(cleaned, ["vyřízeno", "vyřízen"]) -> "vyřízeno"
      String.contains?(cleaned, ["zamítnuto", "zamítnut"]) -> "zamítnuto"
      String.contains?(cleaned, ["pozastaveno", "pozastaven"]) -> "pozastaveno"
      # Return original if no known pattern
      true -> text |> String.trim()
    end
  end

  # Extract debtor name from insolvency detail page
  # Implemented with multiple fallback selectors for Czech debtor names
  defp extract_debtor_name(document) do
    selectors = [
      # Common patterns for Czech debtor names
      "td:contains('Dlužník:') + td",
      "th:contains('Dlužník') + td",
      "td:contains('Jméno dlužníka:') + td",
      "td:contains('Název:') + td",
      "td:contains('Firma:') + td",
      ".debtor-name",
      ".dluznik",
      ".firma",
      "span[data-field='debtor_name']",
      # Generic name patterns
      "*:contains('dlužník')",
      "*:contains('název')",
      ".name"
    ]

    case extract_text_by_selectors(document, selectors) do
      nil ->
        Logger.debug("[JusticeClient] Debtor name not found in document")
        nil

      text ->
        normalize_debtor_name(text)
    end
  rescue
    # ZERO:RESCUE_OK - defensive boundary around Floki/regex parsing of unpredictable external justice.cz HTML; extract_text_by_selectors already guards known Floki failures internally, this is a last-resort net
    e ->
      Logger.warning("[JusticeClient] Error extracting debtor name: #{inspect(e)}")
      nil
  end

  # Helper function to normalize and clean debtor names
  defp normalize_debtor_name(text) do
    text
    |> String.trim()
    # Normalize whitespace
    |> String.replace(~r/\s+/, " ")
    # Remove labels
    |> String.replace(~r/^(Dlužník:|Název:|Firma:)\s*/i, "")
    |> case do
      "" -> nil
      cleaned -> cleaned
    end
  end

  # Extract debtor IČO from insolvency detail page
  # Implemented with multiple fallback selectors for Czech IČO numbers
  defp extract_debtor_ico(document) do
    selectors = [
      # Common patterns for Czech IČO (company identification numbers)
      "td:contains('IČO:') + td",
      "th:contains('IČO') + td",
      "td:contains('IČ:') + td",
      "td:contains('Identifikační číslo:') + td",
      ".ico",
      ".identifikacni-cislo",
      "span[data-field='ico']",
      # Generic patterns that might contain IČO
      "*:contains('IČO')",
      "*:contains('IČ:')",
      "*:contains('identifikačn')"
    ]

    case extract_text_by_selectors(document, selectors) do
      nil ->
        Logger.debug("[JusticeClient] Debtor IČO not found in document")
        nil

      text ->
        extract_ico_from_text(text)
    end
  rescue
    # ZERO:RESCUE_OK - defensive boundary around Floki/regex parsing of unpredictable external justice.cz HTML; extract_text_by_selectors already guards known Floki failures internally, this is a last-resort net
    e ->
      Logger.warning("[JusticeClient] Error extracting debtor IČO: #{inspect(e)}")
      nil
  end

  # Helper function to extract and validate Czech IČO
  defp extract_ico_from_text(text) do
    # IČO is typically 8 digits, but can be shorter (padded with zeros)
    case Regex.run(~r/\b(\d{6,8})\b/, text) do
      [_, ico] ->
        # Pad to 8 digits if necessary and validate
        padded_ico = String.pad_leading(ico, 8, "0")

        if valid_czech_ico?(padded_ico) do
          padded_ico
        else
          # Return original if validation fails - might be valid but unusual format
          ico
        end

      _ ->
        # Try to find any sequence of digits that might be IČO
        case Regex.scan(~r/\d+/, text) do
          [] ->
            nil

          matches ->
            # Take the first match that could be an IČO (6-8 digits)
            Enum.find_value(matches, fn [digits] ->
              if String.length(digits) >= 6 && String.length(digits) <= 8 do
                String.pad_leading(digits, 8, "0")
              end
            end)
        end
    end
  end

  # Helper function to perform basic Czech IČO validation
  defp valid_czech_ico?(ico) do
    # Basic validation - IČO should be 8 digits
    String.match?(ico, ~r/^\d{8}$/)
  end

  # Extract debtor address from insolvency detail page
  # Implemented with multiple fallback selectors for Czech addresses
  defp extract_debtor_address(document) do
    selectors = [
      # Common patterns for Czech addresses
      "td:contains('Adresa:') + td",
      "th:contains('Adresa') + td",
      "td:contains('Sídlo:') + td",
      "td:contains('Bydliště:') + td",
      "td:contains('Místo podnikání:') + td",
      ".address",
      ".adresa",
      ".sidlo",
      "span[data-field='address']",
      # Generic patterns for addresses
      "*:contains('adresa')",
      "*:contains('sídlo')",
      "*:contains('bydliště')"
    ]

    case extract_text_by_selectors(document, selectors) do
      nil ->
        Logger.debug("[JusticeClient] Debtor address not found in document")
        nil

      text ->
        normalize_address(text)
    end
  rescue
    # ZERO:RESCUE_OK - defensive boundary around Floki/regex parsing of unpredictable external justice.cz HTML; extract_text_by_selectors already guards known Floki failures internally, this is a last-resort net
    e ->
      Logger.warning("[JusticeClient] Error extracting debtor address: #{inspect(e)}")
      nil
  end

  # Helper function to normalize and clean addresses
  defp normalize_address(text) do
    text
    |> String.trim()
    # Normalize whitespace
    |> String.replace(~r/\s+/, " ")
    # Remove labels
    |> String.replace(~r/^(Adresa:|Sídlo:|Bydliště:)\s*/i, "")
    |> case do
      "" ->
        nil

      address when byte_size(address) > 200 ->
        # Truncate very long addresses (likely extraction error)
        String.slice(address, 0, 200) <> "..."

      address ->
        address
    end
  end

  # Extract debtor type (person/company) from detail page
  # Implemented with multiple fallback selectors and inference logic
  defp extract_debtor_type(document) do
    selectors = [
      # Common patterns for Czech debtor type
      "td:contains('Typ dlužníka:') + td",
      "th:contains('Typ') + td",
      "td:contains('Právní forma:') + td",
      "td:contains('Osoba:') + td",
      ".debtor-type",
      ".typ-dluzniky",
      ".pravni-forma",
      "span[data-field='debtor_type']",
      # Generic patterns
      "*:contains('fyzická osoba')",
      "*:contains('právnická osoba')",
      "*:contains('podnikatel')",
      "*:contains('společnost')"
    ]

    case extract_text_by_selectors(document, selectors) do
      nil ->
        # Try to infer from other data (debtor name, IČO)
        infer_debtor_type_from_context(document)

      text ->
        normalize_debtor_type(text)
    end
  rescue
    # ZERO:RESCUE_OK - defensive boundary around Floki/regex parsing of unpredictable external justice.cz HTML; extract_text_by_selectors already guards known Floki failures internally, this is a last-resort net
    e ->
      Logger.warning("[JusticeClient] Error extracting debtor type: #{inspect(e)}")
      nil
  end

  # Helper function to normalize debtor type
  defp normalize_debtor_type(text) do
    cleaned = text |> String.trim() |> String.downcase()

    cond do
      String.contains?(cleaned, ["fyzická osoba", "fyzick", "osoba"]) ->
        "fyzická osoba"

      String.contains?(cleaned, ["právnická osoba", "právnick", "společnost"]) ->
        "právnická osoba"

      String.contains?(cleaned, ["podnikatel", "podnikání"]) ->
        "podnikatel"

      String.contains?(cleaned, ["s.r.o.", "a.s.", "k.s.", "v.o.s."]) ->
        "právnická osoba"

      # Return original if no known pattern
      true ->
        text |> String.trim()
    end
  end

  # Helper function to infer debtor type from context
  defp infer_debtor_type_from_context(document) do
    # Try to get IČO - if present, likely a company
    ico = extract_debtor_ico(document)
    name = extract_debtor_name(document)

    cond do
      ico != nil ->
        # Has IČO, likely a legal entity
        "právnická osoba"

      name != nil &&
          String.contains?(String.downcase(name), ["s.r.o.", "a.s.", "k.s.", "v.o.s.", "spol."]) ->
        # Company designation in name
        "právnická osoba"

      name != nil && String.match?(name, ~r/^[A-Z][a-z]+ [A-Z][a-z]+$/) ->
        # Looks like person name (First Last)
        "fyzická osoba"

      true ->
        Logger.debug("[JusticeClient] Could not determine debtor type from context")
        nil
    end
  end

  # Extract administrator name from insolvency detail page
  # Implemented with multiple fallback selectors for Czech insolvency administrators
  defp extract_administrator_name(document) do
    selectors = [
      # Common patterns for Czech administrator names
      "td:contains('Správce:') + td",
      "th:contains('Správce') + td",
      "td:contains('Insolvenční správce:') + td",
      "td:contains('Jméno správce:') + td",
      ".administrator-name",
      ".spravce",
      ".insolvencni-spravce",
      "span[data-field='administrator_name']",
      # Generic patterns
      "*:contains('správce')",
      "*:contains('administrátor')",
      ".admin"
    ]

    case extract_text_by_selectors(document, selectors) do
      nil ->
        Logger.debug("[JusticeClient] Administrator name not found in document")
        nil

      text ->
        normalize_administrator_name(text)
    end
  rescue
    # ZERO:RESCUE_OK - defensive boundary around Floki/regex parsing of unpredictable external justice.cz HTML; extract_text_by_selectors already guards known Floki failures internally, this is a last-resort net
    e ->
      Logger.warning("[JusticeClient] Error extracting administrator name: #{inspect(e)}")
      nil
  end

  # Helper function to normalize administrator names
  defp normalize_administrator_name(text) do
    text
    |> String.trim()
    # Normalize whitespace
    |> String.replace(~r/\s+/, " ")
    # Remove labels
    |> String.replace(~r/^(Správce:|Insolvenční správce:)\s*/i, "")
    |> case do
      "" -> nil
      name -> name
    end
  end

  # Extract administrator address from detail page
  # Implemented with multiple fallback selectors for administrator addresses
  defp extract_administrator_address(document) do
    selectors = [
      # Common patterns for Czech administrator addresses
      "td:contains('Adresa správce:') + td",
      "th:contains('Adresa správce') + td",
      "td:contains('Sídlo správce:') + td",
      ".administrator-address",
      ".adresa-spravce",
      "span[data-field='administrator_address']",
      # Generic patterns near administrator sections
      "*:contains('správce') ~ *:contains('adresa')",
      # Next sibling after administrator name
      "*:contains('správce') + * + *"
    ]

    case extract_text_by_selectors(document, selectors) do
      nil ->
        Logger.debug("[JusticeClient] Administrator address not found in document")
        nil

      text ->
        normalize_address(text)
    end
  rescue
    # ZERO:RESCUE_OK - defensive boundary around Floki/regex parsing of unpredictable external justice.cz HTML; extract_text_by_selectors already guards known Floki failures internally, this is a last-resort net
    e ->
      Logger.warning("[JusticeClient] Error extracting administrator address: #{inspect(e)}")
      nil
  end

  # Extract administrator phone from detail page
  # Implemented with multiple fallback selectors and phone number patterns
  defp extract_administrator_phone(document) do
    selectors = [
      # Common patterns for phone numbers
      "td:contains('Telefon:') + td",
      "td:contains('Tel:') + td",
      "th:contains('Telefon') + td",
      ".administrator-phone",
      ".telefon",
      "span[data-field='administrator_phone']",
      # Generic patterns for phone numbers
      "*:contains('telefon')",
      "*:contains('+420')",
      "a[href^='tel:']"
    ]

    case extract_text_by_selectors(document, selectors) do
      nil ->
        Logger.debug("[JusticeClient] Administrator phone not found in document")
        nil

      text ->
        extract_phone_number(text)
    end
  rescue
    # ZERO:RESCUE_OK - defensive boundary around Floki/regex parsing of unpredictable external justice.cz HTML; extract_text_by_selectors already guards known Floki failures internally, this is a last-resort net
    e ->
      Logger.warning("[JusticeClient] Error extracting administrator phone: #{inspect(e)}")
      nil
  end

  # Extract administrator email from detail page
  # Implemented with multiple fallback selectors and email patterns
  defp extract_administrator_email(document) do
    selectors = [
      # Common patterns for email addresses
      "td:contains('E-mail:') + td",
      "td:contains('Email:') + td",
      "th:contains('E-mail') + td",
      ".administrator-email",
      ".email",
      "span[data-field='administrator_email']",
      # Generic patterns for emails
      "*:contains('@')",
      "a[href^='mailto:']"
    ]

    case extract_text_by_selectors(document, selectors) do
      nil ->
        Logger.debug("[JusticeClient] Administrator email not found in document")
        nil

      text ->
        extract_email_address(text)
    end
  rescue
    # ZERO:RESCUE_OK - defensive boundary around Floki/regex parsing of unpredictable external justice.cz HTML; extract_text_by_selectors already guards known Floki failures internally, this is a last-resort net
    e ->
      Logger.warning("[JusticeClient] Error extracting administrator email: #{inspect(e)}")
      nil
  end

  # Helper function to extract phone numbers from text
  defp extract_phone_number(text) do
    # Czech phone number patterns
    phone_patterns = [
      # +420 XXX XXX XXX
      ~r/\+420\s*\d{3}\s*\d{3}\s*\d{3}/,
      # +420XXXXXXXXX
      ~r/\+420\d{9}/,
      # NNN NNN NNN (9-digit phone without prefix)
      ~r/\d{3}\s*\d{3}\s*\d{3}/,
      # XXXXXXXXX
      ~r/\d{9}/
    ]

    Enum.reduce_while(phone_patterns, nil, fn pattern, _acc ->
      case Regex.run(pattern, text) do
        [phone] ->
          # Clean and normalize phone number
          cleaned = phone |> String.replace(~r/\s+/, " ") |> String.trim()
          {:halt, cleaned}

        _ ->
          {:cont, nil}
      end
    end)
  end

  # Helper function to extract email addresses from text
  defp extract_email_address(text) do
    # Basic email pattern
    case Regex.run(~r/[\w\.-]+@[\w\.-]+\.\w+/, text) do
      [email] ->
        email
        |> String.trim()
        |> String.downcase()

      _ ->
        nil
    end
  end
end
