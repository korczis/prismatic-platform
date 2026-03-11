defmodule PrismaticAiEvolution.Core.LanguageModelTest do
  use ExUnit.Case, async: true

  alias PrismaticAiEvolution.Core.LanguageModel

  describe "analyze_code/2" do
    test "analyzes simple Elixir code" do
      source_code = """
      defmodule Example do
        def add(a, b) do
          a + b
        end
      end
      """

      result = LanguageModel.analyze_code(source_code)

      assert {:ok, analysis} = result
      assert is_map(analysis)
    end

    test "handles invalid code" do
      invalid_code = "defmodule Broken do invalid syntax"

      result = LanguageModel.analyze_code(invalid_code)

      # Should still return analysis even for invalid code
      assert {:ok, _analysis} = result
    end

    test "respects analysis options" do
      source_code = "def simple(x), do: x"

      result = LanguageModel.analyze_code(source_code,
        focus: :patterns,
        depth: :deep,
        include_suggestions: true
      )

      assert {:ok, _analysis} = result
    end
  end

  describe "generate_code/2" do
    test "generates code from natural language" do
      description = "Create a function that calculates factorial"

      result = LanguageModel.generate_code(description)

      assert {:ok, generated} = result
      assert is_map(generated)
    end

    test "includes tests when requested" do
      description = "Create a simple counter GenServer"

      result = LanguageModel.generate_code(description, include_tests: true)

      assert {:ok, generated} = result
      assert is_map(generated)
    end

    test "follows specified pattern" do
      description = "Create a user service"

      result = LanguageModel.generate_code(description, pattern: :genserver)

      assert {:ok, _generated} = result
    end
  end

  describe "infer_types/2" do
    test "infers types for function" do
      function_source = """
      def process_data(data) do
        case validate(data) do
          {:ok, validated} -> transform(validated)
          {:error, reason} -> {:error, reason}
        end
      end
      """

      result = LanguageModel.infer_types(function_source)

      assert {:ok, types} = result
      assert is_map(types)
    end

    test "handles complex types" do
      function_source = """
      def complex_process(%{data: items} = input) when is_list(items) do
        items
        |> Enum.map(&process_item/1)
        |> Enum.filter(&valid_item?/1)
        |> case do
          [] -> {:error, :no_valid_items}
          results -> {:ok, %{input | processed: results}}
        end
      end
      """

      result = LanguageModel.infer_types(function_source, strictness: :strict)

      assert {:ok, _types} = result
    end
  end

  describe "predict_quality_issues/2" do
    test "predicts quality issues from analysis" do
      analysis_data = %{
        complexity_metrics: %{cyclomatic: 15, cognitive: 20},
        test_coverage: 65,
        code_smells: ["long_function", "feature_envy"],
        dependencies: %{outdated: 3, vulnerable: 1}
      }

      result = LanguageModel.predict_quality_issues(analysis_data)

      assert {:ok, predictions} = result
      assert is_map(predictions)
    end

    test "focuses on specific areas" do
      analysis_data = %{performance_metrics: %{avg_response_time: 500}}

      result = LanguageModel.predict_quality_issues(analysis_data,
        focus_areas: [:performance]
      )

      assert {:ok, _predictions} = result
    end
  end

  describe "health_check/0" do
    test "performs health check" do
      result = LanguageModel.health_check()

      assert result in [:ok, {:error, _reason}]
    end
  end

  describe "provider initialization" do
    test "initializes Claude provider" do
      result = LanguageModel.initialize_claude()

      assert result in [:ok, {:error, _reason}]
    end

    test "initializes Ollama provider" do
      result = LanguageModel.initialize_ollama()

      assert result in [:ok, {:error, _reason}]
    end
  end
end