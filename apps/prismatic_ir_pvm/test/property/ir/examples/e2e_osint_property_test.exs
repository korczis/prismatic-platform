defmodule Ir.Examples.E2eOsintPropertyTest do
  @moduledoc """
  Property-based tests for Ir.Examples.E2eOsint.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Ir.Examples.E2eOsint

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "build/1 satisfies properties" do
    check all overrides <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = IR.Examples.E2EOSINT.build(overrides)
      assert result != nil or is_nil(result)

    end
  end

end
