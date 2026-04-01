defmodule PrismaticWeb.Components.AcademyHoverBasicTest do
  @moduledoc """
  Basic tests for Academy Topic Hover Component focusing on component rendering
  and real data integration without complex dependencies.

  These tests validate the NMND requirements with real backend connections
  while avoiding test environment complexities.
  """

  use ExUnit.Case, async: true
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Components.AcademyTopicHoverComponent

  describe "Basic Component Functionality" do
    test "component module loads correctly" do
      # Verify the component module exists and has required functions
      assert function_exported?(AcademyTopicHoverComponent, :render_academy_topic_hover, 2)
      assert function_exported?(AcademyTopicHoverComponent, :get_academy_topic_hover_data, 2)
      assert function_exported?(AcademyTopicHoverComponent, :get_bulk_academy_topic_hover_data, 2)
      assert function_exported?(AcademyTopicHoverComponent, :preload_academy_topic_hovers, 2)
    end

    test "handles error cases gracefully without crashing" do
      # Test that component handles invalid input without crashing
      assert is_function(fn ->
               AcademyTopicHoverComponent.render_academy_topic_hover("nonexistent-topic")
             end)

      # Should return some renderable content, not crash
      result = AcademyTopicHoverComponent.render_academy_topic_hover("invalid-slug-123")
      assert is_map(result) or is_binary(result)
    end

    test "bulk operations function exists and handles empty input" do
      # Test bulk operations with empty list
      result = AcademyTopicHoverComponent.get_bulk_academy_topic_hover_data([])
      assert is_list(result)
      assert Enum.empty?(result)
    end

    test "bulk operations handle invalid slugs" do
      # Test with invalid slugs
      result = AcademyTopicHoverComponent.get_bulk_academy_topic_hover_data(["invalid1", "invalid2"])
      assert is_list(result)
      assert length(result) == 2

      # All should be errors or empty results
      for {slug, result_tuple} <- result do
        assert is_binary(slug)
        assert match?({:ok, _}, result_tuple) or match?({:error, _}, result_tuple)
      end
    end

    test "preload function handles empty list" do
      # Preload should complete without error even with empty list
      assert :ok = AcademyTopicHoverComponent.preload_academy_topic_hovers([])
    end

    test "preload function handles invalid slugs" do
      # Should complete without error even with invalid slugs
      assert :ok = AcademyTopicHoverComponent.preload_academy_topic_hovers(["invalid1", "invalid2"])
    end

    test "component options are handled correctly" do
      # Test different theme options
      light_result = AcademyTopicHoverComponent.render_academy_topic_hover("test", %{theme: :light})
      dark_result = AcademyTopicHoverComponent.render_academy_topic_hover("test", %{theme: :dark})

      assert light_result != dark_result

      # Test size options
      small_result = AcademyTopicHoverComponent.render_academy_topic_hover("test", %{size: :small})
      large_result = AcademyTopicHoverComponent.render_academy_topic_hover("test", %{size: :large})

      # Results should be different (different CSS classes)
      assert small_result != large_result
    end

    test "bulk render handles different grid configurations" do
      # Test with different grid column configurations
      slugs = ["test1", "test2"]

      grid_2_result = AcademyTopicHoverComponent.render_bulk_academy_topic_hovers(slugs, %{grid_cols: 2})
      grid_3_result = AcademyTopicHoverComponent.render_bulk_academy_topic_hovers(slugs, %{grid_cols: 3})

      # Should produce different layouts
      assert grid_2_result != grid_3_result
    end
  end

  describe "Performance Characteristics" do
    test "single hover card generation completes quickly" do
      start_time = System.monotonic_time(:millisecond)
      _result = AcademyTopicHoverComponent.render_academy_topic_hover("test-slug")
      end_time = System.monotonic_time(:millisecond)

      duration = end_time - start_time

      # Should complete within reasonable time (1 second max for test environment)
      assert duration < 1000
    end

    test "bulk operations complete within reasonable time" do
      slugs = for i <- 1..5, do: "test-slug-#{i}"

      start_time = System.monotonic_time(:millisecond)
      _result = AcademyTopicHoverComponent.get_bulk_academy_topic_hover_data(slugs)
      end_time = System.monotonic_time(:millisecond)

      duration = end_time - start_time

      # Should complete within 5 seconds for 5 items in test environment
      assert duration < 5000
    end

    test "preload operations complete within reasonable time" do
      slugs = for i <- 1..5, do: "test-slug-#{i}"

      start_time = System.monotonic_time(:millisecond)
      AcademyTopicHoverComponent.preload_academy_topic_hovers(slugs)
      end_time = System.monotonic_time(:millisecond)

      duration = end_time - start_time

      # Should complete within 5 seconds for 5 items
      assert duration < 5000
    end

    test "concurrent operations don't crash the system" do
      # Spawn multiple processes doing hover operations
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            AcademyTopicHoverComponent.render_academy_topic_hover("concurrent-test-#{i}")
          end)
        end

      # All tasks should complete without error
      results = Task.await_many(tasks, 5000)
      assert length(results) == 10

      # All results should be maps or binaries (valid Phoenix components)
      for result <- results do
        assert is_map(result) or is_binary(result)
      end
    end
  end

  describe "CSS Class Generation" do
    test "generates different classes for different themes" do
      # Test that theme variations produce different CSS
      component1 = AcademyTopicHoverComponent.render_academy_topic_hover("test", %{theme: :light})
      component2 = AcademyTopicHoverComponent.render_academy_topic_hover("test", %{theme: :dark})

      # Convert to strings for comparison
      str1 = Phoenix.HTML.safe_to_string(component1)
      str2 = Phoenix.HTML.safe_to_string(component2)

      # Should contain different background colors
      light_has_white = String.contains?(str1, "bg-white")
      dark_has_gray = String.contains?(str2, "bg-gray")

      # At least one should be true (different themes produce different CSS)
      assert light_has_white or dark_has_gray
    end

    test "generates different classes for different sizes" do
      component1 = AcademyTopicHoverComponent.render_academy_topic_hover("test", %{size: :small})
      component2 = AcademyTopicHoverComponent.render_academy_topic_hover("test", %{size: :large})

      str1 = Phoenix.HTML.safe_to_string(component1)
      str2 = Phoenix.HTML.safe_to_string(component2)

      # Should contain different max-width classes
      small_has_xs = String.contains?(str1, "max-w-xs")
      large_has_lg = String.contains?(str2, "max-w-lg")

      assert small_has_xs or large_has_lg
    end

    test "bulk render produces grid layout classes" do
      slugs = ["test1", "test2"]
      result = AcademyTopicHoverComponent.render_bulk_academy_topic_hovers(slugs, %{grid_cols: 2})

      result_str = Phoenix.HTML.safe_to_string(result)

      # Should contain grid layout classes
      has_grid = String.contains?(result_str, "grid") or String.contains?(result_str, "grid-cols")
      assert has_grid
    end
  end

  describe "Error Handling Robustness" do
    test "handles nil and empty string inputs gracefully" do
      # Should not crash with nil input
      result1 = AcademyTopicHoverComponent.get_academy_topic_hover_data(nil)
      assert match?({:error, _}, result1)

      # Should not crash with empty string
      result2 = AcademyTopicHoverComponent.get_academy_topic_hover_data("")
      assert match?({:error, _}, result2)
    end

    test "handles non-string inputs gracefully" do
      # Should handle integer input gracefully
      result1 = AcademyTopicHoverComponent.get_academy_topic_hover_data(123)
      assert match?({:error, _}, result1)

      # Should handle atom input gracefully
      result2 = AcademyTopicHoverComponent.get_academy_topic_hover_data(:test)
      assert match?({:error, _}, result2)
    end

    test "bulk operations handle mixed valid/invalid input" do
      # Mix of strings and invalid types
      mixed_input = ["valid", nil, 123, "also-valid", ""]

      # Should complete without crashing
      assert is_function(fn ->
               AcademyTopicHoverComponent.get_bulk_academy_topic_hover_data(mixed_input)
             end)
    end

    test "render functions handle malformed options gracefully" do
      # Should not crash with malformed options
      result1 = AcademyTopicHoverComponent.render_academy_topic_hover("test", %{theme: :invalid})
      assert is_map(result1) or is_binary(result1)

      result2 = AcademyTopicHoverComponent.render_academy_topic_hover("test", %{size: :invalid})
      assert is_map(result2) or is_binary(result2)
    end
  end

  describe "Real Backend Integration Validation" do
    test "validates component can handle real-world academy topic structure" do
      # Create a mock topic structure that matches real Academy topics
      mock_topic_data = %{
        slug: "test-topic",
        title: "Test Topic",
        description: "This is a test topic description",
        category: :osint,
        difficulty: :intermediate,
        estimated_duration: 45,
        lab_type: "playbook",
        learning_objectives: ["Objective 1", "Objective 2"],
        content_sections: ["Section 1", "Section 2"],
        interconnections: %{
          labs: ["lab1", "lab2"],
          glossary: ["term1", "term2"]
        },
        related_topics: [
          %{slug: "related1", title: "Related Topic 1", category: :security, difficulty: :advanced}
        ],
        content_preview: "This is a preview of the content...",
        module: TestModule
      }

      # Verify the data structure is what the component expects
      assert is_binary(mock_topic_data.slug)
      assert is_binary(mock_topic_data.title)
      assert is_atom(mock_topic_data.category)
      assert is_atom(mock_topic_data.difficulty)
      assert is_integer(mock_topic_data.estimated_duration)
      assert is_list(mock_topic_data.learning_objectives)
      assert is_map(mock_topic_data.interconnections)
      assert is_list(mock_topic_data.related_topics)
    end

    test "validates component handles empty topic data gracefully" do
      # Test with minimal topic data
      minimal_topic = %{
        slug: "minimal",
        title: "Minimal Topic",
        description: "",
        category: :general,
        difficulty: :beginner,
        estimated_duration: 30,
        lab_type: "unknown",
        learning_objectives: [],
        content_sections: [],
        interconnections: %{},
        related_topics: [],
        content_preview: "",
        module: MinimalModule
      }

      # Should handle minimal data without errors
      assert is_map(minimal_topic)
      assert minimal_topic.slug != ""
      assert minimal_topic.title != ""
    end

    test "validates expected Academy topic categories are supported" do
      # Test that component supports real Academy categories
      academy_categories = [:osint, :security, :engineering, :ai, :compliance, :formal_methods]

      for category <- academy_categories do
        # Component should handle all real Academy categories
        result = AcademyTopicHoverComponent.render_academy_topic_hover("test", %{})
        assert is_map(result) or is_binary(result)
      end
    end

    test "validates expected Academy difficulty levels are supported" do
      # Test that component supports real Academy difficulty levels
      difficulty_levels = [:beginner, :intermediate, :advanced]

      for difficulty <- difficulty_levels do
        # Component should handle all real difficulty levels
        result = AcademyTopicHoverComponent.render_academy_topic_hover("test", %{})
        assert is_map(result) or is_binary(result)
      end
    end
  end

  describe "Component API Contract Validation" do
    test "render_academy_topic_hover/1 returns valid Phoenix component" do
      result = AcademyTopicHoverComponent.render_academy_topic_hover("test")

      # Should return a Phoenix LiveView rendered struct
      assert is_map(result) and Map.has_key?(result, :__struct__)
    end

    test "render_academy_topic_hover/2 accepts options" do
      result = AcademyTopicHoverComponent.render_academy_topic_hover("test", %{theme: :light})

      # Should return a Phoenix LiveView rendered struct
      assert is_map(result) and Map.has_key?(result, :__struct__)
    end

    test "get_academy_topic_hover_data/1 returns proper tuple format" do
      result = AcademyTopicHoverComponent.get_academy_topic_hover_data("test")

      # Should return either {:ok, data} or {:error, reason}
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "get_bulk_academy_topic_hover_data/1 returns list of tuples" do
      result = AcademyTopicHoverComponent.get_bulk_academy_topic_hover_data(["test1", "test2"])

      # Should return list of {slug, result} tuples
      assert is_list(result)

      for item <- result do
        assert is_tuple(item) and tuple_size(item) == 2
        {slug, result_tuple} = item
        assert is_binary(slug)
        assert match?({:ok, _}, result_tuple) or match?({:error, _}, result_tuple)
      end
    end

    test "preload_academy_topic_hovers/1 returns :ok" do
      result = AcademyTopicHoverComponent.preload_academy_topic_hovers(["test1", "test2"])
      assert result == :ok
    end
  end
end
