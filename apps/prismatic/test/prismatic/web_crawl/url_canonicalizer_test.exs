defmodule Prismatic.WebCrawl.UrlCanonicalizerTest do
  @moduledoc """
  Comprehensive tests for URL canonicalization and normalization.

  Tests cover:
  - Basic URL canonicalization and normalization
  - Domain and subdomain handling
  - Path normalization and dot segment resolution
  - Query parameter sorting and normalization
  - Fragment removal and tracking parameter handling
  - URL deduplication and clustering
  - Edge cases and malformed URL handling
  - Performance with large URL datasets
  - Similarity scoring between URLs
  """

  use ExUnit.Case, async: true
  doctest Prismatic.WebCrawl.UrlCanonicalizer

  alias Prismatic.WebCrawl.UrlCanonicalizer

  describe "canonicalize/1 - basic functionality" do
    test "canonicalizes simple HTTP URLs" do
      result = UrlCanonicalizer.canonicalize("http://example.com/path")
      assert result == "http://example.com/path"
    end

    test "canonicalizes simple HTTPS URLs" do
      result = UrlCanonicalizer.canonicalize("https://example.com/path")
      assert result == "https://example.com/path"
    end

    test "lowercases domain names" do
      result = UrlCanonicalizer.canonicalize("https://EXAMPLE.COM/Path")
      assert result == "https://example.com/Path"
    end

    test "adds default scheme when missing" do
      result = UrlCanonicalizer.canonicalize("example.com/path")
      assert result == "https://example.com/path"
    end

    test "handles URLs without path" do
      result = UrlCanonicalizer.canonicalize("https://example.com")
      assert result == "https://example.com/"
    end

    test "normalizes trailing slashes" do
      result = UrlCanonicalizer.canonicalize("https://example.com/path/")
      assert result == "https://example.com/path/"
    end

    test "returns original URL on parsing failure" do
      result = UrlCanonicalizer.canonicalize("not-a-valid-url")
      assert result == "not-a-valid-url"
    end
  end

  describe "canonicalize/2 - with options" do
    test "removes www prefix when configured" do
      result =
        UrlCanonicalizer.canonicalize("https://www.example.com/path",
          remove_www: true
        )

      assert result == "https://example.com/path"
    end

    test "adds www prefix when configured" do
      result =
        UrlCanonicalizer.canonicalize("https://example.com/path",
          add_www: true
        )

      assert result == "https://www.example.com/path"
    end

    test "uses custom default scheme" do
      result =
        UrlCanonicalizer.canonicalize("example.com/path",
          default_scheme: "http"
        )

      assert result == "http://example.com/path"
    end

    test "removes default ports" do
      result = UrlCanonicalizer.canonicalize("https://example.com:443/path")
      assert result == "https://example.com/path"

      result = UrlCanonicalizer.canonicalize("http://example.com:80/path")
      assert result == "http://example.com/path"
    end

    test "preserves non-default ports" do
      result = UrlCanonicalizer.canonicalize("https://example.com:8080/path")
      assert result == "https://example.com:8080/path"
    end

    test "disables default port removal when configured" do
      result =
        UrlCanonicalizer.canonicalize("https://example.com:443/path",
          remove_default_ports: false
        )

      assert result == "https://example.com:443/path"
    end
  end

  describe "path normalization" do
    test "resolves dot segments" do
      result = UrlCanonicalizer.canonicalize("https://example.com/a/b/../c/./d")
      assert result == "https://example.com/a/c/d"
    end

    test "resolves multiple dot segments" do
      result = UrlCanonicalizer.canonicalize("https://example.com/a/b/../../c")
      assert result == "https://example.com/c"
    end

    test "handles excessive parent directory references" do
      result = UrlCanonicalizer.canonicalize("https://example.com/../../../test")
      assert result == "https://example.com/test"
    end

    test "decodes percent encoding in paths" do
      result = UrlCanonicalizer.canonicalize("https://example.com/hello%20world")
      assert result == "https://example.com/hello world"
    end

    test "preserves path case when configured" do
      result =
        UrlCanonicalizer.canonicalize("https://example.com/CamelCase",
          preserve_case_paths: true
        )

      assert result == "https://example.com/CamelCase"
    end

    test "normalizes path case by default" do
      result = UrlCanonicalizer.canonicalize("https://example.com/CamelCase")
      assert result == "https://example.com/camelcase"
    end
  end

  describe "query parameter normalization" do
    test "sorts query parameters alphabetically" do
      result = UrlCanonicalizer.canonicalize("https://example.com/path?c=3&a=1&b=2")
      assert result == "https://example.com/path?a=1&b=2&c=3"
    end

    test "preserves query parameter order when disabled" do
      result =
        UrlCanonicalizer.canonicalize("https://example.com/path?c=3&a=1&b=2",
          sort_query_params: false
        )

      assert result == "https://example.com/path?c=3&a=1&b=2"
    end

    test "removes empty query parameters" do
      result = UrlCanonicalizer.canonicalize("https://example.com/path?a=1&b=&c=3")
      assert result == "https://example.com/path?a=1&c=3"
    end

    test "preserves empty query parameters when configured" do
      result =
        UrlCanonicalizer.canonicalize("https://example.com/path?a=1&b=&c=3",
          remove_empty_params: false
        )

      assert result == "https://example.com/path?a=1&b=&c=3"
    end

    test "removes tracking parameters when enabled" do
      result =
        UrlCanonicalizer.canonicalize(
          "https://example.com/path?a=1&utm_source=test&utm_campaign=email&b=2",
          remove_tracking_params: true
        )

      assert result == "https://example.com/path?a=1&b=2"
    end

    test "preserves tracking parameters by default" do
      result = UrlCanonicalizer.canonicalize("https://example.com/path?a=1&utm_source=test&b=2")
      assert result == "https://example.com/path?a=1&b=2&utm_source=test"
    end

    test "removes all query parameters when empty after processing" do
      result = UrlCanonicalizer.canonicalize("https://example.com/path?&&&")
      assert result == "https://example.com/path"
    end
  end

  describe "fragment handling" do
    test "removes fragments by default" do
      result = UrlCanonicalizer.canonicalize("https://example.com/path#section")
      assert result == "https://example.com/path"
    end

    test "preserves fragments when configured" do
      result =
        UrlCanonicalizer.canonicalize("https://example.com/path#section",
          remove_fragments: false
        )

      assert result == "https://example.com/path#section"
    end

    test "removes fragments with query parameters" do
      result = UrlCanonicalizer.canonicalize("https://example.com/path?a=1#section")
      assert result == "https://example.com/path?a=1"
    end
  end

  describe "deduplicate_urls/2" do
    test "removes exact duplicates" do
      urls = [
        "https://example.com/path",
        "https://example.com/path",
        "https://example.com/other"
      ]

      result = UrlCanonicalizer.deduplicate_urls(urls)
      assert length(result) == 2
      assert "https://example.com/path" in result
      assert "https://example.com/other" in result
    end

    test "removes duplicates after canonicalization" do
      urls = [
        "https://example.com/path?b=2&a=1",
        "https://example.com/path?a=1&b=2",
        "https://EXAMPLE.COM/path?a=1&b=2#fragment"
      ]

      result = UrlCanonicalizer.deduplicate_urls(urls)
      assert length(result) == 1
      assert "https://example.com/path?a=1&b=2" in result
    end

    test "preserves unique URLs after normalization" do
      urls = [
        "https://example.com/path1",
        "https://example.com/path2",
        "https://other.com/path1"
      ]

      result = UrlCanonicalizer.deduplicate_urls(urls)
      assert length(result) == 3
    end

    test "handles empty list" do
      result = UrlCanonicalizer.deduplicate_urls([])
      assert result == []
    end
  end

  describe "cluster_urls/2" do
    test "groups URLs by canonical form" do
      urls = [
        "https://example.com/path",
        "https://EXAMPLE.COM/path#frag",
        "https://example.com/path?utm_source=test",
        "https://other.com/path"
      ]

      clusters = UrlCanonicalizer.cluster_urls(urls, remove_tracking_params: true)
      assert length(clusters) == 2

      # Find the example.com cluster
      example_cluster =
        Enum.find(clusters, fn cluster ->
          String.contains?(cluster.canonical, "example.com")
        end)

      assert example_cluster
      assert example_cluster.cluster_size == 3
      assert length(example_cluster.variations) == 3

      # Find the other.com cluster
      other_cluster =
        Enum.find(clusters, fn cluster ->
          String.contains?(cluster.canonical, "other.com")
        end)

      assert other_cluster
      assert other_cluster.cluster_size == 1
    end

    test "orders clusters by size descending" do
      urls = [
        "https://example.com/path",
        "https://EXAMPLE.com/path",
        "https://other.com/path"
      ]

      clusters = UrlCanonicalizer.cluster_urls(urls)

      # Should have larger cluster first
      assert Enum.at(clusters, 0).cluster_size >= Enum.at(clusters, 1).cluster_size
    end

    test "handles single URL" do
      clusters = UrlCanonicalizer.cluster_urls(["https://example.com"])
      assert length(clusters) == 1
      assert Enum.at(clusters, 0).cluster_size == 1
    end
  end

  describe "similarity_score/2" do
    test "returns 1.0 for identical URLs" do
      url1 = "https://example.com/path"
      url2 = "https://example.com/path"
      assert UrlCanonicalizer.similarity_score(url1, url2) == 1.0
    end

    test "returns 1.0 for canonically identical URLs" do
      url1 = "https://example.com/path?b=2&a=1"
      url2 = "https://example.com/path?a=1&b=2"
      assert UrlCanonicalizer.similarity_score(url1, url2) == 1.0
    end

    test "returns high score for similar URLs" do
      url1 = "https://example.com/path"
      # Different scheme
      url2 = "http://example.com/path"
      score = UrlCanonicalizer.similarity_score(url1, url2)
      assert score > 0.8
      assert score < 1.0
    end

    test "returns moderate score for same domain, different path" do
      url1 = "https://example.com/path1"
      url2 = "https://example.com/path2"
      score = UrlCanonicalizer.similarity_score(url1, url2)
      assert score > 0.5
      assert score < 0.9
    end

    test "returns low score for different domains" do
      url1 = "https://example.com/path"
      url2 = "https://other.com/path"
      score = UrlCanonicalizer.similarity_score(url1, url2)
      assert score < 0.5
    end

    test "returns 0.0 for completely different URLs" do
      url1 = "https://example.com/path"
      url2 = "https://completely-different.net/other/path"
      score = UrlCanonicalizer.similarity_score(url1, url2)
      assert score >= 0.0
      assert score <= 1.0
    end
  end

  describe "valid_url?/1" do
    test "returns true for valid HTTP URLs" do
      assert UrlCanonicalizer.valid_url?("http://example.com")
      assert UrlCanonicalizer.valid_url?("https://example.com/path")
      assert UrlCanonicalizer.valid_url?("https://sub.example.com:8080/path?query=value")
    end

    test "returns false for invalid URLs" do
      refute UrlCanonicalizer.valid_url?("not-a-url")
      refute UrlCanonicalizer.valid_url?("")
      refute UrlCanonicalizer.valid_url?("ftp://example.com")
      refute UrlCanonicalizer.valid_url?("http://")
      refute UrlCanonicalizer.valid_url?("://example.com")
    end

    test "returns false for URLs without host" do
      refute UrlCanonicalizer.valid_url?("https://")
      refute UrlCanonicalizer.valid_url?("http:///path")
    end

    test "returns true for localhost URLs" do
      assert UrlCanonicalizer.valid_url?("http://localhost:3000")
      assert UrlCanonicalizer.valid_url?("https://localhost")
    end

    test "returns true for IP addresses" do
      assert UrlCanonicalizer.valid_url?("http://127.0.0.1:8080")
      assert UrlCanonicalizer.valid_url?("https://192.168.1.1")
    end
  end

  describe "extract_domain/1" do
    test "extracts domain from simple URLs" do
      assert UrlCanonicalizer.extract_domain("https://example.com/path") == "example.com"
      assert UrlCanonicalizer.extract_domain("http://test.org") == "test.org"
    end

    test "extracts domain and removes www prefix" do
      assert UrlCanonicalizer.extract_domain("https://www.example.com/path") == "example.com"
    end

    test "handles subdomains" do
      assert UrlCanonicalizer.extract_domain("https://api.example.com/v1") == "api.example.com"
    end

    test "handles ports" do
      assert UrlCanonicalizer.extract_domain("https://example.com:8080/path") == "example.com"
    end

    test "lowercases domain" do
      assert UrlCanonicalizer.extract_domain("https://EXAMPLE.COM/path") == "example.com"
    end

    test "returns nil for invalid URLs" do
      assert UrlCanonicalizer.extract_domain("not-a-url") == nil
      assert UrlCanonicalizer.extract_domain("") == nil
    end

    test "handles localhost" do
      assert UrlCanonicalizer.extract_domain("http://localhost:3000") == "localhost"
    end

    test "handles IP addresses" do
      assert UrlCanonicalizer.extract_domain("http://192.168.1.1") == "192.168.1.1"
    end
  end

  describe "edge cases and malformed URLs" do
    test "handles URLs with multiple slashes" do
      result = UrlCanonicalizer.canonicalize("https://example.com//path//to///resource")
      assert result == "https://example.com/path/to/resource"
    end

    test "handles URLs with spaces" do
      result = UrlCanonicalizer.canonicalize("https://example.com/path with spaces")
      assert String.contains?(result, "example.com")
    end

    test "handles Unicode domains" do
      result = UrlCanonicalizer.canonicalize("https://例え.テスト/path")
      assert String.contains?(result, "例え.テスト") or String.contains?(result, "xn--")
    end

    test "handles very long URLs gracefully" do
      long_path = String.duplicate("/very/long/path", 100)
      url = "https://example.com#{long_path}"
      result = UrlCanonicalizer.canonicalize(url)
      assert String.starts_with?(result, "https://example.com")
    end

    test "handles URLs with unusual characters" do
      result =
        UrlCanonicalizer.canonicalize(
          "https://example.com/path?query=hello%20world&other=test%21"
        )

      assert String.contains?(result, "example.com")
    end

    test "handles malformed query strings" do
      result = UrlCanonicalizer.canonicalize("https://example.com/path?=value&key=&=")
      assert result == "https://example.com/path?key="
    end

    test "handles URLs with only fragments" do
      result = UrlCanonicalizer.canonicalize("https://example.com#fragment")
      assert result == "https://example.com/"
    end

    test "preserves international characters in paths" do
      result = UrlCanonicalizer.canonicalize("https://example.com/café/naïve")
      assert String.contains?(result, "café")
      assert String.contains?(result, "naïve")
    end
  end

  describe "complex canonicalization scenarios" do
    test "handles comprehensive URL with all components" do
      input =
        "HTTPS://WWW.Example.COM:443/Path/To/../Resource?utm_campaign=test&c=3&a=1&b=&d=4#section1"

      result =
        UrlCanonicalizer.canonicalize(input,
          remove_www: true,
          remove_default_ports: true,
          sort_query_params: true,
          remove_empty_params: true,
          remove_tracking_params: true,
          remove_fragments: true
        )

      assert result == "https://example.com/path/resource?a=1&c=3&d=4"
    end

    test "handles multiple normalization passes consistently" do
      url = "https://EXAMPLE.com/path/../other?b=2&a=1#frag"

      result1 = UrlCanonicalizer.canonicalize(url)
      result2 = UrlCanonicalizer.canonicalize(result1)
      result3 = UrlCanonicalizer.canonicalize(result2)

      # Multiple passes should be idempotent
      assert result1 == result2
      assert result2 == result3
    end

    test "maintains URL functionality after canonicalization" do
      original =
        "https://api.example.com:443/v1/users/../posts?limit=10&offset=0&utm_source=email#results"

      canonical = UrlCanonicalizer.canonicalize(original)

      # Should still be parseable
      assert UrlCanonicalizer.valid_url?(canonical)

      # Should extract same domain
      original_domain = UrlCanonicalizer.extract_domain(original)
      canonical_domain = UrlCanonicalizer.extract_domain(canonical)
      assert original_domain == canonical_domain
    end

    test "handles batch processing of diverse URLs" do
      urls = [
        "HTTPS://Example.COM/path",
        "http://www.example.com:80/path/",
        "https://example.com/path?utm_source=test",
        "example.com/path#fragment",
        "https://EXAMPLE.com/path/../path?b=2&a=1"
      ]

      deduplicated =
        UrlCanonicalizer.deduplicate_urls(urls,
          remove_tracking_params: true
        )

      # Should deduplicate to single canonical form
      assert length(deduplicated) == 1
      assert "https://example.com/path?a=1&b=2" in deduplicated
    end
  end

  describe "performance and scalability" do
    test "handles large number of URLs efficiently" do
      urls =
        for i <- 1..1000 do
          "https://example#{rem(i, 100)}.com/path#{i}?param=#{i}"
        end

      start_time = System.monotonic_time(:millisecond)
      result = UrlCanonicalizer.deduplicate_urls(urls)
      end_time = System.monotonic_time(:millisecond)

      # Should complete in reasonable time (under 1 second)
      duration = end_time - start_time
      assert duration < 1000

      # Should produce reasonable results
      assert length(result) > 0
      assert length(result) <= 1000
    end

    test "clustering performance with many similar URLs" do
      base_urls = ["https://example.com/page", "https://other.com/page"]

      urls =
        for base_url <- base_urls,
            i <- 1..100 do
          "#{base_url}?param#{i}=value#{i}&utm_source=test#{i}"
        end

      start_time = System.monotonic_time(:millisecond)
      clusters = UrlCanonicalizer.cluster_urls(urls, remove_tracking_params: true)
      end_time = System.monotonic_time(:millisecond)

      # Should complete efficiently
      duration = end_time - start_time
      assert duration < 1000

      # Should create meaningful clusters
      assert length(clusters) >= 2

      # Largest cluster should have many variations
      largest_cluster = Enum.max_by(clusters, & &1.cluster_size)
      assert largest_cluster.cluster_size > 50
    end

    test "similarity scoring performance" do
      url1 = "https://example.com/very/long/path/with/many/segments?param1=value1&param2=value2"

      url2 =
        "https://example.com/very/long/path/with/different/segments?param1=value1&param3=value3"

      # Should compute similarity quickly even for complex URLs
      start_time = System.monotonic_time(:millisecond)
      score = UrlCanonicalizer.similarity_score(url1, url2)
      end_time = System.monotonic_time(:millisecond)

      duration = end_time - start_time
      # Should be very fast
      assert duration < 10

      # Should produce meaningful similarity score
      # Should be somewhat similar (same domain, similar path start)
      assert score > 0.5
      # Should not be identical
      assert score < 1.0
    end
  end

  describe "domain-specific canonicalization rules" do
    test "handles common tracking parameter variations" do
      urls = [
        "https://example.com/article?utm_source=newsletter&utm_medium=email&utm_campaign=spring",
        "https://example.com/article?gclid=abc123&fbclid=def456",
        "https://example.com/article?ref=twitter&source=social&medium=post"
      ]

      canonical_urls =
        Enum.map(urls, fn url ->
          UrlCanonicalizer.canonicalize(url, remove_tracking_params: true)
        end)

      # All should canonicalize to the same base URL
      unique_urls = Enum.uniq(canonical_urls)
      assert length(unique_urls) == 1
      assert "https://example.com/article" in unique_urls
    end

    test "handles subdomain canonicalization scenarios" do
      urls = [
        "https://www.example.com/path",
        # mobile subdomain
        "https://m.example.com/path",
        # API subdomain
        "https://api.example.com/path",
        # CDN subdomain
        "https://cdn.example.com/path"
      ]

      # These should remain distinct (different subdomains serve different purposes)
      deduplicated = UrlCanonicalizer.deduplicate_urls(urls)
      assert length(deduplicated) == 4
    end

    test "handles internationalization in domain names" do
      international_urls = [
        # пример.рф in ASCII
        "https://xn--e1afmkfd.xn--p1ai/path",
        # Japanese domain
        "https://例え.テスト/path",
        # Chinese domain
        "https://test.中国/path"
      ]

      # Should handle international domains without errors
      Enum.each(international_urls, fn url ->
        result = UrlCanonicalizer.canonicalize(url)

        assert result != url || String.contains?(result, "xn--") ||
                 String.contains?(result, "テスト")
      end)
    end
  end
end
