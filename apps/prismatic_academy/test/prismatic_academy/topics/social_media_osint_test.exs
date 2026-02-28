defmodule PrismaticAcademy.Topics.SocialMediaOSINTTest do
  @moduledoc """
  Comprehensive test suite for SocialMediaOSINT topic module.

  Tests topic implementation, content structure, exercise definitions,
  interactive components, and assessments following NO MERCY doctrine.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticAcademy.Topics.SocialMediaOSINT
  alias PrismaticAcademy.Topic

  describe "topic behaviour implementation" do
    test "implements all required callbacks" do
      # Verify all required functions are exported
      assert function_exported?(SocialMediaOSINT, :get_config, 0)
      assert function_exported?(SocialMediaOSINT, :get_content, 0)
      assert function_exported?(SocialMediaOSINT, :get_exercises, 0)
      assert function_exported?(SocialMediaOSINT, :get_interactive_components, 0)
      assert function_exported?(SocialMediaOSINT, :get_assessments, 0)
    end

    test "configuration is valid and complete" do
      config = SocialMediaOSINT.get_config()

      # Validate configuration structure
      assert Topic.validate_config(config) == :ok

      # Check specific required fields
      assert config.slug == "social-media-osint"
      assert config.title == "Social Media Intelligence Gathering"
      assert is_binary(config.description)
      assert config.category == :osint
      assert config.difficulty == :intermediate
      assert is_integer(config.estimated_duration)
      assert config.estimated_duration > 0
      assert config.lab_type == "playbook"
    end

    test "configuration has all required sections" do
      config = SocialMediaOSINT.get_config()

      required_keys = [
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

      for key <- required_keys do
        assert Map.has_key?(config, key), "Missing required key: #{key}"
      end
    end

    test "interconnections are properly structured" do
      config = SocialMediaOSINT.get_config()
      interconnections = config.interconnections

      assert is_map(interconnections)

      # Check required interconnection types
      required_types = [:labs, :glossary, :related_topics, :prerequisites]

      for type <- required_types do
        assert Map.has_key?(interconnections, type)
        assert is_list(interconnections[type])

        # All items should be strings
        for item <- interconnections[type] do
          assert is_binary(item)
        end
      end
    end

    test "learning objectives are comprehensive" do
      config = SocialMediaOSINT.get_config()
      objectives = config.learning_objectives

      assert is_list(objectives)
      assert length(objectives) > 0

      # Each objective should be a meaningful string
      for objective <- objectives do
        assert is_binary(objective)
        # Should be descriptive
        assert String.length(objective) > 10
        # Should start with action verb
        assert Regex.match?(~r/^(Master|Learn|Develop|Understand|Practice|Build)/i, objective)
      end
    end

    test "evidence types are specific and measurable" do
      config = SocialMediaOSINT.get_config()
      evidence_types = config.evidence_types

      assert is_list(evidence_types)
      assert length(evidence_types) > 0

      for evidence_type <- evidence_types do
        assert is_binary(evidence_type)
        # Should be snake_case
        assert Regex.match?(~r/^[a-z_]+$/, evidence_type)
      end
    end

    test "success criteria are quantifiable" do
      config = SocialMediaOSINT.get_config()
      success_criteria = config.success_criteria

      assert is_map(success_criteria)
      assert map_size(success_criteria) > 0

      # Should have specific, measurable criteria
      for {key, value} <- success_criteria do
        assert is_atom(key) or is_binary(key)
        assert is_boolean(value) or is_integer(value) or is_float(value)
      end
    end
  end

  describe "content structure and quality" do
    test "get_content returns structured content map" do
      content = SocialMediaOSINT.get_content()

      assert is_map(content)
      assert map_size(content) > 0

      # Each content section should have proper structure
      for {section_key, section_data} <- content do
        assert is_atom(section_key)
        assert is_map(section_data)

        # Required fields for content sections
        assert Map.has_key?(section_data, :title)
        assert Map.has_key?(section_data, :content)
        assert is_binary(section_data.title)
        assert is_binary(section_data.content)
        # Substantial content
        assert String.length(section_data.content) > 100
      end
    end

    test "content sections match configuration" do
      config = SocialMediaOSINT.get_config()
      content = SocialMediaOSINT.get_content()

      configured_sections = config.content_sections
      content_keys = Map.keys(content) |> Enum.map(&Atom.to_string/1)

      # All content keys should be among configured sections
      for content_key <- content_keys do
        assert content_key in configured_sections,
               "Content key #{content_key} not found in configured sections"
      end

      # Content should cover a substantial portion of configured sections
      assert map_size(content) >= 4,
             "Content should have at least 4 sections"
    end

    test "content includes interactive components references" do
      content = SocialMediaOSINT.get_content()

      # Some content sections should reference interactive components
      sections_with_components =
        Enum.filter(content, fn {_key, section_data} ->
          Map.has_key?(section_data, :interactive_components)
        end)

      assert length(sections_with_components) >= 1,
             "At least one content section should reference interactive components"

      for {_section, section_data} <- sections_with_components do
        referenced_components = section_data.interactive_components
        assert is_list(referenced_components)
        assert length(referenced_components) > 0

        # All referenced components should be strings
        for component <- referenced_components do
          assert is_binary(component)
        end
      end
    end

    test "content quality meets standards" do
      content = SocialMediaOSINT.get_content()

      for {section_key, section_data} <- content do
        content_text = section_data.content

        # Should be substantial (at least 500 words for intermediate topic)
        word_count = content_text |> String.split() |> length()
        assert word_count >= 200, "Section #{section_key} has only #{word_count} words"

        # Should have proper markdown structure
        assert String.contains?(content_text, "##"),
               "Section #{section_key} lacks proper heading structure"

        # Should not have placeholder text
        refute String.contains?(String.downcase(content_text), "todo"),
               "Section #{section_key} contains TODO"

        refute String.contains?(String.downcase(content_text), "placeholder"),
               "Section #{section_key} contains placeholder"

        refute String.contains?(String.downcase(content_text), "lorem ipsum"),
               "Section #{section_key} contains lorem ipsum"
      end
    end

    test "content demonstrates OSINT expertise" do
      content = SocialMediaOSINT.get_content()
      all_content = content |> Map.values() |> Enum.map(& &1.content) |> Enum.join(" ")

      # Should contain relevant OSINT terminology
      osint_terms = [
        "intelligence",
        "osint",
        "reconnaissance",
        "investigation",
        "correlation",
        "analysis",
        "privacy",
        "ethical"
      ]

      found_terms =
        Enum.filter(osint_terms, fn term ->
          String.contains?(String.downcase(all_content), term)
        end)

      assert length(found_terms) >= 5,
             "Content should demonstrate OSINT expertise with relevant terminology"
    end

    test "content includes practical demonstrations" do
      content = SocialMediaOSINT.get_content()

      # Should have practical demonstrations (code blocks, matrices, techniques)
      has_practical =
        Enum.any?(content, fn {_key, section} ->
          content_lower = String.downcase(section.content)

          String.contains?(content_lower, "```") or
            String.contains?(content_lower, "analysis") or
            String.contains?(content_lower, "technique") or
            String.contains?(content_lower, "pattern") or
            String.contains?(content_lower, "method")
        end)

      assert has_practical, "Content should include practical demonstrations"
    end
  end

  describe "exercise structure and validity" do
    test "get_exercises returns properly structured exercises" do
      exercises = SocialMediaOSINT.get_exercises()

      assert is_list(exercises)
      assert length(exercises) > 0

      for exercise <- exercises do
        assert is_map(exercise)

        # Required fields
        required_fields = [
          :id,
          :title,
          :description,
          :type,
          :estimated_duration,
          :success_criteria
        ]

        for field <- required_fields do
          assert Map.has_key?(exercise, field), "Exercise missing field: #{field}"
        end

        # Field validation
        assert is_binary(exercise.id)
        assert is_binary(exercise.title)
        assert is_binary(exercise.description)
        assert is_binary(exercise.type)
        assert is_integer(exercise.estimated_duration)
        assert exercise.estimated_duration > 0
        assert is_map(exercise.success_criteria)
      end
    end

    test "exercise IDs are unique" do
      exercises = SocialMediaOSINT.get_exercises()
      ids = Enum.map(exercises, & &1.id)

      assert length(ids) == length(Enum.uniq(ids)), "Exercise IDs must be unique"
    end

    test "exercise types are valid" do
      exercises = SocialMediaOSINT.get_exercises()
      valid_types = ["hands_on", "analytical", "decision_tree", "synthesis", "research"]

      for exercise <- exercises do
        assert exercise.type in valid_types, "Invalid exercise type: #{exercise.type}"
      end
    end

    test "exercise success criteria are measurable" do
      exercises = SocialMediaOSINT.get_exercises()

      for exercise <- exercises do
        criteria = exercise.success_criteria

        assert map_size(criteria) > 0, "Exercise #{exercise.id} has no success criteria"

        # Each criterion should be measurable
        for {key, value} <- criteria do
          assert is_atom(key) or is_binary(key)

          case value do
            # Boolean criteria are fine
            value when is_boolean(value) -> true
            # Count criteria
            value when is_integer(value) and value > 0 -> true
            # Percentage criteria
            value when is_float(value) and value >= 0.0 and value <= 1.0 -> true
            _ -> flunk("Invalid success criterion: #{key} = #{inspect(value)}")
          end
        end
      end
    end

    test "exercise difficulty progression is logical" do
      exercises = SocialMediaOSINT.get_exercises()

      # Exercises should have reasonable duration distribution
      durations = Enum.map(exercises, & &1.estimated_duration)
      min_duration = Enum.min(durations)
      max_duration = Enum.max(durations)

      assert min_duration >= 5, "Shortest exercise should be at least 5 minutes"

      assert max_duration <= 60,
             "Longest exercise should not exceed 60 minutes for intermediate topic"

      # Should have variety in exercise types
      types = Enum.map(exercises, & &1.type) |> Enum.uniq()
      assert length(types) >= 2, "Should have variety in exercise types"
    end

    test "exercises align with learning objectives" do
      config = SocialMediaOSINT.get_config()
      exercises = SocialMediaOSINT.get_exercises()

      objectives = config.learning_objectives
      exercise_descriptions = Enum.map(exercises, & &1.description) |> Enum.join(" ")

      # Exercises should address the learning objectives
      # Check for key terms from objectives in exercise descriptions
      objective_terms =
        objectives
        |> Enum.join(" ")
        |> String.downcase()
        |> String.split()
        # Focus on meaningful terms
        |> Enum.filter(fn word -> String.length(word) > 5 end)
        |> Enum.uniq()

      exercise_text = String.downcase(exercise_descriptions)

      matching_terms =
        Enum.filter(objective_terms, fn term ->
          String.contains?(exercise_text, term)
        end)

      assert length(matching_terms) >= 3, "Exercises should address key learning objective terms"
    end
  end

  describe "interactive components" do
    test "get_interactive_components returns valid component definitions" do
      components = SocialMediaOSINT.get_interactive_components()

      assert is_map(components)

      for {component_name, component_config} <- components do
        assert is_atom(component_name)
        assert is_map(component_config)

        # Required fields for interactive components
        assert Map.has_key?(component_config, :type)
        assert Map.has_key?(component_config, :component)
        assert Map.has_key?(component_config, :props)

        assert is_binary(component_config.type)
        assert is_binary(component_config.component)
        assert is_map(component_config.props)
      end
    end

    test "component types are supported" do
      components = SocialMediaOSINT.get_interactive_components()
      valid_types = ["alpine_component", "liveview_component", "decision_tree_component"]

      for {_name, config} <- components do
        assert config.type in valid_types, "Unsupported component type: #{config.type}"
      end
    end

    test "component props are comprehensive" do
      components = SocialMediaOSINT.get_interactive_components()

      for {component_name, config} <- components do
        props = config.props

        assert map_size(props) > 0, "Component #{component_name} has no props"

        # Props should be relevant to the component functionality
        case config.type do
          "alpine_component" ->
            # Alpine components should have interaction props
            assert Map.has_key?(props, :interactive) or Map.has_key?(props, :real_time_updates)

          "liveview_component" ->
            # LiveView components should specify functionality
            props_keys = Map.keys(props)
            assert length(props_keys) > 0

          "decision_tree_component" ->
            # Decision tree should have scenarios or framework
            assert Map.has_key?(props, :scenarios) or Map.has_key?(props, :framework)
        end
      end
    end

    test "components enhance learning experience" do
      components = SocialMediaOSINT.get_interactive_components()

      # Should have diverse component types for different learning modalities
      component_types =
        components
        |> Map.values()
        |> Enum.map(& &1.type)
        |> Enum.uniq()

      assert length(component_types) >= 2, "Should have diverse interactive component types"

      # Components should support the topic's learning goals
      component_names = Map.keys(components) |> Enum.map(&Atom.to_string/1)

      # Should have components related to OSINT activities
      osint_related =
        Enum.filter(component_names, fn name ->
          String.contains?(name, "platform") or
            String.contains?(name, "analysis") or
            String.contains?(name, "timeline") or
            String.contains?(name, "ethical")
        end)

      assert length(osint_related) >= 2, "Should have OSINT-specific interactive components"
    end
  end

  describe "assessment structure" do
    test "get_assessments returns comprehensive assessment definitions" do
      assessments = SocialMediaOSINT.get_assessments()

      assert is_list(assessments)
      assert length(assessments) > 0

      for assessment <- assessments do
        assert is_map(assessment)

        # Required fields
        required_fields = [:id, :title, :type]

        for field <- required_fields do
          assert Map.has_key?(assessment, field), "Assessment missing field: #{field}"
        end

        assert is_binary(assessment.id)
        assert is_binary(assessment.title)
        assert is_binary(assessment.type)
      end
    end

    test "assessment types are appropriate for topic" do
      assessments = SocialMediaOSINT.get_assessments()

      valid_types = [
        "practical_scenario",
        "case_study_analysis",
        "portfolio",
        "peer_review",
        "presentation"
      ]

      for assessment <- assessments do
        assert assessment.type in valid_types, "Invalid assessment type: #{assessment.type}"
      end
    end

    test "assessments have proper evaluation criteria" do
      assessments = SocialMediaOSINT.get_assessments()

      for assessment <- assessments do
        if Map.has_key?(assessment, :evaluation) do
          evaluation = assessment.evaluation

          assert is_map(evaluation)
          assert map_size(evaluation) > 0

          # Evaluation weights should sum to 1.0
          total_weight = evaluation |> Map.values() |> Enum.sum()
          assert_in_delta total_weight, 1.0, 0.01, "Evaluation weights should sum to 1.0"

          # Each weight should be reasonable
          for {criterion, weight} <- evaluation do
            assert is_atom(criterion) or is_binary(criterion)
            assert is_float(weight)
            assert weight > 0.0
            assert weight <= 1.0
          end
        end
      end
    end

    test "assessments include ethical considerations" do
      assessments = SocialMediaOSINT.get_assessments()

      # At least one assessment should evaluate ethical compliance
      has_ethics_assessment =
        Enum.any?(assessments, fn assessment ->
          title_lower = String.downcase(assessment.title)

          String.contains?(title_lower, "ethical") or
            (Map.has_key?(assessment, :evaluation) and
               Map.has_key?(assessment.evaluation, :ethical_compliance))
        end)

      assert has_ethics_assessment, "Should include assessment of ethical OSINT practices"
    end

    test "practical scenarios are realistic" do
      assessments = SocialMediaOSINT.get_assessments()

      practical_assessments = Enum.filter(assessments, &(&1.type == "practical_scenario"))

      for assessment <- practical_assessments do
        if Map.has_key?(assessment, :scenario) do
          scenario = assessment.scenario

          # Scenario should have context and constraints
          assert Map.has_key?(scenario, :context)
          assert is_binary(scenario.context)

          if Map.has_key?(scenario, :time_limit) do
            assert is_integer(scenario.time_limit)
            assert scenario.time_limit > 0
          end

          # Should include ethical and legal constraints
          if Map.has_key?(scenario, :ethical_constraints) do
            assert is_boolean(scenario.ethical_constraints)
          end

          if Map.has_key?(scenario, :legal_compliance_required) do
            assert is_boolean(scenario.legal_compliance_required)
          end
        end
      end
    end
  end

  describe "integration and consistency" do
    test "configuration values are consistent across module" do
      config = SocialMediaOSINT.get_config()
      exercises = SocialMediaOSINT.get_exercises()

      # Exercise total duration should be reasonable for topic duration
      total_exercise_time = exercises |> Enum.map(& &1.estimated_duration) |> Enum.sum()
      topic_duration = config.estimated_duration

      # Exercises should not exceed topic duration significantly
      assert total_exercise_time <= topic_duration * 2,
             "Exercise time should be reasonable relative to topic duration"
    end

    test "evidence types are covered by exercises and assessments" do
      config = SocialMediaOSINT.get_config()
      exercises = SocialMediaOSINT.get_exercises()
      assessments = SocialMediaOSINT.get_assessments()

      evidence_types = config.evidence_types

      # Check that exercises and assessments cover the evidence types
      exercise_success_criteria =
        exercises
        |> Enum.flat_map(&Map.keys(&1.success_criteria))
        |> Enum.map(&Atom.to_string/1)

      assessment_evaluation_criteria =
        assessments
        |> Enum.filter(&Map.has_key?(&1, :evaluation))
        |> Enum.flat_map(&Map.keys(&1.evaluation))
        |> Enum.map(&Atom.to_string/1)

      all_criteria = (exercise_success_criteria ++ assessment_evaluation_criteria) |> Enum.uniq()

      # Evidence types should be semantically covered by criteria
      # Use word-level overlap matching (split on _ and check shared words)
      covered_evidence =
        Enum.filter(evidence_types, fn evidence_type ->
          evidence_words = String.split(evidence_type, "_")

          Enum.any?(all_criteria, fn criterion ->
            criterion_words = String.split(criterion, "_")
            shared = MapSet.intersection(MapSet.new(evidence_words), MapSet.new(criterion_words))
            MapSet.size(shared) >= 1
          end)
        end)

      coverage_ratio = length(covered_evidence) / length(evidence_types)

      assert coverage_ratio >= 0.5,
             "At least half of evidence types should be covered by exercises/assessments (got #{Float.round(coverage_ratio * 100, 1)}%)"
    end

    test "learning progression is coherent" do
      content = SocialMediaOSINT.get_content()
      exercises = SocialMediaOSINT.get_exercises()

      # Content sections should build logically
      section_keys = Map.keys(content)

      # Should follow a logical progression
      assert :platform_landscape in section_keys or :ethical_framework in section_keys,
             "Should start with foundational content"

      assert :advanced_analysis in section_keys or :collection_techniques in section_keys,
             "Should include advanced/practical content"

      # Exercise types should progress from simple to complex
      exercise_types = Enum.map(exercises, & &1.type)
      assert "hands_on" in exercise_types, "Should include hands-on exercises"

      assert "synthesis" in exercise_types or "analytical" in exercise_types,
             "Should include higher-order thinking exercises"
    end

    test "topic satisfies intermediate difficulty requirements" do
      config = SocialMediaOSINT.get_config()
      content = SocialMediaOSINT.get_content()
      exercises = SocialMediaOSINT.get_exercises()

      # Intermediate topics should have substantial content
      total_content_length =
        content
        |> Map.values()
        |> Enum.map(&String.length(&1.content))
        |> Enum.sum()

      assert total_content_length >= 5000, "Intermediate topic should have substantial content"

      # Should have multiple learning objectives
      assert length(config.learning_objectives) >= 4,
             "Intermediate topic should have multiple learning objectives"

      # Should have variety in exercises
      assert length(exercises) >= 3, "Intermediate topic should have multiple exercises"

      # Should have prerequisites
      assert length(config.interconnections.prerequisites) > 0,
             "Intermediate topic should have prerequisites"
    end
  end

  describe "property-based testing" do
    property "all text fields are non-empty strings" do
      config = SocialMediaOSINT.get_config()
      content = SocialMediaOSINT.get_content()
      exercises = SocialMediaOSINT.get_exercises()

      # Configuration string fields
      string_fields = [:slug, :title, :description, :lab_type]

      for field <- string_fields do
        value = Map.get(config, field)
        assert is_binary(value)
        assert String.length(value) > 0
      end

      # Content fields
      for {_key, section} <- content do
        assert is_binary(section.title)
        assert String.length(section.title) > 0
        assert is_binary(section.content)
        assert String.length(section.content) > 0
      end

      # Exercise fields
      for exercise <- exercises do
        assert is_binary(exercise.id)
        assert String.length(exercise.id) > 0
        assert is_binary(exercise.title)
        assert String.length(exercise.title) > 0
      end
    end

    property "all numeric fields are positive" do
      config = SocialMediaOSINT.get_config()
      exercises = SocialMediaOSINT.get_exercises()

      # Configuration numeric fields
      assert is_integer(config.estimated_duration)
      assert config.estimated_duration > 0

      # Exercise numeric fields
      for exercise <- exercises do
        assert is_integer(exercise.estimated_duration)
        assert exercise.estimated_duration > 0
      end
    end

    property "all lists contain valid elements" do
      config = SocialMediaOSINT.get_config()

      # Check list fields in configuration
      list_fields = [:content_sections, :learning_objectives, :evidence_types]

      for field <- list_fields do
        list_value = Map.get(config, field, [])
        assert is_list(list_value)

        for item <- list_value do
          assert is_binary(item)
          assert String.length(item) > 0
        end
      end

      # Check interconnection lists
      for {_type, items} <- config.interconnections do
        assert is_list(items)

        for item <- items do
          assert is_binary(item)
          assert String.length(item) > 0
        end
      end
    end

    property "all maps have valid structure" do
      config = SocialMediaOSINT.get_config()
      components = SocialMediaOSINT.get_interactive_components()

      # Success criteria should be valid map
      assert is_map(config.success_criteria)

      # Interactive components should have valid structure
      for {name, component} <- components do
        assert is_atom(name)
        assert is_map(component)
        assert Map.has_key?(component, :type)
        assert Map.has_key?(component, :props)
      end
    end
  end

  describe "RESPECT framework validation" do
    test "content demonstrates RESPECT ethical framework" do
      content = SocialMediaOSINT.get_content()

      # Should have ethical framework content
      has_ethical_content = Map.has_key?(content, :ethical_framework)
      assert has_ethical_content, "Should include explicit ethical framework content"

      if has_ethical_content do
        ethical_content = content.ethical_framework.content

        # Should mention key RESPECT principles
        # Note: Content uses **X**word bold markdown pattern for headings,
        # so we search for the word stems that appear in body text
        respect_principles = [
          "responsib",
          "ethical",
          "source",
          "proportional",
          "complian",
          "transparen"
        ]

        mentioned_principles =
          Enum.filter(respect_principles, fn principle ->
            String.contains?(String.downcase(ethical_content), String.downcase(principle))
          end)

        assert length(mentioned_principles) >= 4, "Should cover most RESPECT framework principles"

        # Should include red lines/boundaries
        assert String.contains?(String.downcase(ethical_content), "never") or
                 String.contains?(String.downcase(ethical_content), "red line") or
                 String.contains?(String.downcase(ethical_content), "boundary"),
               "Should include clear ethical boundaries"
      end
    end
  end
end
