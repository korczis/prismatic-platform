defmodule Prismatic.OSINT.CzechLegal.Clients.ISIR do
  @moduledoc """
  Client for Czech ISIR insolvency register.

  Connects to https://isir.justice.cz to search and retrieve insolvency
  proceedings, bankruptcy cases, and restructuring proceedings.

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
  """

  alias Prismatic.OSINT.CzechLegal.Clients.Base

  require Logger

  @base_url "https://isir.justice.cz"
  @search_endpoint "#{@base_url}/isir/common/index.do"
  # Use vysledek_lustrace.do for ICO search - supports aktualnost parameter
  @ico_search_endpoint "#{@base_url}/isir/ueu/vysledek_lustrace.do"
  # 2 seconds between requests
  @rate_limit_delay 2000

  @doc """
  Search for insolvency proceedings by debtor name.
  """
  @spec search_by_name(term()) :: term()
  def search_by_name(debtor_name) when is_binary(debtor_name) do
    sanitized_name = Base.sanitize_query(debtor_name)

    Logger.info("ISIR search by name: #{sanitized_name}")

    Base.rate_limit(@rate_limit_delay)

    params = [
      {"jmeno", sanitized_name},
      {"oddil", "subjekt"}
    ]

    case Base.get(@search_endpoint, params: params, timeout: 30_000) do
      {:ok, html_body} ->
        parse_search_results(html_body, :name, sanitized_name)

      {:error, :not_found} ->
        Logger.info("No ISIR proceedings found for: #{sanitized_name}")
        {:ok, []}

      {:error, reason} = error ->
        Logger.error("ISIR search failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Search for insolvency proceedings by IČO.
  """
  @spec search_by_ico(term()) :: term()
  def search_by_ico(ico) when is_binary(ico) do
    sanitized_ico = String.replace(ico, ~r/\D/, "")

    Logger.info("ISIR search by IČO: #{sanitized_ico}")

    Base.rate_limit(@rate_limit_delay)

    params = [
      {"ic", sanitized_ico},
      {"oddil", "subjekt"},
      # CRITICAL: Include both current AND completed insolvencies for CER compliance
      # Without this parameter, only active insolvencies are returned (false negatives)
      {"aktualnost", "AKTUALNI_I_UKONCENA"}
    ]

    # Use vysledek_lustrace.do endpoint which supports aktualnost parameter
    case Base.get(@ico_search_endpoint, params: params, timeout: 30_000) do
      {:ok, html_body} ->
        parse_search_results(html_body, :ico, sanitized_ico)

      {:error, :not_found} ->
        Logger.info("No ISIR proceedings found for IČO: #{sanitized_ico}")
        {:ok, []}

      {:error, reason} = error ->
        Logger.error("ISIR ICO search failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Get detailed insolvency proceeding information.
  """
  @spec get_proceeding_details(term()) :: {:ok, term()} | {:error, term()}
  def get_proceeding_details(case_number) when is_binary(case_number) do
    Logger.info("ISIR proceeding detail fetch: #{case_number}")

    Base.rate_limit(@rate_limit_delay)

    params = [
      {"vec", case_number}
    ]

    detail_url = "#{@base_url}/isir/ueu/vysledek_lustrace.do"

    case Base.get(detail_url, params: params, timeout: 30_000) do
      {:ok, html_body} ->
        parse_proceeding_details(html_body, case_number)

      {:error, reason} = error ->
        Logger.error("ISIR detail fetch failed: #{inspect(reason)}")
        error
    end
  end

  ## Private Parsing Functions

  defp parse_search_results(html, search_type, search_term) do
    # Production HTML parsing with Floki for ISIR insolvency search results
    Logger.debug("Parsing ISIR search results with Floki (#{search_type}): #{search_term}")

    with {:ok, document} <- Floki.parse_document(html),
         proceedings <- extract_isir_search_proceedings(document, search_type, search_term) do
      {:ok, proceedings}
    else
      {:error, reason} ->
        Logger.warning("Failed to parse ISIR HTML: #{inspect(reason)}, returning empty")
        {:ok, []}
    end
  end

  defp extract_isir_search_proceedings(document, search_type, search_term) do
    # Extract proceeding entries from ISIR search results
    # ISIR typically uses tables with class "result-table" or "isir-table"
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
    case Base.get(@base_url, timeout: 10_000) do
      {:ok, _} -> {:ok, :healthy}
      {:error, reason} -> {:error, reason}
    end
  end
end
