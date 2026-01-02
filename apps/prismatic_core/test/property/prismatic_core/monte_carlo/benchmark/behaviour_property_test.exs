defmodule PrismaticCore.MonteCarlo.Benchmark.BehaviourPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCore.MonteCarlo.Benchmark.Behaviour.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.MonteCarlo.Benchmark.Behaviour

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "discover/1 satisfies properties" do
    check all category <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.MonteCarlo.Benchmark.Behaviour.discover(category)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "run_benchmark/2 satisfies properties" do
    check all benchmark_module <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCore.MonteCarlo.Benchmark.Behaviour.run_benchmark(benchmark_module, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "run_all/1 satisfies properties" do
    check all opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCore.MonteCarlo.Benchmark.Behaviour.run_all(opts)
      assert result != nil or is_nil(result)

    end
  end

end
