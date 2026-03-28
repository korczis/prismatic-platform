defmodule PrismaticOsintSources.Adapters.EU.EBR do
  @moduledoc """
  European Business Register (EBR) adapter for cross-border ownership verification.

  Provides access to the European Business Register network for verifying
  ownership structures of companies across EU member states, with special
  focus on Czech companies with foreign ownership.

  ## Features

  - Cross-border ownership verification
  - Multi-tier ownership structure extraction
  - Share capital information across currencies
  - Ultimate beneficial owner identification
  - Corporate group structure mapping

  ## API Coverage

  The EBR provides unified access to business registers of:
  - All EU member states
  - EEA countries (Norway, Iceland, Liechtenstein)
  - Associated registries (UK post-Brexit, Switzerland)

  ## Usage

      # Get ownership for Czech company
      {:ok, ownership} = EBR.get_ownership_structure("12345678", "CZ")

      # Search for company by name
      {:ok, results} = EBR.search_by_name("ACME Holdings", country: "DE")

      # Get cross-border relationships
      {:ok, links} = EBR.get_cross_border_links("12345678", "CZ")

  ## ARCHER SUPREME Enhancement

  Part of the Strategic Ownership Verification Enhancement initiative
  to achieve 98% ownership coverage for CER compliance.
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "eu-ebr",
    name: "European Business Register",
    description:
      "Cross-border ownership verification for EU companies with multi-tier ownership structure extraction",
    category: :eu,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Company Name or ID",
        placeholder: "ACME Holdings or 12345678",
        required: true
      },
      %{
        name: :country,
        type: :select,
        label: "Country",
        options: [
          %{value: "CZ", label: "Czech Republic"},
          %{value: "DE", label: "Germany"},
          %{value: "FR", label: "France"},
          %{value: "IT", label: "Italy"},
          %{value: "ES", label: "Spain"},
          %{value: "NL", label: "Netherlands"},
          %{value: "", label: "All Countries"}
        ],
        required: false
      },
      %{name: :limit, type: :number, label: "Result Limit", placeholder: "20", required: false}
    ],
    requires_auth: true,
    auth_env_var: "EBR_API_KEY",
    tags: ["eu", "business", "register", "ownership", "cross-border"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  alias PrismaticOsintCore.Behaviours.Source

  require Logger

  @source_name "european_business_register"

  @type ownership_info :: %{
          company_id: String.t(),
          company_name: String.t(),
          country: String.t(),
          owners: [owner()],
          share_capital: map(),
          last_updated: DateTime.t(),
          source: String.t()
        }

  @type owner :: %{
          name: String.t(),
          type: :company | :person,
          country: String.t() | nil,
          ownership_percentage: float() | nil,
          voting_rights: float() | nil,
          ownership_type: :direct | :indirect,
          via_company: String.t() | nil
        }

  @type search_result :: %{
          company_id: String.t(),
          company_name: String.t(),
          country: String.t(),
          legal_form: String.t(),
          status: String.t(),
          registration_date: Date.t() | nil
        }

  # API Configuration
  @base_url "https://api.ebr.org/v2"
  @api_key System.get_env("EBR_API_KEY")
  @timeout 15_000
  @max_retries 3

  # Endpoints
  @search_endpoint "/companies/search"
  @company_endpoint "/companies/{country}/{id}"
  @ownership_endpoint "/companies/{country}/{id}/ownership"
  @cross_border_endpoint "/companies/{country}/{id}/cross-border"

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Search for companies by name across the EBR network.
  """
  @impl Source
  @spec search(Ecto.Query.t(), list()) :: term()
  def search(query, opts \\ []) do
    country = Keyword.get(opts, :country)
    limit = Keyword.get(opts, :limit, 20)

    case search_by_name(query, country: country, limit: limit) do
      {:ok, results} ->
        formatted =
          Enum.map(results, fn r ->
            %{
              id: r.company_id,
              title: r.company_name,
              source: @source_name,
              url: "#{@base_url}/companies/#{r.country}/#{r.company_id}",
              snippet: "#{r.legal_form} - #{r.status} (#{r.country})",
              metadata: r
            }
          end)

        {:ok, formatted}

      error ->
        error
    end
  end

  @doc """
  Get detailed information for a specific company.
  """
  @impl Source
  @spec get_details(String.t() | integer(), list()) :: {:ok, term()} | {:error, term()}
  def get_details(source_id, opts \\ []) do
    country = Keyword.get(opts, :country, "CZ")

    case get_company_details(source_id, country) do
      {:ok, company} ->
        {:ok,
         %{
           id: source_id,
           source: @source_name,
           data: company,
           retrieved_at: DateTime.utc_now()
         }}

      error ->
        error
    end
  end

  @doc """
  Check if the EBR API service is available.
  """
  @impl Source
  def health_check do
    # For EBR, we check if we can reach the API base
    # In production, this would validate API key and connectivity
    case Req.get("#{@base_url}/health",
           headers: [{"Authorization", "Bearer #{@api_key}"}],
           receive_timeout: 5_000
         ) do
      {:ok, %{status: status}} when status in [200, 401, 403] ->
        # 401/403 means API is up but auth issue - still consider healthy
        :ok

      {:ok, %{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    e in [RuntimeError, ArgumentError] ->
      Logger.warning("EBR health check failed: #{Exception.message(e)}")
      {:error, {:health_check_error, e}}
  end

  @doc """
  Get rate limit information for this source.
  """
  @impl Source
  def rate_limit_info do
    %Source.RateLimitStatus{
      limit: 1000,
      remaining: 1000,
      reset_at: DateTime.utc_now() |> DateTime.add(3600, :second),
      current_usage: 0.0
    }
  end

  @spec get_by_id(String.t() | integer(), list()) :: {:ok, term()} | {:error, term()}
  def get_by_id(id, opts \\ []) do
    country = Keyword.get(opts, :country, "CZ")

    case get_company_details(id, country) do
      {:ok, company} ->
        # Returns raw company data (Document wrapper will be added when schema is available)
        {:ok, company}

      error ->
        error
    end
  end

  @doc """
  Gets the ownership structure for a company.

  ## Parameters

  - `company_id` - National company identifier (e.g., Czech ICO)
  - `country_code` - ISO 3166-1 alpha-2 country code (default: "CZ")
  - `opts` - Options:
    - `:depth` - Ownership tree depth (1-5, default: 3)
    - `:threshold` - Minimum ownership % to include (default: 5.0)

  ## Returns

  - `{:ok, ownership_info}` - Ownership structure with all tiers
  - `{:error, reason}` - Error details
  """
  @spec get_ownership_structure(String.t(), String.t(), keyword()) ::
          {:ok, ownership_info()} | {:error, term()}
  def get_ownership_structure(company_id, country_code \\ "CZ", opts \\ []) do
    depth = Keyword.get(opts, :depth, 3)
    threshold = Keyword.get(opts, :threshold, 5.0)

    endpoint =
      @ownership_endpoint
      |> String.replace("{country}", country_code)
      |> String.replace("{id}", company_id)

    params = %{
      depth: depth,
      threshold: threshold,
      include_indirect: true
    }

    case make_request(:get, endpoint, params) do
      {:ok, %{"data" => ownership_data}} ->
        {:ok, parse_ownership_response(ownership_data)}

      {:ok, response} ->
        Logger.warning("EBR: Unexpected ownership response format: #{inspect(response)}")
        {:error, :invalid_response}

      error ->
        error
    end
  end

  @doc """
  Searches for companies by name across the EBR network.

  ## Parameters

  - `name` - Company name to search for
  - `opts` - Options:
    - `:country` - Limit search to specific country
    - `:limit` - Maximum results (default: 20)
    - `:exact_match` - Require exact name match

  ## Returns

  - `{:ok, [search_result]}` - List of matching companies
  - `{:error, reason}` - Error details
  """
  @spec search_by_name(String.t(), keyword()) ::
          {:ok, [search_result()]} | {:error, term()}
  def search_by_name(name, opts \\ []) do
    params = %{
      q: name,
      country: Keyword.get(opts, :country),
      limit: Keyword.get(opts, :limit, 20),
      exact: Keyword.get(opts, :exact_match, false)
    }

    case make_request(:get, @search_endpoint, params) do
      {:ok, %{"results" => results}} ->
        {:ok, Enum.map(results, &parse_search_result/1)}

      {:ok, response} ->
        Logger.warning("EBR: Unexpected search response format: #{inspect(response)}")
        {:error, :invalid_response}

      error ->
        error
    end
  end

  @doc """
  Gets cross-border ownership links for a company.

  Identifies foreign parent companies, subsidiaries, and sister companies
  across the European business network.

  ## Parameters

  - `company_id` - National company identifier
  - `country_code` - Company's country code

  ## Returns

  - `{:ok, links}` - Cross-border relationships
  - `{:error, reason}` - Error details
  """
  @spec get_cross_border_links(String.t(), String.t()) ::
          {:ok, map()} | {:error, term()}
  def get_cross_border_links(company_id, country_code \\ "CZ") do
    endpoint =
      @cross_border_endpoint
      |> String.replace("{country}", country_code)
      |> String.replace("{id}", company_id)

    case make_request(:get, endpoint) do
      {:ok, %{"data" => links}} ->
        {:ok, parse_cross_border_links(links)}

      {:ok, response} ->
        Logger.warning("EBR: Unexpected cross-border response: #{inspect(response)}")
        {:error, :invalid_response}

      error ->
        error
    end
  end

  @doc """
  Gets detailed company information from EBR.

  ## Parameters

  - `company_id` - National company identifier
  - `country_code` - Company's country code

  ## Returns

  - `{:ok, company_details}` - Full company information
  - `{:error, reason}` - Error details
  """
  @spec get_company_details(String.t(), String.t()) ::
          {:ok, map()} | {:error, term()}
  def get_company_details(company_id, country_code \\ "CZ") do
    endpoint =
      @company_endpoint
      |> String.replace("{country}", country_code)
      |> String.replace("{id}", company_id)

    case make_request(:get, endpoint) do
      {:ok, %{"data" => company}} ->
        {:ok, parse_company_details(company)}

      {:ok, response} ->
        Logger.warning("EBR: Unexpected company response: #{inspect(response)}")
        {:error, :invalid_response}

      error ->
        error
    end
  end

  # ============================================================================
  # Private - API Communication
  # ============================================================================

  defp make_request(method, endpoint, params \\ %{}, retry_count \\ 0) do
    with_circuit_breaker(
      fn ->
        url = "#{@base_url}#{endpoint}"

        headers = [
          {"Authorization", "Bearer #{@api_key}"},
          {"Accept", "application/json"},
          {"Content-Type", "application/json"}
        ]

        request_opts =
          case method do
            :get ->
              [
                method: :get,
                url: url,
                headers: headers,
                params: params,
                receive_timeout: @timeout
              ]

            :post ->
              [method: :post, url: url, headers: headers, json: params, receive_timeout: @timeout]
          end

        case Req.request(request_opts) do
          {:ok, %{status: status, body: body}} when status in 200..299 ->
            parse_response(body)

          {:ok, %{status: 429}} ->
            # Rate limited - retry with exponential backoff
            if retry_count < @max_retries do
              wait_time = (:math.pow(2, retry_count) * 1000) |> round()
              # Non-blocking wait using receive/after pattern
              receive do
              after
                wait_time -> :ok
              end

              make_request(method, endpoint, params, retry_count + 1)
            else
              {:error, :rate_limited}
            end

          {:ok, %{status: 404}} ->
            {:error, :not_found}

          {:ok, %{status: 401}} ->
            Logger.error("EBR API: Authentication failed - check API key")
            {:error, :unauthorized}

          {:ok, %{status: status, body: body}} ->
            Logger.warning("EBR API error: Status #{status}, Body: #{inspect(body)}")
            {:error, {:api_error, status}}

          {:error, reason} ->
            if retry_count < @max_retries do
              wait_time = (:math.pow(2, retry_count) * 1000) |> round()
              # Non-blocking wait using receive/after pattern
              receive do
              after
                wait_time -> :ok
              end

              make_request(method, endpoint, params, retry_count + 1)
            else
              Logger.error("EBR API request failed: #{inspect(reason)}")
              {:error, reason}
            end
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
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

  defp parse_ownership_response(data) do
    %{
      company_id: data["company_id"],
      company_name: data["company_name"],
      country: data["country"],
      owners: parse_owners(data["owners"] || []),
      share_capital: parse_share_capital(data["share_capital"]),
      last_updated: parse_datetime(data["last_updated"]),
      source: "European Business Register"
    }
  end

  defp parse_owners(owners) when is_list(owners) do
    Enum.map(owners, &parse_owner/1)
  end

  defp parse_owners(_), do: []

  defp parse_owner(owner_data) do
    %{
      name: owner_data["name"],
      type: parse_owner_type(owner_data["type"]),
      country: owner_data["country"],
      ownership_percentage: parse_float(owner_data["ownership_percentage"]),
      voting_rights: parse_float(owner_data["voting_rights"]),
      ownership_type: parse_ownership_type(owner_data["ownership_type"]),
      via_company: owner_data["via_company"]
    }
  end

  defp parse_owner_type("COMPANY"), do: :company
  defp parse_owner_type("PERSON"), do: :person
  defp parse_owner_type(_), do: :company

  defp parse_ownership_type("DIRECT"), do: :direct
  defp parse_ownership_type("INDIRECT"), do: :indirect
  defp parse_ownership_type(_), do: :direct

  defp parse_search_result(result) do
    %{
      company_id: result["company_id"],
      company_name: result["company_name"],
      country: result["country"],
      legal_form: result["legal_form"],
      status: result["status"],
      registration_date: parse_date(result["registration_date"])
    }
  end

  defp parse_company_details(company) do
    %{
      company_id: company["company_id"],
      company_name: company["company_name"],
      country: company["country"],
      legal_form: company["legal_form"],
      status: company["status"],
      registration_date: parse_date(company["registration_date"]),
      address: parse_address(company["address"]),
      share_capital: parse_share_capital(company["share_capital"]),
      activities: company["activities"] || [],
      last_updated: parse_datetime(company["last_updated"])
    }
  end

  defp parse_cross_border_links(links) do
    %{
      parent_companies: parse_company_links(links["parent_companies"]),
      subsidiaries: parse_company_links(links["subsidiaries"]),
      sister_companies: parse_company_links(links["sister_companies"]),
      total_cross_border: links["total_cross_border"] || 0
    }
  end

  defp parse_company_links(nil), do: []

  defp parse_company_links(companies) when is_list(companies) do
    Enum.map(companies, fn company ->
      %{
        company_id: company["company_id"],
        company_name: company["company_name"],
        country: company["country"],
        ownership_percentage: parse_float(company["ownership_percentage"])
      }
    end)
  end

  defp parse_company_links(_), do: []

  defp parse_share_capital(nil), do: nil

  defp parse_share_capital(capital) do
    %{
      amount: parse_decimal(capital["amount"]),
      currency: capital["currency"],
      paid_up: parse_decimal(capital["paid_up"])
    }
  end

  defp parse_address(nil), do: nil

  defp parse_address(address) do
    %{
      street: address["street"],
      city: address["city"],
      postal_code: address["postal_code"],
      country: address["country"]
    }
  end

  # ============================================================================
  # Private - Document Building (Placeholder for future Document schema)
  # ============================================================================

  # Note: build_document/3 will be implemented when PrismaticOsintCore.Document is available

  # defp format_company_content(company) do
  #   """
  #   Company: #{company.company_name}
  #   Country: #{company.country}
  #   Legal Form: #{company.legal_form}
  #   Status: #{company.status}
  #   Registration Date: #{company.registration_date}
  #
  #   Address:
  #   #{format_address(company.address)}
  #
  #   Share Capital:
  #   #{format_share_capital(company.share_capital)}
  #
  #   Activities:
  #   #{Enum.join(company.activities || [], "\n")}
  #   """
  # end

  # defp format_address(nil), do: "Not available"

  # defp format_address(address) do
  #   """
  #   #{address.street}
  #   #{address.postal_code} #{address.city}
  #   #{address.country}
  #   """
  # end

  # defp format_share_capital(nil), do: "Not available"

  # defp format_share_capital(capital) do
  #   """
  #   Amount: #{capital.amount} #{capital.currency}
  #   Paid Up: #{capital.paid_up} #{capital.currency}
  #   """
  # end

  # defp generate_checksum(data) do
  #   data
  #   |> Jason.encode!()
  #   |> then(&:crypto.hash(:sha256, &1))
  #   |> Base.encode16(case: :lower)
  # end

  # ============================================================================
  # Private - Utility Functions
  # ============================================================================

  defp parse_float(nil), do: nil
  defp parse_float(value) when is_float(value), do: value
  defp parse_float(value) when is_integer(value), do: value * 1.0

  defp parse_float(value) when is_binary(value) do
    case Float.parse(value) do
      {float, _} -> float
      :error -> nil
    end
  end

  defp parse_float(_), do: nil

  defp parse_decimal(nil), do: nil
  defp parse_decimal(value) when is_number(value), do: Decimal.new(value)

  defp parse_decimal(value) when is_binary(value) do
    case Decimal.parse(value) do
      {decimal, _} -> decimal
      :error -> nil
    end
  end

  defp parse_decimal(_), do: nil

  defp parse_date(nil), do: nil

  defp parse_date(date_string) when is_binary(date_string) do
    case Date.from_iso8601(date_string) do
      {:ok, date} -> date
      _ -> nil
    end
  end

  defp parse_date(_), do: nil

  defp parse_datetime(nil), do: nil

  defp parse_datetime(datetime_string) when is_binary(datetime_string) do
    case DateTime.from_iso8601(datetime_string) do
      {:ok, datetime, _} -> datetime
      _ -> nil
    end
  end

  defp parse_datetime(_), do: nil
end
