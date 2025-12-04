defmodule PrismaticOsintSources.Adapters.Czech.ISIR do
  @moduledoc """
  Production-grade Czech ISIR insolvency register client.

  Connects to https://isir.justice.cz to search and retrieve insolvency
  proceedings, bankruptcy cases, and restructuring proceedings.

  ## Features

  - **Complete ISIR API** - Search by name/IČO, get proceeding details
  - **ETS Caching** - 6-hour TTL for proceeding data
  - **Rate Limiting** - 2 seconds between requests (conservative)
  - **Source Behaviour** - Full compliance with unified OSINT interface
  - **Health Monitoring** - Automatic health checks
  - **Production HTML Parsing** - Robust Floki-based extraction
  - **Circuit Breaker** - 3 failures, 60s timeout

  ## API Endpoints

  - Search: https://isir.justice.cz/isir/common/index.do
  - Detail: https://isir.justice.cz/isir/ueu/vysledek_lustrace.do

  ## Data Retrieved

  - Insolvency proceedings (bankruptcy, restructuring, debt relief)
  - Debtor information and identification
  - Court and case numbers
  - Administrator/trustee details
  - Creditor claims and amounts
  - Proceeding status and outcomes

  ## Examples

      alias PrismaticOsintSources.Adapters.Czech.ISIR

      # Search by name
      {:ok, proceedings} = ISIR.search("Jan Novák")

      # Get proceeding details
      {:ok, details} = ISIR.get_details("INS 12345/2024")

      # Health check
      :ok = ISIR.health_check()
  """

  @behaviour PrismaticOsintCore.Behaviours.Source

  alias PrismaticOsintCore.Infrastructure.RateLimiter
  require Logger

  @source_name "czech_isir"
  @base_url "https://isir.justice.cz"
  @search_endpoint "#{@base_url}/isir/common/index.do"
  @detail_endpoint "#{@base_url}/isir/ueu/vysledek_lustrace.do"
  # Use vysledek_lustrace.do for ICO search - supports aktualnost parameter for completed insolvencies
  @ico_search_endpoint "#{@base_url}/isir/ueu/vysledek_lustrace.do"

  # ETS cache configuration
  @cache_table :isir_cache
  @cache_ttl :timer.hours(6)

  # Circuit breaker configuration
  @circuit_breaker_key :isir_circuit_breaker
  @circuit_breaker_threshold 3
  @circuit_breaker_timeout 60_000

  ## Source Behaviour Implementation

  @impl true
  def search(query, opts \\ []) do
    case String.trim(query) do
      "" ->
        {:error, :empty_query}

      trimmed_query ->
        search_type = Keyword.get(opts, :search_type, :auto_detect)
        actual_search_type = determine_search_type(trimmed_query, search_type)

        Logger.info("ISIR search (#{actual_search_type}): #{trimmed_query}")

        with :ok <- check_circuit_breaker(),
             :ok <- RateLimiter.check_rate_limit(@source_name),
             {:ok, proceedings} <- do_search(trimmed_query, actual_search_type) do
          results = Enum.map(proceedings, &format_search_result/1)
          {:ok, results}
        else
          {:error, :rate_limited} = error ->
            Logger.info("ISIR rate limited")
            error

          {:error, :circuit_open} = error ->
            Logger.warning("ISIR circuit breaker is open")
            error

          {:error, reason} = error ->
            record_failure()
            Logger.error("ISIR search failed: #{inspect(reason)}")
            error
        end
    end
  end

  @impl true
  def get_details(source_id, _opts \\ []) do
    case String.trim(source_id) do
      "" ->
        {:error, :invalid_source_id}

      case_number ->
        Logger.info("ISIR detail fetch: #{case_number}")

        # Check ETS cache first
        cache_key = "detail:#{case_number}"

        case :ets.lookup(@cache_table, cache_key) do
          [{^cache_key, cached_details, timestamp}] ->
            if System.monotonic_time(:millisecond) - timestamp < @cache_ttl do
              Logger.debug("ISIR cache hit for: #{case_number}")
              {:ok, cached_details}
            else
              :ets.delete(@cache_table, cache_key)
              fetch_and_cache_details(case_number, cache_key)
            end

          [] ->
            fetch_and_cache_details(case_number, cache_key)
        end
    end
  end

  @impl true
  def health_check do
    case Req.get(@base_url, receive_timeout: 10_000) do
      {:ok, %Req.Response{status: status}} when status in 200..299 ->
        reset_circuit_breaker()
        :ok

      {:ok, %Req.Response{status: status}} ->
        Logger.warning("ISIR health check failed with status: #{status}")
        {:error, {:http_error, status}}

      {:error, reason} ->
        Logger.error("ISIR health check failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @impl true
  def rate_limit_info do
    status = RateLimiter.get_status(@source_name)

    if status do
      %PrismaticOsintCore.Behaviours.Source.RateLimitStatus{
        limit: status.max_tokens,
        remaining: trunc(status.current_tokens),
        reset_at: DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), 1, :second),
        current_usage: (status.max_tokens - status.current_tokens) / status.max_tokens
      }
    else
      %PrismaticOsintCore.Behaviours.Source.RateLimitStatus{
        limit: 10,
        remaining: 10,
        reset_at: DateTime.utc_now() |> DateTime.truncate(:second),
        current_usage: 0.0
      }
    end
  end

  ## Public Convenience Functions

  @doc """
  Search for insolvency proceedings by debtor name.
  """
  def search_by_name(debtor_name), do: search(debtor_name, search_type: :name)

  @doc """
  Search for insolvency proceedings by IČO.
  """
  def search_by_ico(ico), do: search(ico, search_type: :ico)

  @doc """
  Get detailed insolvency proceeding information.
  """
  def get_proceeding_details(case_number), do: get_details(case_number)

  ## Private Implementation

  def init do
    # Create ETS cache table
    :ets.new(@cache_table, [
      :set,
      :named_table,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    Logger.info("ISIR client initialized with ETS caching")
  end

  defp determine_search_type(query, :auto_detect) do
    # IČO is 8 digits, possibly with spaces
    if String.replace(query, ~r/\s/, "") |> String.match?(~r/^\d{8}$/) do
      :ico
    else
      :name
    end
  end

  defp determine_search_type(_query, search_type), do: search_type

  defp do_search(query, search_type) do
    params = build_search_params(query, search_type)

    # Use appropriate endpoint - ICO search uses vysledek_lustrace.do for aktualnost parameter support
    endpoint = if search_type == :ico, do: @ico_search_endpoint, else: @search_endpoint

    case Req.get(endpoint, params: params, receive_timeout: 30_000) do
      {:ok, %Req.Response{status: 200, body: html_body}} ->
        record_success()
        parse_search_results(html_body, search_type, query)

      {:ok, %Req.Response{status: 404}} ->
        record_success()
        Logger.info("No ISIR proceedings found for: #{query}")
        {:ok, []}

      {:ok, %Req.Response{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp build_search_params(query, :name) do
    [
      {"jmeno", sanitize_query(query)},
      {"oddil", "subjekt"}
    ]
  end

  defp build_search_params(query, :ico) do
    sanitized_ico = String.replace(query, ~r/\D/, "")

    [
      {"ic", sanitized_ico},
      {"oddil", "subjekt"},
      # CRITICAL: Include both current AND completed insolvencies for CER compliance
      # Without this parameter, only active insolvencies are returned (false negatives)
      {"aktualnost", "AKTUALNI_I_UKONCENA"}
    ]
  end

  defp sanitize_query(query) do
    query
    |> String.trim()
    |> String.replace(~r/[^\p{L}\p{N}\s\-\.]/u, "")
    |> String.slice(0..100)
  end

  defp fetch_and_cache_details(case_number, cache_key) do
    with :ok <- check_circuit_breaker(),
         :ok <- RateLimiter.check_rate_limit(@source_name),
         {:ok, details} <- do_get_details(case_number) do
      # Cache the result
      timestamp = System.monotonic_time(:millisecond)
      :ets.insert(@cache_table, {cache_key, details, timestamp})
      Logger.debug("ISIR cached details for: #{case_number}")

      {:ok, details}
    else
      {:error, :rate_limited} = error ->
        Logger.info("ISIR rate limited")
        error

      {:error, :circuit_open} = error ->
        Logger.warning("ISIR circuit breaker is open")
        error

      {:error, reason} = error ->
        record_failure()
        Logger.error("ISIR detail fetch failed: #{inspect(reason)}")
        error
    end
  end

  defp do_get_details(case_number) do
    params = [{"vec", case_number}]

    case Req.get(@detail_endpoint, params: params, receive_timeout: 30_000) do
      {:ok, %Req.Response{status: 200, body: html_body}} ->
        record_success()
        parse_proceeding_details(html_body, case_number)

      {:ok, %Req.Response{status: 404}} ->
        {:error, :not_found}

      {:ok, %Req.Response{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp format_search_result(proceeding) do
    %{
      source: :czech_isir,
      source_id: proceeding.case_number,
      title: "ISIR #{proceeding.proceeding_type}: #{proceeding.debtor_name}",
      url: "#{@detail_endpoint}?vec=#{URI.encode(proceeding.case_number)}",
      data: %{
        case_number: proceeding.case_number,
        court: proceeding.court,
        debtor_name: proceeding.debtor_name,
        debtor_ico: proceeding.debtor_ico,
        proceeding_type: proceeding.proceeding_type,
        filing_date: proceeding.filing_date,
        status: proceeding.status,
        administrator_name: proceeding.administrator_name
      },
      confidence: calculate_confidence(proceeding),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        source: "ISIR",
        data_type: "insolvency_proceeding",
        last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }
  end

  defp calculate_confidence(proceeding) do
    base_confidence = 0.7

    confidence_adjustments = [
      if(proceeding.debtor_ico, do: 0.15, else: 0.0),
      if(proceeding.filing_date, do: 0.1, else: 0.0),
      if(proceeding.administrator_name && proceeding.administrator_name != "",
        do: 0.05,
        else: 0.0
      )
    ]

    (base_confidence + Enum.sum(confidence_adjustments))
    |> min(1.0)
    |> Float.round(2)
  end

  ## HTML Parsing Functions

  defp parse_search_results(html, search_type, search_term) do
    Logger.debug("Parsing ISIR search results with Floki (#{search_type}): #{search_term}")

    with {:ok, document} <- Floki.parse_document(html),
         proceedings <- extract_isir_search_proceedings(document, search_type, search_term) do
      {:ok, proceedings}
    else
      {:error, reason} ->
        Logger.warning("Failed to parse ISIR HTML: #{inspect(reason)}")
        {:ok, []}
    end
  end

  defp extract_isir_search_proceedings(document, search_type, search_term) do
    document
    |> Floki.find("tr.result, table.isir-table tbody tr, .proceeding-row")
    |> Enum.map(&extract_isir_proceeding_from_row(&1, search_type, search_term))
    |> Enum.reject(&is_nil/1)
  end

  defp extract_isir_proceeding_from_row(row, search_type, search_term) do
    case_number =
      row
      |> Floki.find(".case-number, td:nth-child(1), .spisovazn")
      |> Floki.text()
      |> String.trim()

    court = row |> Floki.find(".court, td:nth-child(2), .soud") |> Floki.text() |> String.trim()

    debtor_name =
      row |> Floki.find(".debtor, td:nth-child(3), .dluznik") |> Floki.text() |> String.trim()

    debtor_ico = row |> Floki.find(".ico, .ic, td:nth-child(4)") |> Floki.text() |> String.trim()

    proceeding_type_text =
      row |> Floki.find(".type, .druh, td:nth-child(5)") |> Floki.text() |> String.trim()

    filing_date_text =
      row |> Floki.find(".filing-date, .datum, td:nth-child(6)") |> Floki.text() |> String.trim()

    status_text =
      row |> Floki.find(".status, .stav, td:nth-child(7)") |> Floki.text() |> String.trim()

    administrator =
      row
      |> Floki.find(".administrator, .spravce, td:nth-child(8)")
      |> Floki.text()
      |> String.trim()

    # Skip rows with no case number
    if case_number != "" do
      %{
        case_number: case_number,
        court: court,
        debtor_name: if(debtor_name != "", do: debtor_name, else: search_term),
        debtor_ico: if(search_type == :ico, do: search_term, else: debtor_ico),
        proceeding_type: normalize_proceeding_type(proceeding_type_text),
        filing_date: parse_isir_date(filing_date_text),
        status: normalize_isir_status(status_text),
        administrator_name: administrator,
        source_url: @search_endpoint
      }
    else
      nil
    end
  end

  defp parse_proceeding_details(html, case_number) do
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
      source_url: "#{@detail_endpoint}?vec=#{URI.encode(case_number)}",
      raw_html: nil
    }
  end

  ## Helper Functions

  defp extract_isir_field(document, field_names) when is_list(field_names) do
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

  defp parse_isir_date(date_text) when is_binary(date_text) do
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

  defp parse_isir_date(_), do: nil

  defp normalize_proceeding_type(type_text) do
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
    status_lower = String.downcase(status_text)

    cond do
      String.contains?(status_lower, ["aktivní", "probíhá", "active"]) -> "active"
      String.contains?(status_lower, ["ukončen", "concluded", "skončen"]) -> "concluded"
      String.contains?(status_lower, ["čeká", "pending", "očekává"]) -> "pending"
      String.contains?(status_lower, ["zamítnut", "rejected", "dismissed"]) -> "rejected"
      true -> status_text
    end
  end

  defp normalize_debtor_type(type_text) do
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

  ## Circuit Breaker Implementation

  defp check_circuit_breaker do
    case Process.get(@circuit_breaker_key) do
      {failures, last_failure} when failures >= @circuit_breaker_threshold ->
        time_since_failure = System.monotonic_time(:millisecond) - last_failure

        if time_since_failure >= @circuit_breaker_timeout do
          Logger.info("ISIR circuit breaker timeout expired, allowing request")
          :ok
        else
          {:error, :circuit_open}
        end

      _ ->
        :ok
    end
  end

  defp record_success do
    Process.put(@circuit_breaker_key, {0, nil})
  end

  defp record_failure do
    case Process.get(@circuit_breaker_key) do
      {failures, _} ->
        new_failures = failures + 1
        Process.put(@circuit_breaker_key, {new_failures, System.monotonic_time(:millisecond)})

        if new_failures >= @circuit_breaker_threshold do
          Logger.error("ISIR circuit breaker opened after #{new_failures} failures")
        end

      nil ->
        Process.put(@circuit_breaker_key, {1, System.monotonic_time(:millisecond)})
    end
  end

  defp reset_circuit_breaker do
    Process.put(@circuit_breaker_key, {0, nil})
  end
end
