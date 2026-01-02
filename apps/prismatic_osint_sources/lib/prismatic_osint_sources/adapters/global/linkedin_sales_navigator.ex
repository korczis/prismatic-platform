defmodule PrismaticOsintSources.Adapters.Global.LinkedInSalesNavigator do
  @moduledoc """
  LinkedIn Sales Navigator OSINT adapter for professional network intelligence.

  Provides access to LinkedIn's professional network data through
  the Sales Navigator API for lead and account research.

  ## Features

  - **Lead Search**: Find professionals by criteria
  - **Account Search**: Company and organization lookup
  - **Profile Enrichment**: Detailed professional data
  - **Connection Insights**: Network analysis
  - **Activity Tracking**: Engagement monitoring

  ## API Documentation

  - https://docs.microsoft.com/en-us/linkedin/sales/
  - Rate Limits: Based on LinkedIn partnership tier

  ## Usage

      {:ok, state} = LinkedInSalesNavigator.init(access_token: "token")
      {:ok, findings} = LinkedInSalesNavigator.run("person name", state)

  Note: Requires LinkedIn Sales Navigator API access.

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          access_token: String.t(),
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://api.linkedin.com/v2"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :linkedin_sales_navigator

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.LinkedInSalesNavigator.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.LinkedInSalesNavigator.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.LinkedInSalesNavigator.init([])
    result
  """
  def init(opts) do
    access_token = Keyword.get(opts, :access_token) || System.get_env("LINKEDIN_ACCESS_TOKEN")

    if is_nil(access_token) or access_token == "" do
      {:error, :missing_access_token}
    else
      {:ok,
       %{
         access_token: access_token,
         base_url: Keyword.get(opts, :base_url, @default_base_url),
         timeout: Keyword.get(opts, :timeout, @default_timeout)
       }}
    end
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.LinkedInSalesNavigator.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.LinkedInSalesNavigator.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.LinkedInSalesNavigator.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("linkedin_sales_navigator"),
           {:ok, query, opts} <- parse_subject(subject),
           {:ok, data} <- search_people(query, opts, state) do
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
  Search for people.
  """
  @spec search_people(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search people.

    iex> PrismaticOsintSources.Adapters.Global.LinkedInSalesNavigator.search_people(arg_1, arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.LinkedInSalesNavigator.search_people(arg_2, arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.LinkedInSalesNavigator.search_people(arg_3, arg_3, %{})
    result
  """
  def search_people(query, opts \\ [], state) do
    params =
      [
        {"keywords", query},
        {"count", to_string(Keyword.get(opts, :count, 25))}
      ]
      |> add_optional_params(opts)

    query_string = URI.encode_query(params)
    url = "#{state.base_url}/salesNavigatorProfiles?#{query_string}"

    get_request(url, state)
  end

  @doc """
  Search for companies.
  """
  @spec search_companies(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search companies.

    iex> PrismaticOsintSources.Adapters.Global.LinkedInSalesNavigator.search_companies(arg_1, arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.LinkedInSalesNavigator.search_companies(arg_2, arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.LinkedInSalesNavigator.search_companies(arg_3, arg_3, %{})
    result
  """
  def search_companies(query, opts \\ [], state) do
    params =
      [
        {"keywords", query},
        {"count", to_string(Keyword.get(opts, :count, 25))}
      ]
      |> add_optional_params(opts)

    query_string = URI.encode_query(params)
    url = "#{state.base_url}/salesNavigatorAccounts?#{query_string}"

    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec add_optional_params([{String.t(), String.t()}], keyword()) :: [{String.t(), String.t()}]
  defp add_optional_params(params, opts) do
    optional_mappings = [
      {:start, "start"},
      {:company, "currentCompany"},
      {:title, "currentTitle"},
      {:location, "location"},
      {:industry, "industry"},
      {:seniority, "seniority"}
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
      {~c"Authorization", String.to_charlist("Bearer #{state.access_token}")},
      {~c"X-Restli-Protocol-Version", ~c"2.0.0"},
      {~c"User-Agent", ~c"PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 403, _}, _, _}} ->
        {:error, :forbidden}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("LinkedIn API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("LinkedIn HTTP error: #{inspect(reason)}")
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

  defp parse_subject(%{name: name}), do: {:ok, name, []}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(query, data) do
    elements = Map.get(data, "elements") || []
    paging = Map.get(data, "paging") || %{}
    total = Map.get(paging, "total", length(elements))

    # Analyze companies
    company_counts =
      elements
      |> Enum.map(fn e -> get_in(e, ["currentPositions", Access.at(0), "companyName"]) end)
      |> Enum.filter(& &1)
      |> Enum.frequencies()

    # Analyze seniorities
    seniority_counts =
      elements
      |> Enum.map(fn e -> Map.get(e, "seniority") end)
      |> Enum.filter(& &1)
      |> Enum.frequencies()

    profiles =
      elements
      |> Enum.take(20)
      |> Enum.map(fn profile ->
        current_position = get_in(profile, ["currentPositions", Access.at(0)]) || %{}

        %{
          name: Map.get(profile, "fullName"),
          headline: Map.get(profile, "headline"),
          location: Map.get(profile, "location"),
          industry: Map.get(profile, "industry"),
          seniority: Map.get(profile, "seniority"),
          current_title: Map.get(current_position, "title"),
          current_company: Map.get(current_position, "companyName"),
          profile_url: Map.get(profile, "profileUrl"),
          connection_degree: Map.get(profile, "connectionDegree"),
          shared_connections: Map.get(profile, "sharedConnectionsCount")
        }
      end)

    [
      Finding.new(
        title: "LinkedIn: \"#{truncate(query, 30)}\" - #{total} profiles",
        snippet: build_snippet(profiles, company_counts, seniority_counts),
        category: :identity,
        risk_level: :low,
        confidence: 0.90,
        source_type: :social_media,
        source_ref: "https://www.linkedin.com/",
        metadata: %{
          provider: "linkedin_sales_navigator",
          query: query,
          total_results: total,
          company_distribution: company_counts,
          seniority_distribution: seniority_counts,
          profiles: profiles
        }
      )
    ]
  end

  @spec build_snippet([map()], map(), map()) :: String.t()
  defp build_snippet([], _, _) do
    "No profiles found matching the query."
  end

  defp build_snippet([first | _] = _profiles, companies, seniorities) do
    top_companies =
      companies
      |> Enum.sort_by(fn {_k, v} -> -v end)
      |> Enum.take(3)
      |> Enum.map(fn {c, _} -> c end)
      |> Enum.join(", ")

    top_seniority =
      seniorities
      |> Enum.sort_by(fn {_k, v} -> -v end)
      |> Enum.take(1)
      |> Enum.map(fn {s, _} -> s end)
      |> List.first()

    """
    Top: #{first.name || "Unknown"} - #{first.current_title || "Unknown"} at #{first.current_company || "Unknown"}
    Companies: #{top_companies}
    Common seniority: #{top_seniority || "Various"}
    """
    |> String.trim()
  end

  @spec truncate(String.t(), integer()) :: String.t()
  defp truncate(string, length) do
    if String.length(string) > length do
      String.slice(string, 0, length) <> "..."
    else
      string
    end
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
      %{provider: :linkedin_sales_navigator, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
