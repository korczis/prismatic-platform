defmodule PrismaticOsintSources.Adapters.Czech.HlidacStatu do
  @moduledoc """
  Hlídač státu (State Watchdog) API client for Czech public contract and transparency data.

  Official API: https://api.hlidacstatu.cz/api/v2
  Documentation: https://hlidacstatu.docs.apiary.io/

  ## Features

  - **Company lookup** - Get company info by ICO
  - **Contract search** - Search public contracts by ICO, keywords, date range
  - **Politician info** - Check for political connections
  - **Subsidy lookup** - Search for grants and subsidies
  - **Media monitoring** - Check for mentions in state documents

  ## Authentication

  Requires API key in Authorization header: `Authorization: Token YOUR_API_KEY`

  ## Examples

      # Get company info
      {:ok, company} = HlidacStatu.get_company("00014915")

      # Search contracts
      {:ok, contracts} = HlidacStatu.search_contracts("00014915", limit: 10)

      # Check politician connections
      {:ok, politicians} = HlidacStatu.get_politician_connections("00014915")
  """

  @behaviour PrismaticOsintCore.Behaviours.Source

  require Logger

  alias PrismaticOsintCore.Behaviours.Source

  @base_url "https://api.hlidacstatu.cz/api/v2"
  @timeout 30_000

  # ============================================================================
  # Source Behaviour Implementation
  # ============================================================================

  @impl Source
  @spec search(String.t(), keyword()) ::
          {:ok, [Source.search_result()]} | {:error, Source.error_reason()}
  def search(query, opts \\ []) do
    limit = Keyword.get(opts, :limit, 10)

    with {:ok, contracts} <- search_contracts(query, limit: limit) do
      formatted_results =
        contracts.results
        |> Enum.take(limit)
        |> Enum.map(&format_as_search_result/1)

      {:ok, formatted_results}
    end
  end

  @impl Source
  @spec get_details(String.t(), keyword()) ::
          {:ok, Source.detail_result()} | {:error, Source.error_reason()}
  def get_details(source_id, _opts \\ []) do
    with {:ok, profile} <- get_company_profile(source_id) do
      {:ok, format_as_detail_result(source_id, profile)}
    end
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    # Test API connectivity with a simple request
    case http_get("#{@base_url}/") do
      {:ok, %{status: status}} when status in [200, 401, 403] ->
        :ok

      {:ok, %{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl Source
  @spec rate_limit_info() :: Source.RateLimitStatus.t()
  def rate_limit_info do
    %Source.RateLimitStatus{
      limit: 1000,
      remaining: 1000,
      reset_at: DateTime.utc_now() |> DateTime.add(3600, :second),
      current_usage: 0.0
    }
  end

  defp format_as_search_result(contract) when is_map(contract) do
    %{
      source: :czech_hlidac_statu,
      source_id: Map.get(contract, "id", "unknown"),
      title: Map.get(contract, "predmet", "Public Contract"),
      data: contract,
      confidence: 0.9,
      timestamp: DateTime.utc_now()
    }
  end

  defp format_as_detail_result(ico, profile) do
    %{
      source: :czech_hlidac_statu,
      source_id: ico,
      title: get_in(profile, [:company, "jmeno"]) || "Company #{ico}",
      data: profile,
      confidence: 0.9,
      timestamp: DateTime.utc_now()
    }
  end

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Get company information by ICO.

  Returns company name, ICO, data box IDs, and other basic info.

  ## Examples

      iex> HlidacStatu.get_company("00014915")
      {:ok, %{
        ico: "00014915",
        jmeno: "Metrostav a.s.",
        datove_schranky: ["bnpcf46"],
        ...
      }}
  """
  @spec get_company(String.t()) :: {:ok, map()} | {:error, term()}
  def get_company(ico) when is_binary(ico) do
    url = "#{@base_url}/firmy/#{ico}"

    case http_get(url) do
      {:ok, %{status: 200, body: body}} ->
        parse_response(body)

      {:ok, %{status: 404}} ->
        {:error, :company_not_found}

      {:ok, %{status: 401}} ->
        {:error, :unauthorized}

      {:ok, %{status: status}} when status in 301..308 ->
        Logger.warning("HlidacStatu redirect detected - API key may be invalid")
        {:error, :unauthorized}

      {:ok, %{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Search public contracts for a company by ICO.

  ## Options

  - `:limit` - Maximum number of results (default: 10)
  - `:page` - Page number (default: 1)
  - `:date_from` - Filter contracts from date (ISO format)
  - `:date_to` - Filter contracts to date (ISO format)

  ## Examples

      iex> HlidacStatu.search_contracts("00014915", limit: 5)
      {:ok, %{
        total: 1523,
        page: 1,
        results: [
          %{
            predmet: "Contract subject...",
            hodnota_bez_dph: 1500000,
            datum_uzavreni: "2024-01-15",
            ...
          }
        ]
      }}
  """
  @spec search_contracts(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def search_contracts(ico, opts \\ []) do
    limit = Keyword.get(opts, :limit, 10)
    page = Keyword.get(opts, :page, 1)

    # Build query - Hlídač státu uses Lucene-style queries
    query = build_contract_query(ico, opts)

    url = "#{@base_url}/smlouvy/hledat?dotaz=#{URI.encode(query)}&page=#{page}&pageSize=#{limit}"

    case http_get(url) do
      {:ok, %{status: 200, body: body}} ->
        case parse_response(body) do
          {:ok, data} ->
            {:ok,
             %{
               total: Map.get(data, "total", 0),
               page: page,
               page_size: limit,
               results: Map.get(data, "results", [])
             }}

          error ->
            error
        end

      {:ok, %{status: 400, body: body}} ->
        Logger.warning("HlidacStatu contract search failed: #{body}")
        {:error, {:bad_request, body}}

      {:ok, %{status: 401}} ->
        {:error, :unauthorized}

      {:ok, %{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Check if company has connections to politicians or politically exposed persons.

  Returns list of politicians with contracts or relationships with the company.
  """
  @spec get_politician_connections(String.t()) :: {:ok, list()} | {:error, term()}
  @doc """
  Gets politician connections given ico.

    iex> PrismaticOsintSources.Adapters.Czech.HlidacStatu.get_politician_connections(arg_1)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Czech.HlidacStatu.get_politician_connections(arg_2)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Czech.HlidacStatu.get_politician_connections(arg_3)
    {:ok, result}
  """
  def get_politician_connections(ico) when is_binary(ico) do
    # Search for contracts where politician's related entities are involved
    query = "ico:#{ico} AND osobaid:*"
    url = "#{@base_url}/smlouvy/hledat?dotaz=#{URI.encode(query)}&page=1&pageSize=100"

    case http_get(url) do
      {:ok, %{status: 200, body: body}} ->
        case parse_response(body) do
          {:ok, data} ->
            results = Map.get(data, "results", [])
            politicians = extract_politician_info(results)
            {:ok, politicians}

          error ->
            error
        end

      {:ok, %{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Search subsidies and grants received by company.

  Returns list of subsidies with amounts, providers, and dates.
  """
  @spec search_subsidies(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search subsidies.

    iex> PrismaticOsintSources.Adapters.Czech.HlidacStatu.search_subsidies(arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.HlidacStatu.search_subsidies(arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.HlidacStatu.search_subsidies(arg_3, arg_3)
    result
  """
  def search_subsidies(ico, opts \\ []) do
    limit = Keyword.get(opts, :limit, 10)
    page = Keyword.get(opts, :page, 1)

    query = "ico:#{ico}"
    url = "#{@base_url}/dotace/hledat?dotaz=#{URI.encode(query)}&page=#{page}&pageSize=#{limit}"

    case http_get(url) do
      {:ok, %{status: 200, body: body}} ->
        case parse_response(body) do
          {:ok, data} ->
            {:ok,
             %{
               total: Map.get(data, "total", 0),
               page: page,
               results: Map.get(data, "results", [])
             }}

          error ->
            error
        end

      {:ok, %{status: 404}} ->
        {:ok, %{total: 0, page: 1, results: []}}

      {:ok, %{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get criminal records for a legal entity from the Registry of Criminal Records.

  Returns criminal convictions, penalties, and bans for legal entities.

  ## Examples

      iex> get_criminal_records("00014915")
      {:ok, %{
        has_records: true,
        records: [%{
          id: "00014915-20220621",
          conviction_date: ~D[2022-06-21],
          offenses: [...],
          penalties: [...],
          bans: [%{type: "public_procurement", duration_years: 3}]
        }],
        total: 1
      }}
  """
  @spec get_criminal_records(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_criminal_records(ico, _opts \\ []) do
    Logger.debug("Fetching criminal records for ICO #{ico}")

    # Search criminal records dataset
    query = "ico:#{ico}"

    url =
      "#{@base_url}/datasety/rejstrik-trestu-pravnickych-osob/hledat?dotaz=#{URI.encode(query)}"

    case http_get(url) do
      {:ok, %{status: 200, body: body}} ->
        case parse_response(body) do
          {:ok, data} ->
            records = Map.get(data, "results", [])
            parsed_records = Enum.map(records, &parse_criminal_record/1)

            {:ok,
             %{
               has_records: records != [],
               records: parsed_records,
               total: length(records),
               checked_at: DateTime.utc_now()
             }}

          {:error, reason} ->
            {:error, {:parse_error, reason}}
        end

      {:ok, %{status: 404}} ->
        {:ok, %{has_records: false, records: [], total: 0, checked_at: DateTime.utc_now()}}

      {:ok, %{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    e ->
      Logger.error("Error fetching criminal records: #{inspect(e)}")
      {:error, :request_failed}
  end

  @doc """
  Get comprehensive company profile including contracts, subsidies, political connections, and criminal records.

  This is a high-level function for CER vetting that aggregates multiple API calls.
  """
  @spec get_company_profile(String.t()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets company profile given ico.

    iex> PrismaticOsintSources.Adapters.Czech.HlidacStatu.get_company_profile(arg_1)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Czech.HlidacStatu.get_company_profile(arg_2)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Czech.HlidacStatu.get_company_profile(arg_3)
    {:ok, result}
  """
  def get_company_profile(ico) when is_binary(ico) do
    with {:ok, company} <- get_company(ico),
         {:ok, contracts} <- search_contracts(ico, limit: 20),
         {:ok, subsidies} <- search_subsidies(ico, limit: 10),
         {:ok, politicians} <- get_politician_connections(ico),
         {:ok, criminal_records} <- get_criminal_records(ico) do
      profile = %{
        company: company,
        contracts: contracts,
        subsidies: subsidies,
        political_connections: politicians,
        criminal_records: criminal_records,
        risk_assessment: assess_risk(contracts, subsidies, politicians, criminal_records),
        fetched_at: DateTime.utc_now()
      }

      {:ok, profile}
    else
      {:error, :company_not_found} ->
        # Company not in Hlídač státu database - not an error for CER
        {:ok,
         %{
           company: nil,
           contracts: %{total: 0, results: []},
           subsidies: %{total: 0, results: []},
           political_connections: [],
           criminal_records: %{has_records: false, records: [], total: 0},
           risk_assessment: %{level: :minimal, reasons: ["No data in Hlídač státu"]},
           fetched_at: DateTime.utc_now()
         }}

      error ->
        error
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp http_get(url) do
    api_key = get_api_key()

    headers = [
      {"Authorization", "Token #{api_key}"},
      {"Content-Type", "application/json"},
      {"User-Agent", "Prismatic-Platform/1.0"}
    ]

    # Disable automatic redirects to avoid login page redirects
    Req.get(url, headers: headers, receive_timeout: @timeout, redirect: false)
  rescue
    e ->
      Logger.error("HlidacStatu HTTP request failed: #{inspect(e)}")
      {:error, {:request_failed, e}}
  end

  defp get_api_key do
    System.get_env("HLIDAC_STATU_API_KEY") ||
      Application.get_env(:prismatic_osint_sources, :hlidac_statu_api_key)
  end

  defp parse_response(body) when is_binary(body) do
    Jason.decode(body)
  end

  defp parse_response(body) when is_map(body) do
    {:ok, body}
  end

  defp build_contract_query(ico, opts) do
    base_query = "ico:#{ico}"

    # Add date filters if provided
    query =
      case {Keyword.get(opts, :date_from), Keyword.get(opts, :date_to)} do
        {nil, nil} ->
          base_query

        {from, nil} ->
          "#{base_query} AND datumUzavreni:[#{from} TO *]"

        {nil, to} ->
          "#{base_query} AND datumUzavreni:[* TO #{to}]"

        {from, to} ->
          "#{base_query} AND datumUzavreni:[#{from} TO #{to}]"
      end

    query
  end

  defp extract_politician_info(contracts) when is_list(contracts) do
    contracts
    |> Enum.flat_map(fn contract ->
      # Extract osobaId fields which link to politicians
      contract
      |> Map.get("platce", %{})
      |> Map.get("osobaid", [])
      |> List.wrap()
    end)
    |> Enum.uniq()
    |> Enum.map(fn person_id ->
      %{
        person_id: person_id,
        source: :hlidac_statu,
        verified: true
      }
    end)
  end

  defp extract_politician_info(_), do: []

  defp parse_criminal_record(record) when is_map(record) do
    # Parse criminal conviction date
    conviction_date =
      case Map.get(record, "datumPravniMoci") do
        date_str when is_binary(date_str) ->
          case Date.from_iso8601(String.slice(date_str, 0, 10)) do
            {:ok, date} -> date
            _ -> nil
          end

        _ ->
          nil
      end

    # Parse offenses
    offenses =
      record
      |> Map.get("paragrafy", [])
      |> Enum.map(fn offense ->
        %{
          code: "§#{Map.get(offense, "zakon", %{}) |> Map.get("paragrafCislo")}",
          intent: Map.get(offense, "zavineni"),
          description: Map.get(offense, "zakonPopis")
        }
      end)

    # Parse penalties and bans
    penalties =
      record
      |> Map.get("tresty", [])
      |> Enum.map(fn penalty ->
        case Map.get(penalty, "druh") do
          # Financial penalty
          "PT_PO" ->
            amount =
              penalty
              |> Map.get("vymery", [])
              |> Enum.find(fn v -> Map.get(v, "polozkaZkratka") == "POCDENSAZ" end)
              |> then(fn v ->
                if v, do: String.to_integer(Map.get(v, "hodnota", "0")), else: 0
              end)

            rate =
              penalty
              |> Map.get("vymery", [])
              |> Enum.find(fn v -> Map.get(v, "polozkaZkratka") == "DENSAZ" end)
              |> then(fn v ->
                if v, do: String.to_integer(Map.get(v, "hodnota", "0")), else: 0
              end)

            %{type: "financial_penalty", amount_czk: amount * rate, paid: true}

          # Public procurement ban
          "ZPVZUVS" ->
            years =
              penalty
              |> Map.get("vymery", [])
              |> Enum.find(fn v -> Map.get(v, "polozkaZkratka") == "POCROK" end)
              |> then(fn v ->
                if v, do: String.to_integer(Map.get(v, "hodnota", "0")), else: 0
              end)

            %{type: "public_procurement_ban", duration_years: years}

          # Public announcement
          "UR_PO" ->
            %{type: "public_announcement", description: "Verdict publication in national press"}

          _ ->
            %{type: "other", description: Map.get(penalty, "druhText")}
        end
      end)

    %{
      id: Map.get(record, "id"),
      ico: Map.get(record, "ico"),
      company_name: Map.get(record, "nazevFirmy"),
      conviction_date: conviction_date,
      offenses: offenses,
      penalties: penalties,
      case_numbers: extract_case_numbers(record)
    }
  end

  defp extract_case_numbers(record) do
    odsouzeni = Map.get(record, "odsouzeni", %{})

    [
      Map.get(odsouzeni, "prvniInstance", %{}) |> Map.get("spisovaZnacka"),
      Map.get(odsouzeni, "odvolaciSoud", %{}) |> Map.get("spisovaZnacka")
    ]
    |> Enum.filter(& &1)
  end

  defp assess_risk(contracts, subsidies, politicians, criminal_records) do
    # Calculate risk based on public contracts, political connections, and criminal records
    contract_count = Map.get(contracts, :total, 0)
    subsidy_count = Map.get(subsidies, :total, 0)
    politician_count = length(politicians)
    has_criminal_record = Map.get(criminal_records, :has_records, false)

    risk_level =
      cond do
        has_criminal_record -> :critical
        politician_count > 5 -> :high
        politician_count > 0 -> :medium
        contract_count > 100 -> :medium
        subsidy_count > 20 -> :medium
        contract_count > 0 or subsidy_count > 0 -> :low
        true -> :minimal
      end

    reasons = []
    reasons = if has_criminal_record, do: ["⚠️ CRIMINAL CONVICTION FOUND" | reasons], else: reasons

    reasons =
      if politician_count > 0,
        do: ["#{politician_count} political connections found" | reasons],
        else: reasons

    reasons =
      if contract_count > 50, do: ["#{contract_count} public contracts" | reasons], else: reasons

    reasons =
      if subsidy_count > 10, do: ["#{subsidy_count} subsidies received" | reasons], else: reasons

    %{
      level: risk_level,
      reasons: reasons,
      contract_count: contract_count,
      subsidy_count: subsidy_count,
      politician_count: politician_count,
      has_criminal_record: has_criminal_record,
      criminal_record_count: Map.get(criminal_records, :total, 0)
    }
  end
end
