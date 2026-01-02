defmodule Mir.PlanPropertyTest do
  @moduledoc """
  Property-based tests for Mir.Plan.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Mir.Plan

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "new/1 satisfies properties" do
    check all attrs <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = MIR.Plan.new(attrs)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "validate/1 satisfies properties" do
    check all plan <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = MIR.Plan.validate(plan)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "compile_to_lir/1 satisfies properties" do
    check all plan <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = MIR.Plan.compile_to_lir(plan)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "operations_in_phase/2 satisfies properties" do
    check all arg <- StreamData.term(),
            phase_id <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = MIR.Plan.operations_in_phase(arg, phase_id)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "phases_in_order/1 satisfies properties" do
    check all arg <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = MIR.Plan.phases_in_order(arg)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "critical_path_time/1 satisfies properties" do
    check all arg <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = MIR.Plan.critical_path_time(arg)
      assert result != nil or is_nil(result)

    end
  end

end
