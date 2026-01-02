defmodule PrismaticOsintSources.Adapters.Global.Crunchbase do
  @moduledoc """
  Crunchbase OSINT adapter for company intelligence.

  Crunchbase provides comprehensive data on companies, funding
  rounds, acquisitions, and key people.

  ## Features

  - **Company Profiles**: Detailed company information
  - **Funding Data**: Investment rounds and amounts
  - **Acquisitions**: M&A activity tracking
  - **Key People**: Founders, executives, board members
  - **Similar Companies**: Related company discovery

  ## API Documentation

  - https://data.crunchbase.com/docs
  - Rate Limits: Based on subscription tier

  ## Usage

      {:ok, state} = Crunchbase.init(api_key: "your-key")
      {:ok, findings} = Crunchbase.run("company-name", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          api_key: String.t(),
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://api.crunchbase.com/api/v4"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :crunchbase

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.Crunchbase.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Crunchbase.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Crunchbase.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("CRUNCHBASE_API_KEY")

    if is_nil(api_key) or api_key == "" do
      {:error, :missing_api_key}
    else
      {:ok,
       %{
         api_key: api_key,
         base_url: Keyword.get(opts, :base_url, @default_base_url),
         timeout: Keyword.get(opts, :timeout, @default_timeout)
       }}
    end
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("crunchbase"),
           {:ok, query} <- parse_subject(subject),
           {:ok, data} <- search_organizations(query, state) do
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
  Search for organizations.
  """
  @spec search_organizations(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search organizations.

    iex> PrismaticOsintSources.Adapters.Global.Crunchbase.search_organizations(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Crunchbase.search_organizations(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Crunchbase.search_organizations(arg_3, %{})
    result
  """
  def search_organizations(query, state) do
    body = %{
      "field_ids" => [
        "identifier",
        "short_description",
        "founded_on",
        "num_employees_enum",
        "funding_total",
        "last_funding_type",
        "categories",
        "location_identifiers",
        "website_url",
        "linkedin",
        "twitter"
      ],
      "query" => [
        %{
          "type" => "predicate",
          "field_id" => "identifier",
          "operator_id" => "contains",
          "values" => [query]
        }
      ],
      "limit" => 10
    }

    post_request("#{state.base_url}/searches/organizations", body, state)
  end

  @doc """
  Get organization details by permalink.
  """
  @spec get_organization(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets organization given permalink and given state.

    iex> PrismaticOsintSources.Adapters.Global.Crunchbase.get_organization(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.Crunchbase.get_organization(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.Crunchbase.get_organization(arg_3, %{})
    {:ok, result}
  """
  def get_organization(permalink, state) do
    url =
      "#{state.base_url}/entities/organizations/#{permalink}?card_ids=fields,funding_rounds,founders,investors"

    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec post_request(String.t(), map(), state()) :: {:ok, map()} | {:error, term()}
  defp post_request(url, body, state) do
    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"Content-Type", ~c"application/json"},
      {~c"X-cb-user-key", String.to_charlist(state.api_key)},
      {~c"User-Agent", ~c"PrismaticOSINT/1.0"}
    ]

    body_json = Jason.encode!(body)

    case :httpc.request(
           :post,
           {String.to_charlist(url), headers, ~c"application/json", body_json},
           [timeout: state.timeout],
           []
         ) do
      {:ok, {{_, 200, _}, _headers, resp_body}} ->
        {:ok, Jason.decode!(List.to_string(resp_body))}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, resp_body}} ->
        Logger.warning("Crunchbase API error: #{status} - #{resp_body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Crunchbase HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"X-cb-user-key", String.to_charlist(state.api_key)},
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
        Logger.warning("Crunchbase API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Crunchbase HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) and byte_size(subject) > 0 do
    {:ok, subject}
  end

  defp parse_subject(%{company: company}), do: {:ok, company}
  defp parse_subject(%{name: name}), do: {:ok, name}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(query, data) do
    entities = Map.get(data, "entities") || []

    companies =
      entities
      |> Enum.take(10)
      |> Enum.map(fn entity ->
        props = Map.get(entity, "properties") || %{}
        identifier = Map.get(props, "identifier") || %{}

        %{
          name: Map.get(identifier, "value"),
          permalink: Map.get(identifier, "permalink"),
          description: Map.get(props, "short_description"),
          founded: Map.get(props, "founded_on"),
          employees: Map.get(props, "num_employees_enum"),
          funding_total: get_in(props, ["funding_total", "value_usd"]),
          last_funding_type: Map.get(props, "last_funding_type"),
          categories: Map.get(props, "categories") || [],
          location: Map.get(props, "location_identifiers") || [],
          website: get_in(props, ["website_url", "value"]),
          linkedin: get_in(props, ["linkedin", "value"]),
          twitter: get_in(props, ["twitter", "value"])
        }
      end)

    [
      Finding.new(
        title: "Crunchbase: \"#{query}\" - #{length(companies)} companies",
        snippet: build_snippet(companies),
        category: :business,
        risk_level: :low,
        confidence: 0.92,
        source_type: :business_registry,
        source_ref: "https://www.crunchbase.com/discover/organizations",
        metadata: %{
          provider: "crunchbase",
          query: query,
          total_results: length(companies),
          companies: companies
        }
      )
    ]
  end

  @spec build_snippet([map()]) :: String.t()
  defp build_snippet([]) do
    "No companies found matching the query."
  end

  defp build_snippet([first | _rest] = companies) do
    funding_str =
      if first.funding_total do
        "$#{format_money(first.funding_total)} raised"
      else
        "Funding unknown"
      end

    """
    Found: #{length(companies)} companies
    Top: #{first.name || "Unknown"} - #{first.description || "No description"}
    #{funding_str}
    """
    |> String.trim()
  end

  @spec format_money(number()) :: String.t()
  defp format_money(amount) when amount >= 1_000_000_000 do
    "#{Float.round(amount / 1_000_000_000, 1)}B"
  end

  defp format_money(amount) when amount >= 1_000_000 do
    "#{Float.round(amount / 1_000_000, 1)}M"
  end

  defp format_money(amount) when amount >= 1_000 do
    "#{Float.round(amount / 1_000, 1)}K"
  end

  defp format_money(amount), do: to_string(amount)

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
      %{provider: :crunchbase, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
