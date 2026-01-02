defmodule PrismaticOsintSources.Adapters.Global.NewsAPI do
  @moduledoc """
  NewsAPI OSINT adapter for news article intelligence.

  NewsAPI provides access to articles from 80,000+ news sources
  and blogs worldwide.

  ## Features

  - **Headlines**: Top headlines by country/category
  - **Everything Search**: Full article search
  - **Source Discovery**: Find news sources
  - **Language Support**: 55+ languages
  - **Real-Time**: Breaking news coverage

  ## API Documentation

  - https://newsapi.org/docs
  - Rate Limits: 100/day free, higher on paid plans

  ## Usage

      {:ok, state} = NewsAPI.init(api_key: "your-key")
      {:ok, findings} = NewsAPI.run("search query", state)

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

  @default_base_url "https://newsapi.org/v2"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :newsapi

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.NewsAPI.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.NewsAPI.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.NewsAPI.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("NEWSAPI_API_KEY")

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
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.NewsAPI.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.NewsAPI.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.NewsAPI.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("newsapi"),
           {:ok, query, opts} <- parse_subject(subject),
           {:ok, data} <- search_everything(query, opts, state) do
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
  Search all articles.
  """
  @spec search_everything(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search everything.

    iex> PrismaticOsintSources.Adapters.Global.NewsAPI.search_everything(arg_1, arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.NewsAPI.search_everything(arg_2, arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.NewsAPI.search_everything(arg_3, arg_3, %{})
    result
  """
  def search_everything(query, opts \\ [], state) do
    params =
      [
        {"apiKey", state.api_key},
        {"q", query},
        {"pageSize", to_string(Keyword.get(opts, :page_size, 100))},
        {"sortBy", Keyword.get(opts, :sort_by, "publishedAt")}
      ]
      |> add_optional_params(opts)

    query_string = URI.encode_query(params)
    url = "#{state.base_url}/everything?#{query_string}"

    get_request(url, state)
  end

  @doc """
  Get top headlines.
  """
  @spec top_headlines(keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes top headlines.

    iex> PrismaticOsintSources.Adapters.Global.NewsAPI.top_headlines(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.NewsAPI.top_headlines(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.NewsAPI.top_headlines(arg_3, %{})
    result
  """
  def top_headlines(opts \\ [], state) do
    params =
      [
        {"apiKey", state.api_key},
        {"pageSize", to_string(Keyword.get(opts, :page_size, 100))}
      ]
      |> add_optional_params(opts)

    query_string = URI.encode_query(params)
    url = "#{state.base_url}/top-headlines?#{query_string}"

    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec add_optional_params([{String.t(), String.t()}], keyword()) :: [{String.t(), String.t()}]
  defp add_optional_params(params, opts) do
    optional_mappings = [
      {:language, "language"},
      {:country, "country"},
      {:category, "category"},
      {:sources, "sources"},
      {:domains, "domains"},
      {:from, "from"},
      {:to, "to"}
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
        parsed = Jason.decode!(List.to_string(body))

        if Map.get(parsed, "status") == "ok" do
          {:ok, parsed}
        else
          {:error, Map.get(parsed, "message", "Unknown error")}
        end

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("NewsAPI error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("NewsAPI HTTP error: #{inspect(reason)}")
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
    articles = Map.get(data, "articles") || []
    total_results = Map.get(data, "totalResults", 0)

    # Analyze sources
    source_counts =
      articles
      |> Enum.map(fn a -> get_in(a, ["source", "name"]) end)
      |> Enum.filter(& &1)
      |> Enum.frequencies()

    formatted_articles =
      articles
      |> Enum.take(20)
      |> Enum.map(fn article ->
        %{
          title: Map.get(article, "title"),
          description: Map.get(article, "description"),
          content: Map.get(article, "content"),
          url: Map.get(article, "url"),
          image: Map.get(article, "urlToImage"),
          published_at: Map.get(article, "publishedAt"),
          source: get_in(article, ["source", "name"]),
          author: Map.get(article, "author")
        }
      end)

    [
      Finding.new(
        title: "News: \"#{truncate(query, 30)}\" - #{total_results} articles",
        snippet: build_snippet(formatted_articles, source_counts),
        category: :information,
        risk_level: :low,
        confidence: 0.90,
        source_type: :news,
        source_ref: "https://newsapi.org/",
        metadata: %{
          provider: "newsapi",
          query: query,
          total_results: total_results,
          source_distribution: source_counts,
          articles: formatted_articles
        }
      )
    ]
  end

  @spec build_snippet([map()], map()) :: String.t()
  defp build_snippet([], _) do
    "No articles found matching the query."
  end

  defp build_snippet([first | _] = _articles, sources) do
    top_sources =
      sources
      |> Enum.sort_by(fn {_k, v} -> -v end)
      |> Enum.take(3)
      |> Enum.map(fn {s, _} -> s end)
      |> Enum.join(", ")

    """
    Latest: #{truncate(first.title || "", 60)}
    Source: #{first.source || "Unknown"} | #{first.published_at || "Date unknown"}
    Top sources: #{top_sources}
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
      %{provider: :newsapi, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
