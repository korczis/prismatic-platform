# Social Core Benchmarks
#
# Comprehensive benchmark suite for PrismaticSocialCore functionality following 3NL approach:
# - L1 (Logic): Core data structure operations and validation
# - L2 (Neural): Pattern matching and transformation pipelines
# - L3 (Linguistic): Content parsing and normalization
#
# Run with: mix run apps/social_core/bench/social_core_bench.exs
#
# Requirements: {:benchee, "~> 1.0"} in mix.exs

# =============================================================================
# Mock/Helper Modules for Self-Contained Benchmarks
# =============================================================================

defmodule SocialCoreBench.Helpers do
  @moduledoc """
  Helper functions for generating test data and mock structures.
  """

  @platforms ["facebook", "linkedin", "twitter", "instagram", "tiktok", "youtube", "github"]
  @relationship_types ["follows", "friend", "connection", "subscriber", "member", "blocked"]
  @post_types ["post", "story", "reel", "video", "article", "tweet"]

  def random_string(length \\ 16) do
    :crypto.strong_rand_bytes(length) |> Base.url_encode64() |> binary_part(0, length)
  end

  def random_platform, do: Enum.random(@platforms)
  def random_relationship_type, do: Enum.random(@relationship_types)
  def random_post_type, do: Enum.random(@post_types)

  def generate_uuid, do: UUID.uuid4()

  def generate_profile_attrs(opts \\ []) do
    %{
      platform: opts[:platform] || random_platform(),
      platform_id: opts[:platform_id] || random_string(12),
      username: opts[:username] || "user_#{random_string(8)}",
      display_name: opts[:display_name] || "User #{random_string(6)}",
      bio: opts[:bio] || "Bio text #{random_string(50)}",
      avatar_url: opts[:avatar_url] || "https://example.com/avatar/#{random_string(8)}.jpg",
      cover_url: opts[:cover_url] || "https://example.com/cover/#{random_string(8)}.jpg",
      location: opts[:location] || "City, Country",
      website: opts[:website] || "https://#{random_string(8)}.com",
      verified: opts[:verified] || Enum.random([true, false]),
      follower_count: opts[:follower_count] || :rand.uniform(1_000_000),
      following_count: opts[:following_count] || :rand.uniform(10_000),
      post_count: opts[:post_count] || :rand.uniform(5_000),
      metadata: opts[:metadata] || %{"source" => "benchmark", "version" => "1.0"}
    }
  end

  def generate_post_attrs(opts \\ []) do
    %{
      platform: opts[:platform] || random_platform(),
      platform_id: opts[:platform_id] || random_string(16),
      post_type: opts[:post_type] || random_post_type(),
      content: opts[:content] || generate_content(),
      media_urls: opts[:media_urls] || generate_media_urls(),
      link_url: opts[:link_url] || "https://example.com/#{random_string(12)}",
      hashtags: opts[:hashtags] || generate_hashtags(),
      mentions: opts[:mentions] || generate_mentions(),
      like_count: opts[:like_count] || :rand.uniform(100_000),
      comment_count: opts[:comment_count] || :rand.uniform(10_000),
      share_count: opts[:share_count] || :rand.uniform(5_000),
      view_count: opts[:view_count] || :rand.uniform(1_000_000),
      metadata: opts[:metadata] || %{"source" => "benchmark"},
      published_at: opts[:published_at] || DateTime.utc_now() |> DateTime.add(-:rand.uniform(86400 * 30), :second)
    }
  end

  def generate_relationship_attrs(opts \\ []) do
    %{
      source_profile_id: opts[:source_profile_id] || generate_uuid(),
      target_profile_id: opts[:target_profile_id] || generate_uuid(),
      relationship_type: opts[:relationship_type] || random_relationship_type(),
      platform: opts[:platform] || random_platform(),
      metadata: opts[:metadata] || %{"source" => "benchmark"}
    }
  end

  def generate_content(word_count \\ 50) do
    words = ~w(the a an is are was were be been being have has had do does did will would could should may might must shall can need dare)
    nouns = ~w(user post comment like share tweet profile follower friend message notification feed story reel video photo)
    verbs = ~w(posted shared liked commented followed unfollowed blocked mentioned tagged replied retweeted)
    adjectives = ~w(new viral trending popular amazing great awesome fantastic incredible wonderful exciting)

    all_words = words ++ nouns ++ verbs ++ adjectives

    1..word_count
    |> Enum.map(fn _ -> Enum.random(all_words) end)
    |> Enum.join(" ")
  end

  def generate_hashtags(count \\ 5) do
    Enum.map(1..count, fn _ -> "##{random_string(8)}" end)
  end

  def generate_mentions(count \\ 3) do
    Enum.map(1..count, fn _ -> "@#{random_string(8)}" end)
  end

  def generate_media_urls(count \\ 2) do
    Enum.map(1..count, fn _ -> "https://media.example.com/#{random_string(16)}.jpg" end)
  end

  def generate_profiles(count) do
    Enum.map(1..count, fn _ -> generate_profile_attrs() end)
  end

  def generate_posts(count) do
    Enum.map(1..count, fn _ -> generate_post_attrs() end)
  end

  def generate_relationships(count) do
    Enum.map(1..count, fn _ -> generate_relationship_attrs() end)
  end
end

defmodule SocialCoreBench.DataStructures do
  @moduledoc """
  Mock data structures for benchmarking when schemas are not available.
  """

  defstruct [:id, :platform, :platform_id, :content, :metadata, :created_at]

  def new(attrs \\ %{}) do
    %__MODULE__{
      id: Map.get(attrs, :id, UUID.uuid4()),
      platform: Map.get(attrs, :platform, "twitter"),
      platform_id: Map.get(attrs, :platform_id, "123"),
      content: Map.get(attrs, :content, "Hello world"),
      metadata: Map.get(attrs, :metadata, %{}),
      created_at: Map.get(attrs, :created_at, DateTime.utc_now())
    }
  end
end

defmodule SocialCoreBench.Normalizer do
  @moduledoc """
  Content normalization utilities for benchmarking.
  """

  @doc "Normalize text content - remove extra whitespace, normalize unicode"
  def normalize_text(text) when is_binary(text) do
    text
    |> String.trim()
    |> String.replace(~r/\s+/, " ")
    |> String.downcase()
  end

  def normalize_text(_), do: ""

  @doc "Extract hashtags from content"
  def extract_hashtags(content) when is_binary(content) do
    Regex.scan(~r/#\w+/, content)
    |> List.flatten()
    |> Enum.uniq()
  end

  def extract_hashtags(_), do: []

  @doc "Extract mentions from content"
  def extract_mentions(content) when is_binary(content) do
    Regex.scan(~r/@\w+/, content)
    |> List.flatten()
    |> Enum.uniq()
  end

  def extract_mentions(_), do: []

  @doc "Extract URLs from content"
  def extract_urls(content) when is_binary(content) do
    Regex.scan(~r/https?:\/\/[^\s]+/, content)
    |> List.flatten()
    |> Enum.uniq()
  end

  def extract_urls(_), do: []

  @doc "Normalize platform name"
  def normalize_platform(platform) when is_binary(platform) do
    platform
    |> String.downcase()
    |> String.trim()
    |> case do
      "x" -> "twitter"
      "fb" -> "facebook"
      "ig" -> "instagram"
      "li" -> "linkedin"
      "yt" -> "youtube"
      "tt" -> "tiktok"
      "gh" -> "github"
      other -> other
    end
  end

  def normalize_platform(platform) when is_atom(platform), do: Atom.to_string(platform)
  def normalize_platform(_), do: "unknown"
end

defmodule SocialCoreBench.EngagementCalculator do
  @moduledoc """
  Engagement score calculation utilities.
  """

  @like_weight 1.0
  @comment_weight 2.0
  @share_weight 3.0
  @view_weight 0.01

  def calculate_score(likes, comments, shares, views \\ 0) do
    likes * @like_weight +
      comments * @comment_weight +
      shares * @share_weight +
      views * @view_weight
  end

  def calculate_engagement_rate(engagement_score, follower_count) when follower_count > 0 do
    (engagement_score / follower_count * 100)
    |> Float.round(4)
  end

  def calculate_engagement_rate(_, _), do: 0.0

  def calculate_viral_score(shares, views) when views > 0 do
    (shares / views * 100)
    |> Float.round(4)
  end

  def calculate_viral_score(_, _), do: 0.0

  def categorize_engagement(score) do
    cond do
      score >= 10000 -> :viral
      score >= 1000 -> :high
      score >= 100 -> :medium
      score >= 10 -> :low
      true -> :minimal
    end
  end
end

defmodule SocialCoreBench.GraphOperations do
  @moduledoc """
  Social graph operation utilities for benchmarking.
  """

  @doc "Build adjacency list from relationships"
  def build_adjacency_list(relationships) do
    Enum.reduce(relationships, %{}, fn rel, acc ->
      source = rel[:source_profile_id] || rel.source_profile_id
      target = rel[:target_profile_id] || rel.target_profile_id

      acc
      |> Map.update(source, [target], fn targets -> [target | targets] end)
    end)
  end

  @doc "Find mutual connections between two profiles"
  def find_mutual_connections(adjacency, profile_a, profile_b) do
    connections_a = Map.get(adjacency, profile_a, []) |> MapSet.new()
    connections_b = Map.get(adjacency, profile_b, []) |> MapSet.new()

    MapSet.intersection(connections_a, connections_b)
    |> MapSet.to_list()
  end

  @doc "Calculate degree centrality"
  def calculate_degree_centrality(adjacency) do
    total_nodes = map_size(adjacency)

    if total_nodes > 1 do
      Enum.map(adjacency, fn {node, connections} ->
        {node, length(connections) / (total_nodes - 1)}
      end)
      |> Map.new()
    else
      %{}
    end
  end

  @doc "Find shortest path using BFS"
  def shortest_path(adjacency, start_node, end_node) do
    bfs(adjacency, [{start_node, [start_node]}], MapSet.new([start_node]), end_node)
  end

  defp bfs(_adjacency, [], _visited, _target), do: nil

  defp bfs(adjacency, [{current, path} | rest], visited, target) do
    if current == target do
      path
    else
      neighbors =
        Map.get(adjacency, current, [])
        |> Enum.reject(&MapSet.member?(visited, &1))

      new_visited = Enum.reduce(neighbors, visited, &MapSet.put(&2, &1))
      new_queue = rest ++ Enum.map(neighbors, fn n -> {n, path ++ [n]} end)

      bfs(adjacency, new_queue, new_visited, target)
    end
  end

  @doc "Detect communities using simple label propagation"
  def detect_communities(adjacency, iterations \\ 10) do
    # Initialize each node with its own label
    initial_labels = adjacency |> Map.keys() |> Enum.with_index() |> Map.new()

    Enum.reduce(1..iterations, initial_labels, fn _, labels ->
      Enum.reduce(adjacency, labels, fn {node, neighbors}, acc ->
        if neighbors == [] do
          acc
        else
          neighbor_labels = Enum.map(neighbors, &Map.get(acc, &1, 0))

          most_common =
            neighbor_labels
            |> Enum.frequencies()
            |> Enum.max_by(fn {_, count} -> count end)
            |> elem(0)

          Map.put(acc, node, most_common)
        end
      end)
    end)
  end
end

defmodule SocialCoreBench.ContentAnalysis do
  @moduledoc """
  Content analysis utilities for benchmarking.
  """

  @sentiment_positive ~w(amazing awesome great love wonderful fantastic excellent beautiful happy excited)
  @sentiment_negative ~w(terrible awful bad hate horrible worst disappointing sad angry frustrated)

  def analyze_sentiment(content) when is_binary(content) do
    words = content |> String.downcase() |> String.split(~r/\s+/)

    positive_count = Enum.count(words, &(&1 in @sentiment_positive))
    negative_count = Enum.count(words, &(&1 in @sentiment_negative))
    total = positive_count + negative_count

    cond do
      total == 0 -> :neutral
      positive_count > negative_count -> :positive
      negative_count > positive_count -> :negative
      true -> :neutral
    end
  end

  def analyze_sentiment(_), do: :neutral

  def calculate_readability(content) when is_binary(content) do
    sentences = String.split(content, ~r/[.!?]+/) |> Enum.filter(&(String.trim(&1) != ""))
    words = String.split(content, ~r/\s+/) |> Enum.filter(&(String.trim(&1) != ""))
    syllables = Enum.sum(Enum.map(words, &count_syllables/1))

    word_count = length(words)
    sentence_count = max(length(sentences), 1)

    if word_count > 0 do
      # Flesch Reading Ease approximation
      206.835 - 1.015 * (word_count / sentence_count) - 84.6 * (syllables / word_count)
    else
      0.0
    end
  end

  def calculate_readability(_), do: 0.0

  defp count_syllables(word) do
    word
    |> String.downcase()
    |> String.replace(~r/[^a-z]/, "")
    |> String.graphemes()
    |> Enum.chunk_every(1, 1, :discard)
    |> Enum.count(fn [char] -> char in ~w(a e i o u) end)
    |> max(1)
  end

  def extract_entities(content) when is_binary(content) do
    %{
      hashtags: SocialCoreBench.Normalizer.extract_hashtags(content),
      mentions: SocialCoreBench.Normalizer.extract_mentions(content),
      urls: SocialCoreBench.Normalizer.extract_urls(content),
      emails: Regex.scan(~r/[\w.+-]+@[\w-]+\.[\w.-]+/, content) |> List.flatten()
    }
  end

  def extract_entities(_), do: %{hashtags: [], mentions: [], urls: [], emails: []}

  def calculate_content_quality(content) when is_binary(content) do
    word_count = content |> String.split(~r/\s+/) |> length()
    has_media_ref = String.contains?(content, ["http://", "https://"])
    has_hashtags = String.contains?(content, "#")
    has_mentions = String.contains?(content, "@")

    base_score = min(word_count / 50, 1.0) * 40
    media_score = if has_media_ref, do: 20, else: 0
    hashtag_score = if has_hashtags, do: 20, else: 0
    mention_score = if has_mentions, do: 20, else: 0

    base_score + media_score + hashtag_score + mention_score
  end

  def calculate_content_quality(_), do: 0.0
end

defmodule SocialCoreBench.TimeSeriesAnalysis do
  @moduledoc """
  Time series analysis for engagement metrics.
  """

  def calculate_moving_average(values, window_size) when is_list(values) and window_size > 0 do
    values
    |> Enum.chunk_every(window_size, 1, :discard)
    |> Enum.map(fn window ->
      Enum.sum(window) / length(window)
    end)
  end

  def calculate_moving_average(_, _), do: []

  def detect_trend(values) when is_list(values) and length(values) >= 2 do
    n = length(values)
    x_values = Enum.to_list(0..(n - 1))

    x_mean = Enum.sum(x_values) / n
    y_mean = Enum.sum(values) / n

    numerator =
      Enum.zip(x_values, values)
      |> Enum.map(fn {x, y} -> (x - x_mean) * (y - y_mean) end)
      |> Enum.sum()

    denominator =
      Enum.map(x_values, fn x -> (x - x_mean) ** 2 end)
      |> Enum.sum()

    if denominator != 0 do
      slope = numerator / denominator

      cond do
        slope > 0.1 -> :increasing
        slope < -0.1 -> :decreasing
        true -> :stable
      end
    else
      :stable
    end
  end

  def detect_trend(_), do: :insufficient_data

  def find_anomalies(values, threshold \\ 2.0) when is_list(values) and length(values) >= 2 do
    mean = Enum.sum(values) / length(values)

    variance =
      Enum.map(values, fn v -> (v - mean) ** 2 end)
      |> Enum.sum()
      |> Kernel./(length(values))

    std_dev = :math.sqrt(variance)

    values
    |> Enum.with_index()
    |> Enum.filter(fn {v, _} -> abs(v - mean) > threshold * std_dev end)
    |> Enum.map(fn {v, i} -> %{index: i, value: v, z_score: (v - mean) / max(std_dev, 0.001)} end)
  end

  def find_anomalies(_, _), do: []

  def calculate_growth_rate(current, previous) when previous > 0 do
    ((current - previous) / previous * 100)
    |> Float.round(2)
  end

  def calculate_growth_rate(current, _) when current > 0, do: 100.0
  def calculate_growth_rate(_, _), do: 0.0
end

defmodule SocialCoreBench.Validation do
  @moduledoc """
  Validation utilities for social data.
  """

  @valid_platforms ~w(facebook linkedin twitter instagram tiktok youtube github)
  @url_regex ~r/^https?:\/\/[^\s]+$/
  @email_regex ~r/^[\w.+-]+@[\w-]+\.[\w.-]+$/

  def validate_platform(platform) when is_binary(platform) do
    String.downcase(platform) in @valid_platforms
  end

  def validate_platform(_), do: false

  def validate_url(url) when is_binary(url), do: Regex.match?(@url_regex, url)
  def validate_url(_), do: false

  def validate_email(email) when is_binary(email), do: Regex.match?(@email_regex, email)
  def validate_email(_), do: false

  def validate_username(username) when is_binary(username) do
    byte_size(username) >= 1 and byte_size(username) <= 50 and
      Regex.match?(~r/^[\w.-]+$/, username)
  end

  def validate_username(_), do: false

  def validate_content_length(content, max_length \\ 10000) when is_binary(content) do
    String.length(content) <= max_length
  end

  def validate_content_length(_, _), do: false

  def validate_engagement_metrics(metrics) when is_map(metrics) do
    required = [:likes, :comments, :shares]

    Enum.all?(required, fn key ->
      case Map.get(metrics, key) do
        nil -> false
        value when is_integer(value) and value >= 0 -> true
        _ -> false
      end
    end)
  end

  def validate_engagement_metrics(_), do: false

  def validate_profile(profile) when is_map(profile) do
    with true <- validate_platform(Map.get(profile, :platform, "")),
         true <- Map.has_key?(profile, :platform_id),
         platform_id when is_binary(platform_id) <- Map.get(profile, :platform_id),
         true <- byte_size(platform_id) > 0 do
      :ok
    else
      _ -> {:error, :invalid_profile}
    end
  end

  def validate_profile(_), do: {:error, :invalid_profile}

  def validate_post(post) when is_map(post) do
    with true <- validate_platform(Map.get(post, :platform, "")),
         true <- Map.has_key?(post, :platform_id),
         platform_id when is_binary(platform_id) <- Map.get(post, :platform_id),
         true <- byte_size(platform_id) > 0 do
      :ok
    else
      _ -> {:error, :invalid_post}
    end
  end

  def validate_post(_), do: {:error, :invalid_post}
end

defmodule SocialCoreBench.Transformation do
  @moduledoc """
  Data transformation pipelines for benchmarking.
  """

  alias SocialCoreBench.{Normalizer, EngagementCalculator, ContentAnalysis}

  def transform_raw_post(raw_post) when is_map(raw_post) do
    %{
      platform: Normalizer.normalize_platform(Map.get(raw_post, :platform, "")),
      platform_id: Map.get(raw_post, :platform_id, ""),
      content: Normalizer.normalize_text(Map.get(raw_post, :content, "")),
      hashtags: Normalizer.extract_hashtags(Map.get(raw_post, :content, "")),
      mentions: Normalizer.extract_mentions(Map.get(raw_post, :content, "")),
      urls: Normalizer.extract_urls(Map.get(raw_post, :content, "")),
      engagement_score:
        EngagementCalculator.calculate_score(
          Map.get(raw_post, :likes, 0),
          Map.get(raw_post, :comments, 0),
          Map.get(raw_post, :shares, 0),
          Map.get(raw_post, :views, 0)
        ),
      sentiment: ContentAnalysis.analyze_sentiment(Map.get(raw_post, :content, "")),
      quality_score: ContentAnalysis.calculate_content_quality(Map.get(raw_post, :content, "")),
      transformed_at: DateTime.utc_now()
    }
  end

  def transform_raw_post(_), do: %{}

  def batch_transform_posts(posts) when is_list(posts) do
    posts
    |> Task.async_stream(&transform_raw_post/1, max_concurrency: System.schedulers_online())
    |> Enum.map(fn {:ok, result} -> result end)
  end

  def batch_transform_posts(_), do: []

  def transform_profile_for_export(profile) when is_map(profile) do
    %{
      id: Map.get(profile, :id),
      platform: Map.get(profile, :platform),
      username: Map.get(profile, :username),
      display_name: Map.get(profile, :display_name),
      metrics: %{
        followers: Map.get(profile, :follower_count, 0),
        following: Map.get(profile, :following_count, 0),
        posts: Map.get(profile, :post_count, 0)
      },
      verified: Map.get(profile, :verified, false),
      exported_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  def transform_profile_for_export(_), do: %{}

  def aggregate_engagement_by_platform(posts) when is_list(posts) do
    posts
    |> Enum.group_by(& &1[:platform])
    |> Enum.map(fn {platform, platform_posts} ->
      total_likes = Enum.sum(Enum.map(platform_posts, &Map.get(&1, :like_count, 0)))
      total_comments = Enum.sum(Enum.map(platform_posts, &Map.get(&1, :comment_count, 0)))
      total_shares = Enum.sum(Enum.map(platform_posts, &Map.get(&1, :share_count, 0)))

      {platform,
       %{
         post_count: length(platform_posts),
         total_likes: total_likes,
         total_comments: total_comments,
         total_shares: total_shares,
         avg_engagement:
           EngagementCalculator.calculate_score(
             div(total_likes, max(length(platform_posts), 1)),
             div(total_comments, max(length(platform_posts), 1)),
             div(total_shares, max(length(platform_posts), 1))
           )
       }}
    end)
    |> Map.new()
  end

  def aggregate_engagement_by_platform(_), do: %{}
end

# =============================================================================
# Benchmark Suites
# =============================================================================

alias SocialCoreBench.{
  Helpers,
  Normalizer,
  EngagementCalculator,
  GraphOperations,
  ContentAnalysis,
  TimeSeriesAnalysis,
  Validation,
  Transformation
}

# Pre-generate test data for benchmarks
small_profiles = Helpers.generate_profiles(100)
medium_profiles = Helpers.generate_profiles(1_000)
large_profiles = Helpers.generate_profiles(10_000)

small_posts = Helpers.generate_posts(100)
medium_posts = Helpers.generate_posts(1_000)
large_posts = Helpers.generate_posts(10_000)

small_relationships = Helpers.generate_relationships(100)
medium_relationships = Helpers.generate_relationships(1_000)
large_relationships = Helpers.generate_relationships(10_000)

sample_content_short = Helpers.generate_content(10)
sample_content_medium = Helpers.generate_content(100)
sample_content_long = Helpers.generate_content(500)

sample_content_with_entities =
  "Check out @user1 and @user2! Amazing #elixir #phoenix content at https://example.com/article"

sample_time_series = Enum.map(1..100, fn _ -> :rand.uniform(10000) end)
large_time_series = Enum.map(1..10000, fn _ -> :rand.uniform(10000) end)

adjacency_small = GraphOperations.build_adjacency_list(small_relationships)
adjacency_medium = GraphOperations.build_adjacency_list(medium_relationships)

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("SOCIAL CORE BENCHMARK SUITE")
IO.puts("Following 3NL Approach: Logic | Neural | Linguistic")
IO.puts(String.duplicate("=", 80) <> "\n")

# =============================================================================
# Suite 1: Profile Data Structure Operations (L1 - Logic)
# =============================================================================

Benchee.run(
  %{
    "social_core/Helpers.generate_profile_attrs/default" => fn -> Helpers.generate_profile_attrs() end,
    "social_core/Helpers.generate_profile_attrs/with_opts" => fn ->
      Helpers.generate_profile_attrs(platform: "twitter", verified: true)
    end,
    "social_core/Helpers.generate_profiles/batch_100" => fn -> Helpers.generate_profiles(100) end,
    "social_core/Helpers.generate_profiles/batch_1000" => fn -> Helpers.generate_profiles(1000) end,
    "social_core/Profile.map_access/small" => fn ->
      Enum.map(small_profiles, & &1[:platform])
    end,
    "social_core/Profile.filter/verified" => fn ->
      Enum.filter(medium_profiles, &(&1[:verified] == true))
    end,
    "social_core/Profile.sort/by_followers" => fn ->
      Enum.sort_by(medium_profiles, & &1[:follower_count], :desc)
    end,
    "social_core/Profile.group/by_platform" => fn ->
      Enum.group_by(medium_profiles, & &1[:platform])
    end,
    "social_core/Validation.validate_profile/batch" => fn ->
      Enum.map(small_profiles, &Validation.validate_profile/1)
    end
  },
  title: "Suite 1: Profile Data Structure Operations (L1)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 2: Post Data Structure Operations (L1 - Logic)
# =============================================================================

Benchee.run(
  %{
    "social_core/Helpers.generate_post_attrs/default" => fn -> Helpers.generate_post_attrs() end,
    "social_core/Helpers.generate_post_attrs/with_opts" => fn ->
      Helpers.generate_post_attrs(platform: "instagram", post_type: "reel")
    end,
    "social_core/Helpers.generate_posts/batch_100" => fn -> Helpers.generate_posts(100) end,
    "social_core/Helpers.generate_posts/batch_1000" => fn -> Helpers.generate_posts(1000) end,
    "social_core/EngagementCalculator.calculate_score/batch" => fn ->
      Enum.map(small_posts, fn post ->
        EngagementCalculator.calculate_score(
          post[:like_count] || 0,
          post[:comment_count] || 0,
          post[:share_count] || 0,
          post[:view_count] || 0
        )
      end)
    end,
    "social_core/Post.filter/by_engagement" => fn ->
      Enum.filter(medium_posts, fn post ->
        score =
          EngagementCalculator.calculate_score(
            post[:like_count] || 0,
            post[:comment_count] || 0,
            post[:share_count] || 0
          )

        score > 1000
      end)
    end,
    "social_core/Post.sort/by_date" => fn ->
      Enum.sort_by(medium_posts, & &1[:published_at], {:desc, DateTime})
    end,
    "social_core/Validation.validate_post/batch" => fn ->
      Enum.map(small_posts, &Validation.validate_post/1)
    end
  },
  title: "Suite 2: Post Data Structure Operations (L1)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 3: Text Normalization (L3 - Linguistic)
# =============================================================================

Benchee.run(
  %{
    "social_core/Normalizer.normalize_text/short" => fn -> Normalizer.normalize_text(sample_content_short) end,
    "social_core/Normalizer.normalize_text/medium" => fn -> Normalizer.normalize_text(sample_content_medium) end,
    "social_core/Normalizer.normalize_text/long" => fn -> Normalizer.normalize_text(sample_content_long) end,
    "social_core/Normalizer.extract_hashtags/default" => fn -> Normalizer.extract_hashtags(sample_content_with_entities) end,
    "social_core/Normalizer.extract_mentions/default" => fn -> Normalizer.extract_mentions(sample_content_with_entities) end,
    "social_core/Normalizer.extract_urls/default" => fn -> Normalizer.extract_urls(sample_content_with_entities) end,
    "social_core/Normalizer.normalize_platform/variations" => fn ->
      Enum.map(~w(TWITTER Twitter x X fb FB instagram IG), &Normalizer.normalize_platform/1)
    end,
    "social_core/Normalizer.normalize_text/batch_100" => fn ->
      Enum.map(small_posts, fn post -> Normalizer.normalize_text(post[:content] || "") end)
    end,
    "social_core/Normalizer.normalize_text/batch_1000" => fn ->
      Enum.map(medium_posts, fn post -> Normalizer.normalize_text(post[:content] || "") end)
    end
  },
  title: "Suite 3: Text Normalization (L3)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 4: Content Analysis (L2 - Neural / L3 - Linguistic)
# =============================================================================

Benchee.run(
  %{
    "social_core/ContentAnalysis.analyze_sentiment/short" => fn -> ContentAnalysis.analyze_sentiment(sample_content_short) end,
    "social_core/ContentAnalysis.analyze_sentiment/medium" => fn -> ContentAnalysis.analyze_sentiment(sample_content_medium) end,
    "social_core/ContentAnalysis.analyze_sentiment/long" => fn -> ContentAnalysis.analyze_sentiment(sample_content_long) end,
    "social_core/ContentAnalysis.calculate_readability/default" => fn -> ContentAnalysis.calculate_readability(sample_content_medium) end,
    "social_core/ContentAnalysis.extract_entities/default" => fn -> ContentAnalysis.extract_entities(sample_content_with_entities) end,
    "social_core/ContentAnalysis.calculate_content_quality/default" => fn ->
      ContentAnalysis.calculate_content_quality(sample_content_with_entities)
    end,
    "social_core/ContentAnalysis.analyze_sentiment/batch_100" => fn ->
      Enum.map(small_posts, fn post -> ContentAnalysis.analyze_sentiment(post[:content] || "") end)
    end,
    "social_core/ContentAnalysis.extract_entities/batch_100" => fn ->
      Enum.map(small_posts, fn post -> ContentAnalysis.extract_entities(post[:content] || "") end)
    end
  },
  title: "Suite 4: Content Analysis (L2/L3)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 5: Engagement Calculations (L1 - Logic)
# =============================================================================

Benchee.run(
  %{
    "social_core/EngagementCalculator.calculate_score/default" => fn ->
      EngagementCalculator.calculate_score(1000, 200, 50, 50_000)
    end,
    "social_core/EngagementCalculator.calculate_engagement_rate/default" => fn ->
      EngagementCalculator.calculate_engagement_rate(5000, 100_000)
    end,
    "social_core/EngagementCalculator.calculate_viral_score/default" => fn ->
      EngagementCalculator.calculate_viral_score(1000, 100_000)
    end,
    "social_core/EngagementCalculator.categorize_engagement/batch" => fn ->
      Enum.map([1, 50, 500, 5000, 50_000], &EngagementCalculator.categorize_engagement/1)
    end,
    "social_core/EngagementCalculator.calculate_score/batch_100" => fn ->
      Enum.map(small_posts, fn post ->
        EngagementCalculator.calculate_score(
          post[:like_count] || 0,
          post[:comment_count] || 0,
          post[:share_count] || 0
        )
      end)
    end,
    "social_core/EngagementCalculator.calculate_score/batch_1000" => fn ->
      Enum.map(medium_posts, fn post ->
        EngagementCalculator.calculate_score(
          post[:like_count] || 0,
          post[:comment_count] || 0,
          post[:share_count] || 0
        )
      end)
    end,
    "social_core/Transformation.aggregate_engagement_by_platform/default" => fn ->
      Transformation.aggregate_engagement_by_platform(medium_posts)
    end
  },
  title: "Suite 5: Engagement Calculations (L1)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 6: Graph Operations (L2 - Neural)
# =============================================================================

Benchee.run(
  %{
    "social_core/GraphOperations.build_adjacency_list/small" => fn -> GraphOperations.build_adjacency_list(small_relationships) end,
    "social_core/GraphOperations.build_adjacency_list/medium" => fn -> GraphOperations.build_adjacency_list(medium_relationships) end,
    "social_core/GraphOperations.find_mutual_connections/default" => fn ->
      nodes = Map.keys(adjacency_small)

      if length(nodes) >= 2 do
        [a, b | _] = nodes
        GraphOperations.find_mutual_connections(adjacency_small, a, b)
      end
    end,
    "social_core/GraphOperations.calculate_degree_centrality/small" => fn ->
      GraphOperations.calculate_degree_centrality(adjacency_small)
    end,
    "social_core/GraphOperations.shortest_path/default" => fn ->
      nodes = Map.keys(adjacency_small)

      if length(nodes) >= 2 do
        [a | rest] = nodes
        b = List.last(rest)
        GraphOperations.shortest_path(adjacency_small, a, b)
      end
    end,
    "social_core/GraphOperations.detect_communities/5_iterations" => fn ->
      GraphOperations.detect_communities(adjacency_small, 5)
    end,
    "social_core/GraphOperations.detect_communities/10_iterations" => fn ->
      GraphOperations.detect_communities(adjacency_small, 10)
    end
  },
  title: "Suite 6: Graph Operations (L2)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 7: Time Series Analysis (L2 - Neural)
# =============================================================================

Benchee.run(
  %{
    "social_core/TimeSeriesAnalysis.calculate_moving_average/window_5" => fn ->
      TimeSeriesAnalysis.calculate_moving_average(sample_time_series, 5)
    end,
    "social_core/TimeSeriesAnalysis.calculate_moving_average/window_10" => fn ->
      TimeSeriesAnalysis.calculate_moving_average(sample_time_series, 10)
    end,
    "social_core/TimeSeriesAnalysis.calculate_moving_average/large" => fn ->
      TimeSeriesAnalysis.calculate_moving_average(large_time_series, 10)
    end,
    "social_core/TimeSeriesAnalysis.detect_trend/default" => fn -> TimeSeriesAnalysis.detect_trend(sample_time_series) end,
    "social_core/TimeSeriesAnalysis.detect_trend/large" => fn -> TimeSeriesAnalysis.detect_trend(large_time_series) end,
    "social_core/TimeSeriesAnalysis.find_anomalies/default" => fn -> TimeSeriesAnalysis.find_anomalies(sample_time_series) end,
    "social_core/TimeSeriesAnalysis.find_anomalies/strict" => fn -> TimeSeriesAnalysis.find_anomalies(sample_time_series, 1.5) end,
    "social_core/TimeSeriesAnalysis.calculate_growth_rate/batch" => fn ->
      sample_time_series
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.map(fn [prev, curr] -> TimeSeriesAnalysis.calculate_growth_rate(curr, prev) end)
    end
  },
  title: "Suite 7: Time Series Analysis (L2)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 8: Validation Operations (L1 - Logic)
# =============================================================================

Benchee.run(
  %{
    "social_core/Validation.validate_platform/valid" => fn -> Validation.validate_platform("twitter") end,
    "social_core/Validation.validate_platform/invalid" => fn -> Validation.validate_platform("invalid_platform") end,
    "social_core/Validation.validate_url/default" => fn -> Validation.validate_url("https://example.com/path") end,
    "social_core/Validation.validate_email/default" => fn -> Validation.validate_email("user@example.com") end,
    "social_core/Validation.validate_username/default" => fn -> Validation.validate_username("valid_user_123") end,
    "social_core/Validation.validate_content_length/default" => fn -> Validation.validate_content_length(sample_content_long) end,
    "social_core/Validation.validate_engagement_metrics/default" => fn ->
      Validation.validate_engagement_metrics(%{likes: 100, comments: 50, shares: 25})
    end,
    "social_core/Validation.validate_profile/batch" => fn ->
      Enum.map(small_profiles, &Validation.validate_profile/1)
    end,
    "social_core/Validation.validate_post/batch" => fn ->
      Enum.map(small_posts, &Validation.validate_post/1)
    end
  },
  title: "Suite 8: Validation Operations (L1)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 9: Transformation Pipelines (L1/L2/L3 - Full 3NL)
# =============================================================================

sample_raw_post = %{
  platform: "TWITTER",
  platform_id: "123456789",
  content: "Amazing #elixir content from @elixirlang! Check https://elixir-lang.org",
  likes: 500,
  comments: 100,
  shares: 50,
  views: 10000
}

Benchee.run(
  %{
    "social_core/Transformation.transform_raw_post/single" => fn -> Transformation.transform_raw_post(sample_raw_post) end,
    "social_core/Transformation.transform_raw_post/batch_100" => fn ->
      Enum.map(small_posts, fn post ->
        Map.merge(post, %{likes: post[:like_count], comments: post[:comment_count], shares: post[:share_count]})
      end)
      |> Enum.map(&Transformation.transform_raw_post/1)
    end,
    "social_core/Transformation.batch_transform_posts/parallel_100" => fn ->
      small_posts
      |> Enum.map(fn post ->
        Map.merge(post, %{likes: post[:like_count], comments: post[:comment_count], shares: post[:share_count]})
      end)
      |> Transformation.batch_transform_posts()
    end,
    "social_core/Transformation.transform_profile_for_export/single" => fn ->
      Transformation.transform_profile_for_export(hd(small_profiles))
    end,
    "social_core/Transformation.transform_profile_for_export/batch" => fn ->
      Enum.map(small_profiles, &Transformation.transform_profile_for_export/1)
    end,
    "social_core/Transformation.aggregate_engagement_by_platform/100" => fn ->
      Transformation.aggregate_engagement_by_platform(small_posts)
    end,
    "social_core/Transformation.aggregate_engagement_by_platform/1000" => fn ->
      Transformation.aggregate_engagement_by_platform(medium_posts)
    end
  },
  title: "Suite 9: Transformation Pipelines (L1/L2/L3)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 10: Concurrent Operations (L2 - Neural)
# =============================================================================

Benchee.run(
  %{
    "social_core/ContentAnalysis.analyze_sentiment/sequential_100" => fn ->
      Enum.map(small_posts, fn post ->
        ContentAnalysis.analyze_sentiment(post[:content] || "")
      end)
    end,
    "social_core/ContentAnalysis.analyze_sentiment/parallel_100" => fn ->
      small_posts
      |> Task.async_stream(fn post ->
        ContentAnalysis.analyze_sentiment(post[:content] || "")
      end)
      |> Enum.map(fn {:ok, result} -> result end)
    end,
    "social_core/ContentAnalysis.analyze_sentiment/sequential_1000" => fn ->
      Enum.map(medium_posts, fn post ->
        ContentAnalysis.analyze_sentiment(post[:content] || "")
      end)
    end,
    "social_core/ContentAnalysis.analyze_sentiment/parallel_1000" => fn ->
      medium_posts
      |> Task.async_stream(
        fn post -> ContentAnalysis.analyze_sentiment(post[:content] || "") end,
        max_concurrency: System.schedulers_online()
      )
      |> Enum.map(fn {:ok, result} -> result end)
    end,
    "social_core/ContentAnalysis.analyze_sentiment/flow_1000" => fn ->
      medium_posts
      |> Flow.from_enumerable()
      |> Flow.map(fn post -> ContentAnalysis.analyze_sentiment(post[:content] || "") end)
      |> Enum.to_list()
    end,
    "social_core/ContentAnalysis.combined_analysis/parallel" => fn ->
      small_posts
      |> Task.async_stream(fn post ->
        content = post[:content] || ""

        %{
          sentiment: ContentAnalysis.analyze_sentiment(content),
          entities: ContentAnalysis.extract_entities(content),
          quality: ContentAnalysis.calculate_content_quality(content)
        }
      end)
      |> Enum.map(fn {:ok, result} -> result end)
    end,
    "social_core/Transformation.multi_step_pipeline/flow" => fn ->
      small_posts
      |> Flow.from_enumerable()
      |> Flow.map(fn post ->
        content = post[:content] || ""
        %{post | content: Normalizer.normalize_text(content)}
      end)
      |> Flow.map(fn post ->
        Map.put(post, :sentiment, ContentAnalysis.analyze_sentiment(post[:content]))
      end)
      |> Flow.map(fn post ->
        Map.put(post, :quality, ContentAnalysis.calculate_content_quality(post[:content]))
      end)
      |> Enum.to_list()
    end
  },
  title: "Suite 10: Concurrent Operations (L2)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 11: Large Dataset Operations (L1/L2 Stress Test)
# =============================================================================

Benchee.run(
  %{
    "social_core/Post.filter/large_dataset" => fn ->
      Enum.filter(large_posts, fn post -> (post[:like_count] || 0) > 50_000 end)
    end,
    "social_core/Post.sort/large_dataset" => fn ->
      Enum.sort_by(large_posts, & &1[:like_count], :desc)
    end,
    "social_core/Post.group/large_dataset" => fn ->
      Enum.group_by(large_posts, & &1[:platform])
    end,
    "social_core/Post.reduce/large_dataset" => fn ->
      Enum.reduce(large_posts, 0, fn post, acc -> acc + (post[:like_count] || 0) end)
    end,
    "social_core/Post.map_reduce/large" => fn ->
      large_posts
      |> Enum.map(& &1[:like_count])
      |> Enum.filter(&(not is_nil(&1)))
      |> Enum.sum()
    end,
    "social_core/Post.filter/parallel_large" => fn ->
      large_posts
      |> Flow.from_enumerable()
      |> Flow.filter(fn post -> (post[:like_count] || 0) > 50_000 end)
      |> Enum.to_list()
    end,
    "social_core/Transformation.aggregate_engagement_by_platform/large" => fn ->
      Transformation.aggregate_engagement_by_platform(large_posts)
    end
  },
  title: "Suite 11: Large Dataset Operations (Stress Test)",
  memory_time: 2,
  warmup: 1,
  time: 5
)

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("BENCHMARK SUITE COMPLETE")
IO.puts(String.duplicate("=", 80) <> "\n")
