defmodule PrismaticOsintSources.Adapters.Global.GoogleCustomSearch do
  @moduledoc """
  Google Custom Search OSINT adapter for web search intelligence.

  Google Custom Search API provides programmatic access to Google
  search with customizable search parameters.

  ## Features

  - **Web Search**: Full Google search results
  - **Image Search**: Image-specific searches
  - **Site Search**: Restrict to specific domains
  - **Date Filtering**: Time-based result filtering
  - **Safe Search**: Content moderation levels

  ## API Documentation

  - https://developers.google.com/custom-search/v1/overview
  - Rate Limits: 100 queries/day free, 10,000/day paid

  ## Usage

      {:ok, state} = GoogleCustomSearch.init(api_key: "key", cx: "search-engine-id")
      {:ok, findings} = GoogleCustomSearch.run("query terms", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          api_key: String.t(),
          cx: String.t(),
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://www.googleapis.com/customsearch/v1"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :google_custom_search

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.GoogleCustomSearch.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.GoogleCustomSearch.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.GoogleCustomSearch.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("GOOGLE_CUSTOM_SEARCH_API_KEY")
    cx = Keyword.get(opts, :cx) || System.get_env("GOOGLE_CUSTOM_SEARCH_CX")

    cond do
      is_nil(api_key) or api_key == "" ->
        {:error, :missing_api_key}

      is_nil(cx) or cx == "" ->
        {:error, :missing_search_engine_id}

      true ->
        {:ok,
         %{
           api_key: api_key,
           cx: cx,
           base_url: Keyword.get(opts, :base_url, @default_base_url),
           timeout: Keyword.get(opts, :timeout, @default_timeout)
         }}
    end
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.GoogleCustomSearch.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GoogleCustomSearch.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GoogleCustomSearch.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("google_custom_search"),
           {:ok, query, opts} <- parse_subject(subject),
           {:ok, data} <- search(query, opts, state) do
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
  Perform web search.
  """
  @spec search(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search.

    iex> PrismaticOsintSources.Adapters.Global.GoogleCustomSearch.search(arg_1, arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GoogleCustomSearch.search(arg_2, arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GoogleCustomSearch.search(arg_3, arg_3, %{})
    result
  """
  def search(query, opts \\ [], state) do
    params =
      [
        {"key", state.api_key},
        {"cx", state.cx},
        {"q", query},
        {"num", to_string(Keyword.get(opts, :num, 10))}
      ]
      |> add_optional_params(opts)

    query_string = URI.encode_query(params)
    url = "#{state.base_url}?#{query_string}"

    get_request(url, state)
  end

  @doc """
  Perform image search.
  """
  @spec image_search(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes image search.

    iex> PrismaticOsintSources.Adapters.Global.GoogleCustomSearch.image_search(arg_1, arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GoogleCustomSearch.image_search(arg_2, arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GoogleCustomSearch.image_search(arg_3, arg_3, %{})
    result
  """
  def image_search(query, opts \\ [], state) do
    search(query, Keyword.put(opts, :search_type, "image"), state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec add_optional_params([{String.t(), String.t()}], keyword()) :: [{String.t(), String.t()}]
  defp add_optional_params(params, opts) do
    optional_mappings = [
      {:search_type, "searchType"},
      {:site_search, "siteSearch"},
      {:date_restrict, "dateRestrict"},
      {:lr, "lr"},
      {:safe, "safe"},
      {:start, "start"},
      {:file_type, "fileType"},
      {:rights, "rights"},
      {:img_size, "imgSize"},
      {:img_type, "imgType"}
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

      {:ok, {{_, 403, _}, _, _}} ->
        {:error, :quota_exceeded}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("Google Custom Search API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Google Custom Search HTTP error: #{inspect(reason)}")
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

  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(query, data) do
    items = Map.get(data, "items") || []
    search_info = Map.get(data, "searchInformation") || %{}
    total_results = Map.get(search_info, "totalResults", "0") |> String.to_integer()

    results =
      items
      |> Enum.take(10)
      |> Enum.map(fn item ->
        %{
          title: Map.get(item, "title"),
          link: Map.get(item, "link"),
          snippet: Map.get(item, "snippet"),
          display_link: Map.get(item, "displayLink"),
          mime: Map.get(item, "mime"),
          file_format: Map.get(item, "fileFormat"),
          pagemap: Map.get(item, "pagemap")
        }
      end)

    [
      Finding.new(
        title: "Google: \"#{truncate(query, 30)}\" - #{total_results} results",
        snippet: build_snippet(query, results, total_results),
        category: :information,
        risk_level: :low,
        confidence: 0.95,
        source_type: :search_engine,
        source_ref: "https://www.google.com/search?q=#{URI.encode(query)}",
        metadata: %{
          provider: "google_custom_search",
          query: query,
          total_results: total_results,
          search_time: Map.get(search_info, "searchTime"),
          results: results
        }
      )
    ]
  end

  @spec build_snippet(String.t(), [map()], integer()) :: String.t()
  defp build_snippet(_query, [], 0) do
    "No results found."
  end

  defp build_snippet(_query, results, total) do
    top_domains =
      results
      |> Enum.map(& &1.display_link)
      |> Enum.filter(& &1)
      |> Enum.frequencies()
      |> Enum.sort_by(fn {_k, v} -> -v end)
      |> Enum.take(3)
      |> Enum.map(fn {d, _} -> d end)
      |> Enum.join(", ")

    first_result = List.first(results)
    first_snippet = if first_result, do: truncate(first_result.snippet || "", 100), else: ""

    """
    Total: #{format_number(total)} results
    Top domains: #{top_domains}
    #{first_snippet}
    """
    |> String.trim()
  end

  @spec format_number(integer()) :: String.t()
  defp format_number(num) when num >= 1_000_000 do
    "#{Float.round(num / 1_000_000, 1)}M"
  end

  defp format_number(num) when num >= 1_000 do
    "#{Float.round(num / 1_000, 1)}K"
  end

  defp format_number(num), do: to_string(num)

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
      %{provider: :google_custom_search, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
