defmodule PrismaticOsintSources.Adapters.Global.SocialSearcher do
  @moduledoc """
  Social Searcher OSINT adapter for social media monitoring.

  Social Searcher provides real-time social media search and monitoring
  across multiple platforms including Twitter, Facebook, Instagram, and more.

  ## Features

  - **Multi-Platform Search**: Search across 12+ social networks
  - **Real-Time Monitoring**: Track mentions and keywords
  - **Sentiment Analysis**: Analyze social sentiment
  - **User Analysis**: Get user activity and influence

  ## API Documentation

  - https://www.social-searcher.com/api/
  - Rate Limits: Based on subscription

  ## Usage

      {:ok, state} = SocialSearcher.init(api_key: "your-key")
      {:ok, findings} = SocialSearcher.run("@username", state)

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
  @default_timeout 30_000

  # Supported networks
  @networks ["twitter", "facebook", "instagram", "youtube", "reddit", "tumblr", "flickr", "dailymotion", "vimeo", "web"]

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :social_searcher

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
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
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("social_searcher"),
           {:ok, query} <- extract_query(subject),
           {:ok, data} <- search(query, [], state) do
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
  Search social media for a query.
  """
  @spec search(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  def search(query, opts, state) do
    networks = Keyword.get(opts, :networks, @networks)
    limit = Keyword.get(opts, :limit, 100)

    network_param = Enum.join(networks, ",")
    url = "#{state.base_url}/search?key=#{state.api_key}&q=#{URI.encode(query)}&network=#{network_param}&limit=#{limit}"

    get_request(url, state)
  end

  @doc """
  Search by username across networks.
  """
  @spec search_user(String.t(), state()) :: {:ok, map()} | {:error, term()}
  def search_user(username, state) do
    # Search for @username mentions
    search("@#{String.replace(username, "@", "")}", [], state)
  end

  @doc """
  Get user statistics.
  """
  @spec user_stats(String.t(), state()) :: {:ok, map()} | {:error, term()}
  def user_stats(query, state) do
    url = "#{state.base_url}/users?key=#{state.api_key}&q=#{URI.encode(query)}"
    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    headers = [
      {"Accept", "application/json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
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
  # Subject Extraction
  # ============================================================================

  @spec extract_query(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp extract_query(subject) when is_binary(subject) do
    {:ok, subject}
  end

  defp extract_query(%{query: query}), do: {:ok, query}
  defp extract_query(%{username: username}), do: {:ok, "@#{username}"}
  defp extract_query(%{hashtag: hashtag}), do: {:ok, "##{hashtag}"}
  defp extract_query(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(query, data) do
    posts = Map.get(data, "posts", [])
    meta = Map.get(data, "meta", %{})

    if Enum.empty?(posts) do
      []
    else
      # Group posts by network
      by_network = Enum.group_by(posts, &Map.get(&1, "network"))

      # Calculate sentiment distribution
      sentiment_stats = calculate_sentiment(posts)

      main_finding = [
        Finding.new(
          title: "Social Searcher: \"#{truncate(query, 30)}\" - #{length(posts)} Post(s)",
          snippet: build_main_snippet(posts, by_network, sentiment_stats),
          category: :identity,
          risk_level: :low,
          confidence: 0.85,
          source_type: :tech_analysis,
          source_ref: "https://www.social-searcher.com/",
          metadata: %{
            provider: "social_searcher",
            query: query,
            post_count: length(posts),
            networks: Map.keys(by_network),
            posts_by_network:
              Enum.map(by_network, fn {network, p} -> {network, length(p)} end)
              |> Map.new(),
            sentiment: sentiment_stats,
            request_time: Map.get(meta, "requestTime"),
            posts:
              Enum.take(posts, 20)
              |> Enum.map(fn p ->
                %{
                  network: Map.get(p, "network"),
                  user: Map.get(p, "user", %{}) |> Map.get("name"),
                  text: Map.get(p, "text") |> truncate(200),
                  posted: Map.get(p, "posted"),
                  sentiment: Map.get(p, "sentiment"),
                  url: Map.get(p, "url")
                }
              end)
          }
        )
      ]

      network_findings = build_network_findings(query, by_network)
      user_findings = build_user_findings(query, posts)

      main_finding ++ network_findings ++ user_findings
    end
  end

  @spec build_network_findings(String.t(), map()) :: [Finding.t()]
  defp build_network_findings(query, by_network) do
    by_network
    |> Enum.take(3)
    |> Enum.map(fn {network, posts} ->
      Finding.new(
        title: "Social Searcher: #{String.capitalize(network)} - #{length(posts)} Post(s)",
        snippet: build_network_snippet(posts),
        category: :identity,
        risk_level: :low,
        confidence: 0.80,
        source_type: :tech_analysis,
        source_ref: "https://www.social-searcher.com/",
        metadata: %{
          provider: "social_searcher",
          query: query,
          network: network,
          post_count: length(posts),
          unique_users:
            posts
            |> Enum.map(&get_in(&1, ["user", "name"]))
            |> Enum.uniq()
            |> length()
        }
      )
    end)
  end

  @spec build_user_findings(String.t(), list()) :: [Finding.t()]
  defp build_user_findings(query, posts) do
    # Find most active users
    user_counts =
      posts
      |> Enum.map(&get_in(&1, ["user", "name"]))
      |> Enum.filter(&(&1 != nil))
      |> Enum.frequencies()
      |> Enum.sort_by(fn {_user, count} -> -count end)
      |> Enum.take(5)

    if Enum.empty?(user_counts) do
      []
    else
      [
        Finding.new(
          title: "Social Searcher: Top Users for \"#{truncate(query, 20)}\"",
          snippet:
            user_counts
            |> Enum.map(fn {user, count} -> "#{user} (#{count})" end)
            |> Enum.join(", "),
          category: :identity,
          risk_level: :low,
          confidence: 0.75,
          source_type: :tech_analysis,
          source_ref: "https://www.social-searcher.com/",
          metadata: %{
            provider: "social_searcher",
            query: query,
            top_users: Map.new(user_counts)
          }
        )
      ]
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  @spec calculate_sentiment(list()) :: map()
  defp calculate_sentiment(posts) do
    sentiments =
      posts
      |> Enum.map(&Map.get(&1, "sentiment"))
      |> Enum.filter(&(&1 != nil))
      |> Enum.frequencies()

    total = Enum.sum(Map.values(sentiments))

    if total > 0 do
      %{
        positive: Map.get(sentiments, "positive", 0),
        negative: Map.get(sentiments, "negative", 0),
        neutral: Map.get(sentiments, "neutral", 0),
        total: total,
        positive_ratio: Float.round(Map.get(sentiments, "positive", 0) / total, 2),
        negative_ratio: Float.round(Map.get(sentiments, "negative", 0) / total, 2)
      }
    else
      %{positive: 0, negative: 0, neutral: 0, total: 0}
    end
  end

  @spec truncate(String.t() | nil, integer()) :: String.t()
  defp truncate(nil, _length), do: ""

  defp truncate(string, length) do
    if String.length(string) > length do
      String.slice(string, 0, length) <> "..."
    else
      string
    end
  end

  # ============================================================================
  # Snippet Builders
  # ============================================================================

  @spec build_main_snippet(list(), map(), map()) :: String.t()
  defp build_main_snippet(posts, by_network, sentiment_stats) do
    network_str =
      by_network
      |> Enum.take(3)
      |> Enum.map(fn {network, p} -> "#{network}: #{length(p)}" end)
      |> Enum.join(", ")

    sentiment_str =
      if Map.get(sentiment_stats, :total, 0) > 0 do
        pos = Map.get(sentiment_stats, :positive_ratio, 0)
        neg = Map.get(sentiment_stats, :negative_ratio, 0)
        "Sentiment: +#{pos * 100}% / -#{neg * 100}%"
      else
        ""
      end

    """
    Posts: #{length(posts)} across #{map_size(by_network)} networks
    #{network_str}
    #{sentiment_str}
    """
    |> String.trim()
  end

  @spec build_network_snippet(list()) :: String.t()
  defp build_network_snippet(posts) do
    posts
    |> Enum.take(3)
    |> Enum.map(fn p ->
      user = get_in(p, ["user", "name"]) || "Unknown"
      text = Map.get(p, "text", "") |> truncate(50)
      "#{user}: #{text}"
    end)
    |> Enum.join(" | ")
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
