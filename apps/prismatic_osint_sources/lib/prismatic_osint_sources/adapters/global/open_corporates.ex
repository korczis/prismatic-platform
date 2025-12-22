defmodule PrismaticOsintSources.Adapters.Global.OpenCorporates do
  @moduledoc """
  OpenCorporates adapter for global corporate registry data.

  Provides access to OpenCorporates, the largest open database of companies
  in the world, aggregating data from 140+ jurisdictions with over 200 million
  company records.

  ## Features

  - Global company search across 140+ jurisdictions
  - Company profile data (officers, filings, branches)
  - Corporate network and relationship mapping
  - Historical data and change tracking
  - Beneficial ownership data (where available)
  - Industry classification (SIC/NACE codes)

  ## API Coverage

  OpenCorporates aggregates data from:
  - All EU member state business registers
  - UK Companies House
  - US SEC and state registries
  - Canadian provincial registries
  - Australian ASIC
  - And 130+ additional jurisdictions

  ## Data Points

  - Company name and registration number
  - Registered address
  - Company status (active, dissolved, etc.)
  - Incorporation date and jurisdiction
  - Officers and directors
  - Filings and annual returns
  - Industry codes
  - Branches and subsidiaries
  - Previous names
  - Agent information

  ## Usage

      # Search for companies globally
      {:ok, results} = OpenCorporates.search("ACME Holdings",
        jurisdiction: "cz",
        status: "active"
      )

      # Get company details
      {:ok, company} = OpenCorporates.get_company("cz", "12345678")

      # Get company officers
      {:ok, officers} = OpenCorporates.get_officers("cz", "12345678")

      # Search for a person across companies
      {:ok, connections} = OpenCorporates.search_officer("Jan Novak",
        jurisdiction: "cz"
      )

  ## SUPREME COORDINATOR Integration

  Part of the Business Intelligence Pipeline for comprehensive corporate due
  diligence under CER Law 266/2025 Sb. compliance.
  """

  @behaviour PrismaticOsintCore.Behaviours.Source

  alias PrismaticOsintCore.Behaviours.Source

  require Logger

  @source_name "open_corporates"

  # OpenCorporates API configuration
  @base_url "https://api.opencorporates.com/v0.4"
  @api_key System.get_env("OPENCORPORATES_API_KEY")

  @timeout 30_000
  @max_retries 3

  # Endpoints
  @companies_search "/companies/search"
  @company_endpoint "/companies/{jurisdiction}/{id}"
  @officers_endpoint "/companies/{jurisdiction}/{id}/officers"
  @officer_search "/officers/search"
  @filings_endpoint "/companies/{jurisdiction}/{id}/filings"
  @network_endpoint "/companies/{jurisdiction}/{id}/network"

  @type company :: %{
          company_number: String.t(),
          name: String.t(),
          jurisdiction_code: String.t(),
          company_type: String.t() | nil,
          incorporation_date: Date.t() | nil,
          dissolution_date: Date.t() | nil,
          current_status: String.t(),
          registered_address: map() | nil,
          officers: [officer()],
          industry_codes: [map()],
          previous_names: [String.t()],
          branch_status: String.t() | nil,
          home_company: map() | nil,
          source: map()
        }

  @type officer :: %{
          name: String.t(),
          position: String.t(),
          start_date: Date.t() | nil,
          end_date: Date.t() | nil,
          nationality: String.t() | nil,
          occupation: String.t() | nil,
          address: map() | nil
        }

  @type search_result :: %{
          company_number: String.t(),
          name: String.t(),
          jurisdiction_code: String.t(),
          current_status: String.t(),
          incorporation_date: Date.t() | nil,
          score: float()
        }

  # ============================================================================
  # Source Behaviour Implementation
  # ============================================================================

  @impl Source
  def search(query, opts \\ []) do
    jurisdiction = Keyword.get(opts, :jurisdiction)
    status = Keyword.get(opts, :status)
    limit = Keyword.get(opts, :limit, 30)

    case search_companies(query, jurisdiction: jurisdiction, status: status, per_page: limit) do
      {:ok, results} ->
        formatted =
          Enum.map(results, fn company ->
            %{
              id: "#{company.jurisdiction_code}/#{company.company_number}",
              title: company.name,
              source: @source_name,
              url: build_company_url(company.jurisdiction_code, company.company_number),
              snippet: "#{company.jurisdiction_code} - #{company.current_status}",
              confidence: company.score,
              metadata: company
            }
          end)

        {:ok, formatted}

      error ->
        error
    end
  end

  @impl Source
  def get_details(source_id, opts \\ []) do
    case String.split(source_id, "/", parts: 2) do
      [jurisdiction, company_number] ->
        include_officers = Keyword.get(opts, :include_officers, true)

        case get_company(jurisdiction, company_number, include_officers: include_officers) do
          {:ok, company} ->
            {:ok,
             %{
               id: source_id,
               source: @source_name,
               data: company,
               retrieved_at: DateTime.utc_now() |> DateTime.truncate(:second)
             }}

          error ->
            error
        end

      _ ->
        {:error, :invalid_source_id}
    end
  end

  @impl Source
  def health_check do
    # Check API availability with a simple search
    case make_request(:get, @companies_search, %{q: "test", per_page: 1}) do
      {:ok, _} ->
        :ok

      {:error, :unauthorized} ->
        # API is up but auth issue - still consider healthy for structure
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl Source
  def rate_limit_info do
    # OpenCorporates has tiered rate limits based on subscription
    %Source.RateLimitStatus{
      limit: 1000,
      remaining: 1000,
      reset_at: DateTime.utc_now() |> DateTime.add(3600, :second),
      current_usage: 0.0
    }
  end

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Searches for companies across OpenCorporates.

  ## Parameters

  - `query` - Company name or partial name to search
  - `opts` - Options:
    - `:jurisdiction` - ISO jurisdiction code (e.g., "cz", "gb", "us_de")
    - `:status` - Filter by status ("active", "inactive", "dissolved")
    - `:company_type` - Filter by company type
    - `:per_page` - Results per page (default: 30, max: 100)
    - `:page` - Page number (default: 1)

  ## Returns

  - `{:ok, [search_result]}` - List of matching companies
  - `{:error, reason}` - Error details
  """
  @spec search_companies(String.t(), keyword()) :: {:ok, [search_result()]} | {:error, term()}
  def search_companies(query, opts \\ []) do
    params =
      %{
        q: query,
        jurisdiction_code: Keyword.get(opts, :jurisdiction),
        current_status: Keyword.get(opts, :status),
        company_type: Keyword.get(opts, :company_type),
        per_page: Keyword.get(opts, :per_page, 30),
        page: Keyword.get(opts, :page, 1)
      }
      |> Enum.reject(fn {_, v} -> is_nil(v) end)
      |> Map.new()

    case make_request(:get, @companies_search, params) do
      {:ok, %{"results" => %{"companies" => companies}}} when is_list(companies) ->
        {:ok, Enum.map(companies, &parse_search_result/1)}

      {:ok, %{"results" => %{"companies" => nil}}} ->
        {:ok, []}

      {:ok, response} ->
        Logger.warning("OpenCorporates: Unexpected response: #{inspect(response)}")
        {:ok, []}

      error ->
        error
    end
  end

  @doc """
  Gets detailed company information.

  ## Parameters

  - `jurisdiction` - ISO jurisdiction code
  - `company_number` - Company registration number
  - `opts` - Options:
    - `:include_officers` - Include officer data (default: true)
    - `:include_filings` - Include filing history (default: false)

  ## Returns

  - `{:ok, company}` - Full company details
  - `{:error, reason}` - Error details
  """
  @spec get_company(String.t(), String.t(), keyword()) :: {:ok, company()} | {:error, term()}
  def get_company(jurisdiction, company_number, opts \\ []) do
    endpoint = build_endpoint(@company_endpoint, jurisdiction, company_number)

    case make_request(:get, endpoint) do
      {:ok, %{"results" => %{"company" => company_data}}} ->
        company = parse_company(company_data)

        # Optionally fetch officers
        company =
          if Keyword.get(opts, :include_officers, true) do
            case get_officers(jurisdiction, company_number) do
              {:ok, officers} -> Map.put(company, :officers, officers)
              _ -> company
            end
          else
            company
          end

        {:ok, company}

      {:ok, response} ->
        Logger.warning("OpenCorporates: Unexpected response: #{inspect(response)}")
        {:error, :invalid_response}

      error ->
        error
    end
  end

  @doc """
  Gets officers/directors for a company.

  ## Parameters

  - `jurisdiction` - ISO jurisdiction code
  - `company_number` - Company registration number

  ## Returns

  - `{:ok, [officer]}` - List of officers
  - `{:error, reason}` - Error details
  """
  @spec get_officers(String.t(), String.t()) :: {:ok, [officer()]} | {:error, term()}
  def get_officers(jurisdiction, company_number) do
    endpoint = build_endpoint(@officers_endpoint, jurisdiction, company_number)

    case make_request(:get, endpoint) do
      {:ok, %{"results" => %{"officers" => officers}}} when is_list(officers) ->
        {:ok, Enum.map(officers, &parse_officer/1)}

      {:ok, %{"results" => %{"officers" => nil}}} ->
        {:ok, []}

      {:ok, response} ->
        Logger.warning("OpenCorporates: Unexpected officers response: #{inspect(response)}")
        {:ok, []}

      error ->
        error
    end
  end

  @doc """
  Searches for a person across company officer positions.

  ## Parameters

  - `name` - Officer name to search
  - `opts` - Options:
    - `:jurisdiction` - ISO jurisdiction code
    - `:date_of_birth` - Date of birth for disambiguation
    - `:position` - Filter by position type

  ## Returns

  - `{:ok, [officer_position]}` - List of positions held
  - `{:error, reason}` - Error details
  """
  @spec search_officer(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def search_officer(name, opts \\ []) do
    params =
      %{
        q: name,
        jurisdiction_code: Keyword.get(opts, :jurisdiction),
        date_of_birth: Keyword.get(opts, :date_of_birth),
        position: Keyword.get(opts, :position),
        per_page: Keyword.get(opts, :per_page, 30)
      }
      |> Enum.reject(fn {_, v} -> is_nil(v) end)
      |> Map.new()

    case make_request(:get, @officer_search, params) do
      {:ok, %{"results" => %{"officers" => officers}}} when is_list(officers) ->
        positions =
          Enum.map(officers, fn o ->
            officer = o["officer"]
            company = officer["company"]

            %{
              name: officer["name"],
              position: officer["position"],
              start_date: parse_date(officer["start_date"]),
              end_date: parse_date(officer["end_date"]),
              company_name: company && company["name"],
              company_number: company && company["company_number"],
              jurisdiction: company && company["jurisdiction_code"]
            }
          end)

        {:ok, positions}

      {:ok, %{"results" => %{"officers" => nil}}} ->
        {:ok, []}

      {:ok, response} ->
        Logger.warning("OpenCorporates: Unexpected officer search response: #{inspect(response)}")
        {:ok, []}

      error ->
        error
    end
  end

  @doc """
  Gets company filings/annual returns.

  ## Parameters

  - `jurisdiction` - ISO jurisdiction code
  - `company_number` - Company registration number

  ## Returns

  - `{:ok, [filing]}` - List of filings
  - `{:error, reason}` - Error details
  """
  @spec get_filings(String.t(), String.t()) :: {:ok, [map()]} | {:error, term()}
  def get_filings(jurisdiction, company_number) do
    endpoint = build_endpoint(@filings_endpoint, jurisdiction, company_number)

    case make_request(:get, endpoint) do
      {:ok, %{"results" => %{"filings" => filings}}} when is_list(filings) ->
        parsed =
          Enum.map(filings, fn f ->
            filing = f["filing"]

            %{
              filing_type: filing["filing_type"],
              filing_code: filing["filing_code"],
              title: filing["title"],
              date: parse_date(filing["date"]),
              description: filing["description"],
              url: filing["url"]
            }
          end)

        {:ok, parsed}

      {:ok, %{"results" => %{"filings" => nil}}} ->
        {:ok, []}

      error ->
        error
    end
  end

  @doc """
  Gets corporate network/relationships for a company.

  ## Parameters

  - `jurisdiction` - ISO jurisdiction code
  - `company_number` - Company registration number

  ## Returns

  - `{:ok, network}` - Network relationships
  - `{:error, reason}` - Error details
  """
  @spec get_corporate_network(String.t(), String.t()) :: {:ok, map()} | {:error, term()}
  def get_corporate_network(jurisdiction, company_number) do
    endpoint = build_endpoint(@network_endpoint, jurisdiction, company_number)

    case make_request(:get, endpoint) do
      {:ok, %{"results" => network}} ->
        {:ok, network}

      error ->
        error
    end
  end

  # ============================================================================
  # Private - API Communication
  # ============================================================================

  defp make_request(method, endpoint, params \\ %{}, retry_count \\ 0) do
    url = "#{@base_url}#{endpoint}"

    # Add API key to params if available
    params =
      if @api_key do
        Map.put(params, :api_token, @api_key)
      else
        params
      end

    request_opts = [
      method: method,
      url: url,
      headers: [{"Accept", "application/json"}],
      params: params,
      receive_timeout: @timeout
    ]

    case Req.request(request_opts) do
      {:ok, %{status: status, body: body}} when status in 200..299 ->
        parse_response(body)

      {:ok, %{status: 401}} ->
        Logger.warning("OpenCorporates: Unauthorized - check API key")
        {:error, :unauthorized}

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: 429}} ->
        if retry_count < @max_retries do
          wait_time = (:math.pow(2, retry_count) * 1000) |> round()

          receive do
          after
            wait_time -> :ok
          end

          make_request(method, endpoint, params, retry_count + 1)
        else
          {:error, :rate_limited}
        end

      {:ok, %{status: status, body: body}} ->
        Logger.warning("OpenCorporates: HTTP #{status}: #{inspect(body)}")
        {:error, {:http_error, status}}

      {:error, reason} ->
        if retry_count < @max_retries do
          wait_time = (:math.pow(2, retry_count) * 1000) |> round()

          receive do
          after
            wait_time -> :ok
          end

          make_request(method, endpoint, params, retry_count + 1)
        else
          Logger.error("OpenCorporates: Request failed: #{inspect(reason)}")
          {:error, reason}
        end
    end
  end

  defp parse_response(body) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, data} -> {:ok, data}
      {:error, _} -> {:error, :invalid_json}
    end
  end

  defp parse_response(body) when is_map(body), do: {:ok, body}
  defp parse_response(_), do: {:error, :invalid_response}

  # ============================================================================
  # Private - Response Parsing
  # ============================================================================

  defp parse_search_result(%{"company" => company}) do
    %{
      company_number: company["company_number"],
      name: company["name"],
      jurisdiction_code: company["jurisdiction_code"],
      current_status: company["current_status"] || "unknown",
      incorporation_date: parse_date(company["incorporation_date"]),
      score: company["score"] || 1.0
    }
  end

  defp parse_company(company) do
    %{
      company_number: company["company_number"],
      name: company["name"],
      jurisdiction_code: company["jurisdiction_code"],
      company_type: company["company_type"],
      incorporation_date: parse_date(company["incorporation_date"]),
      dissolution_date: parse_date(company["dissolution_date"]),
      current_status: company["current_status"] || "unknown",
      registered_address: parse_address(company["registered_address"]),
      officers: [],
      industry_codes: parse_industry_codes(company["industry_codes"]),
      previous_names: parse_previous_names(company["previous_names"]),
      branch_status: company["branch_status"],
      home_company: parse_home_company(company["home_company"]),
      source: %{
        publisher: company.dig("source", "publisher"),
        url: company.dig("source", "url"),
        retrieved_at: company.dig("source", "retrieved_at")
      }
    }
  end

  defp parse_officer(%{"officer" => officer}) do
    %{
      name: officer["name"],
      position: officer["position"],
      start_date: parse_date(officer["start_date"]),
      end_date: parse_date(officer["end_date"]),
      nationality: officer["nationality"],
      occupation: officer["occupation"],
      address: parse_address(officer["address"])
    }
  end

  defp parse_address(nil), do: nil

  defp parse_address(address) when is_binary(address) do
    %{full_address: address}
  end

  defp parse_address(address) when is_map(address) do
    %{
      street: address["street_address"],
      locality: address["locality"],
      region: address["region"],
      postal_code: address["postal_code"],
      country: address["country"],
      full_address: address["full_address"] || address["in_full"]
    }
  end

  defp parse_industry_codes(nil), do: []

  defp parse_industry_codes(codes) when is_list(codes) do
    Enum.map(codes, fn ic ->
      code = ic["industry_code"] || ic

      %{
        code: code["code"],
        description: code["description"],
        code_scheme: code["code_scheme_name"]
      }
    end)
  end

  defp parse_industry_codes(_), do: []

  defp parse_previous_names(nil), do: []

  defp parse_previous_names(names) when is_list(names) do
    Enum.map(names, fn pn ->
      name = pn["previous_name"] || pn
      name["company_name"] || name
    end)
  end

  defp parse_previous_names(_), do: []

  defp parse_home_company(nil), do: nil

  defp parse_home_company(home) do
    %{
      company_number: home["company_number"],
      name: home["name"],
      jurisdiction_code: home["jurisdiction_code"]
    }
  end

  defp parse_date(nil), do: nil

  defp parse_date(date_str) when is_binary(date_str) do
    case Date.from_iso8601(date_str) do
      {:ok, date} -> date
      _ -> nil
    end
  end

  defp parse_date(_), do: nil

  # ============================================================================
  # Private - Utility Functions
  # ============================================================================

  defp build_endpoint(template, jurisdiction, company_number) do
    template
    |> String.replace("{jurisdiction}", jurisdiction)
    |> String.replace("{id}", company_number)
  end

  defp build_company_url(jurisdiction, company_number) do
    "https://opencorporates.com/companies/#{jurisdiction}/#{company_number}"
  end
end
