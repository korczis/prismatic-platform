defmodule PrismaticOsintSources.Adapters.Global.SocialSearcher do
  @moduledoc """
  Social Searcher OSINT adapter for social media monitoring.

  Social Searcher provides real-time social media search across
  multiple platforms including Twitter, Facebook, Instagram, and more.

  ## Features

  - **Multi-Platform Search**: Twitter, Facebook, Instagram, YouTube, etc.
  - **Real-Time Monitoring**: Live social media feeds
  - **Sentiment Analysis**: Post sentiment scoring
  - **Influencer Detection**: Identify key accounts
  - **Trend Analysis**: Topic trending data

  ## API Documentation

  - https://www.social-searcher.com/api-v2/
  - Rate Limits: Based on subscription tier

  ## Usage

      {:ok, state} = SocialSearcher.init(api_key: "your-key")
      {:ok, findings} = SocialSearcher.run("search query", state)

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

  @default_base_url "https://api.social-searcher.com/v2"
  @default_timeout 60_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :social_searcher

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.SocialSearcher.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.SocialSearcher.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.SocialSearcher.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("SOCIAL_SEARCHER_API_KEY")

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

    iex> PrismaticOsintSources.Adapters.Global.SocialSearcher.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.SocialSearcher.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.SocialSearcher.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("social_searcher"),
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
  Search social media posts.
  """
  @spec search(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search.

    iex> PrismaticOsintSources.Adapters.Global.SocialSearcher.search(arg_1, arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.SocialSearcher.search(arg_2, arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.SocialSearcher.search(arg_3, arg_3, %{})
    result
  """
  def search(query, opts \\ [], state) do
    params =
      [
        {"key", state.api_key},
        {"q", query},
        {"limit", to_string(Keyword.get(opts, :limit, 100))}
      ]
      |> add_optional_params(opts)

    query_string = URI.encode_query(params)
    url = "#{state.base_url}/search?#{query_string}"

    get_request(url, state)
  end

  @doc """
  Get user profile by platform and username.
  """
  @spec get_user(String.t(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets user given platform and given username and given state.

    iex> PrismaticOsintSources.Adapters.Global.SocialSearcher.get_user(arg_1, "name_1", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.SocialSearcher.get_user(arg_2, "name_2", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.SocialSearcher.get_user(arg_3, "name_3", %{})
    {:ok, result}
  """
  def get_user(platform, username, state) do
    params = [
      {"key", state.api_key},
      {"network", platform},
      {"user", username}
    ]

    query_string = URI.encode_query(params)
    url = "#{state.base_url}/users?#{query_string}"

    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec add_optional_params([{String.t(), String.t()}], keyword()) :: [{String.t(), String.t()}]
  defp add_optional_params(params, opts) do
    optional_mappings = [
      {:network, "network"},
      {:lang, "lang"},
      {:type, "type"},
      {:since, "since"},
      {:until, "until"}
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
        Logger.warning("Social Searcher API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Social Searcher HTTP error: #{inspect(reason)}")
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
    posts = Map.get(data, "posts") || []

    # Analyze platforms
    platform_counts =
      posts
      |> Enum.map(fn p -> Map.get(p, "network") end)
      |> Enum.filter(& &1)
      |> Enum.frequencies()

    # Analyze sentiment
    sentiments =
      posts
      |> Enum.map(fn p -> Map.get(p, "sentiment") end)
      |> Enum.filter(& &1)
      |> Enum.frequencies()

    # Extract top users
    top_users =
      posts
      |> Enum.map(fn p ->
        %{
          user: get_in(p, ["user", "name"]) || Map.get(p, "user"),
          network: Map.get(p, "network"),
          followers: get_in(p, ["user", "followers"])
        }
      end)
      |> Enum.filter(& &1.user)
      |> Enum.uniq_by(& &1.user)
      |> Enum.sort_by(fn u -> -(u.followers || 0) end)
      |> Enum.take(10)

    # Format posts
    formatted_posts =
      posts
      |> Enum.take(20)
      |> Enum.map(fn p ->
        %{
          text: Map.get(p, "text"),
          network: Map.get(p, "network"),
          user: get_in(p, ["user", "name"]) || Map.get(p, "user"),
          posted: Map.get(p, "posted"),
          url: Map.get(p, "url"),
          sentiment: Map.get(p, "sentiment"),
          lang: Map.get(p, "lang"),
          likes: Map.get(p, "likes"),
          shares: Map.get(p, "shares"),
          comments: Map.get(p, "comments")
        }
      end)

    [
      Finding.new(
        title: "Social: \"#{truncate(query, 30)}\" - #{length(posts)} posts",
        snippet: build_snippet(platform_counts, sentiments, posts),
        category: :social,
        risk_level: :low,
        confidence: 0.85,
        source_type: :social_media,
        source_ref: "https://www.social-searcher.com/",
        metadata: %{
          provider: "social_searcher",
          query: query,
          total_posts: length(posts),
          platform_distribution: platform_counts,
          sentiment_distribution: sentiments,
          top_users: top_users,
          posts: formatted_posts,
          request_id: Map.get(data, "requestid")
        }
      )
    ]
  end

  @spec build_snippet(map(), map(), [map()]) :: String.t()
  defp build_snippet(platforms, sentiments, posts) do
    platform_str =
      platforms
      |> Enum.sort_by(fn {_k, v} -> -v end)
      |> Enum.take(3)
      |> Enum.map(fn {p, c} -> "#{p}: #{c}" end)
      |> Enum.join(", ")

    sentiment_summary =
      cond do
        Map.get(sentiments, "positive", 0) > Map.get(sentiments, "negative", 0) ->
          "Mostly positive"

        Map.get(sentiments, "negative", 0) > Map.get(sentiments, "positive", 0) ->
          "Mostly negative"

        true ->
          "Mixed sentiment"
      end

    sample_text =
      case posts do
        [first | _] -> truncate(Map.get(first, "text") || "", 80)
        [] -> "No posts found"
      end

    """
    Platforms: #{platform_str}
    Sentiment: #{sentiment_summary}
    Sample: #{sample_text}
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
      %{provider: :social_searcher, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
