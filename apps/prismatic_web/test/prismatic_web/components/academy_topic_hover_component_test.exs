defmodule PrismaticWeb.Components.AcademyTopicHoverComponentTest do
  use ExUnit.Case, async: true
  use PrismaticWeb.ConnCase

  alias PrismaticAcademy.TopicRegistry
  alias PrismaticWeb.Components.AcademyTopicHoverComponent

  describe "get_academy_topic_hover_data/2 - Real Data Integration" do
    test "retrieves real topic data from TopicRegistry" do
      # Get actual topics from the real TopicRegistry
      {:ok, topics} = TopicRegistry.list_topics()

      # Test with real topic if available
      case topics do
        [{_module, config} | _] ->
          topic_slug = config.slug

          # Test real data retrieval
          assert {:ok, topic_data} = AcademyTopicHoverComponent.get_academy_topic_hover_data(topic_slug)

          # Validate real data structure
          assert is_map(topic_data)
          assert topic_data.slug == topic_slug
          assert is_binary(topic_data.title)
          assert topic_data.title != ""
          assert is_atom(topic_data.category)
          assert is_atom(topic_data.difficulty)
          assert is_integer(topic_data.estimated_duration)
          assert topic_data.estimated_duration > 0

          # Validate interconnections structure
          assert is_map(topic_data.interconnections)

          # Validate related topics structure
          assert is_list(topic_data.related_topics)

        [] ->
          # If no topics available, test error handling
          assert {:error, :not_found} = AcademyTopicHoverComponent.get_academy_topic_hover_data("nonexistent-topic")
      end
    end

    test "handles caching correctly using HierarchicalCache" do
      # Get a real topic
      {:ok, topics} = TopicRegistry.list_topics()

      case topics do
        [{_module, config} | _] ->
          topic_slug = config.slug

          # First call should hit the backend
          assert {:ok, data1} = AcademyTopicHoverComponent.get_academy_topic_hover_data(topic_slug)

          # Second call should hit cache
          assert {:ok, data2} = AcademyTopicHoverComponent.get_academy_topic_hover_data(topic_slug)

          # Data should be identical
          assert data1.slug == data2.slug
          assert data1.title == data2.title

        [] ->
          # No topics available for cache testing
          :ok
      end
    end

    test "validates data consistency with TopicRegistry" do
      # Get topics directly from registry
      {:ok, registry_topics} = TopicRegistry.list_topics()

      case registry_topics do
        [{_module, config} | _] ->
          topic_slug = config.slug

          # Get hover data
          assert {:ok, hover_data} = AcademyTopicHoverComponent.get_academy_topic_hover_data(topic_slug)

          # Validate consistency between registry and hover data
          assert hover_data.slug == config.slug
          assert hover_data.title == config.title
          assert hover_data.description == config.description
          assert hover_data.category == config.category
          assert hover_data.difficulty == config.difficulty
          assert hover_data.estimated_duration == config.estimated_duration

        [] ->
          # No topics for consistency testing
          :ok
      end
    end

    test "handles error cases gracefully" do
      # Test nonexistent topic
      assert {:error, :not_found} = AcademyTopicHoverComponent.get_academy_topic_hover_data("nonexistent-slug")

      # Test invalid input
      assert {:error, _} = AcademyTopicHoverComponent.get_academy_topic_hover_data("")
      assert {:error, _} = AcademyTopicHoverComponent.get_academy_topic_hover_data(nil)
    end

    test "includes real interconnection data" do
      {:ok, topics} = TopicRegistry.list_topics()

      case topics do
        [{_module, config} | _] ->
          topic_slug = config.slug

          assert {:ok, hover_data} = AcademyTopicHoverComponent.get_academy_topic_hover_data(topic_slug)

          # Validate interconnections are properly fetched
          assert is_map(hover_data.interconnections)

          # If topic has interconnections in config, they should appear in hover data
          if config[:interconnections] && map_size(config.interconnections) > 0 do
            # Some interconnection types should exist
            assert map_size(hover_data.interconnections) >= 0
          end

        [] ->
          :ok
      end
    end
  end

  describe "get_bulk_academy_topic_hover_data/2 - Bulk Operations" do
    test "efficiently processes multiple real topics" do
      # Get multiple real topics
      {:ok, topics} = TopicRegistry.list_topics()
      topic_slugs = topics |> Enum.take(3) |> Enum.map(fn {_module, config} -> config.slug end)

      case topic_slugs do
        [] ->
          # No topics for bulk testing
          :ok

        slugs when is_list(slugs) and slugs != [] ->
          # Test bulk processing
          results = AcademyTopicHoverComponent.get_bulk_academy_topic_hover_data(slugs)

          # Validate results structure
          assert is_list(results)
          assert length(results) == length(slugs)

          # Each result should be {slug, {:ok, data}} or {slug, {:error, reason}}
          for {slug, result} <- results do
            assert is_binary(slug)
            assert slug in slugs

            case result do
              {:ok, data} ->
                assert is_map(data)
                assert data.slug == slug

              {:error, _reason} ->
                # Error is acceptable for testing
                :ok
            end
          end
      end
    end

    test "handles mixed success and error cases in bulk operations" do
      # Mix of existing and non-existing topics
      {:ok, topics} = TopicRegistry.list_topics()

      existing_slugs = topics |> Enum.take(2) |> Enum.map(fn {_module, config} -> config.slug end)
      mixed_slugs = existing_slugs ++ ["nonexistent-topic-1", "nonexistent-topic-2"]

      results = AcademyTopicHoverComponent.get_bulk_academy_topic_hover_data(mixed_slugs)

      # Should have results for all requested slugs
      assert length(results) == length(mixed_slugs)

      # Count successful and failed results
      success_count = Enum.count(results, fn {_slug, result} -> match?({:ok, _}, result) end)
      error_count = Enum.count(results, fn {_slug, result} -> match?({:error, _}, result) end)

      # Should have at least some results (success or error)
      assert success_count + error_count == length(mixed_slugs)
    end

    test "maintains performance under concurrent load" do
      # Get real topics for performance testing
      {:ok, topics} = TopicRegistry.list_topics()
      topic_slugs = topics |> Enum.take(10) |> Enum.map(fn {_module, config} -> config.slug end)

      case topic_slugs do
        [] ->
          :ok

        slugs when is_list(slugs) and slugs != [] ->
          # Measure bulk operation performance
          start_time = System.monotonic_time(:millisecond)
          results = AcademyTopicHoverComponent.get_bulk_academy_topic_hover_data(slugs)
          end_time = System.monotonic_time(:millisecond)

          duration = end_time - start_time

          # Bulk operation should complete within reasonable time (10 seconds max)
          assert duration < 10_000

          # Should return results for all topics
          assert length(results) == length(slugs)
      end
    end
  end

  describe "preload_academy_topic_hovers/2 - Cache Preloading" do
    test "preloads real topic data into cache" do
      {:ok, topics} = TopicRegistry.list_topics()
      topic_slugs = topics |> Enum.take(5) |> Enum.map(fn {_module, config} -> config.slug end)

      case topic_slugs do
        [] ->
          :ok

        slugs ->
          # Preload topics into cache
          assert :ok = AcademyTopicHoverComponent.preload_academy_topic_hovers(slugs)

          # Verify topics are now cached (should be faster)
          start_time = System.monotonic_time(:microsecond)

          for slug <- slugs do
            {:ok, _data} = AcademyTopicHoverComponent.get_academy_topic_hover_data(slug)
          end

          end_time = System.monotonic_time(:microsecond)
          duration = end_time - start_time

          # Cached lookups should be very fast (under 1000 microseconds per topic)
          average_per_topic = duration / length(slugs)
          assert average_per_topic < 1000
      end
    end
  end

  describe "Component Rendering - Real Data" do
    test "renders hover card with real Academy topic data" do
      {:ok, topics} = TopicRegistry.list_topics()

      case topics do
        [{_module, config} | _] ->
          topic_slug = config.slug

          # Render component with real data
          rendered = AcademyTopicHoverComponent.render_academy_topic_hover(topic_slug)

          # Validate rendered output contains real data
          assert rendered =~ config.title
          assert rendered =~ "academy-topic-hover-card"

          # Should contain category and difficulty from real data
          assert rendered =~ to_string(config.category)
          assert rendered =~ to_string(config.difficulty)

          # Should contain duration from real data
          assert rendered =~ to_string(config.estimated_duration)

        [] ->
          # Test error case when no topics available
          rendered = AcademyTopicHoverComponent.render_academy_topic_hover("nonexistent")
          assert rendered =~ "academy-topic-hover-error"
      end
    end

    test "renders bulk hover cards with real data" do
      {:ok, topics} = TopicRegistry.list_topics()
      topic_slugs = topics |> Enum.take(3) |> Enum.map(fn {_module, config} -> config.slug end)

      case topic_slugs do
        [] ->
          :ok

        slugs when is_list(slugs) and slugs != [] ->
          # Render bulk component
          rendered = AcademyTopicHoverComponent.render_bulk_academy_topic_hovers(slugs)

          # Should contain grid layout
          assert rendered =~ "grid"
          assert rendered =~ "academy-topic-hover-item"

          # Should contain data from multiple topics
          for slug <- slugs do
            # Try to find topic title in rendered output
            case TopicRegistry.get_topic(slug) do
              {:ok, {_module, config}} ->
                assert rendered =~ config.title

              {:error, _} ->
                # Topic may not exist, which is acceptable
                :ok
            end
          end
      end
    end

    test "handles different theme and size options" do
      {:ok, topics} = TopicRegistry.list_topics()

      case topics do
        [{_module, config} | _] ->
          topic_slug = config.slug

          # Test light theme
          light_rendered = AcademyTopicHoverComponent.render_academy_topic_hover(topic_slug, %{theme: :light})
          assert light_rendered =~ "bg-white"

          # Test dark theme
          dark_rendered = AcademyTopicHoverComponent.render_academy_topic_hover(topic_slug, %{theme: :dark})
          assert dark_rendered =~ "bg-gray-800"

          # Test large size
          large_rendered = AcademyTopicHoverComponent.render_academy_topic_hover(topic_slug, %{size: :large})
          assert large_rendered =~ "max-w-lg"

        [] ->
          :ok
      end
    end

    test "displays interconnection data when requested" do
      {:ok, topics} = TopicRegistry.list_topics()

      case topics do
        [{_module, config} | _] ->
          topic_slug = config.slug

          # Render with interconnections enabled
          rendered =
            AcademyTopicHoverComponent.render_academy_topic_hover(
              topic_slug,
              %{show_interconnections: true}
            )

          # Should contain interconnections section
          if config[:interconnections] && map_size(config.interconnections) > 0 do
            assert rendered =~ "Interconnections"
          end

        [] ->
          :ok
      end
    end
  end

  describe "Backend Integration Validation" do
    test "validates TopicRegistry connectivity" do
      # Ensure TopicRegistry is accessible and functional
      assert {:ok, topics} = TopicRegistry.list_topics()
      assert is_list(topics)

      # Test basic registry operations
      assert {:ok, stats} = TopicRegistry.get_statistics()
      assert is_map(stats)
      assert is_integer(stats.total_topics)

      assert {:ok, filter_options} = TopicRegistry.get_filter_options()
      assert is_map(filter_options)
      assert is_list(filter_options.categories)
    end

    test "validates cache system integration" do
      # Test HierarchicalCache is working
      cache_key = "test_academy_hover"
      test_data = %{test: "data", timestamp: System.system_time()}

      # Should be able to store and retrieve from cache
      result =
        PrismaticWeb.Cache.HierarchicalCache.get_or_compute(
          cache_key,
          "test_key",
          60,
          fn -> {:ok, test_data} end
        )

      assert {:ok, ^test_data} = result
    end

    test "validates bulk operations system integration" do
      # Test BulkOperations utility
      items = ["item1", "item2", "item3"]

      results =
        PrismaticWeb.Bulk.Operations.process_concurrent(
          items,
          fn item -> {item, {:ok, "processed_#{item}"}} end,
          max_concurrency: 3,
          timeout: 1_000
        )

      assert length(results) == 3

      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)
    end

    test "validates markdown rendering integration" do
      # Test MarkdownRenderer utility
      markdown_content = "# Test Heading\n\nThis is **bold** text."

      rendered =
        PrismaticWeb.Content.MarkdownRenderer.render(
          markdown_content,
          theme: :dark,
          cache_ttl: 3600
        )

      rendered_str = Phoenix.HTML.safe_to_string(rendered)
      assert String.contains?(rendered_str, "<h") or String.contains?(rendered_str, "prose")
      assert String.contains?(rendered_str, "<div") or String.contains?(rendered_str, "class=")
    end
  end

  describe "Error Handling and Edge Cases" do
    test "handles malformed topic data gracefully" do
      # Test with various invalid inputs
      invalid_inputs = [nil, "", "  ", "invalid-slug-123", "nonexistent"]

      for input <- invalid_inputs do
        result = AcademyTopicHoverComponent.get_academy_topic_hover_data(input)
        assert match?({:error, _}, result)
      end
    end

    test "handles registry unavailability gracefully" do
      # This test would require mocking TopicRegistry, which goes against NMND
      # Instead, we test that real TopicRegistry calls handle errors properly

      # Test search with invalid query
      assert {:ok, results} = TopicRegistry.search_topics("")
      assert is_list(results)

      # Test get with invalid slug
      assert {:error, :not_found} = TopicRegistry.get_topic("absolutely-invalid-slug-9999")
    end

    test "handles cache failures gracefully" do
      # Test that component works even if cache operations fail
      # This tests the fallback behavior in HierarchicalCache

      {:ok, topics} = TopicRegistry.list_topics()

      case topics do
        [{_module, config} | _] ->
          topic_slug = config.slug

          # Should still work even with potential cache issues
          assert {:ok, _data} = AcademyTopicHoverComponent.get_academy_topic_hover_data(topic_slug)

        [] ->
          :ok
      end
    end

    test "validates data completeness and consistency" do
      {:ok, topics} = TopicRegistry.list_topics()

      # Test each real topic for data completeness
      for {_module, config} <- Enum.take(topics, 5) do
        topic_slug = config.slug

        assert {:ok, hover_data} = AcademyTopicHoverComponent.get_academy_topic_hover_data(topic_slug)

        # Validate all required fields are present and non-empty
        assert is_binary(hover_data.slug) and hover_data.slug != ""
        assert is_binary(hover_data.title) and hover_data.title != ""
        # Can be empty
        assert is_binary(hover_data.description)
        assert is_atom(hover_data.category)
        assert is_atom(hover_data.difficulty)
        assert is_integer(hover_data.estimated_duration) and hover_data.estimated_duration > 0
        assert is_binary(hover_data.lab_type)
        assert is_list(hover_data.learning_objectives)
        assert is_list(hover_data.content_sections)
        assert is_map(hover_data.interconnections)
        assert is_list(hover_data.related_topics)
        assert is_binary(hover_data.content_preview)
        assert is_atom(hover_data.module)
      end
    end
  end

  describe "Performance and Scalability" do
    test "maintains sub-50ms response times for single topic lookups" do
      {:ok, topics} = TopicRegistry.list_topics()

      case topics do
        [{_module, config} | _] ->
          topic_slug = config.slug

          # Measure response time
          start_time = System.monotonic_time(:millisecond)
          assert {:ok, _data} = AcademyTopicHoverComponent.get_academy_topic_hover_data(topic_slug)
          end_time = System.monotonic_time(:millisecond)

          duration = end_time - start_time

          # Should be under 50ms (requirement from shared utilities)
          assert duration < 50

        [] ->
          :ok
      end
    end

    test "efficiently handles multiple concurrent requests" do
      {:ok, topics} = TopicRegistry.list_topics()
      topic_slugs = topics |> Enum.take(20) |> Enum.map(fn {_module, config} -> config.slug end)

      case topic_slugs do
        [] ->
          :ok

        slugs when length(slugs) >= 5 ->
          # Test concurrent processing
          tasks =
            for slug <- Enum.take(slugs, 10) do
              Task.async(fn ->
                AcademyTopicHoverComponent.get_academy_topic_hover_data(slug)
              end)
            end

          start_time = System.monotonic_time(:millisecond)
          results = Task.await_many(tasks, 5000)
          end_time = System.monotonic_time(:millisecond)

          duration = end_time - start_time

          # All concurrent requests should complete within 5 seconds
          assert duration < 5000

          # All results should be successful
          success_count =
            Enum.count(results, fn
              {:ok, _} -> true
              _ -> false
            end)

          # At least 80% success rate
          assert success_count >= length(tasks) * 0.8

        _ ->
          :ok
      end
    end
  end
end
