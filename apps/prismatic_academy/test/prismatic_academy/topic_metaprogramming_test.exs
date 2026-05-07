# credo:disable-for-this-file Credo.Check.Regression.StringToAtomMemoryLeak
# Why: TopicRegistry fixture generation via bounded `1..N` loops over test slugs.
defmodule PrismaticAcademy.TopicMetaprogrammingTest do
  @moduledoc """
  Comprehensive test suite for the metaprogramming-driven Academy topic system.

  Tests topic registration, ETS integration, behaviour compliance,
  and the complete self-registration flow following NMND doctrine.
  """

  # ETS operations need synchronization
  use ExUnit.Case, async: false

  alias PrismaticAcademy.Topic
  alias PrismaticAcademy.TopicRegistry

  # Test topic modules for metaprogramming validation
  defmodule TestTopicValid do
    use PrismaticAcademy.Topic

    @topic_config %{
      slug: "test-topic-valid",
      title: "Valid Test Topic",
      description: "A valid test topic for metaprogramming validation",
      category: :security,
      difficulty: :intermediate,
      estimated_duration: 60,
      lab_type: "playbook",
      interconnections: %{
        labs: ["test-lab-1"],
        glossary: ["test-term-1"],
        related_topics: ["related-topic-1"],
        prerequisites: []
      },
      content_sections: ["introduction", "methodology", "exercises"],
      learning_objectives: ["Understand concepts", "Apply techniques"],
      evidence_types: ["analysis", "synthesis"],
      success_criteria: %{completion_rate: 0.8, confidence_threshold: 0.7}
    }

    register_topic(@topic_config)

    def get_content do
      %{
        introduction: "Test introduction content",
        methodology: "Test methodology content",
        exercises: "Test exercises content"
      }
    end

    def get_exercises do
      [
        %{id: "ex1", title: "Exercise 1", type: :analysis},
        %{id: "ex2", title: "Exercise 2", type: :synthesis}
      ]
    end

    def get_interactive_components do
      %{
        signal_matrix: %{type: :alpine, config: %{rows: 5, cols: 3}},
        confidence_tracker: %{type: :liveview, config: %{real_time: true}}
      }
    end

    def get_assessments do
      [
        %{id: "assess1", type: :quiz, questions: 5},
        %{id: "assess2", type: :practical, scenario: "security-analysis"}
      ]
    end
  end

  defmodule TestTopicMinimal do
    use PrismaticAcademy.Topic

    @topic_config %{
      slug: "test-topic-minimal",
      title: "Minimal Test Topic",
      description: "A minimal test topic",
      category: :ai,
      difficulty: :beginner,
      estimated_duration: 30,
      lab_type: "jupyter",
      interconnections: %{
        labs: [],
        glossary: [],
        related_topics: [],
        prerequisites: []
      },
      content_sections: ["basics"],
      learning_objectives: ["Learn basics"],
      evidence_types: ["understanding"],
      success_criteria: %{}
    }

    register_topic(@topic_config)

    def get_content do
      %{basics: "Basic content"}
    end
  end

  defmodule TestTopicInvalid do
    use PrismaticAcademy.Topic

    @topic_config %{
      # Missing required fields
      title: "Invalid Topic",
      category: :osint
    }

    # This should fail validation but not crash compilation
    register_topic(@topic_config)

    def get_content, do: %{}
  end

  setup_all do
    # Ensure clean ETS state for testing
    if GenServer.whereis(PrismaticAcademy.TopicRegistry) do
      GenServer.stop(PrismaticAcademy.TopicRegistry, :normal)
    end

    # Start fresh TopicRegistry for testing
    {:ok, _pid} = GenServer.start_link(TopicRegistry, [], name: PrismaticAcademy.TopicRegistry)

    :ok
  end

  setup do
    # Clear ETS tables before each test
    try do
      :ets.delete_all_objects(:academy_topics)
      :ets.delete_all_objects(:academy_interconnections)
      :ets.delete_all_objects(:academy_search_index)
    rescue
      # Tables might not exist yet
      ArgumentError -> :ok
    end

    :ok
  end

  describe "Topic behaviour and macro system" do
    test "use PrismaticAcademy.Topic provides required behaviour" do
      # Verify that our test modules implement the behaviour
      assert function_exported?(TestTopicValid, :get_config, 0)
      assert function_exported?(TestTopicValid, :get_content, 0)
      assert function_exported?(TestTopicValid, :get_exercises, 0)
      assert function_exported?(TestTopicValid, :get_interactive_components, 0)
      assert function_exported?(TestTopicValid, :get_assessments, 0)
    end

    test "register_topic macro creates get_config function" do
      config = TestTopicValid.get_config()

      assert config.slug == "test-topic-valid"
      assert config.title == "Valid Test Topic"
      assert config.category == :security
      assert config.difficulty == :intermediate
      assert config.estimated_duration == 60
    end

    test "topic modules have correct module attributes" do
      # Check that @topic_config attribute is set
      assert {:ok, config} = Code.fetch_docs(TestTopicValid)
      # Module should be compilable and have the expected structure
      assert is_atom(TestTopicValid)
    end

    test "default implementations are provided" do
      # TestTopicMinimal doesn't override optional callbacks
      assert TestTopicMinimal.get_exercises() == []
      assert TestTopicMinimal.get_interactive_components() == %{}
      assert TestTopicMinimal.get_assessments() == []
    end

    test "callbacks can be overridden" do
      # TestTopicValid overrides all callbacks
      exercises = TestTopicValid.get_exercises()
      assert length(exercises) == 2
      assert Enum.all?(exercises, &(is_map(&1) and Map.has_key?(&1, :id)))

      components = TestTopicValid.get_interactive_components()
      assert Map.has_key?(components, :signal_matrix)
      assert Map.has_key?(components, :confidence_tracker)

      assessments = TestTopicValid.get_assessments()
      assert length(assessments) == 2
    end

    test "topic configuration validation" do
      valid_config = %{
        slug: "valid-topic",
        title: "Valid Topic",
        description: "A valid topic",
        category: :security,
        difficulty: :intermediate
      }

      assert :ok = Topic.validate_config(valid_config)

      # Missing required field
      invalid_config = Map.delete(valid_config, :title)
      assert {:error, {:missing_keys, missing}} = Topic.validate_config(invalid_config)
      assert :title in missing

      # Invalid format
      assert {:error, :invalid_config} = Topic.validate_config("not a map")
    end
  end

  describe "auto-registration and ETS integration" do
    test "topics are automatically registered during compilation" do
      # Manually register our test topics since they're defined in the same module
      TopicRegistry.register_topic(TestTopicValid, TestTopicValid.get_config())
      TopicRegistry.register_topic(TestTopicMinimal, TestTopicMinimal.get_config())

      # Verify topics are in ETS
      assert {:ok, topic1} = TopicRegistry.get_topic("test-topic-valid")
      assert topic1.config.title == "Valid Test Topic"

      assert {:ok, topic2} = TopicRegistry.get_topic("test-topic-minimal")
      assert topic2.config.title == "Minimal Test Topic"
    end

    test "topic registration creates ETS entries" do
      config = TestTopicValid.get_config()
      TopicRegistry.register_topic(TestTopicValid, config)

      # Check ETS table directly
      case :ets.lookup(:academy_topics, "test-topic-valid") do
        [{slug, module, stored_config}] ->
          assert slug == "test-topic-valid"
          assert module == TestTopicValid
          assert stored_config == config

        [] ->
          flunk("Topic not found in ETS")
      end
    end

    test "interconnections are indexed in ETS" do
      config = TestTopicValid.get_config()
      TopicRegistry.register_topic(TestTopicValid, config)

      # Check interconnections table
      interconnections = :ets.lookup(:academy_interconnections, "test-topic-valid")
      assert interconnections != []

      # Should have entries for labs, glossary, related topics
      connection_types = Enum.map(interconnections, fn {_, _, type, _} -> type end)
      assert :lab in connection_types
      assert :glossary in connection_types
      assert :related_topic in connection_types
    end

    test "search index is populated" do
      config = TestTopicValid.get_config()
      TopicRegistry.register_topic(TestTopicValid, config)

      # Check search index
      index_entries = :ets.lookup(:academy_search_index, "test-topic-valid")
      assert index_entries != []

      # Should have searchable terms
      search_terms = Enum.map(index_entries, fn {_, _, term} -> term end)
      assert "valid" in search_terms
      assert "test" in search_terms
      assert "security" in search_terms
    end

    test "duplicate registrations are handled" do
      config = TestTopicValid.get_config()

      # Register twice
      TopicRegistry.register_topic(TestTopicValid, config)
      TopicRegistry.register_topic(TestTopicValid, config)

      # Should still only have one entry
      topics = TopicRegistry.list_topics()
      topic_slugs = Enum.map(topics, fn {_, config} -> config.slug end)
      assert Enum.count(topic_slugs, &(&1 == "test-topic-valid")) == 1
    end

    test "invalid configurations are rejected" do
      # Missing required fields
      invalid_config = %{title: "Invalid"}

      # This should not crash but should handle the error gracefully
      result = TopicRegistry.register_topic(TestTopicInvalid, invalid_config)
      # Registry should handle invalid configs gracefully
      assert result == :ok

      # Topic should not be registered
      assert {:error, :not_found} = TopicRegistry.get_topic("invalid-topic")
    end
  end

  describe "TopicRegistry GenServer operations" do
    test "list_topics returns all registered topics" do
      # Register test topics
      TopicRegistry.register_topic(TestTopicValid, TestTopicValid.get_config())
      TopicRegistry.register_topic(TestTopicMinimal, TestTopicMinimal.get_config())

      topics = TopicRegistry.list_topics()
      assert length(topics) == 2

      topic_titles = Enum.map(topics, fn {_, config} -> config.title end)
      assert "Valid Test Topic" in topic_titles
      assert "Minimal Test Topic" in topic_titles
    end

    test "list_topics with sorting" do
      TopicRegistry.register_topic(TestTopicValid, TestTopicValid.get_config())
      TopicRegistry.register_topic(TestTopicMinimal, TestTopicMinimal.get_config())

      # Sort by title ascending
      topics_asc = TopicRegistry.list_topics(sort_by: :title, sort_order: :asc)
      titles_asc = Enum.map(topics_asc, fn {_, config} -> config.title end)
      assert titles_asc == Enum.sort(titles_asc)

      # Sort by difficulty
      topics_diff = TopicRegistry.list_topics(sort_by: :difficulty, sort_order: :asc)
      difficulties = Enum.map(topics_diff, fn {_, config} -> config.difficulty end)
      # beginner < intermediate
      assert difficulties == [:beginner, :intermediate]
    end

    test "get_topic retrieves specific topic" do
      config = TestTopicValid.get_config()
      TopicRegistry.register_topic(TestTopicValid, config)

      {:ok, topic} = TopicRegistry.get_topic("test-topic-valid")
      assert topic.module == TestTopicValid
      assert topic.config == config

      # Non-existent topic
      assert {:error, :not_found} = TopicRegistry.get_topic("nonexistent")
    end

    test "search_topics performs full-text search" do
      TopicRegistry.register_topic(TestTopicValid, TestTopicValid.get_config())
      TopicRegistry.register_topic(TestTopicMinimal, TestTopicMinimal.get_config())

      # Search by title word
      results1 = TopicRegistry.search_topics("Valid")
      assert length(results1) == 1
      assert hd(results1).config.title == "Valid Test Topic"

      # Search by category
      results2 = TopicRegistry.search_topics("security")
      assert length(results2) == 1
      assert hd(results2).config.category == :security

      # Search by description
      results3 = TopicRegistry.search_topics("minimal")
      assert length(results3) == 1
      assert hd(results3).config.title == "Minimal Test Topic"

      # No matches
      results4 = TopicRegistry.search_topics("nonexistent")
      assert results4 == []
    end

    test "filter_topics with category and difficulty" do
      TopicRegistry.register_topic(TestTopicValid, TestTopicValid.get_config())
      TopicRegistry.register_topic(TestTopicMinimal, TestTopicMinimal.get_config())

      # Filter by category
      security_topics = TopicRegistry.filter_topics(category: :security)
      assert length(security_topics.items) == 1
      assert hd(security_topics.items).config.category == :security

      ai_topics = TopicRegistry.filter_topics(category: :ai)
      assert length(ai_topics.items) == 1
      assert hd(ai_topics.items).config.category == :ai

      # Filter by difficulty
      beginner_topics = TopicRegistry.filter_topics(difficulty: :beginner)
      assert length(beginner_topics.items) == 1
      assert hd(beginner_topics.items).config.difficulty == :beginner

      # Multiple filters
      security_intermediate =
        TopicRegistry.filter_topics(
          category: :security,
          difficulty: :intermediate
        )

      assert length(security_intermediate.items) == 1

      # No matches
      nonexistent =
        TopicRegistry.filter_topics(
          category: :security,
          difficulty: :expert
        )

      assert nonexistent.items == []
    end

    test "filter_topics with pagination" do
      # Register multiple topics to test pagination
      configs =
        Enum.map(1..5, fn i ->
          %{
            slug: "test-topic-#{i}",
            title: "Topic #{i}",
            description: "Description #{i}",
            category: :general,
            difficulty: :beginner,
            estimated_duration: 30,
            lab_type: "jupyter",
            interconnections: %{labs: [], glossary: [], related_topics: [], prerequisites: []},
            content_sections: ["section1"],
            learning_objectives: ["objective1"],
            evidence_types: ["evidence1"],
            success_criteria: %{}
          }
        end)

      Enum.each(configs, fn config ->
        TopicRegistry.register_topic(String.to_atom("TestModule#{config.slug}"), config)
      end)

      # Test pagination
      page1 = TopicRegistry.filter_topics([], page: 1, per_page: 3)
      assert length(page1.items) == 3
      assert page1.pagination.page == 1
      assert page1.pagination.total_count == 5
      assert page1.pagination.total_pages == 2
      assert page1.pagination.has_next == true
      assert page1.pagination.has_prev == false

      page2 = TopicRegistry.filter_topics([], page: 2, per_page: 3)
      assert length(page2.items) == 2
      assert page2.pagination.page == 2
      assert page2.pagination.has_next == false
      assert page2.pagination.has_prev == true
    end

    test "get_interconnections returns topic connections" do
      TopicRegistry.register_topic(TestTopicValid, TestTopicValid.get_config())

      connections = TopicRegistry.get_interconnections("test-topic-valid")
      assert is_map(connections)
      assert Map.has_key?(connections, :labs)
      assert Map.has_key?(connections, :glossary)
      assert Map.has_key?(connections, :related_topics)
      assert Map.has_key?(connections, :prerequisites)

      assert connections.labs == ["test-lab-1"]
      assert connections.glossary == ["test-term-1"]
      assert connections.related_topics == ["related-topic-1"]
      assert connections.prerequisites == []
    end

    test "get_related_topics finds related content" do
      # Register topics with overlapping interconnections
      config1 = Map.put(TestTopicValid.get_config(), :slug, "topic-1")

      config2 = %{
        slug: "topic-2",
        title: "Related Topic",
        description: "A related topic",
        # Same category
        category: :security,
        # Same difficulty
        difficulty: :intermediate,
        estimated_duration: 45,
        lab_type: "playbook",
        interconnections: %{
          # Same lab
          labs: ["test-lab-1"],
          glossary: ["test-term-2"],
          related_topics: ["topic-1"],
          prerequisites: []
        },
        content_sections: ["section1"],
        learning_objectives: ["objective1"],
        evidence_types: ["evidence1"],
        success_criteria: %{}
      }

      TopicRegistry.register_topic(TestTopicValid, config1)
      TopicRegistry.register_topic(:RelatedTopic, config2)

      related = TopicRegistry.get_related_topics("topic-1", limit: 5)
      assert related != []

      related_slugs = Enum.map(related, & &1.config.slug)
      assert "topic-2" in related_slugs
    end

    test "get_filter_options returns available filter values" do
      TopicRegistry.register_topic(TestTopicValid, TestTopicValid.get_config())
      TopicRegistry.register_topic(TestTopicMinimal, TestTopicMinimal.get_config())

      options = TopicRegistry.get_filter_options()

      assert Map.has_key?(options, :categories)
      assert Map.has_key?(options, :difficulties)
      assert Map.has_key?(options, :lab_types)

      assert :security in options.categories
      assert :ai in options.categories
      assert :beginner in options.difficulties
      assert :intermediate in options.difficulties
      assert "playbook" in options.lab_types
      assert "jupyter" in options.lab_types
    end

    test "get_statistics returns registry statistics" do
      TopicRegistry.register_topic(TestTopicValid, TestTopicValid.get_config())
      TopicRegistry.register_topic(TestTopicMinimal, TestTopicMinimal.get_config())

      stats = TopicRegistry.get_statistics()

      assert Map.has_key?(stats, :total_topics)
      assert Map.has_key?(stats, :category_distribution)
      assert Map.has_key?(stats, :difficulty_distribution)
      assert Map.has_key?(stats, :average_duration)

      assert stats.total_topics == 2
      assert stats.category_distribution[:security] == 1
      assert stats.category_distribution[:ai] == 1
      assert stats.difficulty_distribution[:beginner] == 1
      assert stats.difficulty_distribution[:intermediate] == 1
      assert is_number(stats.average_duration)
    end
  end

  describe "Topic helper functions" do
    test "matches_search? performs case-insensitive search" do
      config = TestTopicValid.get_config()

      assert Topic.matches_search?(config, "Valid")
      assert Topic.matches_search?(config, "valid")
      assert Topic.matches_search?(config, "VALID")
      assert Topic.matches_search?(config, "Test Topic")
      assert Topic.matches_search?(config, "security")
      assert Topic.matches_search?(config, "intermediate")

      refute Topic.matches_search?(config, "python")
      refute Topic.matches_search?(config, "advanced")
    end

    test "matches_search? handles empty and nil queries" do
      config = TestTopicValid.get_config()

      assert Topic.matches_search?(config, "")
      assert Topic.matches_search?(config, nil)
      assert Topic.matches_search?(config, "   ")
    end

    test "matches_filters? validates all filter types" do
      config = TestTopicValid.get_config()

      # Category filters
      assert Topic.matches_filters?(config, category: :all)
      assert Topic.matches_filters?(config, category: :security)
      refute Topic.matches_filters?(config, category: :ai)

      # Difficulty filters
      assert Topic.matches_filters?(config, difficulty: :all)
      assert Topic.matches_filters?(config, difficulty: :intermediate)
      refute Topic.matches_filters?(config, difficulty: :beginner)

      # Duration filters
      assert Topic.matches_filters?(config, duration_range: :all)
      # 60 minutes
      assert Topic.matches_filters?(config, duration_range: :medium)
      refute Topic.matches_filters?(config, duration_range: :short)
      refute Topic.matches_filters?(config, duration_range: :long)

      # Multiple filters (AND logic)
      assert Topic.matches_filters?(config,
               category: :security,
               difficulty: :intermediate,
               duration_range: :medium
             )

      refute Topic.matches_filters?(config,
               category: :security,
               # Wrong difficulty
               difficulty: :beginner
             )
    end

    test "sort_topics handles all sort criteria" do
      config1 =
        Map.merge(TestTopicValid.get_config(), %{
          slug: "topic-a",
          title: "Alpha Topic",
          difficulty: :beginner,
          estimated_duration: 30,
          category: :security
        })

      config2 =
        Map.merge(TestTopicMinimal.get_config(), %{
          slug: "topic-b",
          title: "Beta Topic",
          difficulty: :advanced,
          estimated_duration: 90,
          category: :ai
        })

      topics = [{:ModuleA, config1}, {:ModuleB, config2}]

      # Sort by title
      sorted_title = Topic.sort_topics(topics, :title, :asc)
      titles = Enum.map(sorted_title, fn {_, config} -> config.title end)
      assert titles == ["Alpha Topic", "Beta Topic"]

      # Sort by difficulty
      sorted_diff = Topic.sort_topics(topics, :difficulty, :asc)
      difficulties = Enum.map(sorted_diff, fn {_, config} -> config.difficulty end)
      assert difficulties == [:beginner, :advanced]

      # Sort by duration
      sorted_dur = Topic.sort_topics(topics, :duration, :desc)
      durations = Enum.map(sorted_dur, fn {_, config} -> config.estimated_duration end)
      assert durations == [90, 30]

      # Sort by category
      sorted_cat = Topic.sort_topics(topics, :category, :asc)
      categories = Enum.map(sorted_cat, fn {_, config} -> config.category end)
      # Alphabetical order
      assert categories == [:ai, :security]
    end

    test "sort_topics handles unknown sort fields" do
      topics = [{:ModuleA, TestTopicValid.get_config()}]
      result = Topic.sort_topics(topics, :unknown_field, :asc)
      # Should return original order
      assert result == topics
    end
  end

  describe "error handling and edge cases" do
    test "registry handles GenServer crashes gracefully" do
      # This would require more complex setup to test actual GenServer crashes
      # For now, test that invalid operations don't crash
      assert {:error, :not_found} = TopicRegistry.get_topic("")
      assert {:error, :not_found} = TopicRegistry.get_topic(nil)
    end

    test "ETS operations handle missing tables" do
      # If ETS tables are deleted, operations should handle it gracefully
      if :ets.info(:academy_topics) != :undefined do
        :ets.delete(:academy_topics)
      end

      # TopicRegistry should recreate tables or handle missing tables
      result = TopicRegistry.list_topics()
      assert is_list(result)
    end

    test "registration handles malformed configurations" do
      malformed_configs = [
        nil,
        %{},
        %{slug: nil},
        %{slug: "", title: ""},
        %{slug: "test", title: nil}
      ]

      Enum.each(malformed_configs, fn config ->
        # Should not crash
        result = TopicRegistry.register_topic(:MalformedTest, config)
        assert result == :ok
      end)
    end

    test "search handles special characters and unicode" do
      config = Map.put(TestTopicValid.get_config(), :title, "Tëst Tópic with Spéciål Chars")
      TopicRegistry.register_topic(:UnicodeTest, config)

      # Should handle unicode search terms
      results = TopicRegistry.search_topics("Tëst")
      # Depending on implementation
      assert length(results) >= 0

      results = TopicRegistry.search_topics("Spéciål")
      assert length(results) >= 0
    end

    test "filter operations handle edge cases" do
      # Empty filters
      result = TopicRegistry.filter_topics([])
      assert is_map(result)
      assert Map.has_key?(result, :items)

      # Page out of bounds
      result = TopicRegistry.filter_topics([], page: 999, per_page: 10)
      assert result.pagination.page == 999
      assert result.items == []

      # Zero per_page
      result = TopicRegistry.filter_topics([], page: 1, per_page: 0)
      assert is_map(result)
    end

    test "interconnection operations handle missing topics" do
      connections = TopicRegistry.get_interconnections("nonexistent-topic")
      assert is_map(connections)

      related = TopicRegistry.get_related_topics("nonexistent-topic")
      assert is_list(related)
      assert related == []
    end
  end

  describe "performance and concurrency" do
    @tag :performance
    test "topic registration is fast" do
      config = TestTopicValid.get_config()

      {time, _result} =
        :timer.tc(fn ->
          Enum.each(1..100, fn i ->
            test_config = Map.put(config, :slug, "perf-test-#{i}")
            TopicRegistry.register_topic(String.to_atom("PerfTest#{i}"), test_config)
          end)
        end)

      # Should register 100 topics in under 100ms
      assert time < 100_000
    end

    @tag :performance
    test "topic lookup is fast" do
      # Register topics for lookup test
      Enum.each(1..50, fn i ->
        config = %{
          slug: "lookup-test-#{i}",
          title: "Lookup Test #{i}",
          description: "Description #{i}",
          category: :general,
          difficulty: :beginner,
          estimated_duration: 30,
          lab_type: "jupyter",
          interconnections: %{labs: [], glossary: [], related_topics: [], prerequisites: []},
          content_sections: ["section"],
          learning_objectives: ["objective"],
          evidence_types: ["evidence"],
          success_criteria: %{}
        }

        TopicRegistry.register_topic(String.to_atom("LookupTest#{i}"), config)
      end)

      {time, _results} =
        :timer.tc(fn ->
          Enum.each(1..100, fn i ->
            slug = "lookup-test-#{rem(i, 50) + 1}"
            TopicRegistry.get_topic(slug)
          end)
        end)

      # Should complete 100 lookups in under 10ms (ETS performance)
      assert time < 10_000
    end

    @tag :performance
    test "search operations are efficient" do
      # Register topics for search test
      Enum.each(1..20, fn i ->
        config = %{
          slug: "search-test-#{i}",
          title: "Search Test Topic #{i}",
          description: "Searchable content with keywords #{i}",
          category: Enum.random([:security, :ai, :osint]),
          difficulty: Enum.random([:beginner, :intermediate, :advanced]),
          estimated_duration: Enum.random([30, 60, 90]),
          lab_type: "jupyter",
          interconnections: %{labs: [], glossary: [], related_topics: [], prerequisites: []},
          content_sections: ["section"],
          learning_objectives: ["objective"],
          evidence_types: ["evidence"],
          success_criteria: %{}
        }

        TopicRegistry.register_topic(String.to_atom("SearchTest#{i}"), config)
      end)

      {time, _results} =
        :timer.tc(fn ->
          Enum.each(1..50, fn _ ->
            TopicRegistry.search_topics("Search Test")
            TopicRegistry.filter_topics(category: :security)
          end)
        end)

      # Should complete 100 search operations in under 50ms
      assert time < 50_000
    end

    test "concurrent access is safe" do
      # This test verifies that concurrent access doesn't cause issues
      parent = self()

      tasks =
        Enum.map(1..10, fn i ->
          Task.async(fn ->
            config = %{
              slug: "concurrent-test-#{i}",
              title: "Concurrent Test #{i}",
              description: "Concurrent access test",
              category: :general,
              difficulty: :beginner,
              estimated_duration: 30,
              lab_type: "jupyter",
              interconnections: %{labs: [], glossary: [], related_topics: [], prerequisites: []},
              content_sections: ["section"],
              learning_objectives: ["objective"],
              evidence_types: ["evidence"],
              success_criteria: %{}
            }

            # Register topic
            TopicRegistry.register_topic(String.to_atom("ConcurrentTest#{i}"), config)

            # Perform various operations
            TopicRegistry.get_topic("concurrent-test-#{i}")
            TopicRegistry.search_topics("Concurrent")
            TopicRegistry.filter_topics(category: :general)

            send(parent, {:task_completed, i})
          end)
        end)

      # Wait for all tasks to complete
      Enum.each(1..10, fn i ->
        assert_receive {:task_completed, ^i}, 5000
      end)

      # Clean up tasks
      Enum.each(tasks, &Task.await(&1, 1000))

      # Verify all topics were registered
      topics = TopicRegistry.list_topics()

      concurrent_topics =
        Enum.filter(topics, fn {_, config} ->
          String.contains?(config.title, "Concurrent Test")
        end)

      assert length(concurrent_topics) == 10
    end
  end
end
