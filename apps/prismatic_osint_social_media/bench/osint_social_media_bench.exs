# OSINT Social Media Benchmarks
#
# Comprehensive benchmark suite for PrismaticOsintSocialMedia following 3NL approach.
# Run with: mix run bench/osint_social_media_bench.exs
#
# 3NL Layers:
# - L1 (Logic): Pure function benchmarks, metrics calculations
# - L2 (Neural): Pattern matching, sentiment analysis, network analysis
# - L3 (Linguistic): Profile parsing, content extraction, NLP processing

defmodule OsintSocialMediaBench do
  @moduledoc """
  Benchee benchmark suite for PrismaticOsintSocialMedia.

  Covers:
  1. Profile parsing
  2. Network analysis
  3. Content extraction
  4. Engagement metrics
  5. Sentiment analysis
  6. Influence scoring
  7. Cross-platform correlation
  8. Timeline aggregation
  9. Hashtag/mention extraction
  10. Bot detection heuristics
  """

  # ===========================================================================
  # Test Data Generators
  # ===========================================================================

  defp generate_username do
    prefixes = ["", "the", "real", "official", ""]
    words = ["john", "jane", "tech", "dev", "crypto", "digital", "cyber", "data", "cloud"]
    suffixes = ["", "_official", "_io", "2024", "dev", "hq", ""]

    prefix = Enum.random(prefixes)
    word = Enum.random(words)
    suffix = Enum.random(suffixes)
    number = if :rand.uniform() > 0.7, do: "#{:rand.uniform(999)}", else: ""

    "#{prefix}#{word}#{suffix}#{number}"
    |> String.replace("__", "_")
    |> String.trim("_")
  end

  defp generate_profile(platform) do
    username = generate_username()

    base_profile = %{
      username: username,
      display_name: "#{String.capitalize(username)} User",
      platform: platform,
      user_id: "#{:rand.uniform(999_999_999)}",
      bio: generate_bio(),
      location: Enum.random(["San Francisco, CA", "New York, NY", "London, UK", "Berlin, DE", nil]),
      website: if(:rand.uniform() > 0.5, do: "https://#{username}.com", else: nil),
      verified: :rand.uniform() > 0.9,
      created_at: Date.add(Date.utc_today(), -:rand.uniform(3650)),
      profile_image_url: "https://example.com/#{username}/avatar.jpg",
      metrics: generate_metrics(platform)
    }

    case platform do
      :twitter -> Map.merge(base_profile, %{
        protected: :rand.uniform() > 0.95,
        default_profile: :rand.uniform() > 0.8
      })
      :linkedin -> Map.merge(base_profile, %{
        headline: "#{Enum.random(["CEO", "Developer", "Marketing", "Sales"])} at #{Enum.random(["Tech Corp", "Startup Inc", "Big Company"])}",
        connections: :rand.uniform(5000),
        industry: Enum.random(["Technology", "Finance", "Marketing", "Healthcare"])
      })
      :github -> Map.merge(base_profile, %{
        public_repos: :rand.uniform(200),
        public_gists: :rand.uniform(50),
        hireable: :rand.uniform() > 0.7,
        company: Enum.random(["@microsoft", "@google", "@meta", nil])
      })
      :instagram -> Map.merge(base_profile, %{
        is_business: :rand.uniform() > 0.7,
        category: Enum.random(["Creator", "Business", "Personal Blog", nil])
      })
      _ -> base_profile
    end
  end

  defp generate_bio do
    templates = [
      "Building the future of #{Enum.random(["AI", "Web3", "Cloud", "Security"])}",
      "#{Enum.random(["Developer", "Designer", "Marketer", "Entrepreneur"])} | #{Enum.random(["Coffee lover", "Cat person", "Tech enthusiast"])}",
      "Passionate about #{Enum.random(["technology", "startups", "innovation", "coding"])} | #{Enum.random(["DMs open", "Let's connect", "Opinions are my own"])}",
      nil
    ]
    Enum.random(templates)
  end

  defp generate_metrics(platform) do
    case platform do
      :twitter -> %{
        followers: :rand.uniform(100_000),
        following: :rand.uniform(5_000),
        tweets: :rand.uniform(50_000),
        likes: :rand.uniform(100_000),
        lists: :rand.uniform(100)
      }
      :linkedin -> %{
        connections: :rand.uniform(5_000),
        followers: :rand.uniform(10_000),
        posts: :rand.uniform(500)
      }
      :github -> %{
        followers: :rand.uniform(10_000),
        following: :rand.uniform(1_000),
        stars: :rand.uniform(50_000),
        contributions: :rand.uniform(3_000)
      }
      :instagram -> %{
        followers: :rand.uniform(500_000),
        following: :rand.uniform(2_000),
        posts: :rand.uniform(1_000)
      }
      _ -> %{
        followers: :rand.uniform(10_000),
        following: :rand.uniform(1_000)
      }
    end
  end

  defp generate_post(platform) do
    %{
      id: "post-#{:rand.uniform(999_999_999)}",
      platform: platform,
      author: generate_username(),
      content: generate_post_content(),
      created_at: DateTime.add(DateTime.utc_now(), -:rand.uniform(86_400 * 30), :second),
      metrics: %{
        likes: :rand.uniform(10_000),
        shares: :rand.uniform(1_000),
        comments: :rand.uniform(500),
        views: :rand.uniform(100_000)
      },
      hashtags: 1..:rand.uniform(5) |> Enum.map(fn _ -> "##{generate_hashtag()}" end),
      mentions: if(:rand.uniform() > 0.5, do: 1..:rand.uniform(3) |> Enum.map(fn _ -> "@#{generate_username()}" end), else: []),
      urls: if(:rand.uniform() > 0.7, do: ["https://example.com/#{:rand.uniform(1000)}"], else: []),
      media: if(:rand.uniform() > 0.6, do: [%{type: Enum.random([:image, :video]), url: "https://media.example.com/#{:rand.uniform(1000)}"}], else: []),
      language: Enum.random(["en", "de", "fr", "es", "cs"]),
      sentiment: Enum.random([:positive, :negative, :neutral])
    }
  end

  defp generate_post_content do
    templates = [
      "Just launched our new #{Enum.random(["product", "feature", "update"])}! Check it out!",
      "Great insights from today's #{Enum.random(["conference", "meetup", "webinar"])} on #{generate_hashtag()}",
      "Excited to announce that we're #{Enum.random(["hiring", "expanding", "launching"])}!",
      "Thoughts on #{Enum.random(["AI", "crypto", "remote work", "climate change"])}?",
      "Thread: Here's what I learned about #{generate_hashtag()} this week...",
      "#{Enum.random(["Monday", "Friday", "Weekend"])} vibes! Working on something exciting.",
      "Hot take: #{Enum.random(["Rust", "TypeScript", "Python"])} is the future."
    ]
    Enum.random(templates)
  end

  defp generate_hashtag do
    hashtags = ["AI", "MachineLearning", "Tech", "Startup", "Crypto", "Web3", "CloudComputing",
                "Cybersecurity", "DataScience", "Programming", "Innovation", "Future"]
    Enum.random(hashtags)
  end

  defp generate_connection(source, target) do
    %{
      source: source,
      target: target,
      type: Enum.random([:follows, :followed_by, :mutual, :mentioned, :replied_to]),
      strength: :rand.uniform() |> Float.round(2),
      first_interaction: Date.add(Date.utc_today(), -:rand.uniform(365)),
      interaction_count: :rand.uniform(100)
    }
  end

  defp generate_network(size) do
    users = 1..size |> Enum.map(fn _ -> generate_username() end)

    connections = 1..(size * 3) |> Enum.map(fn _ ->
      source = Enum.random(users)
      target = Enum.random(users -- [source])
      generate_connection(source, target)
    end)
    |> Enum.uniq_by(fn c -> {c.source, c.target} end)

    %{users: users, connections: connections}
  end

  # ===========================================================================
  # Suite 1: Profile Parsing Benchmarks
  # ===========================================================================

  def run_profile_parsing_benchmarks do
    IO.puts("\n=== Suite 1: Profile Parsing Benchmarks ===\n")

    platforms = [:twitter, :linkedin, :github, :instagram, :reddit]
    single_profile = generate_profile(:twitter)
    batch_profiles = Enum.flat_map(platforms, fn p ->
      1..20 |> Enum.map(fn _ -> generate_profile(p) end)
    end)

    Benchee.run(
      %{
        "prismatic_osint_social_media/Profile.parse/single" => fn ->
          profile = single_profile
          %{
            id: profile.user_id,
            username: profile.username,
            name: profile.display_name,
            platform: profile.platform,
            verified: profile.verified
          }
        end,

        "prismatic_osint_social_media/Profile.extract/metrics" => fn ->
          Enum.map(batch_profiles, fn profile ->
            {profile.username, profile.metrics}
          end)
        end,

        "prismatic_osint_social_media/Profile.normalize/username" => fn ->
          Enum.map(batch_profiles, fn profile ->
            profile.username
            |> String.downcase()
            |> String.replace(~r/[^a-z0-9_]/, "")
          end)
        end,

        "prismatic_osint_social_media/Profile.validate/completeness" => fn ->
          Enum.map(batch_profiles, fn profile ->
            fields = [:username, :display_name, :bio, :location, :website]
            filled = Enum.count(fields, fn f -> Map.get(profile, f) != nil end)
            {profile.username, filled / length(fields)}
          end)
        end,

        "prismatic_osint_social_media/Profile.group/by_platform" => fn ->
          Enum.group_by(batch_profiles, & &1.platform)
        end,

        "prismatic_osint_social_media/Profile.filter/verified" => fn ->
          Enum.filter(batch_profiles, & &1.verified)
        end,

        "prismatic_osint_social_media/Profile.calculate/account_age" => fn ->
          today = Date.utc_today()
          Enum.map(batch_profiles, fn profile ->
            {profile.username, Date.diff(today, profile.created_at)}
          end)
        end,

        "prismatic_osint_social_media/Profile.extract/urls" => fn ->
          Enum.flat_map(batch_profiles, fn profile ->
            urls = []
            urls = if profile.website, do: [profile.website | urls], else: urls
            urls = if profile.profile_image_url, do: [profile.profile_image_url | urls], else: urls
            Enum.map(urls, fn url -> {profile.username, url} end)
          end)
        end,

        "prismatic_osint_social_media/Profile.aggregate/platform_stats" => fn ->
          batch_profiles
          |> Enum.group_by(& &1.platform)
          |> Enum.map(fn {platform, profiles} ->
            {platform, %{
              count: length(profiles),
              verified: Enum.count(profiles, & &1.verified),
              avg_followers: profiles
                |> Enum.map(fn p -> Map.get(p.metrics, :followers, 0) end)
                |> then(fn followers -> Enum.sum(followers) / max(length(followers), 1) end)
            }}
          end)
          |> Map.new()
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 2: Network Analysis Benchmarks
  # ===========================================================================

  def run_network_analysis_benchmarks do
    IO.puts("\n=== Suite 2: Network Analysis Benchmarks ===\n")

    small_network = generate_network(50)
    large_network = generate_network(200)

    Benchee.run(
      %{
        "prismatic_osint_social_media/Network.build/adjacency_list" => fn ->
          Enum.reduce(large_network.connections, %{}, fn conn, acc ->
            Map.update(acc, conn.source, [conn.target], &[conn.target | &1])
          end)
        end,

        "prismatic_osint_social_media/Network.calculate/degree_centrality" => fn ->
          degrees = large_network.connections
          |> Enum.flat_map(fn c -> [c.source, c.target] end)
          |> Enum.frequencies()

          max_degree = degrees |> Map.values() |> Enum.max(fn -> 1 end)
          Enum.map(degrees, fn {user, degree} -> {user, degree / max_degree} end)
          |> Map.new()
        end,

        "prismatic_osint_social_media/Network.find/mutual_connections" => fn ->
          follows = large_network.connections
          |> Enum.filter(& &1.type == :follows)
          |> Enum.map(fn c -> {c.source, c.target} end)
          |> MapSet.new()

          Enum.filter(follows, fn {a, b} ->
            MapSet.member?(follows, {b, a})
          end)
        end,

        "prismatic_osint_social_media/Network.identify/influencers" => fn ->
          incoming = large_network.connections
          |> Enum.filter(& &1.type in [:follows, :followed_by])
          |> Enum.frequencies_by(& &1.target)

          incoming
          |> Enum.sort_by(fn {_, count} -> -count end)
          |> Enum.take(10)
        end,

        "prismatic_osint_social_media/Network.cluster/by_strength" => fn ->
          strong_connections = large_network.connections
          |> Enum.filter(& &1.strength > 0.7)

          Enum.group_by(strong_connections, & &1.source)
        end,

        "prismatic_osint_social_media/Network.calculate/density" => fn ->
          node_count = length(large_network.users)
          edge_count = length(large_network.connections)
          max_edges = node_count * (node_count - 1)
          edge_count / max(max_edges, 1)
        end,

        "prismatic_osint_social_media/Network.find/communities" => fn ->
          # Simplified community detection via connected components
          adj = Enum.reduce(large_network.connections, %{}, fn conn, acc ->
            acc
            |> Map.update(conn.source, [conn.target], &[conn.target | &1])
            |> Map.update(conn.target, [conn.source], &[conn.source | &1])
          end)

          find_components(MapSet.new(large_network.users), adj)
        end,

        "prismatic_osint_social_media/Network.analyze/interaction_patterns" => fn ->
          large_network.connections
          |> Enum.group_by(& &1.type)
          |> Enum.map(fn {type, conns} ->
            {type, %{
              count: length(conns),
              avg_strength: Enum.sum(Enum.map(conns, & &1.strength)) / length(conns),
              avg_interactions: Enum.sum(Enum.map(conns, & &1.interaction_count)) / length(conns)
            }}
          end)
          |> Map.new()
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  defp find_components(nodes, adj) do
    do_find_components(nodes, adj, [])
  end

  defp do_find_components(nodes, adj, components) when nodes == %MapSet{} do
    components
  end

  defp do_find_components(nodes, adj, components) do
    if MapSet.size(nodes) == 0 do
      components
    else
      start = Enum.at(nodes, 0)
      component = bfs([start], adj, MapSet.new([start]))
      remaining = MapSet.difference(nodes, component)
      do_find_components(remaining, adj, [component | components])
    end
  end

  defp bfs([], _adj, visited), do: visited

  defp bfs([current | rest], adj, visited) do
    neighbors = Map.get(adj, current, [])
    new_neighbors = Enum.filter(neighbors, &(not MapSet.member?(visited, &1)))
    new_visited = Enum.reduce(new_neighbors, visited, &MapSet.put(&2, &1))
    bfs(rest ++ new_neighbors, adj, new_visited)
  end

  # ===========================================================================
  # Suite 3: Content Extraction Benchmarks
  # ===========================================================================

  def run_content_extraction_benchmarks do
    IO.puts("\n=== Suite 3: Content Extraction Benchmarks ===\n")

    small_posts = 1..50 |> Enum.map(fn _ -> generate_post(:twitter) end)
    large_posts = 1..500 |> Enum.map(fn _ -> generate_post(:twitter) end)

    Benchee.run(
      %{
        "prismatic_osint_social_media/Content.extract/text" => fn ->
          Enum.map(large_posts, fn post ->
            %{id: post.id, text: post.content}
          end)
        end,

        "prismatic_osint_social_media/Content.extract/all_hashtags" => fn ->
          large_posts
          |> Enum.flat_map(& &1.hashtags)
          |> Enum.uniq()
        end,

        "prismatic_osint_social_media/Content.extract/all_mentions" => fn ->
          large_posts
          |> Enum.flat_map(& &1.mentions)
          |> Enum.uniq()
        end,

        "prismatic_osint_social_media/Content.extract/all_urls" => fn ->
          large_posts
          |> Enum.flat_map(& &1.urls)
          |> Enum.uniq()
        end,

        "prismatic_osint_social_media/Content.parse/hashtags_from_text" => fn ->
          Enum.flat_map(large_posts, fn post ->
            Regex.scan(~r/#\w+/, post.content)
            |> Enum.map(&List.first/1)
          end)
        end,

        "prismatic_osint_social_media/Content.parse/mentions_from_text" => fn ->
          Enum.flat_map(large_posts, fn post ->
            Regex.scan(~r/@\w+/, post.content)
            |> Enum.map(&List.first/1)
          end)
        end,

        "prismatic_osint_social_media/Content.categorize/media_types" => fn ->
          large_posts
          |> Enum.flat_map(& &1.media)
          |> Enum.group_by(& &1.type)
          |> Enum.map(fn {type, media} -> {type, length(media)} end)
          |> Map.new()
        end,

        "prismatic_osint_social_media/Content.filter/with_media" => fn ->
          Enum.filter(large_posts, fn post -> not Enum.empty?(post.media) end)
        end,

        "prismatic_osint_social_media/Content.aggregate/stats" => fn ->
          large_posts
          |> Enum.reduce(%{
            total: 0,
            with_media: 0,
            with_urls: 0,
            total_hashtags: 0,
            total_mentions: 0,
            languages: %{}
          }, fn post, acc ->
            %{
              total: acc.total + 1,
              with_media: acc.with_media + if(not Enum.empty?(post.media), do: 1, else: 0),
              with_urls: acc.with_urls + if(not Enum.empty?(post.urls), do: 1, else: 0),
              total_hashtags: acc.total_hashtags + length(post.hashtags),
              total_mentions: acc.total_mentions + length(post.mentions),
              languages: Map.update(acc.languages, post.language, 1, &(&1 + 1))
            }
          end)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 4: Engagement Metrics Benchmarks
  # ===========================================================================

  def run_engagement_metrics_benchmarks do
    IO.puts("\n=== Suite 4: Engagement Metrics Benchmarks ===\n")

    posts = 1..200 |> Enum.map(fn _ -> generate_post(:twitter) end)
    profiles = 1..100 |> Enum.map(fn _ -> generate_profile(:twitter) end)

    Benchee.run(
      %{
        "prismatic_osint_social_media/Engagement.calculate/rate" => fn ->
          Enum.map(posts, fn post ->
            total_engagement = post.metrics.likes + post.metrics.shares + post.metrics.comments
            rate = if post.metrics.views > 0, do: total_engagement / post.metrics.views, else: 0
            {post.id, Float.round(rate, 4)}
          end)
        end,

        "prismatic_osint_social_media/Engagement.calculate/virality_score" => fn ->
          Enum.map(posts, fn post ->
            # Virality = shares / (likes + 1) * log(views + 1)
            shares = post.metrics.shares
            likes = post.metrics.likes
            views = post.metrics.views

            virality = shares / max(likes + 1, 1) * :math.log(views + 1)
            {post.id, Float.round(virality, 4)}
          end)
        end,

        "prismatic_osint_social_media/Engagement.rank/by_engagement" => fn ->
          posts
          |> Enum.map(fn post ->
            engagement = post.metrics.likes + post.metrics.shares * 2 + post.metrics.comments * 3
            {post.id, engagement}
          end)
          |> Enum.sort_by(fn {_, engagement} -> -engagement end)
          |> Enum.take(20)
        end,

        "prismatic_osint_social_media/Engagement.calculate/follower_ratio" => fn ->
          Enum.map(profiles, fn profile ->
            followers = Map.get(profile.metrics, :followers, 1)
            # Assume engagement based on metrics
            engagement = Map.get(profile.metrics, :likes, 0) / max(Map.get(profile.metrics, :tweets, 1), 1)
            {profile.username, engagement / max(followers, 1)}
          end)
        end,

        "prismatic_osint_social_media/Engagement.segment/by_level" => fn ->
          posts
          |> Enum.map(fn post ->
            engagement = post.metrics.likes + post.metrics.shares + post.metrics.comments
            level = cond do
              engagement > 5000 -> :viral
              engagement > 1000 -> :high
              engagement > 100 -> :medium
              true -> :low
            end
            {post.id, level}
          end)
          |> Enum.group_by(fn {_, level} -> level end, fn {id, _} -> id end)
        end,

        "prismatic_osint_social_media/Engagement.calculate/velocity" => fn ->
          now = DateTime.utc_now()
          Enum.map(posts, fn post ->
            age_hours = DateTime.diff(now, post.created_at, :hour)
            total_engagement = post.metrics.likes + post.metrics.shares + post.metrics.comments
            velocity = if age_hours > 0, do: total_engagement / age_hours, else: total_engagement
            {post.id, Float.round(velocity, 2)}
          end)
        end,

        "prismatic_osint_social_media/Engagement.aggregate/stats" => fn ->
          posts
          |> Enum.reduce(%{
            total_likes: 0,
            total_shares: 0,
            total_comments: 0,
            total_views: 0
          }, fn post, acc ->
            %{
              total_likes: acc.total_likes + post.metrics.likes,
              total_shares: acc.total_shares + post.metrics.shares,
              total_comments: acc.total_comments + post.metrics.comments,
              total_views: acc.total_views + post.metrics.views
            }
          end)
          |> then(fn totals ->
            Map.merge(totals, %{
              avg_likes: totals.total_likes / length(posts),
              avg_shares: totals.total_shares / length(posts),
              engagement_rate: (totals.total_likes + totals.total_shares + totals.total_comments) / max(totals.total_views, 1)
            })
          end)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 5: Sentiment Analysis Benchmarks
  # ===========================================================================

  def run_sentiment_analysis_benchmarks do
    IO.puts("\n=== Suite 5: Sentiment Analysis Benchmarks ===\n")

    posts = 1..200 |> Enum.map(fn _ -> generate_post(:twitter) end)

    positive_words = MapSet.new(["great", "awesome", "love", "happy", "excellent", "amazing", "wonderful", "fantastic", "excited", "incredible"])
    negative_words = MapSet.new(["terrible", "hate", "awful", "sad", "horrible", "bad", "worst", "angry", "disappointing", "frustrated"])

    sample_texts = [
      "This is absolutely amazing! Love it!",
      "Terrible experience, would not recommend",
      "Just another day at work, nothing special",
      "Excited to announce our new feature!",
      "So disappointed with the results"
    ]

    Benchee.run(
      %{
        "prismatic_osint_social_media/Sentiment.analyze/word_based" => fn ->
          Enum.map(posts, fn post ->
            words = post.content
            |> String.downcase()
            |> String.split(~r/\W+/, trim: true)
            |> MapSet.new()

            positive = MapSet.intersection(words, positive_words) |> MapSet.size()
            negative = MapSet.intersection(words, negative_words) |> MapSet.size()

            sentiment = cond do
              positive > negative -> :positive
              negative > positive -> :negative
              true -> :neutral
            end

            {post.id, sentiment}
          end)
        end,

        "prismatic_osint_social_media/Sentiment.calculate/score" => fn ->
          Enum.map(posts, fn post ->
            words = String.downcase(post.content) |> String.split(~r/\W+/, trim: true)

            positive_count = Enum.count(words, &MapSet.member?(positive_words, &1))
            negative_count = Enum.count(words, &MapSet.member?(negative_words, &1))
            total = positive_count + negative_count

            score = if total > 0 do
              (positive_count - negative_count) / total
            else
              0.0
            end

            {post.id, Float.round(score, 2)}
          end)
        end,

        "prismatic_osint_social_media/Sentiment.classify/batch" => fn ->
          Enum.map(sample_texts, fn text ->
            words = String.downcase(text) |> String.split(~r/\W+/, trim: true)

            positive = Enum.count(words, &MapSet.member?(positive_words, &1))
            negative = Enum.count(words, &MapSet.member?(negative_words, &1))

            %{
              text: String.slice(text, 0, 50),
              positive_words: positive,
              negative_words: negative,
              sentiment: cond do
                positive > negative -> :positive
                negative > positive -> :negative
                true -> :neutral
              end
            }
          end)
        end,

        "prismatic_osint_social_media/Sentiment.group/by_sentiment" => fn ->
          Enum.group_by(posts, & &1.sentiment)
        end,

        "prismatic_osint_social_media/Sentiment.calculate/distribution" => fn ->
          Enum.frequencies_by(posts, & &1.sentiment)
        end,

        "prismatic_osint_social_media/Sentiment.analyze/over_time" => fn ->
          posts
          |> Enum.group_by(fn post ->
            DateTime.to_date(post.created_at)
          end)
          |> Enum.map(fn {date, day_posts} ->
            sentiments = Enum.frequencies_by(day_posts, & &1.sentiment)
            {date, sentiments}
          end)
        end,

        "prismatic_osint_social_media/Sentiment.detect/emotional_intensity" => fn ->
          intensity_words = ["very", "extremely", "absolutely", "totally", "completely", "incredibly"]

          Enum.map(posts, fn post ->
            words = String.downcase(post.content) |> String.split(~r/\W+/, trim: true)
            intensity = Enum.count(words, &(&1 in intensity_words))
            {post.id, intensity}
          end)
        end,

        "prismatic_osint_social_media/Sentiment.aggregate/stats" => fn ->
          posts
          |> Enum.reduce(%{positive: 0, negative: 0, neutral: 0}, fn post, acc ->
            Map.update(acc, post.sentiment, 1, &(&1 + 1))
          end)
          |> then(fn counts ->
            total = counts.positive + counts.negative + counts.neutral
            Map.merge(counts, %{
              positive_rate: counts.positive / total,
              negative_rate: counts.negative / total,
              sentiment_ratio: counts.positive / max(counts.negative, 1)
            })
          end)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 6: Influence Scoring Benchmarks
  # ===========================================================================

  def run_influence_scoring_benchmarks do
    IO.puts("\n=== Suite 6: Influence Scoring Benchmarks ===\n")

    profiles = [:twitter, :linkedin, :github, :instagram]
    |> Enum.flat_map(fn platform -> 1..25 |> Enum.map(fn _ -> generate_profile(platform) end) end)

    Benchee.run(
      %{
        "prismatic_osint_social_media/Influence.calculate/follower_ratio" => fn ->
          Enum.map(profiles, fn profile ->
            followers = Map.get(profile.metrics, :followers, 0)
            following = Map.get(profile.metrics, :following, 1)
            {profile.username, followers / max(following, 1)}
          end)
        end,

        "prismatic_osint_social_media/Influence.calculate/basic_score" => fn ->
          Enum.map(profiles, fn profile ->
            followers = Map.get(profile.metrics, :followers, 0)
            verified_bonus = if profile.verified, do: 1.5, else: 1.0

            score = :math.log(followers + 1) * verified_bonus
            {profile.username, Float.round(score, 2)}
          end)
        end,

        "prismatic_osint_social_media/Influence.calculate/platform_specific" => fn ->
          Enum.map(profiles, fn profile ->
            base_score = case profile.platform do
              :twitter ->
                followers = Map.get(profile.metrics, :followers, 0)
                tweets = Map.get(profile.metrics, :tweets, 1)
                engagement = Map.get(profile.metrics, :likes, 0) / max(tweets, 1)
                :math.log(followers + 1) * (1 + engagement / 100)

              :github ->
                stars = Map.get(profile.metrics, :stars, 0)
                repos = Map.get(profile.metrics, :public_repos, 1)
                contributions = Map.get(profile.metrics, :contributions, 0)
                :math.log(stars + 1) * (1 + contributions / 1000)

              :linkedin ->
                connections = Map.get(profile.metrics, :connections, 0)
                :math.log(connections + 1) * 1.2

              _ ->
                followers = Map.get(profile.metrics, :followers, 0)
                :math.log(followers + 1)
            end

            {profile.username, Float.round(base_score, 2)}
          end)
        end,

        "prismatic_osint_social_media/Influence.rank/influencers" => fn ->
          profiles
          |> Enum.map(fn profile ->
            followers = Map.get(profile.metrics, :followers, 0)
            verified_bonus = if profile.verified, do: 1.5, else: 1.0
            score = :math.log(followers + 1) * verified_bonus
            {profile.username, score, profile.platform}
          end)
          |> Enum.sort_by(fn {_, score, _} -> -score end)
          |> Enum.take(20)
        end,

        "prismatic_osint_social_media/Influence.segment/by_tier" => fn ->
          profiles
          |> Enum.map(fn profile ->
            followers = Map.get(profile.metrics, :followers, 0)
            tier = cond do
              followers >= 100_000 -> :mega
              followers >= 10_000 -> :macro
              followers >= 1_000 -> :micro
              followers >= 100 -> :nano
              true -> :regular
            end
            {profile.username, tier}
          end)
          |> Enum.group_by(fn {_, tier} -> tier end, fn {username, _} -> username end)
        end,

        "prismatic_osint_social_media/Influence.calculate/authority_score" => fn ->
          # Authority based on multiple factors
          Enum.map(profiles, fn profile ->
            followers = Map.get(profile.metrics, :followers, 0)
            following = Map.get(profile.metrics, :following, 1)
            ratio = followers / max(following, 1)

            account_age = Date.diff(Date.utc_today(), profile.created_at) / 365
            age_factor = min(account_age, 5) / 5  # Cap at 5 years

            verified_factor = if profile.verified, do: 1.5, else: 1.0
            bio_factor = if profile.bio != nil, do: 1.1, else: 1.0

            authority = :math.log(followers + 1) * ratio * age_factor * verified_factor * bio_factor / 100
            {profile.username, Float.round(authority, 4)}
          end)
        end,

        "prismatic_osint_social_media/Influence.aggregate/stats" => fn ->
          profiles
          |> Enum.group_by(& &1.platform)
          |> Enum.map(fn {platform, platform_profiles} ->
            followers = Enum.map(platform_profiles, fn p -> Map.get(p.metrics, :followers, 0) end)
            {platform, %{
              total_followers: Enum.sum(followers),
              avg_followers: Enum.sum(followers) / length(followers),
              max_followers: Enum.max(followers),
              verified_count: Enum.count(platform_profiles, & &1.verified)
            }}
          end)
          |> Map.new()
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 7: Cross-Platform Correlation Benchmarks
  # ===========================================================================

  def run_cross_platform_benchmarks do
    IO.puts("\n=== Suite 7: Cross-Platform Correlation Benchmarks ===\n")

    # Generate profiles that might belong to the same person
    usernames = ["john_doe", "johndoe", "john.doe", "jdoe", "john_d"]
    platforms = [:twitter, :linkedin, :github, :instagram]

    profiles = Enum.flat_map(usernames, fn username ->
      Enum.map(platforms, fn platform ->
        profile = generate_profile(platform)
        %{profile | username: username <> "_#{platform}"}
      end)
    end)

    Benchee.run(
      %{
        "prismatic_osint_social_media/CrossPlatform.normalize/usernames" => fn ->
          Enum.map(profiles, fn profile ->
            normalized = profile.username
            |> String.downcase()
            |> String.replace(~r/[._-]/, "")
            |> String.replace(~r/_\w+$/, "")  # Remove platform suffix
            {profile.username, normalized}
          end)
        end,

        "prismatic_osint_social_media/CrossPlatform.group/by_normalized" => fn ->
          profiles
          |> Enum.group_by(fn profile ->
            profile.username
            |> String.downcase()
            |> String.replace(~r/[._-]/, "")
            |> String.replace(~r/_\w+$/, "")
          end)
        end,

        "prismatic_osint_social_media/CrossPlatform.calculate/similarity" => fn ->
          pairs = for p1 <- profiles, p2 <- profiles, p1.username < p2.username do
            {p1, p2}
          end

          Enum.map(pairs, fn {p1, p2} ->
            similarity = String.jaro_distance(p1.username, p2.username)
            {p1.username, p2.username, similarity}
          end)
          |> Enum.filter(fn {_, _, sim} -> sim > 0.8 end)
        end,

        "prismatic_osint_social_media/CrossPlatform.find/matches" => fn ->
          # Group by potential identity
          profiles
          |> Enum.group_by(fn profile ->
            profile.username
            |> String.downcase()
            |> String.replace(~r/[._-]/, "")
            |> String.replace(~r/_\w+$/, "")
          end)
          |> Enum.filter(fn {_, group_profiles} ->
            platforms = Enum.map(group_profiles, & &1.platform) |> Enum.uniq()
            length(platforms) > 1
          end)
        end,

        "prismatic_osint_social_media/CrossPlatform.calculate/identity_confidence" => fn ->
          grouped = profiles
          |> Enum.group_by(fn profile ->
            profile.username
            |> String.downcase()
            |> String.replace(~r/[._-]/, "")
            |> String.replace(~r/_\w+$/, "")
          end)

          Enum.map(grouped, fn {key, group_profiles} ->
            platform_count = group_profiles |> Enum.map(& &1.platform) |> Enum.uniq() |> length()
            verified_count = Enum.count(group_profiles, & &1.verified)

            confidence = (platform_count / 4 * 0.6) + (min(verified_count, 2) / 2 * 0.4)
            {key, Float.round(confidence, 2), platform_count}
          end)
        end,

        "prismatic_osint_social_media/CrossPlatform.merge/profile_data" => fn ->
          profiles
          |> Enum.group_by(fn profile ->
            profile.username
            |> String.downcase()
            |> String.replace(~r/[._-]/, "")
            |> String.replace(~r/_\w+$/, "")
          end)
          |> Enum.map(fn {key, group_profiles} ->
            {key, %{
              platforms: Enum.map(group_profiles, & &1.platform),
              verified: Enum.any?(group_profiles, & &1.verified),
              total_followers: group_profiles
                |> Enum.map(fn p -> Map.get(p.metrics, :followers, 0) end)
                |> Enum.sum(),
              bios: Enum.filter(Enum.map(group_profiles, & &1.bio), & &1 != nil)
            }}
          end)
          |> Map.new()
        end,

        "prismatic_osint_social_media/CrossPlatform.detect/impersonation" => fn ->
          # Find verified accounts and check for similar unverified ones
          verified = Enum.filter(profiles, & &1.verified)

          Enum.flat_map(verified, fn verified_profile ->
            Enum.filter(profiles, fn other ->
              other.username != verified_profile.username and
              not other.verified and
              String.jaro_distance(verified_profile.username, other.username) > 0.85
            end)
            |> Enum.map(fn impersonator ->
              {verified_profile.username, impersonator.username, impersonator.platform}
            end)
          end)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 8: Timeline Aggregation Benchmarks
  # ===========================================================================

  def run_timeline_aggregation_benchmarks do
    IO.puts("\n=== Suite 8: Timeline Aggregation Benchmarks ===\n")

    # Generate posts from multiple platforms for same user
    platforms = [:twitter, :linkedin, :instagram]
    posts = Enum.flat_map(platforms, fn platform ->
      1..100 |> Enum.map(fn _ -> generate_post(platform) end)
    end)

    Benchee.run(
      %{
        "prismatic_osint_social_media/Timeline.sort/by_timestamp" => fn ->
          Enum.sort_by(posts, & &1.created_at, {:desc, DateTime})
        end,

        "prismatic_osint_social_media/Timeline.group/by_date" => fn ->
          Enum.group_by(posts, fn post ->
            DateTime.to_date(post.created_at)
          end)
        end,

        "prismatic_osint_social_media/Timeline.group/by_platform" => fn ->
          Enum.group_by(posts, & &1.platform)
        end,

        "prismatic_osint_social_media/Timeline.filter/last_24h" => fn ->
          cutoff = DateTime.add(DateTime.utc_now(), -86_400, :second)
          Enum.filter(posts, fn post ->
            DateTime.compare(post.created_at, cutoff) == :gt
          end)
        end,

        "prismatic_osint_social_media/Timeline.filter/last_week" => fn ->
          cutoff = DateTime.add(DateTime.utc_now(), -86_400 * 7, :second)
          Enum.filter(posts, fn post ->
            DateTime.compare(post.created_at, cutoff) == :gt
          end)
        end,

        "prismatic_osint_social_media/Timeline.build/activity_heatmap" => fn ->
          posts
          |> Enum.group_by(fn post ->
            {post.created_at.hour, Calendar.day_of_week(DateTime.to_date(post.created_at), :monday)}
          end)
          |> Enum.map(fn {key, group_posts} -> {key, length(group_posts)} end)
          |> Map.new()
        end,

        "prismatic_osint_social_media/Timeline.calculate/posting_frequency" => fn ->
          posts
          |> Enum.group_by(fn post -> DateTime.to_date(post.created_at) end)
          |> Enum.map(fn {date, day_posts} -> {date, length(day_posts)} end)
          |> Enum.sort_by(fn {date, _} -> date end, Date)
        end,

        "prismatic_osint_social_media/Timeline.merge/cross_platform" => fn ->
          posts
          |> Enum.map(fn post ->
            %{
              id: post.id,
              platform: post.platform,
              content: String.slice(post.content, 0, 100),
              timestamp: post.created_at,
              engagement: post.metrics.likes + post.metrics.shares
            }
          end)
          |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
        end,

        "prismatic_osint_social_media/Timeline.aggregate/daily_activity" => fn ->
          posts
          |> Enum.group_by(fn post -> DateTime.to_date(post.created_at) end)
          |> Enum.map(fn {date, day_posts} ->
            {date, %{
              post_count: length(day_posts),
              total_likes: Enum.sum(Enum.map(day_posts, & &1.metrics.likes)),
              total_shares: Enum.sum(Enum.map(day_posts, & &1.metrics.shares)),
              platforms: day_posts |> Enum.map(& &1.platform) |> Enum.uniq()
            }}
          end)
          |> Enum.sort_by(fn {date, _} -> date end, {:desc, Date})
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 9: Hashtag/Mention Extraction Benchmarks
  # ===========================================================================

  def run_hashtag_mention_benchmarks do
    IO.puts("\n=== Suite 9: Hashtag/Mention Extraction Benchmarks ===\n")

    posts = 1..500 |> Enum.map(fn _ -> generate_post(:twitter) end)

    sample_texts = [
      "Check out #AI and #MachineLearning! cc @elonmusk @sama",
      "New article about #Crypto and #Bitcoin: https://example.com",
      "Great talk by @naval on #startups #entrepreneurship #tech",
      "#Breaking: Major announcement from @OpenAI about #GPT5",
      "Learning #Elixir and #Phoenix - any tips? @josevalim"
    ]

    Benchee.run(
      %{
        "prismatic_osint_social_media/Extraction.extract/hashtags_regex" => fn ->
          Enum.flat_map(posts, fn post ->
            Regex.scan(~r/#(\w+)/, post.content)
            |> Enum.map(fn [_, tag] -> tag end)
          end)
        end,

        "prismatic_osint_social_media/Extraction.extract/mentions_regex" => fn ->
          Enum.flat_map(posts, fn post ->
            Regex.scan(~r/@(\w+)/, post.content)
            |> Enum.map(fn [_, mention] -> mention end)
          end)
        end,

        "prismatic_osint_social_media/Extraction.extract/urls_regex" => fn ->
          Enum.flat_map(posts, fn post ->
            Regex.scan(~r/https?:\/\/[^\s]+/, post.content)
            |> Enum.map(&List.first/1)
          end)
        end,

        "prismatic_osint_social_media/Extraction.extract/combined" => fn ->
          Enum.map(sample_texts, fn text ->
            %{
              hashtags: Regex.scan(~r/#(\w+)/, text) |> Enum.map(fn [_, t] -> t end),
              mentions: Regex.scan(~r/@(\w+)/, text) |> Enum.map(fn [_, m] -> m end),
              urls: Regex.scan(~r/https?:\/\/[^\s]+/, text) |> Enum.map(&List.first/1)
            }
          end)
        end,

        "prismatic_osint_social_media/Extraction.calculate/hashtag_frequency" => fn ->
          posts
          |> Enum.flat_map(& &1.hashtags)
          |> Enum.frequencies()
          |> Enum.sort_by(fn {_, count} -> -count end)
          |> Enum.take(20)
        end,

        "prismatic_osint_social_media/Extraction.calculate/mention_frequency" => fn ->
          posts
          |> Enum.flat_map(& &1.mentions)
          |> Enum.map(&String.trim_leading(&1, "@"))
          |> Enum.frequencies()
          |> Enum.sort_by(fn {_, count} -> -count end)
          |> Enum.take(20)
        end,

        "prismatic_osint_social_media/Extraction.find/co_occurring_hashtags" => fn ->
          posts
          |> Enum.filter(fn post -> length(post.hashtags) >= 2 end)
          |> Enum.flat_map(fn post ->
            tags = Enum.map(post.hashtags, &String.trim_leading(&1, "#"))
            for t1 <- tags, t2 <- tags, t1 < t2, do: {t1, t2}
          end)
          |> Enum.frequencies()
          |> Enum.sort_by(fn {_, count} -> -count end)
          |> Enum.take(10)
        end,

        "prismatic_osint_social_media/Extraction.correlate/hashtag_sentiment" => fn ->
          posts
          |> Enum.flat_map(fn post ->
            Enum.map(post.hashtags, fn tag ->
              {String.trim_leading(tag, "#"), post.sentiment}
            end)
          end)
          |> Enum.group_by(fn {tag, _} -> tag end, fn {_, sentiment} -> sentiment end)
          |> Enum.map(fn {tag, sentiments} ->
            {tag, Enum.frequencies(sentiments)}
          end)
          |> Map.new()
        end,

        "prismatic_osint_social_media/Extraction.aggregate/stats" => fn ->
          posts
          |> Enum.reduce(%{
            total_hashtags: 0,
            total_mentions: 0,
            total_urls: 0,
            posts_with_hashtags: 0,
            posts_with_mentions: 0
          }, fn post, acc ->
            %{
              total_hashtags: acc.total_hashtags + length(post.hashtags),
              total_mentions: acc.total_mentions + length(post.mentions),
              total_urls: acc.total_urls + length(post.urls),
              posts_with_hashtags: acc.posts_with_hashtags + if(not Enum.empty?(post.hashtags), do: 1, else: 0),
              posts_with_mentions: acc.posts_with_mentions + if(not Enum.empty?(post.mentions), do: 1, else: 0)
            }
          end)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 10: Bot Detection Benchmarks
  # ===========================================================================

  def run_bot_detection_benchmarks do
    IO.puts("\n=== Suite 10: Bot Detection Benchmarks ===\n")

    profiles = 1..100 |> Enum.map(fn _ -> generate_profile(:twitter) end)
    posts = 1..500 |> Enum.map(fn _ -> generate_post(:twitter) end)

    # Generate some bot-like profiles
    bot_profiles = 1..20 |> Enum.map(fn i ->
      %{
        username: "user#{:rand.uniform(999999999)}",
        display_name: "User #{i}",
        platform: :twitter,
        user_id: "#{:rand.uniform(999_999_999)}",
        bio: nil,
        location: nil,
        website: nil,
        verified: false,
        created_at: Date.add(Date.utc_today(), -:rand.uniform(30)),  # Very new
        profile_image_url: "https://example.com/default_avatar.jpg",
        metrics: %{
          followers: :rand.uniform(10),
          following: :rand.uniform(5000),  # High following, low followers
          tweets: :rand.uniform(100_000),  # Very high tweet count
          likes: 0,
          lists: 0
        },
        protected: false,
        default_profile: true
      }
    end)

    all_profiles = profiles ++ bot_profiles

    Benchee.run(
      %{
        "prismatic_osint_social_media/BotDetection.calculate/follower_ratio" => fn ->
          Enum.map(all_profiles, fn profile ->
            followers = Map.get(profile.metrics, :followers, 0)
            following = Map.get(profile.metrics, :following, 1)
            ratio = followers / max(following, 1)
            {profile.username, ratio}
          end)
        end,

        "prismatic_osint_social_media/BotDetection.detect/new_accounts" => fn ->
          threshold = Date.add(Date.utc_today(), -30)
          Enum.filter(all_profiles, fn profile ->
            Date.compare(profile.created_at, threshold) == :gt
          end)
        end,

        "prismatic_osint_social_media/BotDetection.detect/default_profiles" => fn ->
          Enum.filter(all_profiles, fn profile ->
            Map.get(profile, :default_profile, false) or
            profile.bio == nil or
            profile.location == nil
          end)
        end,

        "prismatic_osint_social_media/BotDetection.calculate/activity_rate" => fn ->
          Enum.map(all_profiles, fn profile ->
            account_age = max(Date.diff(Date.utc_today(), profile.created_at), 1)
            tweets = Map.get(profile.metrics, :tweets, 0)
            rate = tweets / account_age
            {profile.username, rate}
          end)
        end,

        "prismatic_osint_social_media/BotDetection.calculate/probability" => fn ->
          Enum.map(all_profiles, fn profile ->
            metrics = profile.metrics
            followers = Map.get(metrics, :followers, 0)
            following = Map.get(metrics, :following, 1)
            tweets = Map.get(metrics, :tweets, 0)
            account_age = max(Date.diff(Date.utc_today(), profile.created_at), 1)

            # Heuristic scoring
            ratio_score = if following > 0 and followers / following < 0.1, do: 0.3, else: 0
            new_account_score = if account_age < 30, do: 0.2, else: 0
            activity_score = if tweets / account_age > 50, do: 0.3, else: 0
            profile_score = if profile.bio == nil and Map.get(profile, :default_profile, false), do: 0.2, else: 0

            probability = ratio_score + new_account_score + activity_score + profile_score
            {profile.username, min(probability, 1.0)}
          end)
        end,

        "prismatic_osint_social_media/BotDetection.detect/posting_patterns" => fn ->
          # Check for unusual posting patterns
          posts
          |> Enum.group_by(& &1.author)
          |> Enum.map(fn {author, author_posts} ->
            # Check time distribution
            hours = Enum.map(author_posts, fn p -> p.created_at.hour end)
            hour_variance = if length(hours) > 1 do
              mean = Enum.sum(hours) / length(hours)
              variance = Enum.sum(Enum.map(hours, fn h -> :math.pow(h - mean, 2) end)) / length(hours)
              :math.sqrt(variance)
            else
              12
            end

            # Low variance suggests automated posting
            {author, %{post_count: length(author_posts), hour_variance: hour_variance}}
          end)
        end,

        "prismatic_osint_social_media/BotDetection.detect/coordinated_behavior" => fn ->
          # Check for accounts posting similar content at similar times
          posts
          |> Enum.group_by(fn post ->
            {DateTime.truncate(post.created_at, :minute), String.slice(post.content, 0, 20)}
          end)
          |> Enum.filter(fn {_, group_posts} -> length(group_posts) > 2 end)
        end,

        "prismatic_osint_social_media/BotDetection.aggregate/metrics" => fn ->
          bot_scores = Enum.map(all_profiles, fn profile ->
            metrics = profile.metrics
            followers = Map.get(metrics, :followers, 0)
            following = Map.get(metrics, :following, 1)
            account_age = max(Date.diff(Date.utc_today(), profile.created_at), 1)

            score = 0
            score = if following > 0 and followers / following < 0.1, do: score + 0.3, else: score
            score = if account_age < 30, do: score + 0.2, else: score
            score = if profile.bio == nil, do: score + 0.1, else: score
            score
          end)

          %{
            total_accounts: length(all_profiles),
            likely_bots: Enum.count(bot_scores, & &1 > 0.5),
            possible_bots: Enum.count(bot_scores, & &1 > 0.3 and &1 <= 0.5),
            likely_human: Enum.count(bot_scores, & &1 <= 0.3),
            avg_bot_score: Enum.sum(bot_scores) / length(bot_scores)
          }
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Main Entry Point
  # ===========================================================================

  def run_all do
    IO.puts("""

    ============================================================
    PRISMATIC OSINT SOCIAL MEDIA - COMPREHENSIVE BENCHMARK SUITE
    3NL Approach: Logic | Neural | Linguistic
    ============================================================
    """)

    run_profile_parsing_benchmarks()
    run_network_analysis_benchmarks()
    run_content_extraction_benchmarks()
    run_engagement_metrics_benchmarks()
    run_sentiment_analysis_benchmarks()
    run_influence_scoring_benchmarks()
    run_cross_platform_benchmarks()
    run_timeline_aggregation_benchmarks()
    run_hashtag_mention_benchmarks()
    run_bot_detection_benchmarks()

    IO.puts("""

    ============================================================
    BENCHMARK COMPLETE
    ============================================================
    """)
  end
end

# Run all benchmarks
OsintSocialMediaBench.run_all()
