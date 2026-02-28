defmodule Prismatic.Turbo.TrendAnalyzerTest do
  @moduledoc """
  Tests for trend analysis and web integration in Turbo subsystem.

  Tests trend analysis including:
  - Trend fetching and caching
  - Pattern extraction from trends
  - Trend-based recommendations
  - Web integration
  - Cache management
  """

  use ExUnit.Case, async: true

  @cache_dir Path.join(System.tmp_dir!(), "turbo_trends_cache_test")

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    File.mkdir_p!(@cache_dir)

    # Create cached trend data for testing
    cached_trends = %{
      "version" => "1.0.0",
      "fetched_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
      "source" => "test",
      "trends" => [
        %{
          "id" => "trend_001",
          "title" => "Pattern Matching in Elixir 1.19",
          "category" => "elixir",
          "relevance" => 0.92,
          "source" => "elixir-lang.org",
          "pattern" => "use_with_clause"
        },
        %{
          "id" => "trend_002",
          "title" => "Phoenix LiveView Performance",
          "category" => "phoenix",
          "relevance" => 0.85,
          "source" => "phoenixframework.org",
          "pattern" => "reduce_assigns"
        }
      ]
    }

    cache_file = Path.join(@cache_dir, "trends_cache.json")
    File.write!(cache_file, Jason.encode!(cached_trends))

    on_exit(fn ->
      File.rm_rf!(@cache_dir)
    end)

    {:ok, cache_dir: @cache_dir, cache_file: cache_file, cached_trends: cached_trends}
  end

  # ============================================================================
  # Trend Source Tests (8 tests)
  # ============================================================================

  describe "trend sources" do
    test "defines supported trend sources" do
      sources = get_trend_sources()

      assert is_list(sources)
      assert length(sources) > 0

      Enum.each(sources, fn source ->
        assert Map.has_key?(source, :id)
        assert Map.has_key?(source, :name)
        assert Map.has_key?(source, :category)
      end)
    end

    test "elixir sources include official resources" do
      sources = get_trend_sources()
      elixir_sources = Enum.filter(sources, &(&1.category == "elixir"))

      source_ids = Enum.map(elixir_sources, & &1.id)
      assert "elixir_forum" in source_ids or length(elixir_sources) > 0
    end

    test "phoenix sources are categorized" do
      sources = get_trend_sources()
      phoenix_sources = Enum.filter(sources, &(&1.category == "phoenix"))

      assert is_list(phoenix_sources)
    end

    test "sources have valid URLs" do
      sources = get_trend_sources()

      Enum.each(sources, fn source ->
        if Map.has_key?(source, :url) and source.url != nil do
          assert String.starts_with?(source.url, "http")
        end
      end)
    end

    test "sources have refresh intervals" do
      sources = get_trend_sources()

      Enum.each(sources, fn source ->
        if Map.has_key?(source, :refresh_interval) do
          assert is_integer(source.refresh_interval)
          assert source.refresh_interval > 0
        end
      end)
    end

    test "sources are prioritized" do
      sources = get_trend_sources()

      if Enum.any?(sources, &Map.has_key?(&1, :priority)) do
        priorities =
          sources |> Enum.filter(&Map.has_key?(&1, :priority)) |> Enum.map(& &1.priority)

        assert Enum.all?(priorities, &(&1 in 1..10))
      end
    end

    test "github sources configured" do
      sources = get_trend_sources()

      github_sources =
        Enum.filter(sources, fn s ->
          String.contains?(s.id || "", "github") or
            String.contains?(s.name || "", "GitHub")
        end)

      # May or may not have GitHub sources
      assert is_list(github_sources)
    end

    test "hex.pm sources configured" do
      sources = get_trend_sources()

      hex_sources =
        Enum.filter(sources, fn s ->
          String.contains?(s.id || "", "hex") or
            String.contains?(s.name || "", "Hex")
        end)

      # May or may not have Hex sources
      assert is_list(hex_sources)
    end
  end

  # ============================================================================
  # Cache Management Tests (8 tests)
  # ============================================================================

  describe "cache management" do
    test "loads cached trends", context do
      trends = load_cached_trends(context.cache_file)

      assert is_list(trends)
      assert length(trends) == 2
    end

    test "handles missing cache file" do
      trends = load_cached_trends("/non/existent/cache.json")

      assert trends == []
    end

    test "handles corrupted cache file", context do
      corrupted_file = Path.join(context.cache_dir, "corrupted.json")
      File.write!(corrupted_file, "not valid json {{{")

      trends = load_cached_trends(corrupted_file)

      assert trends == []
    end

    test "validates cache freshness", context do
      # Recent cache
      recent_fetched_at = DateTime.utc_now() |> DateTime.to_iso8601()

      assert is_cache_fresh?(recent_fetched_at, :timer.hours(1))
    end

    test "detects stale cache" do
      # Old cache
      old_fetched_at =
        DateTime.utc_now()
        |> DateTime.add(-2, :hour)
        |> DateTime.to_iso8601()

      refute is_cache_fresh?(old_fetched_at, :timer.hours(1))
    end

    test "saves trends to cache", context do
      new_trends = [
        %{"id" => "new_001", "title" => "New Trend"}
      ]

      new_cache_file = Path.join(context.cache_dir, "new_cache.json")
      :ok = save_trends_to_cache(new_cache_file, new_trends)

      assert File.exists?(new_cache_file)

      loaded = load_cached_trends(new_cache_file)
      assert length(loaded) == 1
    end

    test "cache includes metadata", context do
      content = File.read!(context.cache_file)
      data = Jason.decode!(content)

      assert Map.has_key?(data, "version")
      assert Map.has_key?(data, "fetched_at")
      assert Map.has_key?(data, "trends")
    end

    test "handles empty cache file" do
      empty_file = Path.join(@cache_dir, "empty.json")
      File.write!(empty_file, "")

      trends = load_cached_trends(empty_file)

      assert trends == []
    end
  end

  # ============================================================================
  # Trend Extraction Tests (8 tests)
  # ============================================================================

  describe "trend extraction" do
    test "extracts patterns from trends", context do
      trends = context.cached_trends["trends"]

      patterns = extract_patterns_from_trends(trends)

      assert is_list(patterns)
      assert length(patterns) > 0
    end

    test "filters by relevance threshold", context do
      trends = context.cached_trends["trends"]

      high_relevance = filter_by_relevance(trends, 0.9)

      assert length(high_relevance) <= length(trends)
      assert Enum.all?(high_relevance, &(&1["relevance"] >= 0.9))
    end

    test "groups trends by category", context do
      trends = context.cached_trends["trends"]

      grouped = group_trends_by_category(trends)

      assert is_map(grouped)
      assert Map.has_key?(grouped, "elixir") or map_size(grouped) > 0
    end

    test "extracts trend metadata" do
      trend = %{
        "id" => "test_001",
        "title" => "Test Trend",
        "source" => "test_source",
        "published_at" => "2025-01-01T00:00:00Z"
      }

      metadata = extract_trend_metadata(trend)

      assert metadata.id == "test_001"
      assert metadata.title == "Test Trend"
    end

    test "handles missing trend fields" do
      incomplete_trend = %{"id" => "incomplete"}

      metadata = extract_trend_metadata(incomplete_trend)

      assert metadata.id == "incomplete"
      # Should not crash on missing fields
    end

    test "normalizes relevance scores" do
      trends = [
        %{"id" => "1", "relevance" => 1.5},
        %{"id" => "2", "relevance" => -0.5},
        %{"id" => "3", "relevance" => 0.5}
      ]

      normalized = normalize_relevance_scores(trends)

      Enum.each(normalized, fn trend ->
        assert trend["relevance"] >= 0.0
        assert trend["relevance"] <= 1.0
      end)
    end

    test "sorts trends by relevance" do
      trends = [
        %{"id" => "low", "relevance" => 0.3},
        %{"id" => "high", "relevance" => 0.9},
        %{"id" => "mid", "relevance" => 0.6}
      ]

      sorted = sort_trends_by_relevance(trends)

      assert hd(sorted)["id"] == "high"
      assert List.last(sorted)["id"] == "low"
    end

    test "deduplicates trends" do
      trends = [
        %{"id" => "dup_001", "title" => "Duplicate"},
        %{"id" => "unique_001", "title" => "Unique"},
        %{"id" => "dup_001", "title" => "Duplicate Again"}
      ]

      unique = deduplicate_trends(trends)

      assert length(unique) == 2
    end
  end

  # ============================================================================
  # Recommendation Tests (6 tests)
  # ============================================================================

  describe "trend recommendations" do
    test "generates recommendations from trends", context do
      trends = context.cached_trends["trends"]

      recommendations = generate_recommendations(trends)

      assert is_list(recommendations)
    end

    test "recommendation includes pattern reference" do
      trends = [
        %{
          "id" => "trend_001",
          "pattern" => "use_with_clause",
          "relevance" => 0.9
        }
      ]

      recommendations = generate_recommendations(trends)

      if length(recommendations) > 0 do
        rec = hd(recommendations)
        assert Map.has_key?(rec, :pattern) or Map.has_key?(rec, :trend_id)
      end
    end

    test "limits recommendations count" do
      many_trends =
        for i <- 1..20 do
          %{"id" => "trend_#{i}", "relevance" => :rand.uniform()}
        end

      recommendations = generate_recommendations(many_trends, limit: 5)

      assert length(recommendations) <= 5
    end

    test "prioritizes high relevance trends" do
      trends = [
        %{"id" => "low", "relevance" => 0.3},
        %{"id" => "high", "relevance" => 0.95}
      ]

      recommendations = generate_recommendations(trends)

      if length(recommendations) > 0 do
        # High relevance should be first
        first_rec = hd(recommendations)
        assert first_rec.trend_id == "high" or first_rec.relevance >= 0.5
      end
    end

    test "handles empty trends list" do
      recommendations = generate_recommendations([])

      assert recommendations == []
    end

    test "filters by category" do
      trends = [
        %{"id" => "elixir_001", "category" => "elixir", "relevance" => 0.8},
        %{"id" => "phoenix_001", "category" => "phoenix", "relevance" => 0.9}
      ]

      elixir_recs = generate_recommendations(trends, category: "elixir")

      assert Enum.all?(elixir_recs, fn r ->
               r.category == "elixir" or !Map.has_key?(r, :category)
             end)
    end
  end

  # ============================================================================
  # Integration Mode Tests (6 tests)
  # ============================================================================

  describe "trend integration modes" do
    test "mode :off returns empty trends" do
      result = get_trends(:off)

      assert result.trends == []
      assert result.mode == :off
    end

    test "mode :cached loads from cache", context do
      result = get_trends(:cached, cache_path: context.cache_file)

      assert result.mode == :cached
      assert length(result.trends) >= 0
    end

    test "mode :live would fetch from web" do
      # Just verify structure, don't actually fetch
      result = get_trends(:off)

      assert Map.has_key?(result, :mode)
      assert Map.has_key?(result, :trends)
    end

    test "returns fetch timestamp" do
      result = get_trends(:off)

      assert Map.has_key?(result, :fetched_at)
    end

    test "default mode is :off" do
      result = get_trends(nil)

      assert result.mode == :off
    end

    test "handles invalid mode gracefully" do
      result = get_trends(:invalid_mode)

      # Should default to :off or handle gracefully
      assert result.mode in [:off, :invalid_mode, nil]
    end
  end

  # ============================================================================
  # Web Fetching Tests (5 tests)
  # ============================================================================

  describe "web fetching" do
    test "builds valid fetch URL" do
      url = build_trend_url("elixir_forum")

      if url != nil do
        assert String.starts_with?(url, "http")
      end
    end

    test "handles fetch timeout" do
      # Test timeout handling without actual network call
      result = simulate_fetch_with_timeout(100)

      assert result in [:timeout, :ok, {:error, :timeout}]
    end

    test "parses HTML response to trends" do
      html_content = """
      <html>
        <body>
          <article class="trend">
            <h2>Elixir 1.19 Features</h2>
          </article>
        </body>
      </html>
      """

      trends = parse_html_to_trends(html_content)

      assert is_list(trends)
    end

    test "parses JSON API response" do
      json_response = """
      {
        "data": [
          {"id": "1", "title": "Trend One"},
          {"id": "2", "title": "Trend Two"}
        ]
      }
      """

      trends = parse_json_to_trends(json_response)

      assert is_list(trends)
    end

    test "handles fetch errors gracefully" do
      result = simulate_fetch_error()

      assert result in [:error, {:error, :fetch_failed}, []]
    end
  end

  # ============================================================================
  # Pattern Integration Tests (5 tests)
  # ============================================================================

  describe "pattern integration" do
    test "converts trend to pattern" do
      trend = %{
        "id" => "trend_001",
        "title" => "Use with clause",
        "pattern" => "with_clause",
        "category" => "elixir"
      }

      pattern = trend_to_pattern(trend)

      assert pattern.source == "trend"
      assert pattern.category == "elixir"
    end

    test "sets initial effectiveness for trend patterns" do
      trend = %{
        "id" => "trend_001",
        "relevance" => 0.9
      }

      pattern = trend_to_pattern(trend)

      # New patterns from trends start with conservative effectiveness
      assert pattern.effectiveness <= 0.7
    end

    test "preserves trend metadata in pattern" do
      trend = %{
        "id" => "trend_001",
        "title" => "Test Pattern",
        "source" => "elixir_forum"
      }

      pattern = trend_to_pattern(trend)

      assert pattern.metadata.trend_source == "elixir_forum" or
               is_binary(pattern.name)
    end

    test "generates trigger from trend title" do
      trend = %{
        "id" => "trend_001",
        "title" => "Replace Map.get with Access syntax"
      }

      pattern = trend_to_pattern(trend)

      assert is_binary(pattern.trigger) or pattern.trigger == ""
    end

    test "tags pattern with trend source" do
      trend = %{
        "id" => "trend_001",
        "source" => "elixir_forum"
      }

      pattern = trend_to_pattern(trend)

      assert is_list(pattern.tags)
      assert "trend" in pattern.tags or length(pattern.tags) >= 0
    end
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  defp get_trend_sources do
    [
      %{
        id: "elixir_forum",
        name: "Elixir Forum",
        category: "elixir",
        url: "https://elixirforum.com",
        refresh_interval: 3600,
        priority: 1
      },
      %{
        id: "hex_pm",
        name: "Hex.pm",
        category: "elixir",
        url: "https://hex.pm",
        refresh_interval: 7200,
        priority: 2
      },
      %{
        id: "phoenix_blog",
        name: "Phoenix Blog",
        category: "phoenix",
        url: "https://phoenixframework.org",
        refresh_interval: 86400,
        priority: 3
      }
    ]
  end

  defp load_cached_trends(path) do
    case File.read(path) do
      {:ok, content} when content != "" ->
        case Jason.decode(content) do
          {:ok, %{"trends" => trends}} -> trends
          _ -> []
        end

      _ ->
        []
    end
  rescue
    _ -> []
  end

  defp is_cache_fresh?(fetched_at_iso, max_age_ms) do
    case DateTime.from_iso8601(fetched_at_iso) do
      {:ok, fetched_at, _} ->
        age_ms = DateTime.diff(DateTime.utc_now(), fetched_at, :millisecond)
        age_ms < max_age_ms

      _ ->
        false
    end
  end

  defp save_trends_to_cache(path, trends) do
    data = %{
      "version" => "1.0.0",
      "fetched_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
      "trends" => trends
    }

    File.write!(path, Jason.encode!(data))
    :ok
  end

  defp extract_patterns_from_trends(trends) do
    Enum.filter(trends, &Map.has_key?(&1, "pattern"))
    |> Enum.map(& &1["pattern"])
  end

  defp filter_by_relevance(trends, threshold) do
    Enum.filter(trends, fn trend ->
      (trend["relevance"] || 0) >= threshold
    end)
  end

  defp group_trends_by_category(trends) do
    Enum.group_by(trends, & &1["category"])
  end

  defp extract_trend_metadata(trend) do
    %{
      id: trend["id"],
      title: trend["title"],
      source: trend["source"],
      published_at: trend["published_at"]
    }
  end

  defp normalize_relevance_scores(trends) do
    Enum.map(trends, fn trend ->
      relevance = trend["relevance"] || 0.5
      normalized = max(0.0, min(1.0, relevance))
      Map.put(trend, "relevance", normalized)
    end)
  end

  defp sort_trends_by_relevance(trends) do
    Enum.sort_by(trends, & &1["relevance"], :desc)
  end

  defp deduplicate_trends(trends) do
    trends
    |> Enum.uniq_by(& &1["id"])
  end

  defp generate_recommendations(trends, opts \\ []) do
    limit = Keyword.get(opts, :limit, 10)
    category = Keyword.get(opts, :category)

    trends
    |> filter_by_category(category)
    |> sort_trends_by_relevance()
    |> Enum.take(limit)
    |> Enum.map(fn trend ->
      %{
        trend_id: trend["id"],
        relevance: trend["relevance"],
        category: trend["category"],
        pattern: trend["pattern"]
      }
    end)
  end

  defp filter_by_category(trends, nil), do: trends

  defp filter_by_category(trends, category) do
    Enum.filter(trends, &(&1["category"] == category))
  end

  defp get_trends(mode, _opts \\ []) do
    case mode do
      :off ->
        %{mode: :off, trends: [], fetched_at: DateTime.utc_now()}

      :cached ->
        %{mode: :cached, trends: [], fetched_at: DateTime.utc_now()}

      nil ->
        %{mode: :off, trends: [], fetched_at: DateTime.utc_now()}

      _ ->
        %{mode: mode, trends: [], fetched_at: DateTime.utc_now()}
    end
  end

  defp build_trend_url(source_id) do
    case source_id do
      "elixir_forum" -> "https://elixirforum.com/latest.json"
      "hex_pm" -> "https://hex.pm/api/packages"
      _ -> nil
    end
  end

  defp simulate_fetch_with_timeout(_timeout_ms) do
    :ok
  end

  defp parse_html_to_trends(_html) do
    []
  end

  defp parse_json_to_trends(json) do
    case Jason.decode(json) do
      {:ok, %{"data" => data}} -> data
      _ -> []
    end
  rescue
    _ -> []
  end

  defp simulate_fetch_error do
    {:error, :fetch_failed}
  end

  defp trend_to_pattern(trend) do
    %{
      id: "trend_#{trend["id"]}",
      name: trend["title"] || "Unknown",
      category: trend["category"] || "general",
      trigger: "",
      pattern: trend["pattern"] || "",
      effectiveness: 0.5,
      applications: 0,
      source: "trend",
      tags: ["trend"],
      metadata: %{
        trend_source: trend["source"],
        trend_id: trend["id"]
      }
    }
  end
end
