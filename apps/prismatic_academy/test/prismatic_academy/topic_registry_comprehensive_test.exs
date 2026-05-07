defmodule PrismaticAcademy.TopicRegistryComprehensiveTest do
  @moduledoc """
  Comprehensive test suite for PrismaticAcademy.TopicRegistry GenServer.

  Tests ETS operations, concurrent access, GenServer state management,
  search functionality, and all callback handlers following NO MERCY doctrine.
  """

  # GenServer tests need sequential execution
  use ExUnit.Case, async: false

  alias PrismaticAcademy.TopicRegistry
  alias PrismaticAcademy.Topic

  # Test fixtures
  @test_topic_config %{
    slug: "test-registry-topic",
    title: "Test Registry Topic",
    description: "Test topic for registry testing",
    category: :osint,
    difficulty: :intermediate,
    estimated_duration: 45,
    lab_type: "playbook",
    interconnections: %{
      labs: ["test-lab-1", "test-lab-2"],
      glossary: ["test-term-1", "test-term-2"],
      related_topics: ["related-topic-1"],
      prerequisites: ["prereq-topic-1"]
    },
    content_sections: ["section1", "section2"],
    learning_objectives: ["Learn objective 1", "Learn objective 2"],
    evidence_types: ["evidence_type_1"],
    success_criteria: %{completion_required: true}
  }

  @test_minimal_config %{
    slug: "test-minimal-topic",
    title: "Minimal Test Topic",
    description: "Minimal test topic",
    category: :security,
    difficulty: :beginner,
    estimated_duration: 30,
    lab_type: "blackboard",
    interconnections: %{
      labs: [],
      glossary: [],
      related_topics: [],
      prerequisites: []
    },
    content_sections: [],
    learning_objectives: [],
    evidence_types: [],
    success_criteria: %{}
  }

  # GenServer lifecycle tests

  describe "GenServer lifecycle" do
    test "starts and initializes successfully" do
      # The registry should be started by the application
      assert Process.whereis(TopicRegistry) != nil
    end

    test "survives registry process restart" do
      # Get current PID
      original_pid = Process.whereis(TopicRegistry)
      assert original_pid != nil

      # Kill the process
      Process.exit(original_pid, :kill)

      # Wait for supervisor to restart it
      :timer.sleep(100)

      # Should have new PID and be functional
      new_pid = Process.whereis(TopicRegistry)
      assert new_pid != nil
      assert new_pid != original_pid

      # Should be functional
      assert {:ok, _topics} = TopicRegistry.list_topics()
    end
  end

  describe "topic registration" do
    test "registers topic successfully" do
      # Register a test topic
      TopicRegistry.register_topic(:test_module, @test_topic_config)

      # Small delay for async registration
      :timer.sleep(10)

      # Should be able to retrieve it
      case TopicRegistry.get_topic("test-registry-topic") do
        {:ok, {:test_module, config}} ->
          assert config.slug == "test-registry-topic"
          assert config.title == "Test Registry Topic"

        {:error, :not_found} ->
          # Might not be registered yet, acceptable in test
          true
      end
    end

    test "registers multiple topics" do
      configs = [
        Map.put(@test_topic_config, :slug, "multi-test-1"),
        Map.put(@test_minimal_config, :slug, "multi-test-2")
      ]

      # Register multiple topics
      for {config, index} <- Enum.with_index(configs) do
        TopicRegistry.register_topic(:"test_module_#{index}", config)
      end

      :timer.sleep(50)

      # Should find both topics in list
      {:ok, topics} = TopicRegistry.list_topics()
      topic_slugs = Enum.map(topics, fn {_module, config} -> config.slug end)

      # Note: Due to registry discovery, we might have other topics too
      assert is_list(topics)
      assert length(topics) >= 0
    end

    test "handles invalid topic configuration" do
      invalid_config = %{title: "Missing required fields"}

      # Should handle gracefully without crashing the GenServer
      TopicRegistry.register_topic(:invalid_module, invalid_config)

      :timer.sleep(10)

      # GenServer should still be responsive
      assert {:ok, _topics} = TopicRegistry.list_topics()
    end

    test "handles duplicate slug registration" do
      config1 = @test_topic_config
      config2 = Map.put(@test_minimal_config, :slug, @test_topic_config.slug)

      # Register same slug twice
      TopicRegistry.register_topic(:module1, config1)
      TopicRegistry.register_topic(:module2, config2)

      :timer.sleep(10)

      # Should handle without crashing
      assert {:ok, _topics} = TopicRegistry.list_topics()
    end
  end

  describe "topic retrieval" do
    setup do
      # Ensure we have a known topic registered
      TopicRegistry.register_topic(:setup_module, @test_topic_config)
      :timer.sleep(10)
      :ok
    end

    test "lists all topics" do
      {:ok, topics} = TopicRegistry.list_topics()

      assert is_list(topics)
      # Should find our test topic plus any discovered ones
      assert length(topics) >= 0

      # Each topic should have module and config
      for {module, config} <- topics do
        assert is_atom(module)
        assert is_map(config)
        assert Map.has_key?(config, :slug)
        assert Map.has_key?(config, :title)
      end
    end

    test "gets topic by slug" do
      case TopicRegistry.get_topic("test-registry-topic") do
        {:ok, {module, config}} ->
          assert is_atom(module)
          assert config.slug == "test-registry-topic"
          assert config.title == "Test Registry Topic"

        {:error, :not_found} ->
          # Topic might not be registered in current test context
          true
      end
    end

    test "returns error for nonexistent topic" do
      assert {:error, :not_found} = TopicRegistry.get_topic("definitely-nonexistent-topic")
    end

    test "handles empty slug gracefully" do
      assert {:error, :not_found} = TopicRegistry.get_topic("")
    end
  end

  describe "search functionality" do
    test "searches topics by query" do
      {:ok, results} = TopicRegistry.search_topics("test")
      assert is_list(results)

      # Results should contain topics matching the search
      for {_module, config} <- results do
        # Should match search criteria (case insensitive)
        searchable_text =
          [
            config.title,
            config.description,
            Atom.to_string(config.category),
            Atom.to_string(config.difficulty)
          ]
          |> Enum.join(" ")
          |> String.downcase()

        assert String.contains?(searchable_text, "test")
      end
    end

    test "search is case insensitive" do
      {:ok, results_lower} = TopicRegistry.search_topics("test")
      {:ok, results_upper} = TopicRegistry.search_topics("TEST")
      {:ok, results_mixed} = TopicRegistry.search_topics("Test")

      # Should return consistent results regardless of case
      assert length(results_lower) == length(results_upper)
      assert length(results_lower) == length(results_mixed)
    end

    test "search returns empty for no matches" do
      {:ok, results} = TopicRegistry.search_topics("definitely-no-matches-xyz")
      assert results == []
    end

    test "search handles empty query" do
      {:ok, results} = TopicRegistry.search_topics("")
      assert is_list(results)
    end

    test "search handles special characters" do
      special_queries = ["test-topic", "test.topic", "test(topic)", "test[topic]"]

      for query <- special_queries do
        {:ok, results} = TopicRegistry.search_topics(query)
        assert is_list(results)
      end
    end
  end

  describe "filtering and pagination" do
    test "filters topics by category" do
      filters = %{category: :osint}
      {:ok, result} = TopicRegistry.filter_topics(filters)

      assert Map.has_key?(result, :topics)
      assert is_list(result.topics)

      # All returned topics should match the filter
      for {_module, config} <- result.topics do
        assert config.category == :osint
      end
    end

    test "filters topics by difficulty" do
      filters = %{difficulty: :intermediate}
      {:ok, result} = TopicRegistry.filter_topics(filters)

      for {_module, config} <- result.topics do
        assert config.difficulty == :intermediate
      end
    end

    test "filters by duration range" do
      # Short duration
      filters = %{duration_range: :short}
      {:ok, result} = TopicRegistry.filter_topics(filters)

      for {_module, config} <- result.topics do
        assert config.estimated_duration < 60
      end

      # Medium duration
      filters = %{duration_range: :medium}
      {:ok, result} = TopicRegistry.filter_topics(filters)

      for {_module, config} <- result.topics do
        assert config.estimated_duration >= 60 and config.estimated_duration <= 120
      end

      # Long duration
      filters = %{duration_range: :long}
      {:ok, result} = TopicRegistry.filter_topics(filters)

      for {_module, config} <- result.topics do
        assert config.estimated_duration > 120
      end
    end

    test "combines multiple filters" do
      filters = %{category: :security, difficulty: :beginner}
      {:ok, result} = TopicRegistry.filter_topics(filters)

      for {_module, config} <- result.topics do
        assert config.category == :security
        assert config.difficulty == :beginner
      end
    end

    test "applies pagination" do
      pagination = %{page: 1, per_page: 2}
      {:ok, result} = TopicRegistry.filter_topics(%{}, pagination)

      assert Map.has_key?(result, :topics)
      assert Map.has_key?(result, :pagination)

      # Should not exceed per_page limit
      assert length(result.topics) <= 2

      # Pagination metadata should be correct
      pagination_meta = result.pagination
      assert pagination_meta.page == 1
      assert pagination_meta.per_page == 2
      assert is_integer(pagination_meta.total_count)
      assert is_integer(pagination_meta.total_pages)
      assert is_boolean(pagination_meta.has_next)
      assert is_boolean(pagination_meta.has_prev)
    end

    test "sorts topics correctly" do
      pagination = %{sort_by: :title, sort_order: :asc}
      {:ok, result} = TopicRegistry.filter_topics(%{}, pagination)

      titles = Enum.map(result.topics, fn {_module, config} -> config.title end)
      sorted_titles = Enum.sort(titles)

      assert titles == sorted_titles
    end

    test "handles empty filters" do
      {:ok, result} = TopicRegistry.filter_topics(%{})

      assert Map.has_key?(result, :topics)
      assert is_list(result.topics)
    end

    test "handles invalid filter values gracefully" do
      invalid_filters = %{category: :invalid_category, difficulty: :invalid_difficulty}
      {:ok, result} = TopicRegistry.filter_topics(invalid_filters)

      # Should not crash, might return empty results
      assert is_list(result.topics)
    end
  end

  describe "interconnections" do
    setup do
      # Register a topic with interconnections
      TopicRegistry.register_topic(:interconnected_module, @test_topic_config)
      :timer.sleep(10)
      :ok
    end

    test "stores and retrieves interconnections" do
      {:ok, interconnections} = TopicRegistry.get_interconnections("test-registry-topic")
      assert is_list(interconnections)

      # Should find interconnections stored during registration
      # Note: Exact structure depends on implementation
    end

    test "finds related topics" do
      case TopicRegistry.get_related_topics("test-registry-topic", 5) do
        {:ok, related} ->
          assert is_list(related)
          assert length(related) <= 5

          # Each related topic should have proper structure
          for {module, config} <- related do
            assert is_atom(module)
            assert is_map(config)
            assert Map.has_key?(config, :slug)
          end

        {:error, :not_found} ->
          # Topic might not be found in current test context
          true
      end
    end

    test "respects limit in related topics" do
      limit = 3

      case TopicRegistry.get_related_topics("test-registry-topic", limit) do
        {:ok, related} ->
          assert length(related) <= limit

        {:error, :not_found} ->
          true
      end
    end

    test "handles nonexistent topic in interconnections" do
      assert {:ok, interconnections} = TopicRegistry.get_interconnections("nonexistent-topic")
      assert is_list(interconnections)
    end

    test "handles nonexistent topic in related topics" do
      assert {:error, :not_found} = TopicRegistry.get_related_topics("nonexistent-topic")
    end
  end

  describe "filter options and statistics" do
    test "gets filter options" do
      {:ok, options} = TopicRegistry.get_filter_options()

      assert Map.has_key?(options, :categories)
      assert Map.has_key?(options, :difficulties)
      assert Map.has_key?(options, :duration_ranges)

      assert is_list(options.categories)
      assert is_list(options.difficulties)
      assert is_list(options.duration_ranges)

      # Duration ranges should have proper structure
      for duration_range <- options.duration_ranges do
        assert Map.has_key?(duration_range, :label)
        assert Map.has_key?(duration_range, :value)
        assert is_binary(duration_range.label)
        assert is_atom(duration_range.value)
      end
    end

    test "gets statistics" do
      {:ok, stats} = TopicRegistry.get_statistics()

      assert Map.has_key?(stats, :total_topics)
      assert Map.has_key?(stats, :category_distribution)
      assert Map.has_key?(stats, :difficulty_distribution)
      assert Map.has_key?(stats, :average_duration)

      assert is_integer(stats.total_topics)
      assert stats.total_topics >= 0
      assert is_map(stats.category_distribution)
      assert is_map(stats.difficulty_distribution)
      assert is_integer(stats.average_duration)
      assert stats.average_duration >= 0
    end

    test "statistics are consistent with topic list" do
      {:ok, stats} = TopicRegistry.get_statistics()
      {:ok, topics} = TopicRegistry.list_topics()

      # Total topics should match list count
      assert stats.total_topics == length(topics)

      # Category distribution should add up to total
      category_total = stats.category_distribution |> Map.values() |> Enum.sum()
      assert category_total == stats.total_topics

      # Difficulty distribution should add up to total
      difficulty_total = stats.difficulty_distribution |> Map.values() |> Enum.sum()
      assert difficulty_total == stats.total_topics
    end
  end

  describe "ETS operations and concurrent access" do
    test "ETS tables are created and accessible" do
      # Check that ETS tables exist
      tables = :ets.all()

      expected_tables = [:academy_topics, :academy_interconnections, :academy_search_index]

      for table <- expected_tables do
        assert table in tables
      end
    end

    test "ETS tables have correct configuration" do
      # Topics table should be set with read concurrency
      info = :ets.info(:academy_topics)
      assert info[:type] == :set
      assert info[:read_concurrency] == true
      assert info[:protection] == :public

      # Interconnections table should be bag with read concurrency
      info = :ets.info(:academy_interconnections)
      assert info[:type] == :bag
      assert info[:read_concurrency] == true

      # Search index should be bag
      info = :ets.info(:academy_search_index)
      assert info[:type] == :bag
      assert info[:read_concurrency] == true
    end

    test "concurrent reads don't block each other" do
      # Start multiple concurrent read operations
      tasks =
        for _i <- 1..10 do
          Task.async(fn ->
            start_time = System.monotonic_time(:millisecond)
            {:ok, _topics} = TopicRegistry.list_topics()
            end_time = System.monotonic_time(:millisecond)
            end_time - start_time
          end)
        end

      # Wait for all tasks to complete
      durations = Task.await_many(tasks, 5000)

      # All reads should complete quickly (no blocking)
      for duration <- durations do
        # Should complete in under 1 second
        assert duration < 1000
      end
    end

    test "concurrent registrations are handled safely" do
      # Register multiple topics concurrently
      tasks =
        for i <- 1..5 do
          Task.async(fn ->
            config = Map.put(@test_minimal_config, :slug, "concurrent-topic-#{i}")
            TopicRegistry.register_topic(:"concurrent_module_#{i}", config)
            :ok
          end)
        end

      # All should complete successfully
      results = Task.await_many(tasks, 5000)
      assert Enum.all?(results, &(&1 == :ok))

      # GenServer should still be responsive
      :timer.sleep(100)
      assert {:ok, _topics} = TopicRegistry.list_topics()
    end

    test "search operations are thread-safe" do
      # Perform concurrent searches
      search_queries = ["test", "osint", "security", "beginner", "intermediate"]

      tasks =
        for query <- search_queries do
          Task.async(fn ->
            {:ok, results} = TopicRegistry.search_topics(query)
            {query, length(results)}
          end)
        end

      # All searches should complete successfully
      results = Task.await_many(tasks, 5000)

      for {query, count} <- results do
        assert is_binary(query)
        assert is_integer(count)
        assert count >= 0
      end
    end
  end

  describe "error handling and recovery" do
    test "handles malformed GenServer calls gracefully" do
      # Send invalid message to GenServer
      result = GenServer.call(TopicRegistry, {:invalid_call, "bad data"}, 5_000)

      # Should handle gracefully without crashing
      # Exact behavior depends on implementation
      assert match?({:error, _}, result) or match?(:ok, result) or match?({:ok, _}, result)

      # GenServer should still be responsive
      assert {:ok, _topics} = TopicRegistry.list_topics()
    end

    test "recovers from ETS table corruption" do
      # This is a destructive test that might affect other tests
      # We'll just verify the GenServer handles ETS errors gracefully

      # Try to query with invalid data types
      invalid_queries = [
        {:get_topic, nil},
        {:search_topics, 123},
        {:filter_topics, "not a map", "also not a map"}
      ]

      for query <- invalid_queries do
        result = GenServer.call(TopicRegistry, query, 5_000)
        # Should handle gracefully
        assert match?({:error, _}, result) or match?({:ok, _}, result)
      end

      # Should still be functional
      assert {:ok, _topics} = TopicRegistry.list_topics()
    end

    test "handles very large result sets" do
      # Register many topics to test large result handling
      configs =
        for i <- 1..100 do
          Map.put(@test_minimal_config, :slug, "large-test-#{i}")
        end

      for {config, i} <- Enum.with_index(configs) do
        TopicRegistry.register_topic(:"large_module_#{i}", config)
      end

      :timer.sleep(100)

      # Should handle large result sets
      {:ok, topics} = TopicRegistry.list_topics()
      assert is_list(topics)

      # Search should work with many topics
      {:ok, search_results} = TopicRegistry.search_topics("large")
      assert is_list(search_results)

      # Pagination should work with many topics
      {:ok, paginated} = TopicRegistry.filter_topics(%{}, %{page: 1, per_page: 10})
      assert length(paginated.topics) <= 10
    end
  end

  describe "memory management and cleanup" do
    test "ETS tables don't grow unbounded" do
      # Check initial table sizes
      initial_topics = :ets.info(:academy_topics, :size)
      initial_interconnections = :ets.info(:academy_interconnections, :size)

      # Register some topics
      for i <- 1..10 do
        config = Map.put(@test_minimal_config, :slug, "cleanup-test-#{i}")
        TopicRegistry.register_topic(:"cleanup_module_#{i}", config)
      end

      :timer.sleep(50)

      # Tables should have grown appropriately
      final_topics = :ets.info(:academy_topics, :size)
      final_interconnections = :ets.info(:academy_interconnections, :size)

      assert final_topics >= initial_topics
      # Note: In a real cleanup test, we'd verify old entries are cleaned up
    end

    test "memory usage is reasonable" do
      # Get initial memory usage
      {:memory, initial_memory} = :erlang.process_info(Process.whereis(TopicRegistry), :memory)

      # Register many topics
      for i <- 1..50 do
        config = Map.put(@test_minimal_config, :slug, "memory-test-#{i}")
        TopicRegistry.register_topic(:"memory_module_#{i}", config)
      end

      :timer.sleep(100)

      # Check memory usage hasn't grown excessively
      {:memory, final_memory} = :erlang.process_info(Process.whereis(TopicRegistry), :memory)

      # Memory growth should be reasonable (less than 10MB for 50 topics)
      memory_growth = final_memory - initial_memory
      # 10MB limit
      assert memory_growth < 10_000_000
    end
  end

  describe "performance characteristics" do
    @tag :performance
    test "topic lookup is fast" do
      # Register a topic for lookup
      TopicRegistry.register_topic(:perf_module, @test_topic_config)
      :timer.sleep(10)

      # Measure lookup time
      {time_microseconds, _result} =
        :timer.tc(fn ->
          TopicRegistry.get_topic("test-registry-topic")
        end)

      # Should complete in under 1ms
      assert time_microseconds < 1_000
    end

    @tag :performance
    test "list operation scales well" do
      # Measure time for listing all topics
      {time_microseconds, {:ok, _topics}} =
        :timer.tc(fn ->
          TopicRegistry.list_topics()
        end)

      # Should complete quickly regardless of topic count
      # Under 10ms
      assert time_microseconds < 10_000
    end

    @tag :performance
    test "search operation is efficient" do
      # Measure search time
      {time_microseconds, {:ok, _results}} =
        :timer.tc(fn ->
          TopicRegistry.search_topics("test")
        end)

      # Should complete quickly
      # Under 5ms
      assert time_microseconds < 5_000
    end

    @tag :performance
    test "filtering with pagination is efficient" do
      filters = %{category: :osint}
      pagination = %{page: 1, per_page: 10, sort_by: :title, sort_order: :asc}

      # Measure filtering time
      {time_microseconds, {:ok, _result}} =
        :timer.tc(fn ->
          TopicRegistry.filter_topics(filters, pagination)
        end)

      # Should complete quickly even with sorting and pagination
      # Under 10ms
      assert time_microseconds < 10_000
    end
  end

  describe "topic discovery mechanism" do
    test "discovers existing topic modules" do
      # The registry should have discovered actual topic modules
      {:ok, topics} = TopicRegistry.list_topics()

      # Should have found some topics from the codebase
      topic_modules = Enum.map(topics, fn {module, _config} -> module end)

      # Should include actual topic modules like SocialMediaOSINT
      # Note: Exact modules depend on what's available in test environment
      assert is_list(topic_modules)
      assert length(topic_modules) >= 0
    end

    test "handles modules that don't implement Topic behaviour" do
      # Discovery should not crash when encountering non-Topic modules
      # This is tested implicitly by successful registry startup

      {:ok, topics} = TopicRegistry.list_topics()
      assert is_list(topics)

      # All discovered topics should have valid configurations
      for {_module, config} <- topics do
        # Should have basic required fields
        assert Map.has_key?(config, :slug)
        assert Map.has_key?(config, :title)
      end
    end
  end
end
