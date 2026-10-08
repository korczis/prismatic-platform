defmodule Prismatic.Registries.JusticeClient do
  @moduledoc """
  Client for accessing Czech Justice.cz registry systems.

  Provides access to:
  - Commercial Register (Obchodní rejstřík)
  - Insolvency Register (Insolvenční rejstřík)
  - Court decisions and proceedings
  - Criminal records (public portions)
  - Association and foundation registers
  """

  require Logger
  alias Prismatic.Registries.ReqOptions

  @base_url "https://or.justice.cz"
  @insolvency_url "https://isir.justice.cz"
  @court_decisions_url "https://infosoud.justice.cz"

  @doc """
  Search commercial register by company name.

  ## Example (live registry call, not a doctest)

      JusticeClient.search_commercial_register("Padeliky Brno")
      #=> {:ok, [%{ico: "12345678", name: "Padeliky Brno s.r.o.", court: "Krajský soud v Brně"}]}
  """
  @spec search_commercial_register(term()) :: term()
  def search_commercial_register(query) when is_binary(query) do
    Logger.info("Searching commercial register for: #{query}")

    params = %{
      "nazev" => query,
      "typHledani" => "obsahuje"
    }

    case make_commercial_request("/ias/ui/rejstrik", params) do
      {:ok, html} ->
        parse_commercial_results(html)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get detailed commercial register information by IČO.
  """
  @spec get_commercial_details(term()) :: {:ok, term()} | {:error, term()}
  def get_commercial_details(ico) when is_binary(ico) do
    Logger.info("Fetching commercial register details for IČO: #{ico}")

    params = %{"ico" => ico}

    case make_commercial_request("/ias/ui/rejstrik-detail", params) do
      {:ok, html} ->
        parse_commercial_details(html)

      {:error, reason} ->
        {:error, reason}
    end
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

  ## Example (live registry call, not a doctest)

      JusticeClient.search_insolvency("Martin Pavlik")
      #=> {:ok, [%{case_number: "INS 12345/23", debtor: "Martin Pavlik", status: "active"}]}
  """
  @spec search_insolvency(term()) :: term()
  def search_insolvency(query) when is_binary(query) do
    Logger.info("Searching insolvency register for: #{query}")

    params =
      if Regex.match?(~r/^\d{8}$/, query) do
        %{"ic" => query, "aktualnost" => "AKTUALNI_I_UKONCENA", "rowsAtOnce" => "50"}
      else
        %{"nazev_osoby" => query, "aktualnost" => "AKTUALNI_I_UKONCENA", "rowsAtOnce" => "50"}
      end

    case make_insolvency_request("/isir/ueu/vysledek_lustrace.do", params) do
      {:ok, html} ->
        parse_insolvency_results(html)

      {:error, reason} ->
        {:error, reason}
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
  Search court decisions by person or company name.
  """
  @spec search_court_decisions(term()) :: term()
  def search_court_decisions(query) when is_binary(query) do
    Logger.info("Searching court decisions for: #{query}")

    params = %{
      "druhRizeni" => "",
      "nazev" => query,
      "typHledani" => "obsahuje"
    }

    case make_court_request("/InfoSoud/public/search.do", params) do
      {:ok, html} ->
        parse_court_decisions(html)

      {:error, reason} ->
        {:error, reason}
    end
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

  defp make_commercial_request(endpoint, params) do
    start_time = System.monotonic_time(:millisecond)
    url = @base_url <> endpoint

    options = [
      url: url,
      params: params,
      headers: [
        {"Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"},
        {"User-Agent", "Mozilla/5.0 (compatible; PrismaticWeb/1.0; OSINT Research)"},
        {"Accept-Language", "cs,en;q=0.9"},
        {"Accept-Encoding", "gzip, deflate"}
      ],
      # Req >= 0.6.1 no longer decompresses unless asked; this request advertises gzip itself.
      compressed: true,
      receive_timeout: 45_000,
      retry: :transient,
      retry_log_level: :debug,
      max_retries: 2
    ]

    result =
      case Req.get(ReqOptions.merge(options)) do
        {:ok, %{status: 200, body: body}} ->
          {:ok, body}

        {:ok, %{status: status}} ->
          Logger.error("Commercial register error: status=#{status}")
          {:error, {:api_error, status}}

        {:error, reason} ->
          Logger.error("Commercial register request failed: #{inspect(reason)}")
          {:error, {:request_failed, reason}}
      end

    # Emit telemetry event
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

  defp parse_commercial_results(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        results = extract_commercial_entries(document)
        {:ok, results}

      {:error, reason} ->
        Logger.error("Failed to parse commercial register HTML: #{inspect(reason)}")
        {:error, {:parse_error, reason}}
    end
  end

  defp extract_commercial_entries(document) do
    document
    |> Floki.find("table.result-table tr")
    # Skip header row
    |> Enum.drop(1)
    |> Enum.map(&parse_commercial_entry/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_commercial_entry(row) do
    cells = Floki.find(row, "td")

    case cells do
      [name_cell, ico_cell, court_cell, status_cell | _] ->
        %{
          name: extract_text(name_cell),
          ico: extract_text(ico_cell),
          court: extract_text(court_cell),
          status: extract_text(status_cell),
          detail_url: extract_detail_url(name_cell)
        }

      _ ->
        nil
    end
  end

  defp parse_commercial_details(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        details = %{
          basic_info: extract_basic_company_info(document),
          statutory_representatives: extract_statutory_representatives(document),
          authorized_persons: extract_authorized_persons(document),
          business_activities: extract_business_activities(document),
          share_capital: extract_share_capital(document),
          court_entries: extract_court_entries(document)
        }

        {:ok, details}

      {:error, reason} ->
        {:error, {:parse_error, reason}}
    end
  end

  # Private functions for Insolvency Register

  defp make_insolvency_request(endpoint, params) do
    start_time = System.monotonic_time(:millisecond)
    url = @insolvency_url <> endpoint

    options = [
      url: url,
      params: params,
      headers: [
        {"Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"},
        {"User-Agent", "Mozilla/5.0 (compatible; PrismaticWeb/1.0; OSINT Research)"},
        {"Accept-Language", "cs,en;q=0.9"}
      ],
      receive_timeout: 30_000,
      retry: :transient,
      retry_log_level: :debug,
      max_retries: 2
    ]

    result =
      case Req.get(ReqOptions.merge(options)) do
        {:ok, %{status: 200, body: body}} ->
          {:ok, body}

        {:ok, %{status: status}} ->
          Logger.error("Insolvency register error: status=#{status}")
          {:error, {:api_error, status}}

        {:error, reason} ->
          Logger.error("Insolvency register request failed: #{inspect(reason)}")
          {:error, {:request_failed, reason}}
      end

    # Emit telemetry event
    duration_ms = System.monotonic_time(:millisecond) - start_time

    :telemetry.execute(
      [:prismatic, :osint, :justice, :request],
      %{count: 1, duration_ms: duration_ms},
      %{
        source: :isir,
        endpoint: endpoint,
        query_type: :insolvency,
        status: extract_status(result),
        success: match?({:ok, _}, result)
      }
    )

    result
  end

  # Real ISIR "lustrace" search-result markup (verified live 2026-07-29) is
  # nothing like the `table.result tr` / plain `<td>` cells this parser used
  # to assume (that shape never existed on the real server, so this always
  # returned `{:ok, []}` even for queries with real matches). Each result is
  # a `<td class="underLined">` containing several `<table class="vysledekLustrace">`
  # blocks: a header (index + detail link), a "Spisová značka" (case
  # number + court) block, a person/IČ/birth-info/address block, and a
  # "Stav řízení" (status) block. See `parse_insolvency_entry/1`.
  defp parse_insolvency_results(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        if query_too_broad?(document) do
          {:error, :query_too_broad}
        else
          {:ok, extract_insolvency_entries(document)}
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

  defp extract_insolvency_entries(document) do
    document
    |> Floki.find("td.underLined")
    |> Enum.filter(fn td -> Floki.find(td, "table.vysledekLustrace") != [] end)
    |> Enum.map(&parse_insolvency_entry/1)
    |> Enum.reject(&is_nil/1)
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

  # Private functions for Court Decisions

  defp make_court_request(endpoint, params) do
    start_time = System.monotonic_time(:millisecond)
    url = @court_decisions_url <> endpoint

    options = [
      url: url,
      params: params,
      headers: [
        {"Accept", "text/html,application/xhtml+xml"},
        {"User-Agent", "Mozilla/5.0 (compatible; PrismaticWeb/1.0; OSINT Research)"}
      ],
      receive_timeout: 30_000
    ]

    result =
      case Req.get(ReqOptions.merge(options)) do
        {:ok, %{status: 200, body: body}} ->
          {:ok, body}

        {:ok, %{status: status}} ->
          {:error, {:api_error, status}}

        {:error, reason} ->
          {:error, {:request_failed, reason}}
      end

    # Emit telemetry event
    duration_ms = System.monotonic_time(:millisecond) - start_time

    :telemetry.execute(
      [:prismatic, :osint, :justice, :request],
      %{count: 1, duration_ms: duration_ms},
      %{
        source: :court_decisions,
        endpoint: endpoint,
        query_type: :court,
        status: extract_status(result),
        success: match?({:ok, _}, result)
      }
    )

    result
  end

  defp parse_court_decisions(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        results = extract_court_decision_entries(document)
        {:ok, results}

      {:error, reason} ->
        {:error, {:parse_error, reason}}
    end
  end

  defp extract_court_decision_entries(document) do
    document
    |> Floki.find("div.result-item")
    |> Enum.map(&parse_court_decision_entry/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_court_decision_entry(item) do
    %{
      case_number: extract_case_number(item),
      date: extract_decision_date(item),
      court: extract_court_name(item),
      type: extract_decision_type(item),
      parties: extract_parties(item),
      summary: extract_decision_summary(item)
    }
  end

  # Utility parsing functions

  # Extract HTTP status code from result tuple for telemetry
  defp extract_status({:ok, _}), do: 200
  defp extract_status({:error, {:api_error, status}}), do: status
  defp extract_status({:error, {:request_failed, _}}), do: 0
  defp extract_status(_), do: nil

  defp extract_text(element) do
    element
    |> Floki.text()
    |> String.trim()
  end

  defp extract_detail_url(element) do
    element
    |> Floki.find("a")
    |> Floki.attribute("href")
    |> List.first()
  end

  defp extract_basic_company_info(document) do
    %{
      name: extract_company_name(document),
      ico: extract_company_ico(document),
      address: extract_company_address(document),
      legal_form: extract_legal_form(document),
      registration_date: extract_registration_date(document)
    }
  end

  defp extract_company_name(document) do
    document
    |> Floki.find("h1")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_company_ico(document) do
    document
    |> Floki.find(".ico")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_company_address(document) do
    document
    |> Floki.find(".address")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_legal_form(document) do
    document
    |> Floki.find(".legal-form")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_registration_date(document) do
    document
    |> Floki.find(".registration-date")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_statutory_representatives(document) do
    document
    |> Floki.find(".statutory-representatives tr")
    |> Enum.drop(1)
    |> Enum.map(fn row ->
      cells = Floki.find(row, "td")

      case cells do
        [name_cell, function_cell, from_cell | _] ->
          %{
            name: extract_text(name_cell),
            function: extract_text(function_cell),
            from_date: extract_text(from_cell)
          }

        _ ->
          nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_authorized_persons(document) do
    document
    |> Floki.find(".authorized-persons tr")
    |> Enum.drop(1)
    |> Enum.map(fn row ->
      cells = Floki.find(row, "td")

      case cells do
        [name_cell, scope_cell | _] ->
          %{
            name: extract_text(name_cell),
            scope: extract_text(scope_cell)
          }

        _ ->
          nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_business_activities(document) do
    document
    |> Floki.find(".business-activities li")
    |> Enum.map(&extract_text/1)
  end

  defp extract_share_capital(document) do
    document
    |> Floki.find(".share-capital")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_court_entries(document) do
    document
    |> Floki.find(".court-entries tr")
    |> Enum.drop(1)
    |> Enum.map(fn row ->
      cells = Floki.find(row, "td")

      case cells do
        [date_cell, type_cell, description_cell | _] ->
          %{
            date: extract_text(date_cell),
            type: extract_text(type_cell),
            description: extract_text(description_cell)
          }

        _ ->
          nil
      end
    end)
    |> Enum.reject(&is_nil/1)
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

  # Court decisions parsing functions

  defp extract_case_number(item) do
    item
    |> Floki.find(".case-number")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_decision_date(item) do
    item
    |> Floki.find(".decision-date")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_court_name(item) do
    item
    |> Floki.find(".court-name")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_decision_type(item) do
    item
    |> Floki.find(".decision-type")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_parties(item) do
    item
    |> Floki.find(".parties")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_decision_summary(item) do
    item
    |> Floki.find(".summary")
    |> Floki.text()
    |> String.trim()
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
