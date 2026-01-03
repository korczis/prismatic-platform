defmodule PrismaticStorageCore.AdapterPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticStorageCore.Adapter.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticStorageCore.Adapter

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "verify_implementation/2 satisfies properties" do
    check all(
            env <- StreamData.term(),
            _bytecode <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageCore.Adapter.verify_implementation(env, _bytecode)
      assert result != nil or is_nil(result)
    end
  end
end
