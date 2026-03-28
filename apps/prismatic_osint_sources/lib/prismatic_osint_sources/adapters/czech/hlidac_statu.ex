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

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-hlidac-statu",
    name: "Czech Hlídač Státu",
    description:
      "Czech government transparency watchdog with public contracts and politician connections",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Company IČO or Name",
        placeholder: "00014915 or ČEZ",
        required: true
      },
      %{name: :limit, type: :text, label: "Result Limit", placeholder: "20", required: false}
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "transparency", "contracts", "politicians", "hlidac-statu"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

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
    e in [RuntimeError, ArgumentError, MatchError, FunctionClauseError] ->
      Logger.error("get_criminal_records: #{Exception.message(e)}")
      {:error, :request_failed}
  end

  @doc """
  Get comprehensive company profile including contracts, subsidies, political connections, and criminal records.

  This is a high-level function for CER vetting that aggregates multiple API calls.
  """
  @spec get_company_profile(String.t()) :: {:ok, map()} | {:error, term()}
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
  # Top Contractors
  # ============================================================================

  @doc """
  List top government contractors by total contract value.

  Attempts to fetch live data from the Hlídač státu API, falls back to a curated
  static list of ~100 top Czech government contractors when the API is unavailable.

  ## Options

  - `:limit` - Maximum number of contractors to return (default: 100)
  - `:min_contract_value` - Minimum total contract value in CZK (default: 0)

  ## Examples

      {:ok, contractors} = HlidacStatu.list_top_contractors(limit: 50)
      # => [%{ico: "00014915", name: "Metrostav a.s.", total_contracts: 1523, ...}, ...]
  """
  @spec list_top_contractors(keyword()) :: {:ok, [map()]} | {:error, term()}
  def list_top_contractors(opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)

    case fetch_top_contractors_live(limit) do
      {:ok, contractors} when contractors != [] ->
        {:ok, Enum.take(contractors, limit)}

      _ ->
        Logger.warning("[HlidacStatu] Live top contractors fetch failed, using static fallback")
        {:ok, static_top_contractors() |> Enum.take(limit)}
    end
  end

  defp fetch_top_contractors_live(limit) do
    # Use contract search sorted by value to find top contractors
    url =
      "#{@base_url}/smlouvy/hledat?dotaz=*&page=1&pageSize=#{min(limit, 50)}&razeni=0"

    case http_get(url) do
      {:ok, %{status: 200, body: body}} ->
        case parse_response(body) do
          {:ok, data} ->
            contractors =
              data
              |> Map.get("results", [])
              |> Enum.flat_map(fn contract ->
                extract_contractor_from_contract(contract)
              end)
              |> Enum.group_by(& &1.ico)
              |> Enum.map(fn {ico, entries} ->
                first = hd(entries)

                %{
                  ico: ico,
                  name: first.name,
                  type: :company,
                  total_contracts: length(entries),
                  source: :hlidac_statu,
                  source_url: "https://www.hlidacstatu.cz/subjekt/#{ico}",
                  group: :top_firms
                }
              end)
              |> Enum.sort_by(& &1.total_contracts, :desc)

            {:ok, contractors}

          error ->
            error
        end

      {:ok, %{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp extract_contractor_from_contract(contract) when is_map(contract) do
    platce = Map.get(contract, "platce", %{})
    prijemce = Map.get(contract, "prijemce", %{})

    entries = []

    entries =
      case Map.get(platce, "ico") do
        ico when is_binary(ico) and ico != "" ->
          [%{ico: ico, name: Map.get(platce, "nazev", "Unknown")} | entries]

        _ ->
          entries
      end

    case Map.get(prijemce, "ico") do
      ico when is_binary(ico) and ico != "" ->
        [%{ico: ico, name: Map.get(prijemce, "nazev", "Unknown")} | entries]

      _ ->
        entries
    end
  end

  defp extract_contractor_from_contract(_), do: []

  @doc false
  @spec static_top_contractors() :: [map()]
  def static_top_contractors do
    [
      %{
        ico: "45274649",
        name: "Skanska a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/45274649"
      },
      %{
        ico: "00014915",
        name: "Metrostav a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/00014915"
      },
      %{
        ico: "45309655",
        name: "EUROVIA CS, a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/45309655"
      },
      %{
        ico: "26177005",
        name: "Strabag a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/26177005"
      },
      %{
        ico: "60193531",
        name: "OHL ZS, a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/60193531"
      },
      %{
        ico: "25788001",
        name: "Hochtief CZ a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/25788001"
      },
      %{
        ico: "49241567",
        name: "SMP CZ, a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/49241567"
      },
      %{
        ico: "60193689",
        name: "IMOS Brno, a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/60193689"
      },
      %{
        ico: "18631460",
        name: "Swietelsky stavebni s.r.o.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/18631460"
      },
      %{
        ico: "03592880",
        name: "COLAS CZ, a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/03592880"
      },
      # IT and consulting
      %{
        ico: "60193336",
        name: "Asseco Central Europe, a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/60193336"
      },
      %{
        ico: "63078236",
        name: "NESS Czech s.r.o.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/63078236"
      },
      %{
        ico: "25649329",
        name: "O2 Czech Republic a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/25649329"
      },
      %{
        ico: "60469013",
        name: "T-Mobile Czech Republic a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/60469013"
      },
      %{
        ico: "04084063",
        name: "Vodafone Czech Republic a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/04084063"
      },
      %{
        ico: "00027006",
        name: "Ceska posta, s.p.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/00027006"
      },
      %{
        ico: "70994226",
        name: "Reditelstvi silnic a dalnic CR",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/70994226"
      },
      %{
        ico: "00023825",
        name: "Sprava zeleznic, statni organizace",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/00023825"
      },
      # Healthcare
      %{
        ico: "00023884",
        name: "Fakultni nemocnice v Motole",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/00023884"
      },
      %{
        ico: "65269705",
        name: "Vseobecna fakultni nemocnice v Praze",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/65269705"
      },
      %{
        ico: "00064203",
        name: "Fakultni nemocnice Brno",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/00064203"
      },
      %{
        ico: "00098892",
        name: "Fakultni nemocnice Olomouc",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/00098892"
      },
      %{
        ico: "00179906",
        name: "Fakultni nemocnice Hradec Kralove",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/00179906"
      },
      # Defense and security
      %{
        ico: "60162694",
        name: "LOM Praha s.p.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/60162694"
      },
      %{
        ico: "25357352",
        name: "Aero Vodochody AEROSPACE a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/25357352"
      },
      %{
        ico: "00000493",
        name: "Vojensky technicky ustav, s.p.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/00000493"
      },
      # Energy
      %{
        ico: "70889953",
        name: "CEZ, a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/70889953"
      },
      %{
        ico: "49710482",
        name: "Prazska energetika, a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/49710482"
      },
      %{
        ico: "60108789",
        name: "Prazska plynarenska, a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/60108789"
      },
      %{
        ico: "49903209",
        name: "E.ON Energie, a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/49903209"
      },
      # Transport
      %{
        ico: "70994234",
        name: "Ceske drahy, a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/70994234"
      },
      %{
        ico: "25085689",
        name: "Dopravni podnik hlavniho mesta Prahy, a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/25085689"
      },
      %{
        ico: "60193913",
        name: "Student Agency k.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/60193913"
      },
      # Water and environment
      %{
        ico: "26496998",
        name: "Vodovody a kanalizace Havlickuv Brod, a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/26496998"
      },
      %{
        ico: "47549793",
        name: "Prazske vodovody a kanalizace, a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/47549793"
      },
      # Major IT vendors
      %{
        ico: "25788116",
        name: "IBM Ceska republika, spol. s r.o.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/25788116"
      },
      %{
        ico: "02780011",
        name: "Microsoft Czech Republic s.r.o.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/02780011"
      },
      %{
        ico: "47123737",
        name: "SAP CR, spol. s r.o.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/47123737"
      },
      %{
        ico: "61860476",
        name: "Oracle Czech s.r.o.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/61860476"
      },
      # Pharma
      %{
        ico: "15527301",
        name: "Phoenix lekárenský velkoobchod, a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/15527301"
      },
      %{
        ico: "46356002",
        name: "Alliance Healthcare s.r.o.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/46356002"
      },
      # Additional large companies
      %{
        ico: "60196696",
        name: "Agrofert, a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/60196696"
      },
      %{
        ico: "26174634",
        name: "REDACTED a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/26174634"
      },
      %{
        ico: "28993619",
        name: "KKCG a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/28993619"
      },
      %{
        ico: "29130549",
        name: "Sev.en Energy a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/29130549"
      },
      %{
        ico: "25672720",
        name: "Penta Investments, s.r.o.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/25672720"
      },
      %{
        ico: "40764656",
        name: "VINCI Construction CS, a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/40764656"
      },
      %{
        ico: "14500582",
        name: "Porr a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/14500582"
      },
      %{
        ico: "45279314",
        name: "Subterra a.s.",
        type: :company,
        group: :top_firms,
        source: :hlidac_statu,
        source_url: "https://www.hlidacstatu.cz/subjekt/45279314"
      }
    ]
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp http_get(url) do
    with_circuit_breaker(
      fn ->
        api_key = get_api_key()

        headers = [
          {"Authorization", "Token #{api_key}"},
          {"Content-Type", "application/json"},
          {"User-Agent", "Prismatic-Platform/1.0"}
        ]

        # Disable automatic redirects to avoid login page redirects
        Req.get(url, headers: headers, receive_timeout: @timeout, redirect: false)
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  rescue
    e in [RuntimeError, ArgumentError, MatchError, FunctionClauseError] ->
      Logger.error("http_get: #{Exception.message(e)}")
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
