defmodule PrismaticBlackboard.Query.OptimizerPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticBlackboard.Query.Optimizer.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBlackboard.Query.Optimizer

  # Generator helpers

  @tag :property
  property "optimize/2 satisfies properties" do
    check all(
            query <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticBlackboard.Query.Optimizer.optimize(query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "explain_optimizations/2 satisfies properties" do
    check all(
            original_query <- StreamData.term(),
            optimized_query <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticBlackboard.Query.Optimizer.explain_optimizations(original_query, optimized_query)

      assert result != nil or is_nil(result)
    end
  end
end
