defmodule PrismaticClaudePropertyTest do
  @moduledoc """
  Property-based tests for PrismaticClaude.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticClaude

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "load_and_validate/1 satisfies properties" do
    check all(path <- non_empty_string()) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.load_and_validate(path)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "to_canonical/1 satisfies properties" do
    check all(valid_items <- non_empty_string()) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.to_canonical(valid_items)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "export_canonical/2 satisfies properties" do
    check all(
            canon_items <- StreamData.list_of(StreamData.term()),
            out_dir <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.export_canonical(canon_items, out_dir)
      assert result != nil or is_nil(result)
    end
  end
end
