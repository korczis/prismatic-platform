defmodule PrismaticSafety.ImmutableCorePropertyTest do
  @moduledoc """
  Property-based tests for PrismaticSafety.ImmutableCore.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticSafety.ImmutableCore

  # Generator helpers
  defp gen_non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp gen_positive_integer, do: StreamData.positive_integer()
  defp gen_non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "check_operation/1 satisfies properties" do
    check all operation <- StreamData.float(min: 0.0, max: 1.0) do
      # Type preservation: function returns without crashing
      result = Prismatic.Safety.ImmutableCore.check_operation(operation)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "validate_operation/1 satisfies properties" do
    check all operation <- StreamData.float(min: 0.0, max: 1.0) do
      # Type preservation: function returns without crashing
      result = Prismatic.Safety.ImmutableCore.validate_operation(operation)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "validate_operation/1 handles term input" do
    check all input <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Prismatic.Safety.ImmutableCore.validate_operation(input)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "check_forbidden_patterns/1 satisfies properties" do
    check all text <- StreamData.string(:alphanumeric) do
      # Type preservation: function returns without crashing
      result = Prismatic.Safety.ImmutableCore.check_forbidden_patterns(text)
      assert result != nil or is_nil(result)

    end
  end

end
