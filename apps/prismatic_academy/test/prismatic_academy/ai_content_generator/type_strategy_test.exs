defmodule PrismaticAcademy.AIContentGenerator.TypeStrategyTest do
  use ExUnit.Case, async: true

  alias PrismaticAcademy.AIContentGenerator.TypeStrategy

  @all_types [:glossary, :case, :lab, :prompt, :api_endpoint, :concept, :pattern, :algorithm]
  @all_levels [:beginner, :intermediate, :advanced]
  @test_slug "signal-analysis"
  @humanized_slug "Signal Analysis"

  describe "generate_title/3" do
    test "glossary type returns guide with level prefix" do
      assert TypeStrategy.generate_title(:glossary, @test_slug, :beginner) ==
               "#{@humanized_slug} \u2014 Beginner Guide"
    end

    test "case type returns Case Study prefix" do
      assert TypeStrategy.generate_title(:case, @test_slug, :intermediate) ==
               "Case Study: #{@humanized_slug}"
    end

    test "lab type returns Hands-On Lab prefix" do
      assert TypeStrategy.generate_title(:lab, @test_slug, :advanced) ==
               "Hands-On Lab: #{@humanized_slug}"
    end

    test "prompt type returns Prompt Engineering prefix" do
      assert TypeStrategy.generate_title(:prompt, @test_slug, :beginner) ==
               "Prompt Engineering: #{@humanized_slug}"
    end

    test "api_endpoint type returns API Reference prefix" do
      assert TypeStrategy.generate_title(:api_endpoint, @test_slug, :intermediate) ==
               "API Reference: #{@humanized_slug}"
    end

    test "concept type returns Understanding prefix" do
      assert TypeStrategy.generate_title(:concept, @test_slug, :beginner) ==
               "Understanding #{@humanized_slug}"
    end

    test "pattern type returns pattern with level prefix" do
      assert TypeStrategy.generate_title(:pattern, @test_slug, :advanced) ==
               "#{@humanized_slug} Pattern \u2014 Advanced Guide"
    end

    test "algorithm type returns Algorithm Deep Dive prefix" do
      assert TypeStrategy.generate_title(:algorithm, @test_slug, :beginner) ==
               "Algorithm Deep Dive: #{@humanized_slug}"
    end

    test "unknown type falls back to level-qualified guide" do
      assert TypeStrategy.generate_title(:unknown, @test_slug, :intermediate) ==
               "#{@humanized_slug} \u2014 Practical Guide"
    end

    test "beginner level uses Beginner qualifier" do
      title = TypeStrategy.generate_title(:glossary, @test_slug, :beginner)
      assert title =~ "Beginner"
    end

    test "intermediate level uses Practical qualifier for glossary" do
      title = TypeStrategy.generate_title(:glossary, @test_slug, :intermediate)
      assert title =~ "Practical"
    end

    test "advanced level uses Advanced qualifier for pattern" do
      title = TypeStrategy.generate_title(:pattern, @test_slug, :advanced)
      assert title =~ "Advanced"
    end

    test "humanizes slug with hyphens into capitalized words" do
      title = TypeStrategy.generate_title(:concept, "risk-based-scoring", :beginner)
      assert title =~ "Risk Based Scoring"
    end

    test "humanizes slug with underscores into capitalized words" do
      title = TypeStrategy.generate_title(:concept, "risk_based_scoring", :beginner)
      assert title =~ "Risk Based Scoring"
    end
  end

  describe "generate_sections/4" do
    test "glossary type returns expected section keys" do
      sections = TypeStrategy.generate_sections(:glossary, @test_slug, :beginner, %{})
      assert Map.has_key?(sections, :overview)
      assert Map.has_key?(sections, :definition)
      assert Map.has_key?(sections, :context)
      assert Map.has_key?(sections, :related_concepts)
      assert Map.has_key?(sections, :practical_application)
    end

    test "case type returns expected section keys" do
      sections = TypeStrategy.generate_sections(:case, @test_slug, :beginner, %{})
      assert Map.has_key?(sections, :scenario)
      assert Map.has_key?(sections, :objectives)
      assert Map.has_key?(sections, :evidence_sources)
      assert Map.has_key?(sections, :analysis_framework)
      assert Map.has_key?(sections, :decision_criteria)
      assert Map.has_key?(sections, :outcome)
    end

    test "lab type returns expected section keys" do
      sections = TypeStrategy.generate_sections(:lab, @test_slug, :beginner, %{})
      assert Map.has_key?(sections, :setup)
      assert Map.has_key?(sections, :objective)
      assert Map.has_key?(sections, :steps)
      assert Map.has_key?(sections, :validation)
      assert Map.has_key?(sections, :cleanup)
    end

    test "prompt type returns expected section keys" do
      sections = TypeStrategy.generate_sections(:prompt, @test_slug, :beginner, %{})
      assert Map.has_key?(sections, :introduction)
      assert Map.has_key?(sections, :template)
      assert Map.has_key?(sections, :iterations)
      assert Map.has_key?(sections, :evaluation)
      assert Map.has_key?(sections, :best_practices)
    end

    test "api_endpoint type returns expected section keys" do
      sections = TypeStrategy.generate_sections(:api_endpoint, @test_slug, :beginner, %{})
      assert Map.has_key?(sections, :endpoint)
      assert Map.has_key?(sections, :parameters)
      assert Map.has_key?(sections, :response)
      assert Map.has_key?(sections, :examples)
      assert Map.has_key?(sections, :error_handling)
    end

    test "concept type returns expected section keys" do
      sections = TypeStrategy.generate_sections(:concept, @test_slug, :beginner, %{})
      assert Map.has_key?(sections, :what)
      assert Map.has_key?(sections, :why)
      assert Map.has_key?(sections, :how)
      assert Map.has_key?(sections, :mental_model)
      assert Map.has_key?(sections, :connections)
    end

    test "pattern type returns expected section keys" do
      sections = TypeStrategy.generate_sections(:pattern, @test_slug, :beginner, %{})
      assert Map.has_key?(sections, :intent)
      assert Map.has_key?(sections, :structure)
      assert Map.has_key?(sections, :implementation)
      assert Map.has_key?(sections, :anti_patterns)
      assert Map.has_key?(sections, :when_to_use)
    end

    test "algorithm type returns expected section keys" do
      sections = TypeStrategy.generate_sections(:algorithm, @test_slug, :beginner, %{})
      assert Map.has_key?(sections, :overview)
      assert Map.has_key?(sections, :complexity)
      assert Map.has_key?(sections, :walkthrough)
      assert Map.has_key?(sections, :implementation)
      assert Map.has_key?(sections, :trade_offs)
    end

    test "unknown type returns fallback section keys" do
      sections = TypeStrategy.generate_sections(:unknown_type, @test_slug, :beginner, %{})
      assert Map.has_key?(sections, :overview)
      assert Map.has_key?(sections, :details)
      assert Map.has_key?(sections, :usage)
    end

    test "all section values are strings" do
      for type <- @all_types do
        sections = TypeStrategy.generate_sections(type, @test_slug, :beginner, %{})

        Enum.each(sections, fn {_key, value} ->
          assert is_binary(value),
                 "Expected string for #{type} section, got: #{inspect(value)}"
        end)
      end
    end

    test "empty context returns sections unchanged" do
      sections_empty = TypeStrategy.generate_sections(:glossary, @test_slug, :beginner, %{})
      refute Map.has_key?(sections_empty, :focus)
    end

    test "context with focus_area adds focus key" do
      context = %{focus_area: "epistemic reasoning"}
      sections = TypeStrategy.generate_sections(:glossary, @test_slug, :beginner, context)
      assert Map.has_key?(sections, :focus)
      assert sections.focus == "Focus area: epistemic reasoning"
    end

    test "context without focus_area returns sections unchanged" do
      context = %{other_key: "value"}
      sections = TypeStrategy.generate_sections(:glossary, @test_slug, :beginner, context)
      refute Map.has_key?(sections, :focus)
    end

    test "beginner level produces different content than advanced" do
      beginner = TypeStrategy.generate_sections(:glossary, @test_slug, :beginner, %{})
      advanced = TypeStrategy.generate_sections(:glossary, @test_slug, :advanced, %{})
      assert beginner.overview != advanced.overview
      assert beginner.definition != advanced.definition
    end

    test "sections include the humanized slug in content" do
      sections = TypeStrategy.generate_sections(:glossary, @test_slug, :beginner, %{})
      assert sections.overview =~ @humanized_slug
    end

    test "api_endpoint includes slug in endpoint path" do
      sections = TypeStrategy.generate_sections(:api_endpoint, @test_slug, :beginner, %{})
      assert sections.endpoint =~ "/api/v1/#{@test_slug}"
    end
  end

  describe "generate_examples/3" do
    test "beginner level returns 2 examples" do
      examples = TypeStrategy.generate_examples(:concept, @test_slug, :beginner)
      assert length(examples) == 2
    end

    test "intermediate level returns 3 examples" do
      examples = TypeStrategy.generate_examples(:concept, @test_slug, :intermediate)
      assert length(examples) == 3
    end

    test "advanced level returns 4 examples" do
      examples = TypeStrategy.generate_examples(:concept, @test_slug, :advanced)
      assert length(examples) == 4
    end

    test "each example has title, code, and explanation keys" do
      examples = TypeStrategy.generate_examples(:concept, @test_slug, :intermediate)

      Enum.each(examples, fn example ->
        assert Map.has_key?(example, :title)
        assert Map.has_key?(example, :code)
        assert Map.has_key?(example, :explanation)
      end)
    end

    test "example titles include Example N prefix" do
      examples = TypeStrategy.generate_examples(:glossary, @test_slug, :intermediate)
      assert Enum.at(examples, 0).title =~ "Example 1:"
      assert Enum.at(examples, 1).title =~ "Example 2:"
      assert Enum.at(examples, 2).title =~ "Example 3:"
    end

    test "api_endpoint examples include curl commands" do
      examples = TypeStrategy.generate_examples(:api_endpoint, @test_slug, :intermediate)
      assert Enum.at(examples, 0).code =~ "curl"
      assert Enum.at(examples, 0).code =~ @test_slug
    end

    test "api_endpoint example titles differ from generic titles" do
      api_examples = TypeStrategy.generate_examples(:api_endpoint, @test_slug, :intermediate)
      generic_examples = TypeStrategy.generate_examples(:concept, @test_slug, :intermediate)
      assert Enum.at(api_examples, 0).title != Enum.at(generic_examples, 0).title
    end

    test "api_endpoint second example includes POST with JSON body" do
      examples = TypeStrategy.generate_examples(:api_endpoint, @test_slug, :intermediate)
      assert Enum.at(examples, 1).code =~ "-X POST"
      assert Enum.at(examples, 1).code =~ "Content-Type: application/json"
    end

    test "non-api examples include LearnTarget in code" do
      examples = TypeStrategy.generate_examples(:concept, @test_slug, :beginner)
      assert Enum.at(examples, 0).code =~ "LearnTarget"
    end

    test "beginner explanations mention getting started" do
      examples = TypeStrategy.generate_examples(:concept, @test_slug, :beginner)
      assert Enum.at(examples, 0).explanation =~ "get started"
    end

    test "intermediate explanations mention standard usage" do
      examples = TypeStrategy.generate_examples(:concept, @test_slug, :intermediate)
      assert Enum.at(examples, 0).explanation =~ "standard"
    end

    test "advanced explanations mention production-grade" do
      examples = TypeStrategy.generate_examples(:concept, @test_slug, :advanced)
      assert Enum.at(examples, 0).explanation =~ "Production-grade"
    end

    test "all example values are strings" do
      for type <- @all_types, level <- @all_levels do
        examples = TypeStrategy.generate_examples(type, @test_slug, level)

        Enum.each(examples, fn example ->
          assert is_binary(example.title), "title not string for #{type}/#{level}"
          assert is_binary(example.code), "code not string for #{type}/#{level}"
          assert is_binary(example.explanation), "explanation not string for #{type}/#{level}"
        end)
      end
    end
  end

  describe "learning_objectives/2" do
    test "glossary returns 3 objectives" do
      objectives = TypeStrategy.learning_objectives(:glossary, @test_slug)
      assert length(objectives) == 3
    end

    test "glossary objectives include define, identify, and distinguish" do
      objectives = TypeStrategy.learning_objectives(:glossary, @test_slug)
      assert Enum.at(objectives, 0) =~ "Define"
      assert Enum.at(objectives, 1) =~ "Identify"
      assert Enum.at(objectives, 2) =~ "Distinguish"
    end

    test "case returns 4 objectives" do
      objectives = TypeStrategy.learning_objectives(:case, @test_slug)
      assert length(objectives) == 4
    end

    test "case objectives include analyze, evaluate, formulate, justify" do
      objectives = TypeStrategy.learning_objectives(:case, @test_slug)
      assert Enum.at(objectives, 0) =~ "Analyze"
      assert Enum.at(objectives, 1) =~ "Evaluate"
      assert Enum.at(objectives, 2) =~ "Formulate"
      assert Enum.at(objectives, 3) =~ "Justify"
    end

    test "lab returns 3 objectives" do
      objectives = TypeStrategy.learning_objectives(:lab, @test_slug)
      assert length(objectives) == 3
    end

    test "prompt returns 3 objectives" do
      objectives = TypeStrategy.learning_objectives(:prompt, @test_slug)
      assert length(objectives) == 3
      assert Enum.at(objectives, 0) =~ "Construct"
    end

    test "api_endpoint returns 3 objectives" do
      objectives = TypeStrategy.learning_objectives(:api_endpoint, @test_slug)
      assert length(objectives) == 3
      assert Enum.at(objectives, 0) =~ "Understand"
    end

    test "concept returns 3 objectives" do
      objectives = TypeStrategy.learning_objectives(:concept, @test_slug)
      assert length(objectives) == 3
      assert Enum.at(objectives, 0) =~ "Explain"
    end

    test "pattern returns 3 objectives" do
      objectives = TypeStrategy.learning_objectives(:pattern, @test_slug)
      assert length(objectives) == 3
      assert Enum.at(objectives, 0) =~ "Recognize"
    end

    test "algorithm returns 3 objectives" do
      objectives = TypeStrategy.learning_objectives(:algorithm, @test_slug)
      assert length(objectives) == 3
      assert Enum.at(objectives, 0) =~ "Trace"
    end

    test "unknown type falls back to 2 generic objectives" do
      objectives = TypeStrategy.learning_objectives(:unknown, @test_slug)
      assert length(objectives) == 2
      assert Enum.at(objectives, 0) =~ "Understand"
      assert Enum.at(objectives, 1) =~ "Apply"
    end

    test "all objectives include the humanized slug" do
      for type <- @all_types do
        objectives = TypeStrategy.learning_objectives(type, @test_slug)

        assert Enum.any?(objectives, &(&1 =~ @humanized_slug)),
               "No objective for #{type} contains '#{@humanized_slug}'"
      end
    end

    test "all objectives are non-empty strings" do
      for type <- @all_types do
        objectives = TypeStrategy.learning_objectives(type, @test_slug)

        Enum.each(objectives, fn obj ->
          assert is_binary(obj) and obj != "",
                 "Empty or non-string objective for #{type}"
        end)
      end
    end
  end
end
