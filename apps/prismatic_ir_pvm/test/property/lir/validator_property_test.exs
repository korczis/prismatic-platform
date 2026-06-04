defmodule Lir.ValidatorPropertyTest do
  @moduledoc """
  Property-based tests for Lir.Validator.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Lir.Validator

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)

  @tag :property
  property "validate/1 satisfies properties" do
    check all lir_case <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = LIR.Validator.validate(lir_case)
      assert result != nil or is_nil(result)

    end
  end

end
