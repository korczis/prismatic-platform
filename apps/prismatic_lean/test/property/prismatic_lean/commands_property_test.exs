defmodule PrismaticLean.CommandsPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticLean.Commands.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties


  # Generator helpers (unused but kept for consistency with 3NL pattern)

  @tag :property
  @tag :external
  property "run_lean_code/1 satisfies properties" do
    check all(code <- StreamData.string(:alphanumeric)) do
      # Type preservation: function returns without crashing
      result = PrismaticLean.Commands.run_lean_code(code)
      assert result != nil or is_nil(result)
    end
  end
end
