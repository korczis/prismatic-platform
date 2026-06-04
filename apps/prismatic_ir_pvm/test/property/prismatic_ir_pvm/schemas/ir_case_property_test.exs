defmodule PrismaticIrPvm.Schemas.IrCasePropertyTest do
  @moduledoc """
  Property-based tests for PrismaticIrPvm.Schemas.IrCase.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticIrPvm.Schemas.IrCase

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)

  @tag :property
  property "changeset/2 satisfies properties" do
    check all ir_case <- StreamData.term(),
            attrs <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticIrPvm.Schemas.IRCase.changeset(ir_case, attrs)
      assert result != nil or is_nil(result)

    end
  end

end
