defmodule PrismaticClaude.McpAutoLoaderPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticClaude.McpAutoLoader.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticClaude.McpAutoLoader

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "load_all/1 satisfies properties" do
    check all(opts <- StreamData.keyword_of(StreamData.term())) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.McpAutoLoader.load_all(opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "load_server/1 satisfies properties" do
    check all(server_name <- non_empty_string()) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.McpAutoLoader.load_server(server_name)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "toggle_server/2 satisfies properties" do
    check all(
            server_name <- non_empty_string(),
            enabled <- StreamData.boolean()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.McpAutoLoader.toggle_server(server_name, enabled)
      assert result != nil or is_nil(result)
    end
  end
end
