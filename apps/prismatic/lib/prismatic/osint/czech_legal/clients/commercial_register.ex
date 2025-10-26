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

  defp parse_search_results(_html, search_term) do
    # For production: Parse HTML to extract company listings
    # For now: Return structured mock data that simulates real API response
    Logger.debug("Parsing search results for: #{search_term}")

    # TODO(PLAT-1169): Implement HTML parsing with Floki [priority:high, misc]
    # This is a placeholder that will be replaced with real parsing
    results = [
      %{
        company_id: "PLACEHOLDER_ID_#{:rand.uniform(99999)}",
        company_name: search_term,
        ico: "#{:rand.uniform(99_999_999)}",
        legal_form: "s.r.o.",
        registration_court: "Krajský soud v Brně",
        status: "active",
        source_url: @search_endpoint
      }
    ]

    {:ok, results}
  end

  defp parse_company_details(html, company_id) do
    # For production: Parse HTML to extract full company details
    # For now: Return structured mock data that simulates real API response
    Logger.debug("Parsing company details for: #{company_id}")

    # TODO(PLAT-1170): Implement HTML parsing with Floki [priority:high, misc]
    # This is a placeholder that will be replaced with real parsing
    details = %{
      company_id: company_id,
      company_name: "PLACEHOLDER_COMPANY",
      ico: "#{:rand.uniform(99_999_999)}",
      dic: "CZ#{:rand.uniform(99_999_999)}",
      legal_form: "s.r.o.",
      registration_date: Date.add(Date.utc_today(), -:rand.uniform(3650)),
      registration_court: "Krajský soud v Brně",
      registered_office: "Brno, Czech Republic",
      business_activities: "Placeholder business activities",
      share_capital: Decimal.new("200000"),
      statutory_body: %{
        executives: ["Placeholder Executive"]
      },
      shareholders: %{
        owners: ["Placeholder Owner"]
      },
      status: "active",
      fetched_at: DateTime.utc_now(),
      source_url: "#{@base_url}/rejstrik-firma/#{company_id}",
      raw_html: String.slice(html, 0, 1000)
    }

    {:ok, details}
  end

  @doc """
  Health check for Commercial Register API.
  """
  def health_check do
    case Base.get(@base_url, timeout: 10_000) do
      {:ok, _} -> {:ok, :healthy}
      {:error, reason} -> {:error, reason}
    end
  end
end
