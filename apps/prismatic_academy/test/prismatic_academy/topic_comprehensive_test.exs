defmodule PrismaticAcademy.TopicComprehensiveTest do
  @moduledoc """
  Comprehensive test suite for PrismaticAcademy.Topic behaviour and metaprogramming.

  Tests compile-time behavior verification, macro expansion, configuration validation,
  and the complete topic registration lifecycle.
  """

  # Compile-time tests need sequential execution
  use ExUnit.Case, async: false
  use ExUnitProperties

  alias PrismaticAcademy.Topic

  # Test Topic Modules for macro testing

  defmodule TestValidTopic do
    use PrismaticAcademy.Topic

    @topic_config %{
      slug: "test-valid-topic",
      title: "Test Valid Topic",
      description: "A valid test topic for testing purposes",
      category: :osint,
      difficulty: :intermediate,
      estimated_duration: 45,
      lab_type: "playbook",
      interconnections: %{
        labs: ["test-lab-1"],
        glossary: ["test-term-1"],
        related_topics: ["related-topic-1"],
        prerequisites: []
      },
      content_sections: ["introduction", "main_content"],
      learning_objectives: ["Learn testing"],
      evidence_types: ["test_evidence"],
      success_criteria: %{test_completion: true}
    }

    register_topic(@topic_config)

    @impl true
    def get_content do
      %{
        introduction: %{
          title: "Test Introduction",
          content: "Test content for introduction"
        }
      }
    end

    @impl true
    def get_exercises do
      [
        %{
          id: "test-exercise-1",
          title: "Test Exercise",
          description: "A test exercise",
          type: "hands_on"
        }
      ]
    end
  end

  defmodule TestMinimalTopic do
    use PrismaticAcademy.Topic

    @topic_config %{
      slug: "test-minimal-topic",
      title: "Test Minimal Topic",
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

    register_topic(@topic_config)

    @impl true
    def get_content, do: %{}
  end

  # Invalid topic for testing validation
  defmodule TestInvalidTopic do
    use PrismaticAcademy.Topic

    @topic_config %{
      # Missing required fields
      title: "Invalid Topic"
    }

    # Note: Not calling register_topic to test validation
  end

  describe "Topic behaviour" do
    test "defines required callbacks" do
      callbacks = PrismaticAcademy.Topic.behaviour_info(:callbacks)

      expected_callbacks = [
        get_config: 0,
        get_content: 0,
        get_exercises: 0,
        get_interactive_components: 0,
        get_assessments: 0
      ]

      for callback <- expected_callbacks do
        assert callback in callbacks
      end
    end

    test "provides default implementations" do
      # TestMinimalTopic only implements get_content/0
      # Other callbacks should use defaults from __using__ macro

      assert TestMinimalTopic.get_exercises() == []
      assert TestMinimalTopic.get_interactive_components() == %{}
      assert TestMinimalTopic.get_assessments() == []
    end

    test "allows overriding default implementations" do
      # TestValidTopic overrides get_exercises/0
      exercises = TestValidTopic.get_exercises()

      assert is_list(exercises)
      assert length(exercises) == 1
      assert List.first(exercises).id == "test-exercise-1"
    end
  end

  describe "register_topic macro" do
    test "generates get_config/0 function" do
      config = TestValidTopic.get_config()

      assert is_map(config)
      assert config.slug == "test-valid-topic"
      assert config.title == "Test Valid Topic"
      assert config.category == :osint
      assert config.difficulty == :intermediate
    end

    test "preserves all configuration fields" do
      config = TestValidTopic.get_config()

      required_fields = [
        :slug,
        :title,
        :description,
        :category,
        :difficulty,
        :estimated_duration,
        :lab_type,
        :interconnections,
        :content_sections,
        :learning_objectives,
        :evidence_types,
        :success_criteria
      ]

      for field <- required_fields do
        assert Map.has_key?(config, field), "Missing field: #{field}"
      end
    end

    test "handles minimal configuration" do
      config = TestMinimalTopic.get_config()

      assert config.slug == "test-minimal-topic"
      assert config.category == :security
      assert config.difficulty == :beginner

      assert config.interconnections == %{
               labs: [],
               glossary: [],
               related_topics: [],
               prerequisites: []
             }
    end

    test "configuration is immutable" do
      original_config = TestValidTopic.get_config()

      # Attempt to modify should not affect the stored config
      modified = Map.put(original_config, :title, "Modified Title")

      # Original should remain unchanged
      assert TestValidTopic.get_config().title == "Test Valid Topic"
      assert modified.title == "Modified Title"
    end
  end

  describe "configuration validation" do
    test "validates complete valid configuration" do
      valid_config = %{
        slug: "test-slug",
        title: "Test Title",
        description: "Test description",
        category: :osint,
        difficulty: :intermediate,
        estimated_duration: 60,
        lab_type: "playbook"
      }

      assert Topic.validate_config(valid_config) == :ok
    end

    test "identifies missing required keys" do
      invalid_config = %{
        slug: "test-slug",
        title: "Test Title"
        # Missing description, category, difficulty
      }

      assert {:error, {:missing_keys, missing_keys}} = Topic.validate_config(invalid_config)
      assert :description in missing_keys
      assert :category in missing_keys
      assert :difficulty in missing_keys
    end

    test "rejects configuration without slug" do
      config_without_slug = %{
        title: "Test Title",
        description: "Test description",
        category: :osint,
        difficulty: :beginner
      }

      assert {:error, {:missing_keys, missing_keys}} = Topic.validate_config(config_without_slug)
      assert :slug in missing_keys
    end

    test "rejects non-map configurations" do
      assert {:error, :invalid_config} = Topic.validate_config("not a map")
      assert {:error, :invalid_config} = Topic.validate_config([:not, :a, :map])
      assert {:error, :invalid_config} = Topic.validate_config(nil)
    end

    property "validation handles any map structure" do
      check all(config <- map_of(atom(:alphanumeric), term())) do
        case Topic.validate_config(config) do
          :ok ->
            # Should have all required keys
            required_keys = [:slug, :title, :description, :category, :difficulty]
            assert Enum.all?(required_keys, &Map.has_key?(config, &1))

          {:error, {:missing_keys, _missing}} ->
            # Expected for incomplete configs
            true

          {:error, :invalid_config} ->
            # Should not happen with map input
            flunk("validate_config returned invalid_config for map: #{inspect(config)}")
        end
      end
    end
  end

  describe "search and filtering helpers" do
    test "matches_search? finds topic by title" do
      config = TestValidTopic.get_config()

      assert Topic.matches_search?(config, "Test Valid")
      assert Topic.matches_search?(config, "valid")
      # Case insensitive
      assert Topic.matches_search?(config, "VALID")
      refute Topic.matches_search?(config, "nonexistent")
    end

    test "matches_search? finds topic by description" do
      config = TestValidTopic.get_config()

      assert Topic.matches_search?(config, "test topic")
      assert Topic.matches_search?(config, "testing purposes")
      refute Topic.matches_search?(config, "completely different")
    end

    test "matches_search? finds topic by category and difficulty" do
      config = TestValidTopic.get_config()

      assert Topic.matches_search?(config, "osint")
      assert Topic.matches_search?(config, "intermediate")
      # Case insensitive
      assert Topic.matches_search?(config, "OSINT")
    end

    test "matches_search? handles empty query" do
      config = TestValidTopic.get_config()

      assert Topic.matches_search?(config, "")
      assert Topic.matches_search?(config, nil)
    end

    property "search is always case insensitive" do
      config = TestValidTopic.get_config()

      check all(query <- string(:alphanumeric, min_length: 1, max_length: 20)) do
        result_lower = Topic.matches_search?(config, String.downcase(query))
        result_upper = Topic.matches_search?(config, String.upcase(query))

        assert result_lower == result_upper
      end
    end
  end

  describe "filtering helpers" do
    test "matches_filters? with category filter" do
      # category: :osint
      osint_config = TestValidTopic.get_config()
      # category: :security
      security_config = TestMinimalTopic.get_config()

      assert Topic.matches_filters?(osint_config, category: :osint)
      refute Topic.matches_filters?(osint_config, category: :security)
      assert Topic.matches_filters?(security_config, category: :security)
      refute Topic.matches_filters?(security_config, category: :osint)
    end

    test "matches_filters? with difficulty filter" do
      # difficulty: :intermediate
      intermediate_config = TestValidTopic.get_config()
      # difficulty: :beginner
      beginner_config = TestMinimalTopic.get_config()

      assert Topic.matches_filters?(intermediate_config, difficulty: :intermediate)
      refute Topic.matches_filters?(intermediate_config, difficulty: :beginner)
      assert Topic.matches_filters?(beginner_config, difficulty: :beginner)
    end

    test "matches_filters? with duration range filters" do
      # 45 minutes
      config_45min = TestValidTopic.get_config()
      # 30 minutes
      config_30min = TestMinimalTopic.get_config()

      # Short: < 60 minutes
      assert Topic.matches_filters?(config_45min, duration_range: :short)
      assert Topic.matches_filters?(config_30min, duration_range: :short)

      # Medium: 60-120 minutes
      refute Topic.matches_filters?(config_45min, duration_range: :medium)
      refute Topic.matches_filters?(config_30min, duration_range: :medium)

      # Long: > 120 minutes
      refute Topic.matches_filters?(config_45min, duration_range: :long)
      refute Topic.matches_filters?(config_30min, duration_range: :long)
    end

    test "matches_filters? with :all values" do
      config = TestValidTopic.get_config()

      assert Topic.matches_filters?(config, category: :all)
      assert Topic.matches_filters?(config, difficulty: :all)
      assert Topic.matches_filters?(config, duration_range: :all)
    end

    test "matches_filters? with multiple filters" do
      config = TestValidTopic.get_config()

      # All matching filters
      filters = [category: :osint, difficulty: :intermediate, duration_range: :short]
      assert Topic.matches_filters?(config, filters)

      # One non-matching filter
      # Wrong difficulty
      filters = [category: :osint, difficulty: :beginner]
      refute Topic.matches_filters?(config, filters)
    end

    test "matches_filters? with empty filters" do
      config = TestValidTopic.get_config()

      assert Topic.matches_filters?(config, [])
    end

    property "unknown filters are ignored" do
      config = TestValidTopic.get_config()

      check all(
              unknown_key <- atom(:alphanumeric),
              unknown_value <- term()
            ) do
        # Unknown filters should not cause the function to fail
        result = Topic.matches_filters?(config, [{unknown_key, unknown_value}])
        assert is_boolean(result)
      end
    end
  end

  describe "sorting helpers" do
    setup do
      topic_configs = [
        %{
          slug: "a-topic",
          title: "Alpha Topic",
          difficulty: :beginner,
          estimated_duration: 30,
          category: :osint
        },
        %{
          slug: "z-topic",
          title: "Zeta Topic",
          difficulty: :advanced,
          estimated_duration: 120,
          category: :security
        },
        %{
          slug: "m-topic",
          title: "Middle Topic",
          difficulty: :intermediate,
          estimated_duration: 60,
          category: :ai
        }
      ]

      topics = Enum.map(topic_configs, fn config -> {:module_name, config} end)

      {:ok, topics: topics}
    end

    test "sort_topics by title ascending", %{topics: topics} do
      sorted = Topic.sort_topics(topics, :title, :asc)
      titles = Enum.map(sorted, fn {_module, config} -> config.title end)

      assert titles == ["Alpha Topic", "Middle Topic", "Zeta Topic"]
    end

    test "sort_topics by title descending", %{topics: topics} do
      sorted = Topic.sort_topics(topics, :title, :desc)
      titles = Enum.map(sorted, fn {_module, config} -> config.title end)

      assert titles == ["Zeta Topic", "Middle Topic", "Alpha Topic"]
    end

    test "sort_topics by difficulty ascending", %{topics: topics} do
      sorted = Topic.sort_topics(topics, :difficulty, :asc)
      difficulties = Enum.map(sorted, fn {_module, config} -> config.difficulty end)

      assert difficulties == [:beginner, :intermediate, :advanced]
    end

    test "sort_topics by difficulty descending", %{topics: topics} do
      sorted = Topic.sort_topics(topics, :difficulty, :desc)
      difficulties = Enum.map(sorted, fn {_module, config} -> config.difficulty end)

      assert difficulties == [:advanced, :intermediate, :beginner]
    end

    test "sort_topics by duration ascending", %{topics: topics} do
      sorted = Topic.sort_topics(topics, :duration, :asc)
      durations = Enum.map(sorted, fn {_module, config} -> config.estimated_duration end)

      assert durations == [30, 60, 120]
    end

    test "sort_topics by duration descending", %{topics: topics} do
      sorted = Topic.sort_topics(topics, :duration, :desc)
      durations = Enum.map(sorted, fn {_module, config} -> config.estimated_duration end)

      assert durations == [120, 60, 30]
    end

    test "sort_topics by category ascending", %{topics: topics} do
      sorted = Topic.sort_topics(topics, :category, :asc)
      categories = Enum.map(sorted, fn {_module, config} -> Atom.to_string(config.category) end)

      # Should be sorted alphabetically: "ai", "osint", "security"
      assert categories == ["ai", "osint", "security"]
    end

    test "sort_topics with unknown sort_by returns original order", %{topics: topics} do
      sorted = Topic.sort_topics(topics, :unknown_field, :asc)
      assert sorted == topics
    end

    test "sort_topics with default sort_order", %{topics: topics} do
      # Default should be ascending
      sorted_default = Topic.sort_topics(topics, :title, nil)
      sorted_asc = Topic.sort_topics(topics, :title, :asc)

      assert sorted_default == sorted_asc
    end
  end

  describe "content structure" do
    test "get_content returns structured content" do
      content = TestValidTopic.get_content()

      assert is_map(content)
      assert Map.has_key?(content, :introduction)

      intro = content.introduction
      assert is_map(intro)
      assert Map.has_key?(intro, :title)
      assert Map.has_key?(intro, :content)
      assert is_binary(intro.title)
      assert is_binary(intro.content)
    end

    test "content sections match configuration" do
      config = TestValidTopic.get_config()
      content = TestValidTopic.get_content()

      # Content should have sections matching the configuration
      assert :introduction in config.content_sections
      assert Map.has_key?(content, :introduction)
    end
  end

  describe "exercise structure" do
    test "get_exercises returns valid exercise list" do
      exercises = TestValidTopic.get_exercises()

      assert is_list(exercises)

      for exercise <- exercises do
        assert Map.has_key?(exercise, :id)
        assert Map.has_key?(exercise, :title)
        assert Map.has_key?(exercise, :description)
        assert Map.has_key?(exercise, :type)

        assert is_binary(exercise.id)
        assert is_binary(exercise.title)
        assert is_binary(exercise.description)
        assert is_binary(exercise.type)
      end
    end

    test "exercise IDs are unique within topic" do
      exercises = TestValidTopic.get_exercises()
      ids = Enum.map(exercises, & &1.id)

      assert length(ids) == length(Enum.uniq(ids))
    end
  end

  describe "interconnections structure" do
    test "interconnections have correct structure" do
      config = TestValidTopic.get_config()
      interconnections = config.interconnections

      assert is_map(interconnections)

      required_keys = [:labs, :glossary, :related_topics, :prerequisites]

      for key <- required_keys do
        assert Map.has_key?(interconnections, key)
        assert is_list(interconnections[key])
      end
    end

    test "interconnection items are strings" do
      config = TestValidTopic.get_config()
      interconnections = config.interconnections

      for {_type, items} <- interconnections do
        for item <- items do
          assert is_binary(item)
        end
      end
    end
  end

  describe "type definitions" do
    test "difficulty type accepts valid values" do
      valid_difficulties = [:beginner, :intermediate, :advanced]

      for difficulty <- valid_difficulties do
        config = %{
          slug: "test",
          title: "Test",
          description: "Test",
          category: :osint,
          difficulty: difficulty
        }

        assert Topic.validate_config(config) == :ok
      end
    end

    test "category type accepts valid values" do
      valid_categories = [:osint, :security, :engineering, :ai, :compliance, :formal_methods]

      for category <- valid_categories do
        config = %{
          slug: "test",
          title: "Test",
          description: "Test",
          category: category,
          difficulty: :beginner
        }

        assert Topic.validate_config(config) == :ok
      end
    end
  end

  describe "integration with existing topic modules" do
    test "can load real topic modules" do
      # Test that we can work with actual topic modules from the codebase
      module = PrismaticAcademy.Topics.SocialMediaOSINT

      # Should implement the Topic behaviour
      assert function_exported?(module, :get_config, 0)
      assert function_exported?(module, :get_content, 0)
      assert function_exported?(module, :get_exercises, 0)

      # Configuration should be valid
      config = module.get_config()
      assert Topic.validate_config(config) == :ok

      # Content should be structured
      content = module.get_content()
      assert is_map(content)

      # Exercises should be valid
      exercises = module.get_exercises()
      assert is_list(exercises)
    end
  end

  describe "compile-time behavior" do
    test "register_topic creates module attributes" do
      # Test that the macro creates the expected module attributes
      assert function_exported?(TestValidTopic, :get_config, 0)

      # The configuration should be compiled into the module
      config = TestValidTopic.get_config()
      assert config.slug == "test-valid-topic"
    end

    test "topic configuration is available at compile time" do
      # The @topic_config attribute should be set correctly
      config = TestValidTopic.get_config()

      # All fields should be preserved exactly as specified
      assert config.slug == "test-valid-topic"
      assert config.title == "Test Valid Topic"
      assert config.category == :osint
      assert config.difficulty == :intermediate
      assert config.estimated_duration == 45
      assert config.lab_type == "playbook"
    end

    test "multiple topics can coexist" do
      # Both test topics should work independently
      valid_config = TestValidTopic.get_config()
      minimal_config = TestMinimalTopic.get_config()

      assert valid_config.slug == "test-valid-topic"
      assert minimal_config.slug == "test-minimal-topic"
      assert valid_config.category != minimal_config.category
    end
  end

  describe "error conditions and edge cases" do
    test "handles malformed interconnections" do
      # Test with various interconnection structures
      configs_with_interconnections = [
        # Empty interconnections
        %{interconnections: %{}},
        # Missing some keys
        %{interconnections: %{labs: ["lab-1"]}},
        # Nil values
        %{interconnections: %{labs: nil, glossary: [], related_topics: [], prerequisites: []}}
      ]

      for interconnections <- configs_with_interconnections do
        config =
          Map.merge(
            %{
              slug: "test",
              title: "Test",
              description: "Test",
              category: :osint,
              difficulty: :beginner
            },
            interconnections
          )

        # Should handle gracefully (validation focuses on core required fields)
        result = Topic.validate_config(config)
        assert match?(:ok, result) or match?({:error, _}, result)
      end
    end

    test "handles unicode in topic fields" do
      unicode_config = %{
        slug: "unicode-tëst-💯",
        title: "Tëst Ünīcōde Tōpic 🚀",
        description: "Test with ñ, é, 中文, and emoji 💡",
        category: :osint,
        difficulty: :beginner
      }

      assert Topic.validate_config(unicode_config) == :ok

      # Search should handle unicode
      assert Topic.matches_search?(unicode_config, "Tëst")
      assert Topic.matches_search?(unicode_config, "emoji")
      assert Topic.matches_search?(unicode_config, "中文")
    end

    test "search handles special characters and regex" do
      config = TestValidTopic.get_config()

      # Special regex characters should be treated literally
      special_queries = ["test[topic]", "test(valid)", "test.topic", "test*topic"]

      for query <- special_queries do
        # Should not crash, should handle as literal strings
        result = Topic.matches_search?(config, query)
        assert is_boolean(result)
      end
    end
  end

  describe "performance characteristics" do
    @tag :performance
    test "matches_search? is efficient with long content" do
      long_config = %{
        slug: "long-test",
        title: "Test Topic",
        description: String.duplicate("Very long description with many words. ", 1000),
        category: :osint,
        difficulty: :beginner
      }

      # Should complete quickly even with long content
      {time_microseconds, result} =
        :timer.tc(fn ->
          Topic.matches_search?(long_config, "description")
        end)

      assert result == true
      # Should complete in under 10ms
      assert time_microseconds < 10_000
    end

    @tag :performance
    test "sort_topics scales with topic count" do
      # Create many topics for sorting test
      many_topics =
        for i <- 1..1000 do
          config = %{
            slug: "topic-#{i}",
            # Random titles for sorting
            title: "Topic #{:rand.uniform(1000)}",
            difficulty: Enum.random([:beginner, :intermediate, :advanced]),
            estimated_duration: :rand.uniform(180),
            category: Enum.random([:osint, :security, :ai])
          }

          {:module_name, config}
        end

      # Sorting should complete quickly
      {time_microseconds, _result} =
        :timer.tc(fn ->
          Topic.sort_topics(many_topics, :title, :asc)
        end)

      # Should complete in under 50ms for 1000 topics
      assert time_microseconds < 50_000
    end
  end
end
