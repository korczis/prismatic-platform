defmodule Prismatic.Registries.AresClient do
  @moduledoc """
  Client for the Czech ARES v3 REST API (Administrativní registr ekonomických
  subjektů, `https://ares.gov.cz/ekonomicke-subjekty-v-be/rest`).

  Every lookup reads the ARES **base record** (`EkonomickySubjekt`,
  `GET /ekonomicke-subjekty/{ico}` or the `/ekonomicke-subjekty/vyhledat`
  search). A result map is built only from what that record carries; a key
  the record does not carry is `nil` ("not known from ARES"), never `false`
  or `[]`, so an unread value cannot pass for a measured answer.

  ## What the base record carries (GitLab #2094)

  Verified on 2026-10-18 against captured records and the live OpenAPI
  schema; the records are in `apps/prismatic/test/fixtures/ares/` (see its
  README.md).

    * `:legal_form` — `pravniForma` is a three-digit code string, mapped to
      `%{code: code, name: name}`. `name` comes from the PravniForma code list
      for the codes in `legal_form_names/0` and is `nil` for any other code.
    * `:vat_payer` — derived from `seznamRegistraci.stavZdrojeDph` (VAT payer
      register) and `stavZdrojeSkDph` (VAT group register): `true` if either
      is `AKTIVNI`, `false` if both say the subject is not (or no longer)
      registered, `nil` otherwise. A member of a VAT group has no own `dic`
      but is a VAT payer; the group's DIČ is `:vat_group_dic`.
    * `:insolvency_info` — derived from `seznamRegistraci.stavZdrojeIr`
      (insolvency register, ISIR): `has_insolvency` is `true` for `AKTIVNI`,
      `false` for `NEEXISTUJICI`, `HISTORICKY` and `ZANIKLY`, `nil` for any
      other state; `register_status` keeps the raw state so a historical
      proceeding stays visible. The base record lists no proceedings, so
      `proceedings` is `nil` — `Prismatic.Registries.JusticeClient.search_insolvency/1`
      reads ISIR itself. `:insolvency_info` is `nil` when the record has no
      ISIR state at all.
    * `:termination_date` — `datumZaniku`.
    * `:business_activities` — the CZ-NACE codes in `czNace`, without names
      (the record carries none) and without a main-activity flag (`main: nil`).
    * `:court_registration` — only the file mark, from the `dalsiUdaje` entry
      whose `datovyZdroj` is `vr`; court name and registration date are `nil`.

  `:status`, `:share_capital`, `:statutory_representatives`,
  `:authorized_persons` and `:business_premises` are always `nil`: the base
  record has none of them. Subject state, share capital and statutory bodies
  are in the VR source (`/ekonomicke-subjekty-vr/{ico}`), establishments in
  the RŽP source. This client deliberately does not issue that second
  request: a VR record is 150–520 KB per company and is mostly natural
  persons' names, birth dates and home addresses, and the same company facts
  are already read from the public register by
  `Prismatic.Registries.JusticeClient.get_commercial_details/1`.

  Before #2094 these fields were read from keys ARES v3 does not have
  (`pravniForma` as `%{"kod", "nazev"}`, `platceDph`, `insolvencniRizeni`,
  `datumZanikuCinnosti`, `stavSubjektu`, `zakladniKapital`, `registraceRES`,
  `statutarniOrgany`, `ekonomickeAktivity`, `provozovny`, `opravneneOsoby`),
  so `legal_form` was always `nil`, `vat_payer` and `has_insolvency` were
  always `false`, and the lists were always `[]`.

  ## Consumers of the nil fields (checked 2026-10-18)

  Every consumer of this client was read for the fields that became `nil`:
  `OsintOrchestrationAdapter` (`extract_activity_names/1` and `extract_main_activity/1`
  have a non-list clause), `OsintEnrichment` (nullable columns), the
  `mix prismatic.registry.search` views (print "not in the ARES record"),
  `PrismaticCer.BeneficialOwnership` (`Map.get(...) ||` fallback). No consumer reads
  `:statutory_representatives`, `:authorized_persons` or `:business_premises` from this
  client; those come from `JusticeClient`.

  ## Search pages (GitLab #2122)

  A search answers one page: `ekonomickeSubjekty` holds at most `pocet`
  subjects and `pocetCelkem` says how many matched in total. When ARES matched
  more subjects than it returned, the search is `{:partial, entities, total}`
  with `total` taken from `pocetCelkem`, never `{:ok, entities}`: the first
  page of a longer list is not the list. Captured example:
  `vyhledat_skoda_121_pocet2.json` (`pocetCelkem` 12, two subjects returned).

  The callers of `search_by_name/1` and `search_by_person/1` are
  `CzechRegistryClient`, `Prismatic.OSINT.RealIntelligenceSources` (person
  intelligence) and `PrismaticWeb.CzechRegistriesLive` (ARES tab); each
  handles the partial answer. Other users of this module call
  `get_by_ico/1` or `legal_form_names/0` only. The ARES adapters in
  `prismatic_osint_sources` and `PrismaticWeb.CzechLegal.Clients.Ares` are
  separate clients with their own search, not callers of this one.

  ## Errors

  An HTTP error, a transport failure, an undecodable body or a body that is
  not an ARES record or search result is `{:error, reason}`. A search answer
  without an integer `pocetCelkem` cannot say whether it is complete and is
  an error too. `{:ok, []}` from a search means ARES answered and nothing
  matched.
  """

  require Logger
  alias Prismatic.Registries.ReqOptions

  @public_api_url "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest"

  @typedoc "A business entity built from an ARES v3 base record."
  @type entity :: %{required(atom()) => term()}

  @typedoc """
  The answer of a name search: every match, the first page of a longer list
  with the number of matches ARES stated (`pocetCelkem`), or an error.
  """
  @type search_result ::
          {:ok, [entity()]} | {:partial, [entity()], pos_integer()} | {:error, term()}

  # Current names (validity open-ended) from the ARES PravniForma code list,
  # zdroj `res`, captured 2026-10-18 (fixtures/ares/ciselnik_pravni_forma_res.json).
  # Limited to the forms a due-diligence subject usually has; a test checks
  # every entry against the captured list so no name here is invented.
  @legal_form_names %{
    "101" => "Fyzická osoba podnikající dle živnostenského zákona",
    "107" => "Zemědělský podnikatel - fyzická osoba",
    "111" => "Veřejná obchodní společnost",
    "112" => "Společnost s ručením omezeným",
    "113" => "Společnost komanditní",
    "117" => "Nadace",
    "118" => "Nadační fond",
    "121" => "Akciová společnost",
    "141" => "Obecně prospěšná společnost",
    "145" => "Společenství vlastníků jednotek",
    "205" => "Družstvo",
    "301" => "Státní podnik",
    "325" => "Organizační složka státu",
    "331" => "Příspěvková organizace",
    "421" => "Odštěpný závod zahraniční právnické osoby",
    "706" => "Spolek",
    "711" => "Politická strana, politické hnutí",
    "801" => "Obec nebo městská část hlavního města Prahy",
    "932" => "Evropská společnost"
  }

  # Values of the StavZdroje code list (zdroj `com`) that answer "is the
  # subject currently registered in this source". BUDOUCI, POZASTAVENY and
  # LOGICKY_SMAZANY answer neither yes nor no, so they map to nil.
  @registered_states ["AKTIVNI"]
  @not_registered_states ["NEEXISTUJICI", "HISTORICKY", "ZANIKLY"]

  @doc """
  Search for business entity by name.

  Issues a `POST` with a JSON body against ARES v3's
  `/ekonomicke-subjekty/vyhledat` endpoint, matching against the
  `obchodniJmeno` (registered business name) field. This is the only
  free-text filter the real ARES REST API (v1.3.0) exposes on this
  endpoint — confirmed against the live OpenAPI schema at
  `https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/v3/api-docs`.

  At most 100 subjects are read. More matches than that are
  `{:partial, first_100, total}` (see "Search pages" in the moduledoc).

  ## Examples

      iex> AresClient.search_by_name("Padeliky Brno")
      {:ok, [%{ico: "12345678", name: "Padeliky Brno s.r.o.", ...}]}

      # 100 subjects returned of the `pocetCelkem` ARES stated
      iex> AresClient.search_by_name("Novák")
      {:partial, [%{ico: _, name: _, ...} | _], total}

      iex> AresClient.search_by_name("Nonexistent Company")
      {:ok, []}
  """
  @spec search_by_name(String.t()) :: search_result()
  def search_by_name(name) when is_binary(name) do
    Logger.info("Searching ARES for business name: #{name}")

    body = %{
      "obchodniJmeno" => name,
      "start" => 0,
      "pocet" => 100
    }

    "/ekonomicke-subjekty/vyhledat"
    |> make_post_request(body)
    |> format_search_result()
  end

  @doc """
  Get detailed business information by IČO (identification number).

  The result carries every key of `search_by_name/1` plus the detail keys;
  see the moduledoc for which of them the ARES base record can fill.

  ## Examples

      iex> AresClient.get_by_ico("12345678")
      {:ok, %{ico: "12345678", name: "Company s.r.o.", address: %{...}, ...}}
  """
  @spec get_by_ico(String.t()) :: {:ok, entity()} | {:error, term()}
  def get_by_ico(ico) when is_binary(ico) do
    Logger.info("Fetching ARES details for IČO: #{ico}")

    # ARES keys every record by the 8-digit, zero-padded IČO; a shorter one from user
    # input or an integer conversion names the same subject.
    with {:ok, record} <- ico |> String.trim() |> String.pad_leading(8, "0") |> fetch_record() do
      {:ok, format_detailed_entity(record)}
    end
  end

  @doc """
  Search for businesses registered under a person's name.

  IMPORTANT (capability caveat, verified against the live ARES v3 OpenAPI
  schema): ARES's public REST API has **no filter for an engaged/statutory
  person's name** on any economic-subject search endpoint (checked
  `/ekonomicke-subjekty/vyhledat`, `-vr`, `-res`, `-rzp`, `-ros`, all of
  which only accept `ico` and/or `obchodniJmeno`/pagination — there is an
  `AngazovanaOsobaFiltr` schema with `jmeno`/`prijmeni` fields defined, but
  it is not wired into any complex filter that public callers can use).
  This function therefore searches the same `obchodniJmeno` (registered
  business name) field as `search_by_name/1`. In practice this still finds
  real matches for self-employed sole traders (OSVČ), who are registered
  in ARES under their own name as the `obchodniJmeno` — e.g. searching
  "Jan Novák" returns any sole trader literally named "Jan Novák". It will
  **not** find companies where the person is merely a director/statutory
  representative/shareholder but the company trades under a different
  name — ARES's public API has no way to search for that linkage.

  At most 50 subjects are read; more matches than that are
  `{:partial, first_50, total}`.
  """
  @spec search_by_person(String.t()) :: search_result()
  def search_by_person(name) when is_binary(name) do
    Logger.info("Searching ARES for person (business-name match only): #{name}")

    body = %{
      "obchodniJmeno" => name,
      "start" => 0,
      "pocet" => 50
    }

    "/ekonomicke-subjekty/vyhledat"
    |> make_post_request(body)
    |> format_search_result()
  end

  @doc """
  Get VAT information by DIČ (tax identification number).

  ARES v3 has no DIČ filter: the `/ekonomicke-subjekty/vyhledat` search
  accepts only a POST body with `ico`, `obchodniJmeno`, `sidlo`,
  `pravniForma`, `financniUrad`, `pravniFormaRos` and `czNace`. A legal
  entity's DIČ is `CZ` followed by its IČO, so such a DIČ is resolved by
  reading the base record of that IČO. Any other DIČ (a natural person's
  `CZ` + birth number, a VAT group's `CZ699…`) cannot be looked up in ARES
  and is `{:error, {:unsupported_dic, dic}}`, without a request.

  `vat_payer` follows the same rule as in `get_by_ico/1`. ARES v3 carries
  neither VAT registration dates nor the unreliable-payer flag (that is the
  MFČR ADIS service), so `vat_registration_date`, `vat_cancellation_date`
  and `unreliable_payer` are always `nil`.
  """
  @spec get_vat_info(String.t()) :: {:ok, map()} | {:error, term()}
  def get_vat_info(dic) when is_binary(dic) do
    Logger.info("Fetching VAT info for DIČ: #{dic}")

    case Regex.run(~r/\ACZ(\d{8})\z/, dic, capture: :all_but_first) do
      [ico] ->
        with {:ok, record} <- fetch_record(ico) do
          {:ok, format_vat_info(record, dic)}
        end

      nil ->
        {:error, {:unsupported_dic, dic}}
    end
  end

  @doc """
  The legal-form names this client attaches to a `pravniForma` code.

  Each entry is the current name of that code in the ARES PravniForma code
  list (zdroj `res`); a code outside this map gets `name: nil`.
  """
  @spec legal_form_names() :: %{String.t() => String.t()}
  def legal_form_names, do: @legal_form_names

  # Private functions

  # A 200 answer whose body is not an ARES record (an HTML error page, a
  # decoded-but-foreign JSON document) is a schema break, not a company.
  defp fetch_record(ico) do
    case make_request("/ekonomicke-subjekty/#{ico}") do
      {:ok, %{"ico" => ^ico} = record} ->
        {:ok, record}

      # A record of another subject answered for this IČO is not this company.
      {:ok, %{"ico" => other} = body} when is_binary(other) ->
        Logger.error("ARES answered IČO #{ico} with the record of #{other}")
        {:error, {:unexpected_response, bounded(body)}}

      {:ok, body} ->
        Logger.error("ARES returned a body that is not a subject record: #{loggable(body)}")
        {:error, {:unexpected_response, bounded(body)}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # An unexpected body can be a whole HTML error page: errors carry its start. A decoded
  # JSON document stays as it is (callers match on it); only its log line is bounded.
  defp bounded(body) when is_binary(body), do: String.slice(body, 0, 500)
  defp bounded(body), do: body

  defp loggable(body),
    do: body |> inspect(limit: 20, printable_limit: 500) |> String.slice(0, 500)

  defp format_search_result({:ok, %{"pocetCelkem" => 0}}), do: {:ok, []}

  # `pocetCelkem` is how many subjects matched, `ekonomickeSubjekty` the page of
  # them that was returned (at most `pocet`). Without the total nothing says
  # whether the page is the whole list (GitLab #2122). An empty page under a
  # positive total contradicts itself and falls through to the error clause.
  defp format_search_result(
         {:ok, %{"ekonomickeSubjekty" => [_ | _] = subjects, "pocetCelkem" => total} = body}
       )
       when is_integer(total) and total > 0 do
    if Enum.all?(subjects, &is_map/1) do
      subjects |> Enum.map(&format_business_entity/1) |> search_page(total)
    else
      {:error, {:unexpected_response, bounded(body)}}
    end
  end

  # Without this clause a changed search envelope raised CaseClauseError in
  # the caller instead of reporting that ARES could not be read.
  defp format_search_result({:ok, body}) do
    Logger.error("ARES returned a body that is not a search result: #{loggable(body)}")
    {:error, {:unexpected_response, bounded(body)}}
  end

  defp format_search_result({:error, reason}), do: {:error, reason}

  defp search_page(entities, total) when total > length(entities),
    do: {:partial, entities, total}

  defp search_page(entities, _total), do: {:ok, entities}

  defp make_request(endpoint, params \\ %{}) do
    url = @public_api_url <> endpoint

    options = [
      url: url,
      params: params,
      headers: [
        {"Accept", "application/json"},
        {"User-Agent", "PrismaticWeb/1.0 OSINT Research Tool"}
      ],
      receive_timeout: 30_000,
      retry: :transient,
      retry_log_level: :debug,
      max_retries: 3
    ]

    case Req.get(ReqOptions.merge(options)) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: status, body: body}} ->
        Logger.error("ARES API error: status=#{status}, body=#{loggable(body)}")
        {:error, {:api_error, status, body}}

      {:error, %{reason: reason}} ->
        Logger.error("ARES request failed: #{inspect(reason)}")
        {:error, {:request_failed, reason}}

      {:error, reason} ->
        Logger.error("ARES unexpected error: #{inspect(reason)}")
        {:error, {:unexpected_error, reason}}
    end
  end

  # ARES v3's `/ekonomicke-subjekty*/vyhledat` search endpoints only accept
  # POST with a JSON request body (schema: EkonomickeSubjektyKomplexFiltr) —
  # a GET with query-string params is rejected with a 400 CHYBA_VSTUPU
  # validation error. Confirmed against the live OpenAPI schema at
  # https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/v3/api-docs and via a
  # live round-trip against https://ares.gov.cz/ekonomicke-subjekty-v-be/rest.
  defp make_post_request(endpoint, body) do
    url = @public_api_url <> endpoint

    options = [
      url: url,
      json: body,
      headers: [
        {"Accept", "application/json"},
        {"User-Agent", "PrismaticWeb/1.0 OSINT Research Tool"}
      ],
      receive_timeout: 30_000,
      retry: :transient,
      retry_log_level: :debug,
      max_retries: 3
    ]

    case Req.post(ReqOptions.merge(options)) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: status, body: body}} ->
        Logger.error("ARES API error: status=#{status}, body=#{loggable(body)}")
        {:error, {:api_error, status, body}}

      {:error, %{reason: reason}} ->
        Logger.error("ARES request failed: #{inspect(reason)}")
        {:error, {:request_failed, reason}}

      {:error, reason} ->
        Logger.error("ARES unexpected error: #{inspect(reason)}")
        {:error, {:unexpected_error, reason}}
    end
  end

  defp format_business_entity(entity) do
    %{
      ico: get_in(entity, ["ico"]),
      name: get_in(entity, ["obchodniJmeno"]) || get_in(entity, ["nazev"]),
      legal_form: format_legal_form(entity),
      address: format_address(entity),
      # The base record has no subject state (`stavSubjektu` is a VR field).
      status: nil,
      registration_date: get_in(entity, ["datumVzniku"]),
      termination_date: get_in(entity, ["datumZaniku"]),
      business_activities: format_business_activities(entity),
      dic: get_in(entity, ["dic"]),
      vat_group_dic: get_in(entity, ["dicSkDph"]),
      vat_payer: vat_payer(entity)
    }
  end

  # Keys the base record does not carry are nil, not [] — see the moduledoc.
  defp format_detailed_entity(entity) do
    basic_info = format_business_entity(entity)

    Map.merge(basic_info, %{
      statutory_representatives: nil,
      authorized_persons: nil,
      share_capital: nil,
      court_registration: format_court_info(entity),
      business_premises: nil,
      insolvency_info: format_insolvency_info(entity)
    })
  end

  defp format_legal_form(%{"pravniForma" => code}) when is_binary(code) and code != "" do
    %{code: code, name: Map.get(@legal_form_names, code)}
  end

  defp format_legal_form(_entity), do: nil

  defp format_address(entity) do
    address_data = get_in(entity, ["sidlo"]) || get_in(entity, ["adresaSidla"])

    case address_data do
      %{} = addr ->
        %{
          street: get_in(addr, ["nazevUlice"]),
          house_number: get_in(addr, ["cisloDomovni"]),
          orientation_number: get_in(addr, ["cisloOrientacni"]),
          city: get_in(addr, ["nazevObce"]),
          postal_code: get_in(addr, ["psc"]),
          district: get_in(addr, ["nazevOkresu"]),
          region: get_in(addr, ["nazevKraje"]),
          country: get_in(addr, ["kodStatu"]),
          full_address: build_full_address(addr)
        }

      _ ->
        nil
    end
  end

  defp build_full_address(addr) do
    parts = [
      get_in(addr, ["nazevUlice"]),
      "#{get_in(addr, ["cisloDomovni"])}#{format_orientation_number(get_in(addr, ["cisloOrientacni"]))}",
      get_in(addr, ["nazevObce"]),
      get_in(addr, ["psc"])
    ]

    parts
    |> Enum.reject(&(is_nil(&1) or &1 == ""))
    |> Enum.join(", ")
  end

  defp format_orientation_number(nil), do: ""
  defp format_orientation_number(num), do: "/#{num}"

  # `czNace` is the CZ-NACE 2025 classification; the record gives codes only.
  defp format_business_activities(%{"czNace" => codes}) when is_list(codes) do
    for code <- codes, is_binary(code), do: %{code: code, name: nil, main: nil}
  end

  defp format_business_activities(_entity), do: nil

  defp format_court_info(entity) do
    case vr_file_mark(entity) do
      nil -> nil
      file_mark -> %{court_name: nil, file_mark: file_mark, registration_date: nil}
    end
  end

  defp vr_file_mark(%{"dalsiUdaje" => details}) when is_list(details) do
    Enum.find_value(details, fn
      %{"datovyZdroj" => "vr", "spisovaZnacka" => mark} when is_binary(mark) and mark != "" ->
        mark

      _other ->
        nil
    end)
  end

  defp vr_file_mark(_entity), do: nil

  # A VAT group member is a VAT payer although its own DIČ register entry is
  # NEEXISTUJICI, so both registers are consulted before answering false.
  defp vat_payer(entity) do
    vat = registration_state(entity, "stavZdrojeDph")
    vat_group = registration_state(entity, "stavZdrojeSkDph")

    cond do
      true in [vat, vat_group] -> true
      vat == false and vat_group == false -> false
      true -> nil
    end
  end

  defp format_insolvency_info(entity) do
    case source_status(entity, "stavZdrojeIr") do
      nil ->
        nil

      status ->
        %{
          has_insolvency: registration_state(entity, "stavZdrojeIr"),
          register_status: status,
          proceedings: nil
        }
    end
  end

  # true = registered in the source now, false = the source says not (or no
  # longer), nil = no state or a state that answers neither.
  defp registration_state(entity, key) do
    case source_status(entity, key) do
      status when status in @registered_states -> true
      status when status in @not_registered_states -> false
      _other -> nil
    end
  end

  defp source_status(%{"seznamRegistraci" => %{} = registrations}, key) do
    case Map.get(registrations, key) do
      status when is_binary(status) -> status
      _other -> nil
    end
  end

  defp source_status(_entity, _key), do: nil

  # The answer is about the DIČ that was asked. A subject whose own DIČ is not registered
  # (a VAT group member such as Komerční banka: `dic` nil, group DIČ in `dicSkDph`) is a
  # VAT payer only under the group DIČ; the DIČ derived from its IČO is not a registration.
  defp format_vat_info(entity, requested_dic) do
    vat_payer =
      cond do
        entity["dic"] == requested_dic -> vat_payer(entity)
        entity["dicSkDph"] == requested_dic -> registration_state(entity, "stavZdrojeSkDph")
        # The record names another DIČ as the subject's registration: this one is not.
        is_binary(entity["dic"]) or is_binary(entity["dicSkDph"]) -> false
        # No DIČ in the record at all: nothing was measured.
        true -> nil
      end

    %{
      ico: get_in(entity, ["ico"]),
      dic: get_in(entity, ["dic"]),
      vat_group_dic: get_in(entity, ["dicSkDph"]),
      vat_payer: vat_payer,
      vat_registration_date: nil,
      vat_cancellation_date: nil,
      unreliable_payer: nil
    }
  end
end
