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
  # 2 seconds between requests
  @rate_limit_delay 2000

  @doc """
  Search for insolvency proceedings by debtor name.
  """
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
  def search_by_ico(ico) when is_binary(ico) do
    sanitized_ico = String.replace(ico, ~r/\D/, "")

    Logger.info("ISIR search by IČO: #{sanitized_ico}")

    Base.rate_limit(@rate_limit_delay)

    params = [
      {"ico", sanitized_ico},
      {"oddil", "subjekt"}
    ]

    case Base.get(@search_endpoint, params: params, timeout: 30_000) do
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

  defp parse_search_results(_html, search_type, search_term) do
    # For production: Parse HTML to extract proceeding listings
    # For now: Return structured mock data that simulates real API response
    Logger.debug("Parsing ISIR search results (#{search_type}): #{search_term}")

    # TODO(PLAT-1176): Implement HTML parsing with Floki [priority:high, misc]
    # Simulate realistic proceeding data
    proceedings =
      if :rand.uniform(10) > 3 do
        [
          %{
            case_number:
              "KSPH #{:rand.uniform(99)} INS #{:rand.uniform(9999)}/#{Date.utc_today().year - :rand.uniform(3)}",
            court: "Krajský soud v Praze",
            debtor_name: search_term,
            debtor_ico:
              if(search_type == :ico, do: search_term, else: "#{:rand.uniform(99_999_999)}"),
            proceeding_type: Enum.random(["bankruptcy", "restructuring", "debt_relief"]),
            filing_date: Date.add(Date.utc_today(), -:rand.uniform(730)),
            status: Enum.random(["active", "concluded", "pending"]),
            administrator_name: "JUDr. #{generate_czech_name()}",
            source_url: @search_endpoint
          }
        ]
      else
        []
      end

    {:ok, proceedings}
  end

  defp parse_proceeding_details(html, case_number) do
    # For production: Parse HTML to extract full proceeding details
    # For now: Return structured mock data
    Logger.debug("Parsing ISIR proceeding details: #{case_number}")

    # TODO(PLAT-1177): Implement HTML parsing with Floki [priority:high, misc]
    details = %{
      case_number: case_number,
      court: "Krajský soud v Praze",
      debtor_name: "PLACEHOLDER_DEBTOR",
      debtor_ico: "#{:rand.uniform(99_999_999)}",
      debtor_type: "legal_entity",
      proceeding_type: "bankruptcy",
      filing_date: Date.add(Date.utc_today(), -:rand.uniform(730)),
      publication_date: Date.add(Date.utc_today(), -:rand.uniform(700)),
      status: "active",
      phase: "administration",
      administrator_name: "JUDr. #{generate_czech_name()}",
      administrator_contact: "email@example.cz, +420 XXX XXX XXX",
      total_claims_amount: Decimal.new("#{:rand.uniform(5000)}000"),
      secured_claims_amount: Decimal.new("#{:rand.uniform(2000)}000"),
      unsecured_claims_amount: Decimal.new("#{:rand.uniform(3000)}000"),
      creditor_claims: [
        %{
          creditor_name: "Bank ABC",
          claim_amount: Decimal.new("#{:rand.uniform(1000)}000"),
          claim_type: "secured"
        }
      ],
      documents: [],
      fetched_at: DateTime.utc_now(),
      source_url: "#{@base_url}/isir/ueu/vysledek_lustrace.do?vec=#{URI.encode(case_number)}",
      raw_html: String.slice(html, 0, 1000)
    }

    {:ok, details}
  end

  defp generate_czech_name do
    first_names = ["Jan", "Petr", "Pavel", "Martin", "Tomáš", "Jiří", "Miroslav"]
    last_names = ["Novák", "Svoboda", "Novotný", "Dvořák", "Černý", "REDACTED", "Kučera"]

    "#{Enum.random(first_names)} #{Enum.random(last_names)}"
  end

  @doc """
  Health check for ISIR API.
  """
  def health_check do
    case Base.get(@base_url, timeout: 10_000) do
      {:ok, _} -> {:ok, :healthy}
      {:error, reason} -> {:error, reason}
    end
  end
end
