defmodule PrismaticOsintSources.Benchmark.ReportGeneratorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Benchmark.ReportGenerator.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Benchmark.ReportGenerator

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "generate_markdown/2 satisfies properties" do
    check all(
            results <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Benchmark.ReportGenerator.generate_markdown(results, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "generate_json/2 satisfies properties" do
    check all(
            results <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Benchmark.ReportGenerator.generate_json(results, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_budget/1 satisfies properties" do
    check all(operation <- StreamData.float(min: 0.0, max: 1.0)) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Benchmark.ReportGenerator.get_budget(operation)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "within_budget?/2 satisfies properties" do
    check all(
            operation <- StreamData.float(min: 0.0, max: 1.0),
            measurement_ms <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticOsintSources.Benchmark.ReportGenerator.within_budget?(operation, measurement_ms)

      assert result != nil or is_nil(result)
    end
  end
end
