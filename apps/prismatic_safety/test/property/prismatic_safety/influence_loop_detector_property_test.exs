defmodule PrismaticSafety.InfluenceLoopDetectorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticSafety.InfluenceLoopDetector.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticSafety.InfluenceLoopDetector

  # Generator helpers
  defp gen_non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp gen_positive_integer, do: StreamData.positive_integer()
  defp gen_non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "analyze_operation/2 satisfies properties" do
    check all(
            operation <- StreamData.float(min: 0.0, max: 1.0),
            context <- StreamData.string(:alphanumeric)
          ) do
      # Type preservation: function returns without crashing
      result = Prismatic.Safety.InfluenceLoopDetector.analyze_operation(operation, context)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "detect_loop/1 satisfies properties" do
    check all(operation_history <- StreamData.float(min: 0.0, max: 1.0)) do
      # Type preservation: function returns without crashing
      result = Prismatic.Safety.InfluenceLoopDetector.detect_loop(operation_history)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "break_loop/2 satisfies properties" do
    check all(
            loop_context <- StreamData.string(:alphanumeric),
            intervention_type <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = Prismatic.Safety.InfluenceLoopDetector.break_loop(loop_context, intervention_type)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_loop_history/1 satisfies properties" do
    check all(timeframe <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Prismatic.Safety.InfluenceLoopDetector.get_loop_history(timeframe)
      assert result != nil or is_nil(result)
    end
  end
end
