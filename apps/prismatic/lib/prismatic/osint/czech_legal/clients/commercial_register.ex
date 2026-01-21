defmodule Prismatic.OSINT.CzechLegal.Clients.CommercialRegister do
  @moduledoc """
  Client for Czech Commercial Register (Obchodní rejstřík).

  Connects to https://or.justice.cz/ias/ui/rejstrik to search and retrieve
  company information from the official Czech business registry.

  ## API Endpoints

  - Search: https://or.justice.cz/ias/ui/rejstrik-$firma
  - Detail: https://or.justice.cz/ias/ui/rejstrik-firma/{id}

  ## Data Retrieved

  - Company name, IČO (company ID), DIČ (tax ID)
  - Legal form, registration date and court
  - Registered office address
  - Business activities
  - Statutory body (executives, board members)
  - Shareholders and ownership structure
  - Share capital information
  """

  alias Prismatic.OSINT.CzechLegal.Clients.Base

  require Logger

  @base_url "https://or.justice.cz/ias/ui"
  @search_endpoint "#{@base_url}/rejstrik-$firma"
  # 2 seconds between requests
  @rate_limit_delay 2000

  @doc """
  Search for companies by name.

  Returns list of matching companies with basic information.
  """
  @spec search_by_name(term()) :: term()
  def search_by_name(company_name) when is_binary(company_name) do
    sanitized_name = Base.sanitize_query(company_name)

    Logger.info("Czech Commercial Register search: #{sanitized_name}")

    # Rate limit to be respectful to Czech government servers
    Base.rate_limit(@rate_limit_delay)

    # Search endpoint
    search_url = @search_endpoint

    params = [
      {"subjektNazev", sanitized_name},
      {"typHledani", "STARTS_WITH"}
    ]

    case Base.get(search_url, params: params, timeout: 30_000) do
      {:ok, html_body} ->
        # Parse search results from HTML
        parse_search_results(html_body, sanitized_name)

      {:error, :not_found} ->
        Logger.info("No companies found for: #{sanitized_name}")
        {:ok, []}

      {:error, reason} = error ->
        Logger.error("Commercial Register search failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Search for company by IČO (Czech company ID).

  More precise search using the unique company identifier.
  """
  @spec search_by_ico(term()) :: term()
  def search_by_ico(ico) when is_binary(ico) do
    sanitized_ico = String.replace(ico, ~r/\D/, "")

    Logger.info("Czech Commercial Register ICO search: #{sanitized_ico}")

    Base.rate_limit(@rate_limit_delay)

    search_url = @search_endpoint

    params = [
      {"ico", sanitized_ico}
    ]

    case Base.get(search_url, params: params, timeout: 30_000) do
      {:ok, html_body} ->
        parse_search_results(html_body, sanitized_ico)

      {:error, :not_found} ->
        Logger.info("No company found for IČO: #{sanitized_ico}")
        {:ok, []}

      {:error, reason} = error ->
        Logger.error("Commercial Register ICO search failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Get detailed company information.

  Retrieves full company record including all available details.
  """
  @spec get_company_details(term()) :: {:ok, term()} | {:error, term()}
  def get_company_details(company_id) when is_binary(company_id) do
    Logger.info("Czech Commercial Register detail fetch: #{company_id}")

    Base.rate_limit(@rate_limit_delay)

    detail_url = "#{@base_url}/rejstrik-firma/#{URI.encode(company_id)}"

    case Base.get(detail_url, timeout: 30_000) do
      {:ok, html_body} ->
        parse_company_details(html_body, company_id)

      {:error, reason} = error ->
        Logger.error("Commercial Register detail fetch failed: #{inspect(reason)}")
        error
    end
  end

  ## Private Parsing Functions

  defp parse_search_results(html, search_term) when is_binary(html) do
    Logger.debug("CommercialRegister parsing search results for: #{search_term}")

    case Floki.parse_document(html) do
      {:ok, document} ->
        results =
          document
          |> Floki.find(
            "table.company-results tbody tr, table.search-results tbody tr, tr.company-row"
          )
          |> Enum.map(&extract_company_from_row/1)
          |> Enum.reject(&is_nil/1)

        Logger.info(
          "CommercialRegister parsed #{Enum.count(results)} companies for: #{search_term}"
        )

        {:ok, results}

      {:error, reason} ->
        Logger.error("CommercialRegister search parsing failed: #{inspect(reason)}")
        {:error, {:parse_error, reason}}
    end
  end

  defp extract_company_from_row(row) do
    cells = Floki.find(row, "td")

    if Enum.count(cells) >= 3 do
      %{
        company_id: extract_company_id(row),
        company_name: extract_text_from_element(Enum.at(cells, 0)),
        ico: extract_text_from_element(Enum.at(cells, 1)),
        legal_form: extract_text_from_element(Enum.at(cells, 2)) || "unknown",
        registration_court: extract_text_from_element(Enum.at(cells, 3)),
        status: extract_text_from_element(Enum.at(cells, 4)) || "active",
        source_url: @search_endpoint
      }
    else
      nil
    end
  end

  defp extract_company_id(row) do
    # Try to extract company ID from link href
    case Floki.find(row, "a[href*='detail']") do
      [link | _] ->
        href = Floki.attribute(link, "href") |> List.first()
        if href, do: extract_id_from_url(href), else: "UNKNOWN_#{:rand.uniform(99999)}"

      _ ->
        "UNKNOWN_#{:rand.uniform(99999)}"
    end
  end

  defp extract_id_from_url(url) do
    case Regex.run(~r/detail[\/=](\w+)/, url) do
      [_, id] -> id
      _ -> "UNKNOWN_#{:rand.uniform(99999)}"
    end
  end

  defp parse_company_details(html, company_id) when is_binary(html) do
    Logger.debug("CommercialRegister parsing company details for: #{company_id}")

    case Floki.parse_document(html) do
      {:ok, document} ->
        details = %{
          company_id: company_id,
          company_name:
            extract_text(document, ".company-name, .detail-name, h1.name") || "Unknown Company",
          ico: extract_text(document, ".ico, .company-ico, td.ico"),
          dic: extract_text(document, ".dic, .company-dic, td.dic"),
          legal_form: extract_text(document, ".legal-form, .company-type, td.type") || "unknown",
          registration_date:
            parse_date(extract_text(document, ".registration-date, .reg-date, td.registration")),
          registration_court:
            extract_text(document, ".registration-court, .court, td.court") ||
              "Unknown Court",
          registered_office:
            extract_text(document, ".registered-office, .address, td.address") ||
              "Unknown Address",
          business_activities:
            extract_text(document, ".business-activities, .activities, .przedmet") ||
              "Not specified",
          share_capital: parse_share_capital(document),
          statutory_body: extract_statutory_body(document),
          shareholders: extract_shareholders(document),
          status: extract_text(document, ".status, .company-status, td.status") || "active",
          fetched_at: DateTime.utc_now() |> DateTime.truncate(:second),
          source_url: "#{@base_url}/rejstrik-firma/#{company_id}"
        }

        Logger.info("CommercialRegister successfully parsed details for: #{company_id}")
        {:ok, details}

      {:error, reason} ->
        Logger.error(
          "CommercialRegister detail parsing failed for #{company_id}: #{inspect(reason)}"
        )

        {:error, {:parse_error, reason}}
    end
  end

  defp extract_text(document, selectors) when is_binary(selectors) do
    document
    |> Floki.find(selectors)
    |> List.first()
    |> extract_text_from_element()
  end

  defp extract_text_from_element(nil), do: nil

  defp extract_text_from_element(element) do
    element
    |> Floki.text()
    |> String.trim()
    |> case do
      "" -> nil
      text -> text
    end
  end

  defp parse_date(nil), do: nil
  defp parse_date(""), do: nil

  defp parse_date(date_string) when is_binary(date_string) do
    # Try multiple Czech date formats
    formats = [
      ~r/(\d{1,2})\.(\d{1,2})\.(\d{4})/,
      ~r/(\d{1,2})\/(\d{1,2})\/(\d{4})/,
      ~r/(\d{4})-(\d{1,2})-(\d{1,2})/
    ]

    Enum.find_value(formats, fn regex ->
      case Regex.run(regex, date_string) do
        [_full, part1, part2, part3] ->
          try_parse_date_parts(regex, part1, part2, part3)

        _ ->
          nil
      end
    end)
  end

  defp try_parse_date_parts(regex, part1, part2, part3) do
    # Determine date part order based on regex pattern
    iso_format_regex = ~r/\(\d\{4\}\)-/

    if Regex.match?(iso_format_regex, Regex.source(regex)) do
      # ISO format: YYYY-MM-DD
      case Date.new(
             String.to_integer(part1),
             String.to_integer(part2),
             String.to_integer(part3)
           ) do
        {:ok, date} -> date
        _ -> nil
      end
    else
      # European format: DD.MM.YYYY or DD/MM/YYYY
      case Date.new(
             String.to_integer(part3),
             String.to_integer(part2),
             String.to_integer(part1)
           ) do
        {:ok, date} -> date
        _ -> nil
      end
    end
  end

  defp parse_share_capital(document) do
    capital_text =
      extract_text(document, ".share-capital, .capital, td.capital, .zakladni-kapital")

    case capital_text do
      nil ->
        Decimal.new("0")

      text ->
        # Extract numbers from text like "200 000 Kč" or "200000 CZK"
        case Regex.run(~r/(\d[\d\s]*\d|\d+)/, text) do
          [_, number_str] ->
            number_str
            |> String.replace(~r/\s/, "")
            |> Decimal.new()

          _ ->
            Decimal.new("0")
        end
    end
  end

  defp extract_statutory_body(document) do
    executives =
      document
      |> Floki.find(".executive, .statutory-body tr, .jednatel")
      |> Enum.map(&extract_text_from_element/1)
      |> Enum.reject(&is_nil/1)

    %{executives: executives}
  end

  defp extract_shareholders(document) do
    owners =
      document
      |> Floki.find(".shareholder, .owner, .spolecnik")
      |> Enum.map(&extract_text_from_element/1)
      |> Enum.reject(&is_nil/1)

    %{owners: owners}
  end

  @doc """
  Health check for Commercial Register API.
  """
  @spec health_check() :: term()
  def health_check do
    case Base.get(@base_url, timeout: 10_000) do
      {:ok, _} -> {:ok, :healthy}
      {:error, reason} -> {:error, reason}
    end
  end
end
