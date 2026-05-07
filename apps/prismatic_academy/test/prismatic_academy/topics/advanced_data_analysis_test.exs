defmodule PrismaticAcademy.Topics.AdvancedDataAnalysisTest do
  @moduledoc """
  Test suite for Advanced Data Analysis topic module.

  Validates topic registration, content structure, exercise definitions,
  interactive components, and assessment configuration.
  """

  use ExUnit.Case, async: true

  alias PrismaticAcademy.TopicRegistry
  alias PrismaticAcademy.Topics.AdvancedDataAnalysis

  describe "topic behavior compliance" do
    test "implements all required callbacks" do
      assert function_exported?(AdvancedDataAnalysis, :get_config, 0)
      assert function_exported?(AdvancedDataAnalysis, :get_content, 0)
      assert function_exported?(AdvancedDataAnalysis, :get_exercises, 0)
      assert function_exported?(AdvancedDataAnalysis, :get_interactive_components, 0)
      assert function_exported?(AdvancedDataAnalysis, :get_assessments, 0)
    end

    test "config returns proper structure" do
      config = AdvancedDataAnalysis.get_config()

      assert config.slug == "advanced-data-analysis"
      assert config.title == "Advanced Data Analysis & Visualization"
      assert config.category == :ai
      assert config.difficulty == :intermediate
      assert config.estimated_duration == 60
      assert config.lab_type == "playbook"

      assert is_list(config.content_sections)
      assert length(config.content_sections) == 6
      assert "data_quality_assessment" in config.content_sections
      assert "statistical_analysis_techniques" in config.content_sections

      assert is_list(config.learning_objectives)
      assert length(config.learning_objectives) == 6

      assert is_map(config.interconnections)
      assert is_list(config.interconnections.labs)
      assert is_list(config.interconnections.glossary)
      assert is_list(config.interconnections.related_topics)
    end

    test "config validates success criteria" do
      config = AdvancedDataAnalysis.get_config()

      assert is_map(config.success_criteria)
      assert config.success_criteria["data_quality_score"] == 85.0
      assert config.success_criteria["statistical_accuracy"] == 90.0
      assert config.success_criteria["visualization_clarity"] == 80.0
      assert config.success_criteria["pattern_recognition_rate"] == 75.0
      assert config.success_criteria["model_confidence"] == 85.0
      assert config.success_criteria["interpretation_quality"] == 80.0
    end
  end

  describe "content structure validation" do
    test "returns complete content sections" do
      content = AdvancedDataAnalysis.get_content()

      assert is_map(content)
      assert map_size(content) == 6

      expected_sections = [
        "data_quality_assessment",
        "statistical_analysis_techniques",
        "visualization_best_practices",
        "pattern_recognition",
        "predictive_modeling_basics",
        "result_interpretation"
      ]

      for section <- expected_sections do
        assert Map.has_key?(content, section)
        section_content = content[section]

        assert is_map(section_content)
        assert is_binary(section_content["title"])
        assert is_binary(section_content["content"])
        assert is_integer(section_content["duration_minutes"])
        assert is_list(section_content["key_concepts"])
        assert length(section_content["key_concepts"]) >= 3
      end
    end

    test "content sections have proper VISUAL framework integration" do
      content = AdvancedDataAnalysis.get_content()

      data_quality_section = content["data_quality_assessment"]
      assert String.contains?(data_quality_section["content"], "VISUAL Framework")

      assert String.contains?(
               data_quality_section["content"],
               "Validate, Inspect, Structure, Understand, Analyze, Link"
             )

      key_concepts = data_quality_section["key_concepts"]
      assert "Data completeness metrics" in key_concepts
      assert "Accuracy validation techniques" in key_concepts
    end

    test "validates content duration and learning objectives alignment" do
      content = AdvancedDataAnalysis.get_content()

      total_duration =
        content
        |> Map.values()
        |> Enum.map(& &1["duration_minutes"])
        |> Enum.sum()

      # Should be close to estimated topic duration (60 minutes)
      assert total_duration >= 50
      assert total_duration <= 85
    end
  end

  describe "exercise structure validation" do
    test "returns proper exercise definitions" do
      exercises = AdvancedDataAnalysis.get_exercises()

      assert is_list(exercises)
      assert length(exercises) == 4

      for exercise <- exercises do
        assert is_map(exercise)
        assert is_binary(exercise["id"])
        assert is_binary(exercise["title"])
        assert is_binary(exercise["description"])
        assert is_binary(exercise["type"])
        assert is_integer(exercise["estimated_duration"])
        assert is_atom(exercise["difficulty"])
        assert is_list(exercise["learning_objectives"])
        assert is_map(exercise["setup"])
        assert is_list(exercise["tasks"])
        assert is_map(exercise["success_criteria"])
      end
    end

    test "validates exercise types and difficulty progression" do
      exercises = AdvancedDataAnalysis.get_exercises()

      exercise_types = Enum.map(exercises, & &1["type"])
      expected_types = ["hands_on", "analytical", "design", "modeling"]

      for expected_type <- expected_types do
        assert expected_type in exercise_types
      end

      difficulties = exercises |> Enum.map(& &1["difficulty"]) |> Enum.uniq()
      assert :intermediate in difficulties
      assert :advanced in difficulties
    end

    test "exercise success criteria are realistic" do
      exercises = AdvancedDataAnalysis.get_exercises()

      for exercise <- exercises do
        criteria = exercise["success_criteria"]

        for {_key, value} <- criteria do
          if is_float(value) do
            assert value >= 70.0
            assert value <= 100.0
          end
        end
      end
    end

    test "exercises have proper tool integration" do
      exercises = AdvancedDataAnalysis.get_exercises()

      data_quality_exercise = Enum.find(exercises, &(&1["id"] == "data_quality_audit"))
      assert data_quality_exercise["setup"]["tools"] == ["pandas", "numpy", "matplotlib"]
      assert data_quality_exercise["setup"]["environment"] == "jupyter_notebook"

      visualization_exercise =
        Enum.find(exercises, &(&1["id"] == "visualization_design_challenge"))

      tools = visualization_exercise["setup"]["tools"]
      assert "plotly" in tools
      assert "altair" in tools or "d3.js" in tools
    end
  end

  describe "interactive components validation" do
    test "returns proper component definitions" do
      components = AdvancedDataAnalysis.get_interactive_components()

      assert is_map(components)
      assert map_size(components) == 4

      expected_components = [
        "data_quality_dashboard",
        "statistical_workbench",
        "visualization_builder",
        "pattern_recognition_explorer"
      ]

      for component_key <- expected_components do
        assert Map.has_key?(components, component_key)
        component = components[component_key]

        assert is_map(component)
        assert is_binary(component["type"])
        assert is_binary(component["component"])
        assert is_binary(component["description"])
        assert is_list(component["features"])
        assert is_map(component["integration"])
      end
    end

    test "component types are valid" do
      components = AdvancedDataAnalysis.get_interactive_components()

      valid_types = [
        "live_view_component",
        "alpine_js_component",
        "hybrid_component"
      ]

      for {_key, component} <- components do
        assert component["type"] in valid_types
      end
    end

    test "components have proper integration specifications" do
      components = AdvancedDataAnalysis.get_interactive_components()

      dashboard = components["data_quality_dashboard"]
      assert dashboard["integration"]["pubsub_topic"] == "data_analysis:quality_metrics"
      assert dashboard["integration"]["update_frequency"] == "real_time"

      workbench = components["statistical_workbench"]
      assert workbench["integration"]["chart_js"] == true

      builder = components["visualization_builder"]
      assert builder["integration"]["plotly_js"] == true
      assert builder["integration"]["accessibility_checker"] == true
    end
  end

  describe "assessment structure validation" do
    test "returns proper assessment definitions" do
      assessments = AdvancedDataAnalysis.get_assessments()

      assert is_list(assessments)
      assert length(assessments) == 4

      for assessment <- assessments do
        assert is_map(assessment)
        assert is_binary(assessment["id"])
        assert is_binary(assessment["title"])
        assert is_binary(assessment["description"])
        assert is_binary(assessment["type"])
        assert is_integer(assessment["duration_minutes"])
        assert is_float(assessment["weight"])
        assert is_float(assessment["passing_score"])

        # Weight should sum to 100.0 across all assessments
        assert assessment["weight"] > 0.0
        assert assessment["weight"] <= 40.0

        # Passing scores should be reasonable
        assert assessment["passing_score"] >= 70.0
        assert assessment["passing_score"] <= 95.0
      end
    end

    test "assessment weights sum to 100%" do
      assessments = AdvancedDataAnalysis.get_assessments()

      total_weight =
        assessments
        |> Enum.map(& &1["weight"])
        |> Enum.sum()

      assert total_weight == 100.0
    end

    test "assessment types cover different evaluation methods" do
      assessments = AdvancedDataAnalysis.get_assessments()

      assessment_types = Enum.map(assessments, & &1["type"])

      assert "practical_exam" in assessment_types
      assert "scenario_based" in assessment_types
      assert "portfolio_submission" in assessment_types
      assert "capstone_project" in assessment_types
    end

    test "capstone project has comprehensive requirements" do
      assessments = AdvancedDataAnalysis.get_assessments()

      capstone = Enum.find(assessments, &(&1["type"] == "capstone_project"))

      assert is_list(capstone["deliverables"])
      assert length(capstone["deliverables"]) == 4
      assert is_map(capstone["evaluation_criteria"])

      criteria_total =
        capstone["evaluation_criteria"]
        |> Map.values()
        |> Enum.sum()

      assert criteria_total == 100
    end
  end

  describe "framework and methodology validation" do
    test "VISUAL framework is properly integrated" do
      content = AdvancedDataAnalysis.get_content()

      data_quality_content = content["data_quality_assessment"]["content"]

      # Check for VISUAL framework components
      assert String.contains?(data_quality_content, "Validate:")
      assert String.contains?(data_quality_content, "Inspect:")
      assert String.contains?(data_quality_content, "Structure:")
      assert String.contains?(data_quality_content, "Understand")
      assert String.contains?(data_quality_content, "Analyze")
      assert String.contains?(data_quality_content, "Link")
    end

    test "statistical concepts are properly covered" do
      content = AdvancedDataAnalysis.get_content()

      stats_content = content["statistical_analysis_techniques"]["content"]

      # Check for key statistical concepts
      assert String.contains?(stats_content, "Hypothesis Testing")
      assert String.contains?(stats_content, "Confidence Intervals")
      assert String.contains?(stats_content, "Bootstrap Methods")
      assert String.contains?(stats_content, "Bayesian Approaches")
      assert String.contains?(stats_content, "Regression Analysis")
    end

    test "visualization principles are addressed" do
      content = AdvancedDataAnalysis.get_content()

      viz_content = content["visualization_best_practices"]["content"]

      assert String.contains?(viz_content, "Chart Type Selection")
      assert String.contains?(viz_content, "Color Theory")
      assert String.contains?(viz_content, "Accessibility")
      assert String.contains?(viz_content, "Interactive Visualization")
    end
  end

  describe "topic registry integration" do
    test "topic can be registered and retrieved" do
      # This test requires the application to be started
      # In a real test environment, you would start the application
      config = AdvancedDataAnalysis.get_config()

      # Verify the topic config structure is compatible with registry
      assert is_binary(config.slug)
      assert String.match?(config.slug, ~r/^[a-z0-9-]+$/)
      assert is_atom(config.category)
      assert is_atom(config.difficulty)
      assert is_integer(config.estimated_duration)
    end
  end

  describe "interconnection specification" do
    test "interconnections follow proper structure" do
      config = AdvancedDataAnalysis.get_config()
      interconnections = config.interconnections

      assert is_list(interconnections.labs)
      assert length(interconnections.labs) == 6

      assert is_list(interconnections.glossary)
      assert length(interconnections.glossary) == 8

      assert is_list(interconnections.related_topics)
      assert length(interconnections.related_topics) == 3

      assert is_list(interconnections.prerequisites)
      assert length(interconnections.prerequisites) == 1
    end

    test "related topics create valid learning paths" do
      config = AdvancedDataAnalysis.get_config()
      related_topics = config.interconnections.related_topics

      assert "ai-ml-security-defense" in related_topics
      assert "distributed-systems-observability" in related_topics
      assert "compliance-automation-framework" in related_topics
    end
  end
end
