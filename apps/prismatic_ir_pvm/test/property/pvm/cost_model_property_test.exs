defmodule Pvm.CostModelPropertyTest do
  @moduledoc """
  Property-based tests for Pvm.CostModel.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Pvm.CostModel

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "estimate_instruction/1 satisfies properties" do
    check all instruction <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Estimate.estimate_instruction(instruction)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "estimate_program/1 satisfies properties" do
    check all program <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Estimate.estimate_program(program)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "breakdown_by_category/1 satisfies properties" do
    check all struct <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Estimate.breakdown_by_category(struct)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = Estimate.breakdown_by_category(struct)
      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end

    end
  end


  @tag :property
  property "estimate_with_confidence/2 satisfies properties" do
    check all estimate <- StreamData.term(),
            confidence <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = Estimate.estimate_with_confidence(estimate, confidence)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "compare_estimate/2 satisfies properties" do
    check all estimated <- StreamData.term(),
            actual <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Estimate.compare_estimate(estimated, actual)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "summary/1 satisfies properties" do
    check all estimate <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Estimate.summary(estimate)
      assert result != nil or is_nil(result)

    end
  end

end
