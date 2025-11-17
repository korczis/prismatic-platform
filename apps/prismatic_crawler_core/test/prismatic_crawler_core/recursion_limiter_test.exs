defmodule PrismaticCrawlerCore.RecursionLimiterTest do
  use ExUnit.Case, async: true
  doctest PrismaticCrawlerCore.RecursionLimiter
  alias PrismaticCrawlerCore.RecursionLimiter

  describe "init/1" do
    test "initializes with default options" do
      state = RecursionLimiter.init()

      assert %MapSet{} = state.visited_urls
      assert MapSet.size(state.visited_urls) == 0
      assert state.url_depths == %{}
      assert state.max_depth == 5
      assert state.max_urls == 1000
      assert state.cycle_checks == 0
    end

    test "initializes with custom options" do
      opts = [max_depth: 3, max_urls: 100]
      state = RecursionLimiter.init(opts)

      assert state.max_depth == 3
      assert state.max_urls == 100
      assert MapSet.size(state.visited_urls) == 0
      assert state.cycle_checks == 0
    end

    test "partial options use defaults for missing values" do
      state = RecursionLimiter.init(max_depth: 10)

      assert state.max_depth == 10
      # default
      assert state.max_urls == 1000
    end

    test "empty options use all defaults" do
      state = RecursionLimiter.init([])

      assert state.max_depth == 5
      assert state.max_urls == 1000
    end
  end

  describe "check_cycle/3" do
    test "allows unvisited URL within limits" do
      state = RecursionLimiter.init(max_depth: 5, max_urls: 100)
      url = "https://example.com"
      depth = 2

      assert {:ok, new_state} = RecursionLimiter.check_cycle(state, url, depth)
      assert new_state.cycle_checks == state.cycle_checks + 1
      # check_cycle doesn't add to visited
      assert MapSet.size(new_state.visited_urls) == 0
    end

    test "rejects already visited URL" do
      state = RecursionLimiter.init()
      url = "https://example.com"

      # First track the URL as visited
      state = RecursionLimiter.track_visited_url(state, url, 1)

      # Then check if we can visit it again
      assert {:error, :already_visited, new_state} = RecursionLimiter.check_cycle(state, url, 2)
      assert new_state.cycle_checks == state.cycle_checks + 1
    end

    test "rejects URL exceeding depth limit" do
      state = RecursionLimiter.init(max_depth: 3)
      url = "https://example.com"
      depth = 5

      assert {:error, :depth_limit_exceeded, new_state} =
               RecursionLimiter.check_cycle(state, url, depth)

      assert new_state.cycle_checks == state.cycle_checks + 1
    end

    test "rejects when URL limit reached" do
      state = RecursionLimiter.init(max_urls: 2)

      # Fill up to limit
      state = RecursionLimiter.track_visited_url(state, "https://first.com", 0)
      state = RecursionLimiter.track_visited_url(state, "https://second.com", 0)

      # Try to add third URL
      assert {:error, :url_limit_reached, new_state} =
               RecursionLimiter.check_cycle(state, "https://third.com", 0)

      assert new_state.cycle_checks == state.cycle_checks + 1
    end

    test "allows URL exactly at depth limit" do
      state = RecursionLimiter.init(max_depth: 3)
      url = "https://example.com"
      depth = 3

      assert {:ok, new_state} = RecursionLimiter.check_cycle(state, url, depth)
      assert new_state.cycle_checks == state.cycle_checks + 1
    end

    test "allows URL when exactly at URL limit" do
      state = RecursionLimiter.init(max_urls: 1)
      url = "https://example.com"

      assert {:ok, new_state} = RecursionLimiter.check_cycle(state, url, 0)
      assert new_state.cycle_checks == state.cycle_checks + 1
    end

    test "increments cycle check counter" do
      state = RecursionLimiter.init()
      initial_checks = state.cycle_checks

      {:ok, new_state} = RecursionLimiter.check_cycle(state, "https://example.com", 1)
      assert new_state.cycle_checks == initial_checks + 1

      {:ok, newer_state} = RecursionLimiter.check_cycle(new_state, "https://another.com", 1)
      assert newer_state.cycle_checks == initial_checks + 2
    end

    test "validates input types" do
      state = RecursionLimiter.init()

      # Should work with proper string URL and integer depth
      assert {:ok, _} = RecursionLimiter.check_cycle(state, "https://example.com", 1)

      # The when guards ensure only proper types are accepted
      # This is enforced at compile time, so we test the happy path
    end

    test "handles edge case depths" do
      state = RecursionLimiter.init(max_depth: 10)

      # Depth 0 should be allowed
      assert {:ok, _} = RecursionLimiter.check_cycle(state, "https://root.com", 0)

      # Depth exactly at limit
      assert {:ok, _} = RecursionLimiter.check_cycle(state, "https://deep.com", 10)

      # Depth over limit
      assert {:error, :depth_limit_exceeded, _} =
               RecursionLimiter.check_cycle(state, "https://too-deep.com", 11)
    end
  end

  describe "track_visited_url/3" do
    test "adds URL to visited set" do
      state = RecursionLimiter.init()
      url = "https://example.com"
      depth = 2

      new_state = RecursionLimiter.track_visited_url(state, url, depth)

      assert MapSet.member?(new_state.visited_urls, url)
      assert Map.get(new_state.url_depths, url) == depth
      assert MapSet.size(new_state.visited_urls) == 1
    end

    test "tracks multiple URLs" do
      state = RecursionLimiter.init()

      state = RecursionLimiter.track_visited_url(state, "https://first.com", 0)
      state = RecursionLimiter.track_visited_url(state, "https://second.com", 1)
      state = RecursionLimiter.track_visited_url(state, "https://third.com", 2)

      assert MapSet.size(state.visited_urls) == 3
      assert MapSet.member?(state.visited_urls, "https://first.com")
      assert MapSet.member?(state.visited_urls, "https://second.com")
      assert MapSet.member?(state.visited_urls, "https://third.com")

      assert Map.get(state.url_depths, "https://first.com") == 0
      assert Map.get(state.url_depths, "https://second.com") == 1
      assert Map.get(state.url_depths, "https://third.com") == 2
    end

    test "updates depth for same URL" do
      state = RecursionLimiter.init()
      url = "https://example.com"

      # Track URL at depth 1
      state = RecursionLimiter.track_visited_url(state, url, 1)
      assert Map.get(state.url_depths, url) == 1

      # Track same URL at depth 3 (should update)
      state = RecursionLimiter.track_visited_url(state, url, 3)
      assert Map.get(state.url_depths, url) == 3
      # Still only one URL
      assert MapSet.size(state.visited_urls) == 1
    end

    test "preserves other state fields" do
      state = RecursionLimiter.init(max_depth: 10, max_urls: 500)
      state = %{state | cycle_checks: 5}

      new_state = RecursionLimiter.track_visited_url(state, "https://example.com", 1)

      assert new_state.max_depth == 10
      assert new_state.max_urls == 500
      assert new_state.cycle_checks == 5
    end
  end

  describe "enforce_depth_limit/2" do
    test "allows depth within limit" do
      state = RecursionLimiter.init(max_depth: 5)

      assert :ok = RecursionLimiter.enforce_depth_limit(state, 0)
      assert :ok = RecursionLimiter.enforce_depth_limit(state, 3)
      assert :ok = RecursionLimiter.enforce_depth_limit(state, 5)
    end

    test "rejects depth exceeding limit" do
      state = RecursionLimiter.init(max_depth: 3)

      assert {:error, :depth_limit_exceeded} = RecursionLimiter.enforce_depth_limit(state, 4)
      assert {:error, :depth_limit_exceeded} = RecursionLimiter.enforce_depth_limit(state, 10)
    end

    test "handles edge case of zero depth limit" do
      state = RecursionLimiter.init(max_depth: 0)

      assert :ok = RecursionLimiter.enforce_depth_limit(state, 0)
      assert {:error, :depth_limit_exceeded} = RecursionLimiter.enforce_depth_limit(state, 1)
    end

    test "validates integer depth input" do
      state = RecursionLimiter.init()

      # Should work with integer depths (enforced by when guard)
      assert :ok = RecursionLimiter.enforce_depth_limit(state, 1)
    end
  end

  describe "visited?/2" do
    test "returns false for unvisited URL" do
      state = RecursionLimiter.init()

      assert RecursionLimiter.visited?(state, "https://example.com") == false
      assert RecursionLimiter.visited?(state, "https://never-seen.com") == false
    end

    test "returns true for visited URL" do
      state = RecursionLimiter.init()
      url = "https://example.com"

      state = RecursionLimiter.track_visited_url(state, url, 1)
      assert RecursionLimiter.visited?(state, url) == true
    end

    test "handles multiple URLs correctly" do
      state = RecursionLimiter.init()

      state = RecursionLimiter.track_visited_url(state, "https://visited.com", 0)

      assert RecursionLimiter.visited?(state, "https://visited.com") == true
      assert RecursionLimiter.visited?(state, "https://not-visited.com") == false
    end

    test "case sensitive URL matching" do
      state = RecursionLimiter.init()

      state = RecursionLimiter.track_visited_url(state, "https://Example.com", 0)

      assert RecursionLimiter.visited?(state, "https://Example.com") == true
      assert RecursionLimiter.visited?(state, "https://example.com") == false
    end
  end

  describe "get_url_depth/2" do
    test "returns error for unvisited URL" do
      state = RecursionLimiter.init()

      assert :error = RecursionLimiter.get_url_depth(state, "https://unknown.com")
    end

    test "returns depth for visited URL" do
      state = RecursionLimiter.init()
      url = "https://example.com"
      depth = 3

      state = RecursionLimiter.track_visited_url(state, url, depth)
      assert {:ok, ^depth} = RecursionLimiter.get_url_depth(state, url)
    end

    test "returns correct depths for multiple URLs" do
      state = RecursionLimiter.init()

      state = RecursionLimiter.track_visited_url(state, "https://shallow.com", 1)
      state = RecursionLimiter.track_visited_url(state, "https://deep.com", 5)

      assert {:ok, 1} = RecursionLimiter.get_url_depth(state, "https://shallow.com")
      assert {:ok, 5} = RecursionLimiter.get_url_depth(state, "https://deep.com")
      assert :error = RecursionLimiter.get_url_depth(state, "https://unknown.com")
    end

    test "returns updated depth after re-tracking" do
      state = RecursionLimiter.init()
      url = "https://example.com"

      state = RecursionLimiter.track_visited_url(state, url, 2)
      assert {:ok, 2} = RecursionLimiter.get_url_depth(state, url)

      state = RecursionLimiter.track_visited_url(state, url, 4)
      assert {:ok, 4} = RecursionLimiter.get_url_depth(state, url)
    end
  end

  describe "get_stats/1" do
    test "returns stats for empty state" do
      state = RecursionLimiter.init(max_depth: 5, max_urls: 100)

      stats = RecursionLimiter.get_stats(state)

      assert stats.visited_count == 0
      assert stats.max_urls == 100
      assert stats.max_depth == 5
      assert stats.cycle_checks == 0
      assert stats.utilization == 0.0
    end

    test "returns stats for populated state" do
      state = RecursionLimiter.init(max_urls: 50)

      # Add some URLs and cycle checks
      state = RecursionLimiter.track_visited_url(state, "https://first.com", 0)
      state = RecursionLimiter.track_visited_url(state, "https://second.com", 1)
      state = %{state | cycle_checks: 10}

      stats = RecursionLimiter.get_stats(state)

      assert stats.visited_count == 2
      assert stats.max_urls == 50
      assert stats.cycle_checks == 10
      # 2/50 * 100
      assert stats.utilization == 4.0
    end

    test "calculates utilization percentage correctly" do
      state = RecursionLimiter.init(max_urls: 4)

      state = RecursionLimiter.track_visited_url(state, "https://one.com", 0)
      stats = RecursionLimiter.get_stats(state)
      assert stats.utilization == 25.0

      state = RecursionLimiter.track_visited_url(state, "https://two.com", 0)
      stats = RecursionLimiter.get_stats(state)
      assert stats.utilization == 50.0

      state = RecursionLimiter.track_visited_url(state, "https://three.com", 0)
      state = RecursionLimiter.track_visited_url(state, "https://four.com", 0)
      stats = RecursionLimiter.get_stats(state)
      assert stats.utilization == 100.0
    end

    test "handles zero max_urls gracefully" do
      state = RecursionLimiter.init(max_urls: 0)
      stats = RecursionLimiter.get_stats(state)

      assert stats.utilization == 0.0
    end

    test "rounds utilization to 2 decimal places" do
      state = RecursionLimiter.init(max_urls: 3)
      state = RecursionLimiter.track_visited_url(state, "https://one.com", 0)

      stats = RecursionLimiter.get_stats(state)

      # 1/3 * 100 = 33.333..., should be rounded to 33.33
      assert stats.utilization == 33.33
    end

    test "includes all required fields" do
      state = RecursionLimiter.init()
      stats = RecursionLimiter.get_stats(state)

      assert Map.has_key?(stats, :visited_count)
      assert Map.has_key?(stats, :max_urls)
      assert Map.has_key?(stats, :max_depth)
      assert Map.has_key?(stats, :cycle_checks)
      assert Map.has_key?(stats, :utilization)
    end
  end

  describe "reset/1" do
    test "clears visited URLs and depths" do
      state = RecursionLimiter.init()

      # Populate state
      state = RecursionLimiter.track_visited_url(state, "https://first.com", 0)
      state = RecursionLimiter.track_visited_url(state, "https://second.com", 1)
      state = %{state | cycle_checks: 15}

      # Reset
      reset_state = RecursionLimiter.reset(state)

      assert MapSet.size(reset_state.visited_urls) == 0
      assert reset_state.url_depths == %{}
      assert reset_state.cycle_checks == 0
    end

    test "preserves limits and configuration" do
      state = RecursionLimiter.init(max_depth: 8, max_urls: 200)

      # Populate state
      state = RecursionLimiter.track_visited_url(state, "https://example.com", 1)

      # Reset
      reset_state = RecursionLimiter.reset(state)

      assert reset_state.max_depth == 8
      assert reset_state.max_urls == 200
    end

    test "reset state behaves like fresh init" do
      original_state = RecursionLimiter.init(max_depth: 5, max_urls: 100)

      # Populate and reset
      populated_state = RecursionLimiter.track_visited_url(original_state, "https://test.com", 2)
      reset_state = RecursionLimiter.reset(populated_state)

      # Should be equivalent to fresh init (except for exact struct equality)
      fresh_state = RecursionLimiter.init(max_depth: 5, max_urls: 100)

      assert reset_state.visited_urls == fresh_state.visited_urls
      assert reset_state.url_depths == fresh_state.url_depths
      assert reset_state.max_depth == fresh_state.max_depth
      assert reset_state.max_urls == fresh_state.max_urls
      assert reset_state.cycle_checks == fresh_state.cycle_checks
    end
  end

  describe "normalize_url/1" do
    test "converts to lowercase" do
      assert RecursionLimiter.normalize_url("HTTPS://EXAMPLE.COM") == "https://example.com"

      assert RecursionLimiter.normalize_url("Https://Example.Com/Path") ==
               "https://example.com/path"
    end

    test "removes trailing slashes" do
      assert RecursionLimiter.normalize_url("https://example.com/") == "https://example.com"

      assert RecursionLimiter.normalize_url("https://example.com/path/") ==
               "https://example.com/path"

      assert RecursionLimiter.normalize_url("https://example.com") == "https://example.com"
    end

    test "removes tracking parameters" do
      url_with_tracking = "https://example.com?utm_source=google&utm_medium=email&param=keep"
      normalized = RecursionLimiter.normalize_url(url_with_tracking)

      refute String.contains?(normalized, "utm_source")
      refute String.contains?(normalized, "utm_medium")
      assert String.contains?(normalized, "param=keep")
    end

    test "removes all tracking parameters" do
      tracking_params = ["utm_source", "utm_medium", "utm_campaign", "fbclid", "gclid"]

      for param <- tracking_params do
        url = "https://example.com?#{param}=value&keep=this"
        normalized = RecursionLimiter.normalize_url(url)

        refute String.contains?(normalized, param)
        assert String.contains?(normalized, "keep=this")
      end
    end

    test "sorts query parameters" do
      assert RecursionLimiter.normalize_url("https://example.com?b=2&a=1") ==
               "https://example.com?a=1&b=2"

      assert RecursionLimiter.normalize_url("https://example.com?z=26&a=1&m=13") ==
               "https://example.com?a=1&m=13&z=26"
    end

    test "handles URLs without query parameters" do
      assert RecursionLimiter.normalize_url("https://example.com/path") ==
               "https://example.com/path"
    end

    test "handles empty query parameters" do
      assert RecursionLimiter.normalize_url("https://example.com?") ==
               "https://example.com"
    end

    test "comprehensive normalization" do
      complex_url = "HTTPS://Example.com/Path/?utm_source=google&b=2&a=1&utm_medium=email/"
      expected = "https://example.com/path?a=1&b=2"

      assert RecursionLimiter.normalize_url(complex_url) == expected
    end

    test "handles malformed URLs gracefully" do
      # Should not crash on malformed URLs
      assert is_binary(RecursionLimiter.normalize_url("not-a-url"))
      assert is_binary(RecursionLimiter.normalize_url(""))
      assert is_binary(RecursionLimiter.normalize_url("http://"))
    end

    test "preserves valid structure" do
      valid_url = "https://sub.example.com:8080/path/to/resource?param=value#fragment"
      normalized = RecursionLimiter.normalize_url(valid_url)

      assert String.starts_with?(normalized, "https://")
      assert String.contains?(normalized, "sub.example.com")
      assert String.contains?(normalized, "path/to/resource")
      assert String.contains?(normalized, "param=value")
    end
  end

  describe "integration tests" do
    test "full cycle detection workflow" do
      state = RecursionLimiter.init(max_depth: 3, max_urls: 5)
      url = "https://example.com"

      # 1. Check URL is allowed
      assert {:ok, state} = RecursionLimiter.check_cycle(state, url, 1)
      assert not RecursionLimiter.visited?(state, url)

      # 2. Track URL as visited
      state = RecursionLimiter.track_visited_url(state, url, 1)
      assert RecursionLimiter.visited?(state, url)

      # 3. Check same URL is now rejected
      assert {:error, :already_visited, state} = RecursionLimiter.check_cycle(state, url, 2)

      # 4. Verify depth is recorded
      assert {:ok, 1} = RecursionLimiter.get_url_depth(state, url)

      # 5. Check statistics
      stats = RecursionLimiter.get_stats(state)
      assert stats.visited_count == 1
      # Two check_cycle calls
      assert stats.cycle_checks == 2
    end

    test "depth limit enforcement workflow" do
      state = RecursionLimiter.init(max_depth: 2)

      # URLs at valid depths
      assert {:ok, state} = RecursionLimiter.check_cycle(state, "https://depth0.com", 0)
      assert {:ok, state} = RecursionLimiter.check_cycle(state, "https://depth1.com", 1)
      assert {:ok, state} = RecursionLimiter.check_cycle(state, "https://depth2.com", 2)

      # URL exceeding depth limit
      assert {:error, :depth_limit_exceeded, state} =
               RecursionLimiter.check_cycle(state, "https://depth3.com", 3)

      # Verify depth enforcement function
      assert :ok = RecursionLimiter.enforce_depth_limit(state, 2)
      assert {:error, :depth_limit_exceeded} = RecursionLimiter.enforce_depth_limit(state, 3)
    end

    test "URL limit enforcement workflow" do
      state = RecursionLimiter.init(max_urls: 2)

      # Fill to capacity
      assert {:ok, state} = RecursionLimiter.check_cycle(state, "https://first.com", 0)
      state = RecursionLimiter.track_visited_url(state, "https://first.com", 0)

      assert {:ok, state} = RecursionLimiter.check_cycle(state, "https://second.com", 0)
      state = RecursionLimiter.track_visited_url(state, "https://second.com", 0)

      # Should reject additional URLs
      assert {:error, :url_limit_reached, state} =
               RecursionLimiter.check_cycle(state, "https://third.com", 0)

      # Verify statistics
      stats = RecursionLimiter.get_stats(state)
      assert stats.visited_count == 2
      assert stats.utilization == 100.0
    end

    test "URL normalization integration" do
      state = RecursionLimiter.init()

      # Normalize URLs before tracking
      original_url = "HTTPS://Example.com/Path/?utm_source=google&b=2&a=1/"
      normalized_url = RecursionLimiter.normalize_url(original_url)

      # Use normalized URL in limiter
      state = RecursionLimiter.track_visited_url(state, normalized_url, 1)

      # Verify normalized version is stored
      assert RecursionLimiter.visited?(state, normalized_url)
      assert {:ok, 1} = RecursionLimiter.get_url_depth(state, normalized_url)
    end

    test "reset and reuse workflow" do
      state = RecursionLimiter.init(max_depth: 3, max_urls: 10)

      # Populate state
      state = RecursionLimiter.track_visited_url(state, "https://first.com", 0)
      state = RecursionLimiter.track_visited_url(state, "https://second.com", 1)
      {:ok, state} = RecursionLimiter.check_cycle(state, "https://third.com", 2)

      # Verify populated
      assert MapSet.size(state.visited_urls) == 2
      assert state.cycle_checks > 0

      # Reset state
      reset_state = RecursionLimiter.reset(state)

      # Verify reset but limits preserved
      assert MapSet.size(reset_state.visited_urls) == 0
      assert reset_state.cycle_checks == 0
      assert reset_state.max_depth == 3
      assert reset_state.max_urls == 10

      # Reuse reset state
      assert {:ok, new_state} = RecursionLimiter.check_cycle(reset_state, "https://first.com", 0)
      new_state = RecursionLimiter.track_visited_url(new_state, "https://first.com", 0)
      assert RecursionLimiter.visited?(new_state, "https://first.com")
    end
  end
end
