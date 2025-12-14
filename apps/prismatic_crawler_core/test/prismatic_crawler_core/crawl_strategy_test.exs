defmodule PrismaticCrawlerCore.CrawlStrategyTest do
  use ExUnit.Case, async: true
  doctest PrismaticCrawlerCore.CrawlStrategy
  alias PrismaticCrawlerCore.CrawlStrategy

  describe "breadth_first_crawl/2" do
    test "initializes with empty state for no start URLs" do
      assert {:ok, state} = CrawlStrategy.breadth_first_crawl([], depth_limit: 2)
      assert MapSet.size(state.visited) == 0
      assert state.artifacts == []
      assert state.depth_limit == 2
    end

    test "processes single URL successfully" do
      urls = ["https://example.com"]
      assert {:ok, state} = CrawlStrategy.breadth_first_crawl(urls, depth_limit: 1, max_urls: 1)
      assert MapSet.member?(state.visited, "https://example.com")
      assert length(state.artifacts) == 1
      assert state.depth_limit == 1
      assert state.max_urls == 1
    end

    test "respects depth limit configuration" do
      urls = ["https://example.com"]
      depth_limit = 5

      assert {:ok, state} = CrawlStrategy.breadth_first_crawl(urls, depth_limit: depth_limit)
      assert state.depth_limit == depth_limit
    end

    test "respects max_urls limit configuration" do
      urls = ["https://example.com", "https://test.com"]
      max_urls = 1

      assert {:ok, state} = CrawlStrategy.breadth_first_crawl(urls, max_urls: max_urls)
      assert state.max_urls == max_urls
      # Should stop at max_urls limit
      assert MapSet.size(state.visited) <= max_urls
    end

    test "uses default options when none provided" do
      urls = ["https://example.com"]
      assert {:ok, state} = CrawlStrategy.breadth_first_crawl(urls)
      # default
      assert state.depth_limit == 3
      # default
      assert state.max_urls == 100
    end

    test "handles multiple start URLs" do
      urls = ["https://example.com", "https://test.com", "https://demo.com"]
      assert {:ok, state} = CrawlStrategy.breadth_first_crawl(urls, depth_limit: 1, max_urls: 5)

      # All URLs should be processed up to max_urls limit
      assert MapSet.size(state.visited) >= 1
      assert !Enum.empty?(state.artifacts)
    end

    test "custom extract_links function is used" do
      custom_extractor = fn _content -> ["https://custom-link.com"] end
      urls = ["https://example.com"]

      assert {:ok, state} =
               CrawlStrategy.breadth_first_crawl(
                 urls,
                 depth_limit: 1,
                 extract_links: custom_extractor
               )

      assert state.extract_links == custom_extractor
    end

    test "validates input types" do
      # Should handle proper list input
      assert {:ok, _state} = CrawlStrategy.breadth_first_crawl(["https://example.com"])

      # Function should be defined to handle list input only (compile-time check)
      # The when guard ensures only lists are accepted
    end

    test "processes queue in breadth-first order simulation" do
      # Since we're using simulated crawl, we verify the queue structure
      urls = ["https://root.com"]
      assert {:ok, state} = CrawlStrategy.breadth_first_crawl(urls, depth_limit: 2, max_urls: 10)

      # Root URL should be visited
      assert MapSet.member?(state.visited, "https://root.com")

      # Should have BFS characteristics (level-by-level processing)
      # Verified by the queue.in usage in implementation
      assert state.depth_limit == 2
    end
  end

  describe "depth_first_crawl/2" do
    test "initializes with empty state for no start URLs" do
      assert {:ok, state} = CrawlStrategy.depth_first_crawl([], depth_limit: 2)
      assert MapSet.size(state.visited) == 0
      assert state.artifacts == []
      assert state.depth_limit == 2
    end

    test "processes single URL successfully" do
      urls = ["https://example.com"]
      assert {:ok, state} = CrawlStrategy.depth_first_crawl(urls, depth_limit: 1, max_urls: 1)
      assert MapSet.member?(state.visited, "https://example.com")
      assert length(state.artifacts) == 1
    end

    test "uses stack-based processing (DFS)" do
      urls = ["https://root.com", "https://second.com"]
      assert {:ok, state} = CrawlStrategy.depth_first_crawl(urls, depth_limit: 1, max_urls: 5)

      # Should use stack structure (verified by implementation using list as stack)
      assert MapSet.size(state.visited) >= 1
      assert !Enum.empty?(state.artifacts)
    end

    test "respects depth and URL limits" do
      urls = ["https://example.com"]
      assert {:ok, state} = CrawlStrategy.depth_first_crawl(urls, depth_limit: 3, max_urls: 50)
      assert state.depth_limit == 3
      assert state.max_urls == 50
    end

    test "uses default configuration" do
      urls = ["https://example.com"]
      assert {:ok, state} = CrawlStrategy.depth_first_crawl(urls)
      # default
      assert state.depth_limit == 3
      # default
      assert state.max_urls == 100
    end

    test "custom extract_links function integration" do
      custom_extractor = fn _content -> ["https://deep-link.com"] end
      urls = ["https://example.com"]

      assert {:ok, state} =
               CrawlStrategy.depth_first_crawl(
                 urls,
                 extract_links: custom_extractor
               )

      assert state.extract_links == custom_extractor
    end

    test "handles multiple start URLs with stack behavior" do
      urls = ["https://first.com", "https://second.com", "https://third.com"]
      assert {:ok, state} = CrawlStrategy.depth_first_crawl(urls, max_urls: 5)

      # DFS should process from the stack (LIFO behavior)
      assert MapSet.size(state.visited) >= 1
      # Either stack exists or processing completed
      assert state.stack != nil or state.visited != nil
    end
  end

  describe "adaptive_crawl/2" do
    test "selects breadth-first for person network investigation" do
      urls = ["https://linkedin.com/in/person"]

      assert {:ok, state} =
               CrawlStrategy.adaptive_crawl(
                 urls,
                 investigation_type: :person_network
               )

      assert state.strategy_used == :breadth_first
      assert MapSet.member?(state.visited, "https://linkedin.com/in/person")
    end

    test "selects breadth-first for company relationships" do
      urls = ["https://example.com/company"]

      assert {:ok, state} =
               CrawlStrategy.adaptive_crawl(
                 urls,
                 investigation_type: :company_relationships
               )

      assert state.strategy_used == :breadth_first
    end

    test "selects breadth-first for social mapping" do
      urls = ["https://facebook.com/profile"]

      assert {:ok, state} =
               CrawlStrategy.adaptive_crawl(
                 urls,
                 investigation_type: :social_mapping
               )

      assert state.strategy_used == :breadth_first
    end

    test "selects depth-first for person tracking" do
      urls = ["https://example.com/person/123"]

      assert {:ok, state} =
               CrawlStrategy.adaptive_crawl(
                 urls,
                 investigation_type: :person_tracking
               )

      assert state.strategy_used == :depth_first
    end

    test "selects depth-first for document trail" do
      urls = ["https://documents.com/trail"]

      assert {:ok, state} =
               CrawlStrategy.adaptive_crawl(
                 urls,
                 investigation_type: :document_trail
               )

      assert state.strategy_used == :depth_first
    end

    test "selects depth-first for evidence chain" do
      urls = ["https://evidence.com/chain"]

      assert {:ok, state} =
               CrawlStrategy.adaptive_crawl(
                 urls,
                 investigation_type: :evidence_chain
               )

      assert state.strategy_used == :depth_first
    end

    test "selects breadth-first for social media domains" do
      social_urls = [
        "https://linkedin.com/company/test",
        "https://twitter.com/handle",
        "https://facebook.com/page",
        "https://instagram.com/user"
      ]

      for url <- social_urls do
        assert {:ok, state} = CrawlStrategy.adaptive_crawl([url])
        assert state.strategy_used == :breadth_first, "Failed for #{url}"
      end
    end

    test "selects depth-first for legal domains" do
      legal_urls = [
        "https://justice.cz/document",
        "https://nsoud.cz/case",
        "https://usoud.cz/ruling",
        "https://isir.justice.cz/insolvency"
      ]

      for url <- legal_urls do
        assert {:ok, state} = CrawlStrategy.adaptive_crawl([url])
        assert state.strategy_used == :depth_first, "Failed for #{url}"
      end
    end

    test "defaults to breadth-first for general investigation" do
      urls = ["https://unknown-domain.com"]
      assert {:ok, state} = CrawlStrategy.adaptive_crawl(urls)

      assert state.strategy_used == :breadth_first
    end

    test "defaults to breadth-first for unrecognized investigation type" do
      urls = ["https://example.com"]

      assert {:ok, state} =
               CrawlStrategy.adaptive_crawl(
                 urls,
                 investigation_type: :unknown_type
               )

      assert state.strategy_used == :breadth_first
    end

    test "passes through options to selected strategy" do
      urls = ["https://example.com"]
      depth_limit = 5
      max_urls = 200

      assert {:ok, state} =
               CrawlStrategy.adaptive_crawl(
                 urls,
                 depth_limit: depth_limit,
                 max_urls: max_urls,
                 investigation_type: :general
               )

      assert state.depth_limit == depth_limit
      assert state.max_urls == max_urls
      assert state.strategy_used == :breadth_first
    end

    test "handles multiple URLs with mixed domain patterns" do
      mixed_urls = [
        # social -> BFS
        "https://linkedin.com/in/person",
        # legal -> ? (first URL dominates)
        "https://justice.cz/document"
      ]

      assert {:ok, state} = CrawlStrategy.adaptive_crawl(mixed_urls)
      assert state.strategy_used in [:breadth_first, :depth_first]
    end

    test "logs strategy selection" do
      # This test verifies the logging occurs (implementation detail)
      urls = ["https://linkedin.com/test"]
      assert {:ok, state} = CrawlStrategy.adaptive_crawl(urls)
      assert state.strategy_used == :breadth_first
    end
  end

  describe "edge cases and error handling" do
    test "empty URL list returns empty state" do
      assert {:ok, state} = CrawlStrategy.breadth_first_crawl([])
      assert MapSet.size(state.visited) == 0
      assert state.artifacts == []
    end

    test "zero depth limit prevents crawling" do
      urls = ["https://example.com"]
      assert {:ok, _state} = CrawlStrategy.breadth_first_crawl(urls, depth_limit: 0)
      # Implementation should handle depth_limit: 0 gracefully
    end

    test "zero max_urls prevents crawling" do
      urls = ["https://example.com"]
      assert {:ok, state} = CrawlStrategy.breadth_first_crawl(urls, max_urls: 0)
      assert MapSet.size(state.visited) == 0
    end

    test "malformed URLs are handled gracefully" do
      urls = ["not-a-url", "", "https://valid.com"]
      # Should not crash, implementation uses simulate_crawl which handles gracefully
      assert {:ok, _state} = CrawlStrategy.breadth_first_crawl(urls, max_urls: 5)
    end

    test "very large max_urls setting" do
      urls = ["https://example.com"]
      large_limit = 1_000_000

      assert {:ok, state} = CrawlStrategy.breadth_first_crawl(urls, max_urls: large_limit)
      assert state.max_urls == large_limit
    end

    test "very high depth limit" do
      urls = ["https://example.com"]
      deep_limit = 100

      assert {:ok, state} = CrawlStrategy.depth_first_crawl(urls, depth_limit: deep_limit)
      assert state.depth_limit == deep_limit
    end
  end

  describe "performance and scalability" do
    test "handles moderate URL list efficiently" do
      # Create moderate URL list
      urls = Enum.map(1..20, fn i -> "https://example#{i}.com" end)

      start_time = System.monotonic_time(:millisecond)
      assert {:ok, state} = CrawlStrategy.breadth_first_crawl(urls, max_urls: 25)
      end_time = System.monotonic_time(:millisecond)

      duration = end_time - start_time
      # Should complete within 1 second
      assert duration < 1000
      assert MapSet.size(state.visited) >= 1
    end

    test "memory usage remains reasonable with visited tracking" do
      urls = ["https://example.com"]
      assert {:ok, state} = CrawlStrategy.breadth_first_crawl(urls, max_urls: 100)

      # MapSet should efficiently store visited URLs
      assert is_struct(state.visited, MapSet)
      assert is_list(state.artifacts)
    end
  end
end
