defmodule PrismaticOsintSources.Adapters.Global.OpenCorporates do
  @moduledoc """
  OpenCorporates OSINT adapter for company registry intelligence.

  OpenCorporates aggregates company data from official registries
  worldwide, providing access to 200M+ companies.

  ## Features

  - **Global Coverage**: 140+ jurisdictions
  - **Official Data**: From government registries
  - **Company Search**: By name, number, or officer
  - **Officer Search**: Director and shareholder data
  - **Filing History**: Corporate filings and changes

  ## API Documentation

  - https://api.opencorporates.com/documentation
  - Rate Limits: Based on subscription tier

  ## Usage

      {:ok, state} = OpenCorporates.init(api_token: "***REMOVED***")
      {:ok, findings} = OpenCorporates.run("company-name", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          api_token: String.t(),
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://api.opencorporates.com/v0.4"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :open_corporates

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.OpenCorporates.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.OpenCorporates.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.OpenCorporates.init([])
    result
  """
  def init(opts) do
    api_token = Keyword.get(opts, :api_token) || System.get_env("OPENCORPORATES_API_TOKEN")

    if is_nil(api_token) or api_token == "" do
      {:error, :missing_api_token}
    else
      {:ok,
       %{
         api_token: api_token,
         base_url: Keyword.get(opts, :base_url, @default_base_url),
         timeout: Keyword.get(opts, :timeout, @default_timeout)
       }}
    end
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.OpenCorporates.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.OpenCorporates.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.OpenCorporates.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("open_corporates"),
           {:ok, query, opts} <- parse_subject(subject),
           {:ok, data} <- search_companies(query, opts, state) do
        findings = build_findings(query, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Search for companies by name.
  """
  @spec search_companies(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search companies.

    iex> PrismaticOsintSources.Adapters.Global.OpenCorporates.search_companies(arg_1, arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.OpenCorporates.search_companies(arg_2, arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.OpenCorporates.search_companies(arg_3, arg_3, %{})
    result
  """
  def search_companies(query, opts \\ [], state) do
    params =
      [
        {"api_token", state.api_token},
        {"q", query},
        {"per_page", to_string(Keyword.get(opts, :per_page, 30))}
      ]
      |> add_optional_params(opts)

    query_string = URI.encode_query(params)
    url = "#{state.base_url}/companies/search?#{query_string}"

    get_request(url, state)
  end

  @doc """
  Get company details by jurisdiction and number.
  """
  @spec get_company(String.t(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets company given jurisdiction code and given company number and given state.

    iex> PrismaticOsintSources.Adapters.Global.OpenCorporates.get_company(arg_1, 10, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.OpenCorporates.get_company(arg_2, 20, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.OpenCorporates.get_company(arg_3, 30, %{})
    {:ok, result}
  """
  def get_company(jurisdiction_code, company_number, state) do
    url =
      "#{state.base_url}/companies/#{jurisdiction_code}/#{company_number}?api_token=#{state.api_token}"

    get_request(url, state)
  end

  @doc """
  Search for officers by name.
  """
  @spec search_officers(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search officers.

    iex> PrismaticOsintSources.Adapters.Global.OpenCorporates.search_officers("name_1", arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.OpenCorporates.search_officers("name_2", arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.OpenCorporates.search_officers("name_3", arg_3, %{})
    result
  """
  def search_officers(name, opts \\ [], state) do
    params =
      [
        {"api_token", state.api_token},
        {"q", name},
        {"per_page", to_string(Keyword.get(opts, :per_page, 30))}
      ]
      |> add_optional_params(opts)

    query_string = URI.encode_query(params)
    url = "#{state.base_url}/officers/search?#{query_string}"

    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec add_optional_params([{String.t(), String.t()}], keyword()) :: [{String.t(), String.t()}]
  defp add_optional_params(params, opts) do
    optional_mappings = [
      {:jurisdiction_code, "jurisdiction_code"},
      {:country_code, "country_code"},
      {:status, "status"},
      {:company_type, "company_type"},
      {:industry_codes, "industry_codes"}
    ]

    Enum.reduce(optional_mappings, params, fn {key, param_name}, acc ->
      case Keyword.get(opts, key) do
        nil -> acc
        value -> [{param_name, to_string(value)} | acc]
      end
    end)
  end

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"User-Agent", ~c"PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("OpenCorporates API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("OpenCorporates HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, String.t(), keyword()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) and byte_size(subject) > 0 do
    {:ok, subject, []}
  end

  defp parse_subject(%{query: query} = map) when is_binary(query) do
    opts =
      map
      |> Map.drop([:query])
      |> Enum.map(fn {k, v} -> {k, v} end)

    {:ok, query, opts}
  end

  defp parse_subject(%{company: company}), do: {:ok, company, []}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(query, data) do
    results = get_in(data, ["results", "companies"]) || []

    companies =
      results
      |> Enum.take(20)
      |> Enum.map(fn result ->
        company = Map.get(result, "company") || %{}

        %{
          name: Map.get(company, "name"),
          company_number: Map.get(company, "company_number"),
          jurisdiction_code: Map.get(company, "jurisdiction_code"),
          incorporation_date: Map.get(company, "incorporation_date"),
          dissolution_date: Map.get(company, "dissolution_date"),
          company_type: Map.get(company, "company_type"),
          registry_url: Map.get(company, "registry_url"),
          opencorporates_url: Map.get(company, "opencorporates_url"),
          current_status: Map.get(company, "current_status"),
          registered_address: get_in(company, ["registered_address", "street_address"]),
          officers_count: get_in(company, ["number_of_officers"])
        }
      end)

    total = get_in(data, ["results", "total_count"]) || length(companies)

    # Analyze jurisdictions
    jurisdictions =
      companies
      |> Enum.map(& &1.jurisdiction_code)
      |> Enum.filter(& &1)
      |> Enum.frequencies()

    [
      Finding.new(
        title: "OpenCorp: \"#{query}\" - #{total} companies",
        snippet: build_snippet(companies, jurisdictions),
        category: :business,
        risk_level: :low,
        confidence: 0.95,
        source_type: :business_registry,
        source_ref: "https://opencorporates.com/",
        metadata: %{
          provider: "open_corporates",
          query: query,
          total_results: total,
          jurisdictions: jurisdictions,
          companies: companies
        }
      )
    ]
  end

  @spec build_snippet([map()], map()) :: String.t()
  defp build_snippet([], _) do
    "No companies found matching the query."
  end

  defp build_snippet([first | _] = companies, jurisdictions) do
    top_jurisdictions =
      jurisdictions
      |> Enum.sort_by(fn {_k, v} -> -v end)
      |> Enum.take(3)
      |> Enum.map(fn {j, c} -> "#{j}: #{c}" end)
      |> Enum.join(", ")

    status = first.current_status || "Unknown status"

    """
    Found: #{length(companies)} companies
    Top: #{first.name} (#{first.jurisdiction_code || "?"}) - #{status}
    Jurisdictions: #{top_jurisdictions}
    """
    |> String.trim()
  end

  # ============================================================================
  # Telemetry
  # ============================================================================

  @spec emit_telemetry(term(), integer()) :: :ok
  defp emit_telemetry(result, start_time) do
    duration = System.monotonic_time() - start_time

    {status, metadata} =
      case result do
        {:ok, findings} -> {:success, %{findings_count: length(findings)}}
        {:error, reason} -> {:error, %{error_reason: inspect(reason)}}
      end

    :telemetry.execute(
      [:prismatic, :osint, :provider, :run],
      %{duration: duration},
      %{provider: :open_corporates, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
