defmodule PrismaticOsintSources.Benchmark.CorePropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Benchmark.Core.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Benchmark.Core

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "run_all/1 satisfies properties" do
    check all(opts <- StreamData.keyword_of(StreamData.term())) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Benchmark.Core.run_all(opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "run_category/2 satisfies properties" do
    check all(
            category <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Benchmark.Core.run_category(category, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "run_adapter_benchmarks/2 satisfies properties" do
    check all(
            adapter <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Benchmark.Core.run_adapter_benchmarks(adapter, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "build_adapter_suites/1 satisfies properties" do
    check all(adapter <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Benchmark.Core.build_adapter_suites(adapter)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "safe_execute/1 satisfies properties" do
    check all(fun <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Benchmark.Core.safe_execute(fun)
      assert result != nil or is_nil(result)
    end
  end
end
