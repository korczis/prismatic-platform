defmodule Prismatic.OSINT.CzechLegal.Clients.ISIR do
  @moduledoc """
  Client for Czech ISIR insolvency register.

  Connects to https://isir.justice.cz to search and retrieve insolvency
  proceedings, bankruptcy cases, and restructuring proceedings.

  ## Searches delegate to `Prismatic.Registries.JusticeClient` (#2094)

  `search_by_ico/1`, `search_by_name/1` and `search_by_person_name/1` call
  `JusticeClient.search_insolvency_page/1` /
  `JusticeClient.search_person_insolvency_page/1`, whose parser is built
  against the real "lustrace" result page and requires the page's own
  statement of how many debtors it found. This module used to parse with
  selectors the site does not render (`tr.result`, `table.isir-table tbody
  tr`, `.proceeding-row`) and turned a parse failure into `{:ok, []}`, so every
  debtor with real proceedings read as clean.

  A search returns
  `{:ok, %{proceedings: [proceeding], stated_count: n, truncated: boolean}}`.
  ISIR returns at most 50 debtors per request; `truncated` is `true` when it
  states more and `proceedings` holds only the first 50. `{:ok, %{proceedings:
  []}}` means ISIR answered and stated zero. A page that cannot be read is
  `{:error, {:parse_error, reason}}`; ISIR's "query too broad" rejection is
  `{:error, :query_too_broad}`; HTTP failures keep JusticeClient's reasons.

  A proceeding carries what the result list shows: `:case_number`, `:court`,
  `:debtor_name`, `:debtor_ico`, `:debtor_birth_info`, `:debtor_address`,
  `:status` (ISIR's own wording, e.g. "Prohlášený konkurs"), `:state`,
  `:detail_url` and `:source_url`. `:state` is `:active` or `:closed` from the
  register's own closed-case marking (`JusticeClient`'s `:case_closed`), and
  `:unknown` when the marking is missing or contradicts the wording (a case
  marked current whose status says "skončená"). Proceeding type, filing date,
  administrator and claims are on the case detail, not the list, and are not
  returned.

  ## Return shape changed in #2094: consumer audit (2026-10-18)

  `search_by_ico/1` and `search_by_name/1` used to return `{:ok, [proceeding]}`.
  Every caller under `lib/` was looked up with whole-word matching (a
  `git grep` pathspec of `'apps/*/lib'` matches nothing, so the paths are
  filtered afterwards):

      git grep -n -w search_by_name -- apps | grep /lib/
      git grep -n -w search_by_ico -- apps | grep /lib/
      git grep -n -w search_by_person_name -- apps | grep /lib/
      git grep -n 'Clients.ISIR' -- apps config

  The only caller of this module is `Prismatic.OSINT.CzechLegal.Agents.ISIRAgent`
  (updated). The other `Isir.search_by_*` hits are different modules:
  `prismatic_cer` (`minimal_vetting.ex`, `vetting.ex`, `supplier_risk.ex`,
  `monitoring/registry_poller.ex`), `prismatic_osint_czech_legal/domain.ex` and
  `prismatic_osint_sources/pipelines/czech_business_intelligence.ex` alias
  `PrismaticOsintSources.Adapters.Czech.Isir`; `prismatic_web`'s
  `contexts/czech_legal_intelligence.ex` aliases
  `PrismaticWeb.CzechLegal.Clients.Isir`. The live test
  `test/prismatic/osint/czech_legal/czech_api_integration_test.exs` was updated
  to the new shape.

  ## Request spacing

  Every ISIR request of this client waits for a slot of the one ISIR source
  that `Prismatic.Registries.JusticeClient` keeps in
  `Prismatic.OSINT.CzechLegal.Clients.RateLimiter`: the searches inside
  JusticeClient, one slot per request sent, and `get_proceeding_details/1` and
  `health_check/0` through `JusticeClient.await_isir_slot/0`. So this client's
  requests are spaced with every other ISIR request of the VM, not only with
  each other (GitLab #2115). The interval is JusticeClient's
  `isir_rate_limit_ms` (default 2 s); this module's own `rate_limit_ms` setting
  is gone. Without the limiter a lookup is `{:error, :rate_limiter_not_started}`
  and sends nothing.
  """

  alias Prismatic.OSINT.CzechLegal.Clients.Base
  alias Prismatic.Registries.JusticeClient

  require Logger

  @base_url "https://isir.justice.cz"
  @lustrace_url "#{@base_url}/isir/ueu/vysledek_lustrace.do"

  @typedoc "One debtor's proceeding as the ISIR result list shows it."
  @type proceeding :: %{
          case_number: String.t() | nil,
          court: String.t() | nil,
          debtor_name: String.t() | nil,
          debtor_ico: String.t() | nil,
          debtor_birth_info: String.t() | nil,
          debtor_address: String.t() | nil,
          status: String.t() | nil,
          state: :active | :closed | :unknown,
          detail_url: String.t() | nil,
          source_url: String.t()
        }

  @typedoc "A search answer and whether ISIR returned every debtor it found."
  @type search_result :: %{
          proceedings: [proceeding()],
          stated_count: non_neg_integer(),
          truncated: boolean()
        }

  @doc """
  Search for insolvency proceedings by debtor name.

  The name goes whole into ISIR's "Příjmení/název" field, which is what a
  company name needs. For a natural person use `search_by_person_name/1`.
  """
  @spec search_by_name(String.t()) :: {:ok, search_result()} | {:error, term()}
  def search_by_name(debtor_name) when is_binary(debtor_name) do
    # Trimmed only: Base.sanitize_query/1 strips "," and "." and would turn
    # "Sberbank CZ, a.s." into a name ISIR does not hold.
    case String.trim(debtor_name) do
      "" ->
        {:error, :empty_query}

      name ->
        # The name may be a natural person's: not logged.
        Logger.debug("ISIR search by name")
        search(fn -> JusticeClient.search_insolvency_page(name) end)
    end
  end

  @doc """
  Search for a natural person's insolvency proceedings.

  Takes a full name (split by `JusticeClient.split_person_name/1`) or
  `{first_name, surname}` and sends the first name and the surname in ISIR's
  separate fields.
  """
  @spec search_by_person_name(String.t() | {String.t() | nil, String.t()}) ::
          {:ok, search_result()} | {:error, term()}
  def search_by_person_name(name) when is_binary(name) or is_tuple(name) do
    Logger.debug("ISIR search by person name")
    search(fn -> JusticeClient.search_person_insolvency_page(name) end)
  end

  @doc """
  Search for insolvency proceedings by IČO.

  Non-digits are removed and a shorter number is padded with leading zeros to
  the eight digits ISIR's IČ field takes; anything longer is
  `{:error, :invalid_ico}`.
  """
  @spec search_by_ico(String.t()) :: {:ok, search_result()} | {:error, term()}
  def search_by_ico(ico) when is_binary(ico) do
    case String.replace(ico, ~r/\D/, "") do
      digits when byte_size(digits) in 1..8 ->
        padded = String.pad_leading(digits, 8, "0")
        Logger.info("ISIR search by IČO: #{padded}")
        search(fn -> JusticeClient.search_insolvency_page(padded) end)

      _ ->
        {:error, :invalid_ico}
    end
  end

  # JusticeClient waits for an ISIR slot before each request it sends, so the
  # search takes none here: a second one would make every search wait one
  # interval more (a person's name can take several requests).
  defp search(fetch_page) do
    case fetch_page.() do
      {:ok, %{entries: entries, stated_count: stated, truncated: truncated}} ->
        {:ok,
         %{
           proceedings: Enum.map(entries, &proceeding/1),
           stated_count: stated,
           truncated: truncated
         }}

      {:error, reason} ->
        Logger.error("ISIR search failed: #{inspect(reason)}")
        {:error, search_error(reason)}
    end
  end

  # JusticeClient names a 200 page that is not a readable result list
  # `{:unexpected_page, why}`; for this client's callers that is a parse
  # failure, the one error a reader must never mistake for "nothing found".
  defp search_error({:unexpected_page, why}), do: {:parse_error, why}
  defp search_error(reason), do: reason

  defp proceeding(entry) do
    %{
      case_number: entry.case_number,
      court: entry.court,
      debtor_name: entry.debtor,
      debtor_ico: entry.ico,
      debtor_birth_info: entry.birth_info,
      debtor_address: entry.address,
      status: entry.status,
      state: proceeding_state(entry),
      detail_url: entry.detail_url,
      source_url: entry.detail_url || @lustrace_url
    }
  end

  # Active or closed from what the list shows, never guessed: the register's
  # closed-case marking decides, and a case marked current whose wording says
  # it ended ("Odškrtnutá - skončená věc", "Pravomocně skončená věc") is
  # contradictory and so :unknown, as is a case without the marking.
  defp proceeding_state(%{case_closed: true}), do: :closed

  defp proceeding_state(%{case_closed: false} = entry) do
    if ended_wording?(entry.status), do: :unknown, else: :active
  end

  defp proceeding_state(_entry), do: :unknown

  # Stems of ISIR wordings for a proceeding that ended: finished, stopped,
  # rejected, cancelled, withdrawn. A case marked current with one of them is
  # contradictory, so its state is unknown rather than active.
  @ended_stems ["skončen", "ukončen", "zastaven", "odmítnut", "zrušen", "zpětvzet", "vzat zpět"]

  defp ended_wording?(status) when is_binary(status),
    do: String.contains?(String.downcase(status), @ended_stems)

  defp ended_wording?(_status), do: false

  @doc """
  Get detailed insolvency proceeding information.
  """
  @spec get_proceeding_details(term()) :: {:ok, term()} | {:error, term()}
  def get_proceeding_details(case_number) when is_binary(case_number) do
    Logger.info("ISIR proceeding detail fetch: #{case_number}")

    params = [
      {"vec", case_number}
    ]

    with :ok <- JusticeClient.await_isir_slot() do
      case Base.get(@lustrace_url, params: params, timeout: 30_000) do
        {:ok, html_body} ->
          parse_proceeding_details(html_body, case_number)

        {:error, reason} = error ->
          Logger.error("ISIR detail fetch failed: #{inspect(reason)}")
          error
      end
    end
  end

  ## Private Parsing Functions

  defp parse_isir_date(date_text) do
    # Parse Czech date format: "DD.MM.YYYY" or "D.M.YYYY"
    case Regex.run(~r/(\d{1,2})\.(\d{1,2})\.(\d{4})/, date_text) do
      [_, day, month, year] ->
        case Date.new(String.to_integer(year), String.to_integer(month), String.to_integer(day)) do
          {:ok, date} -> date
          _ -> nil
        end

      _ ->
        case Date.from_iso8601(date_text) do
          {:ok, date} -> date
          _ -> nil
        end
    end
  end

  defp normalize_proceeding_type(type_text) do
    # Normalize Czech insolvency proceeding types to English
    type_lower = String.downcase(type_text)

    cond do
      String.contains?(type_lower, ["konkurs", "bankruptcy", "úpadek"]) ->
        "bankruptcy"

      String.contains?(type_lower, ["reorganizace", "restructuring", "reorganisation"]) ->
        "restructuring"

      String.contains?(type_lower, ["oddlužení", "debt relief", "debt-relief"]) ->
        "debt_relief"

      String.contains?(type_lower, ["nepatrný", "minor", "малая"]) ->
        "minor_bankruptcy"

      true ->
        type_text
    end
  end

  defp normalize_isir_status(status_text) do
    # Normalize Czech ISIR status terms to English
    status_lower = String.downcase(status_text)

    cond do
      String.contains?(status_lower, ["aktivní", "probíhá", "active"]) -> "active"
      String.contains?(status_lower, ["ukončen", "concluded", "skončen"]) -> "concluded"
      String.contains?(status_lower, ["čeká", "pending", "očekává"]) -> "pending"
      String.contains?(status_lower, ["zamítnut", "rejected", "dismissed"]) -> "rejected"
      true -> status_text
    end
  end

  defp parse_proceeding_details(html, case_number) do
    # Production HTML parsing with Floki for ISIR insolvency proceeding details
    Logger.debug("Parsing ISIR proceeding details with Floki for #{case_number}")

    with {:ok, document} <- Floki.parse_document(html),
         details <- extract_isir_proceeding_details(document, case_number) do
      {:ok, details}
    else
      {:error, reason} ->
        Logger.warning("Failed to parse ISIR detail HTML: #{inspect(reason)}")
        {:error, {:parse_failed, reason}}
    end
  end

  defp extract_isir_proceeding_details(document, case_number) do
    # Extract comprehensive insolvency proceeding details
    debtor_name = extract_isir_field(document, ["debtor-name", "dlužník", "jméno", "název"])
    debtor_ico = extract_isir_field(document, ["ico", "ičo", "ic"])
    debtor_type = extract_isir_field(document, ["debtor-type", "typ-dlužníka", "type"])
    court = extract_isir_field(document, ["court", "soud"])

    proceeding_type_text =
      extract_isir_field(document, ["proceeding-type", "druh-řízení", "type"])

    filing_date_text = extract_isir_field(document, ["filing-date", "datum-podání", "podáno"])

    publication_date_text =
      extract_isir_field(document, ["publication-date", "datum-zveřejnění", "published"])

    status = extract_isir_field(document, ["status", "stav"])
    phase = extract_isir_field(document, ["phase", "fáze", "stage"])

    administrator_name = extract_isir_field(document, ["administrator", "správce", "trustee"])

    administrator_contact =
      extract_isir_field(document, ["administrator-contact", "kontakt-správce", "contact"])

    total_claims_text =
      extract_isir_field(document, ["total-claims", "celkové-pohledávky", "total"])

    secured_claims_text =
      extract_isir_field(document, ["secured-claims", "zajištěné-pohledávky", "secured"])

    unsecured_claims_text =
      extract_isir_field(document, ["unsecured-claims", "nezajištěné-pohledávky", "unsecured"])

    creditor_claims = extract_creditor_claims(document)
    documents = extract_documents(document)

    %{
      case_number: case_number,
      court: court || "Krajský soud",
      debtor_name: debtor_name || "Unknown",
      debtor_ico: debtor_ico,
      debtor_type: normalize_debtor_type(debtor_type),
      proceeding_type: normalize_proceeding_type(proceeding_type_text || ""),
      filing_date: parse_isir_date(filing_date_text || ""),
      publication_date: parse_isir_date(publication_date_text || ""),
      status: normalize_isir_status(status || "unknown"),
      phase: normalize_isir_phase(phase || "unknown"),
      administrator_name: administrator_name,
      administrator_contact: administrator_contact,
      total_claims_amount: parse_isir_amount(total_claims_text),
      secured_claims_amount: parse_isir_amount(secured_claims_text),
      unsecured_claims_amount: parse_isir_amount(unsecured_claims_text),
      creditor_claims: creditor_claims,
      documents: documents,
      fetched_at: DateTime.utc_now() |> DateTime.truncate(:second),
      source_url: "#{@base_url}/isir/ueu/vysledek_lustrace.do?vec=#{URI.encode(case_number)}",
      raw_html: nil
    }
  end

  defp extract_isir_field(document, field_names) when is_list(field_names) do
    # Try multiple field name variations with ISIR-specific selectors
    selectors =
      Enum.flat_map(field_names, fn name ->
        [
          ".#{name}",
          "##{name}",
          "dt:fl-contains('#{String.capitalize(name)}') + dd",
          "tr:fl-contains('#{String.capitalize(name)}') td:nth-child(2)",
          "[data-field='#{name}']",
          ".field-#{name} .value"
        ]
      end)

    selectors
    |> Enum.reduce_while(nil, fn selector, _acc ->
      case Floki.find(document, selector) do
        [] -> {:cont, nil}
        elements -> {:halt, elements |> Floki.text() |> String.trim()}
      end
    end)
  end

  defp normalize_debtor_type(type_text) do
    # Normalize debtor type to standard categories
    if type_text do
      type_lower = String.downcase(type_text)

      cond do
        String.contains?(type_lower, ["právnická", "legal", "společnost", "company"]) ->
          "legal_entity"

        String.contains?(type_lower, ["fyzická", "individual", "osoba"]) ->
          "individual"

        String.contains?(type_lower, ["podnikatel", "entrepreneur", "živnostník"]) ->
          "entrepreneur"

        true ->
          type_text
      end
    else
      "unknown"
    end
  end

  defp normalize_isir_phase(phase_text) do
    # Normalize ISIR proceeding phases
    phase_lower = String.downcase(phase_text)

    cond do
      String.contains?(phase_lower, ["zjišťování", "investigation", "šetření"]) -> "investigation"
      String.contains?(phase_lower, ["správa", "administration"]) -> "administration"
      String.contains?(phase_lower, ["zpeněžení", "monetization", "liquidation"]) -> "liquidation"
      String.contains?(phase_lower, ["rozdělování", "distribution"]) -> "distribution"
      String.contains?(phase_lower, ["ukončeno", "concluded", "finished"]) -> "concluded"
      true -> phase_text
    end
  end

  defp parse_isir_amount(nil), do: Decimal.new(0)

  defp parse_isir_amount(amount_text) do
    # Parse Czech currency format: "1 500 000,50 Kč" or "1.500.000,50"
    cleaned =
      amount_text
      |> String.replace(~r/[^\d,.]/, "")
      |> String.replace(~r/\s+/, "")
      # Remove thousands separator
      |> String.replace(".", "")
      # Czech decimal comma to dot
      |> String.replace(",", ".")

    case Decimal.parse(cleaned) do
      {decimal, _} -> decimal
      :error -> Decimal.new(0)
    end
  end

  defp extract_creditor_claims(document) do
    # Extract list of creditor claims from claims table
    document
    |> Floki.find("table.claims tbody tr, .creditor-row, .claim-entry")
    |> Enum.map(&extract_creditor_claim/1)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_creditor_claim(row) do
    creditor_name =
      row |> Floki.find(".creditor-name, td:nth-child(1)") |> Floki.text() |> String.trim()

    claim_amount_text =
      row |> Floki.find(".claim-amount, td:nth-child(2)") |> Floki.text() |> String.trim()

    claim_type =
      row |> Floki.find(".claim-type, td:nth-child(3)") |> Floki.text() |> String.trim()

    if creditor_name != "" do
      %{
        creditor_name: creditor_name,
        claim_amount: parse_isir_amount(claim_amount_text),
        claim_type: normalize_claim_type(claim_type)
      }
    else
      nil
    end
  end

  defp normalize_claim_type(type_text) do
    type_lower = String.downcase(type_text)

    cond do
      String.contains?(type_lower, ["zajištěn", "secured"]) -> "secured"
      String.contains?(type_lower, ["nezajištěn", "unsecured"]) -> "unsecured"
      String.contains?(type_lower, ["přednostní", "priority"]) -> "priority"
      true -> type_text
    end
  end

  defp extract_documents(document) do
    # Extract list of related documents
    document
    |> Floki.find(".document-row, .file-entry, table.documents tbody tr")
    |> Enum.map(&extract_document/1)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_document(row) do
    title =
      row
      |> Floki.find(".document-title, .title, td:nth-child(1)")
      |> Floki.text()
      |> String.trim()

    date_text =
      row |> Floki.find(".document-date, .date, td:nth-child(2)") |> Floki.text() |> String.trim()

    link = row |> Floki.find("a") |> Floki.attribute("href") |> List.first()

    if title != "" do
      %{
        title: title,
        date: parse_isir_date(date_text),
        url: if(link, do: "#{@base_url}#{link}", else: nil)
      }
    else
      nil
    end
  end

  @doc """
  Health check for ISIR API.
  """
  @spec health_check() :: term()
  def health_check do
    with :ok <- JusticeClient.await_isir_slot() do
      case Base.get(@base_url, timeout: 10_000) do
        {:ok, _} -> {:ok, :healthy}
        {:error, reason} -> {:error, reason}
      end
    end
  end
end
