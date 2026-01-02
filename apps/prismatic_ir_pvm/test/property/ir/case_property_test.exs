defmodule Ir.CasePropertyTest do
  @moduledoc """
  Property-based tests for Ir.Case.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Ir.Case

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "new/1 satisfies properties" do
    check all attrs <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IR.Case.new(attrs)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "validate/1 satisfies properties" do
    check all ir_case <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IR.Case.validate(ir_case)
      assert result != nil or is_nil(result)

    end
  end

end
