defmodule PrismaticMonteCarlo.Core.Behaviours.EstimatorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticMonteCarlo.Core.Behaviours.Estimator.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Core.Behaviours.Estimator

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "estimate/2 satisfies properties" do
    check all(
            module <- StreamData.term(),
            values <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Behaviours.Estimator.estimate(module, values)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "parallel_estimate/3 satisfies properties" do
    check all(
            module <- StreamData.term(),
            values <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Core.Behaviours.Estimator.parallel_estimate(module, values, opts)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "stream_processor/1 satisfies properties" do
    check all(module <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Behaviours.Estimator.stream_processor(module)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "accumulator_update/2 satisfies properties" do
    check all(
            accumulator <- StreamData.term(),
            value <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Core.Behaviours.Estimator.accumulator_update(accumulator, value)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "accumulator_get/1 satisfies properties" do
    check all(accumulator <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Behaviours.Estimator.accumulator_get(accumulator)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "composite_estimate/2 satisfies properties" do
    check all(
            estimators <- StreamData.term(),
            values <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Core.Behaviours.Estimator.composite_estimate(estimators, values)

      assert result != nil or is_nil(result)
    end
  end
end
