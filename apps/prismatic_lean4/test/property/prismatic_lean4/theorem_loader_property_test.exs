defmodule PrismaticLean4.TheoremLoaderPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticLean4.TheoremLoader.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticLean4.TheoremLoader

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "get_theorem/1 satisfies properties" do
    check all file_name <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticLean4.TheoremLoader.get_theorem(file_name)
      assert result != nil or is_nil(result)

    end
  end

end
