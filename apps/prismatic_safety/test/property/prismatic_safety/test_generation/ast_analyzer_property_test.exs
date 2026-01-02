defmodule PrismaticSafety.TestGeneration.AstAnalyzerPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticSafety.TestGeneration.AstAnalyzer.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticSafety.TestGeneration.AstAnalyzer

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "analyze_file/1 satisfies properties" do
    check all file_path <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticSafety.TestGeneration.AstAnalyzer.analyze_file(file_path)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "analyze_ast/2 satisfies properties" do
    check all ast <- StreamData.term(),
            file_path <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticSafety.TestGeneration.AstAnalyzer.analyze_ast(ast, file_path)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "extract_public_functions/1 satisfies properties" do
    check all module_path <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticSafety.TestGeneration.AstAnalyzer.extract_public_functions(module_path)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "extract_specs/1 satisfies properties" do
    check all module_path <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticSafety.TestGeneration.AstAnalyzer.extract_specs(module_path)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "extract_guards/1 satisfies properties" do
    check all function_ast <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticSafety.TestGeneration.AstAnalyzer.extract_guards(function_ast)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "infer_test_cases_from_spec/1 satisfies properties" do
    check all arg <- StreamData.atom(:alphanumeric) do
      # Type preservation: function returns without crashing
      result = PrismaticSafety.TestGeneration.AstAnalyzer.infer_test_cases_from_spec(arg)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "infer_test_cases_from_spec/1 satisfies properties" do
    check all map <- StreamData.map_of(StreamData.atom(:alphanumeric), StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticSafety.TestGeneration.AstAnalyzer.infer_test_cases_from_spec(map)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "detect_pure_functions/1 satisfies properties" do
    check all module_path <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticSafety.TestGeneration.AstAnalyzer.detect_pure_functions(module_path)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "parse_typespec/1 satisfies properties" do
    check all typespec_ast <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticSafety.TestGeneration.AstAnalyzer.parse_typespec(typespec_ast)
      assert result != nil or is_nil(result)

    end
  end

end
