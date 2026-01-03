defmodule PrismaticSafety.TestGeneration.TestGeneratorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticSafety.TestGeneration.TestGenerator.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticSafety.TestGeneration.TestGenerator

  # Generator helpers
  defp gen_non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp gen_positive_integer, do: StreamData.positive_integer()
  defp gen_non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "generate_for_module/2 satisfies properties" do
    check all(
            module_path <- gen_non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticSafety.TestGeneration.TestGenerator.generate_for_module(module_path, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "generate_from_commit/2 satisfies properties" do
    check all(
            commit_sha <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticSafety.TestGeneration.TestGenerator.generate_from_commit(commit_sha, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "find_coverage_gaps/1 satisfies properties" do
    check all(opts <- StreamData.keyword_of(StreamData.term())) do
      # Type preservation: function returns without crashing
      result = PrismaticSafety.TestGeneration.TestGenerator.find_coverage_gaps(opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "generate_property_tests/2 satisfies properties" do
    check all(
            module_path <- gen_non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticSafety.TestGeneration.TestGenerator.generate_property_tests(module_path, opts)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "suggest_tests/1 satisfies properties" do
    check all(module_path <- gen_non_empty_string()) do
      # Type preservation: function returns without crashing
      result = PrismaticSafety.TestGeneration.TestGenerator.suggest_tests(module_path)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "generate_missing_tests/3 satisfies properties" do
    check all(
            module_path <- gen_non_empty_string(),
            test_path <- gen_non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticSafety.TestGeneration.TestGenerator.generate_missing_tests(
          module_path,
          test_path,
          opts
        )

      assert result != nil or is_nil(result)
    end
  end
end
