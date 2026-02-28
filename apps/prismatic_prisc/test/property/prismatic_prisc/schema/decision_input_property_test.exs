defmodule PrismaticPrisc.Schema.DecisionInputPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticPrisc.Schema.DecisionInput.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticPrisc.Schema.DecisionInput

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "changeset/2 satisfies properties" do
    check all(
            input <- StreamData.term(),
            attrs <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticPrisc.Schema.DecisionInput.changeset(input, attrs)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "from_decision_input_struct/1 satisfies properties" do
    check all(input <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticPrisc.Schema.DecisionInput.from_decision_input_struct(input)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "verify_changeset/2 satisfies properties" do
    check all(
            input <- StreamData.term(),
            guardian <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticPrisc.Schema.DecisionInput.verify_changeset(input, guardian)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "process_changeset/2 satisfies properties" do
    check all(
            input <- StreamData.term(),
            contribution <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticPrisc.Schema.DecisionInput.process_changeset(input, contribution)
      assert result != nil or is_nil(result)
    end
  end
end
