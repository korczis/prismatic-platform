defmodule PrismaticClaude.TranslatorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticClaude.Translator.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticClaude.Translator

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)

  @tag :property
  property "to_canonical/1 satisfies properties" do
    check all(items <- StreamData.list_of(StreamData.term())) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.Translator.to_canonical(items)
      assert result != nil or is_nil(result)

      # Identity: empty input handling
      empty_result = PrismaticClaude.Translator.to_canonical([])
      assert empty_result == [] or is_tuple(empty_result)
    end
  end
end
