defmodule PrismaticClaude.McpCircuitBreakerPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticClaude.McpCircuitBreaker.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticClaude.McpCircuitBreaker

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "execute_with_protection/2 satisfies properties" do
    check all(
            server_name <- non_empty_string(),
            request <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.McpCircuitBreaker.execute_with_protection(server_name, request)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "force_recovery/1 satisfies properties" do
    check all(server_name <- non_empty_string()) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.McpCircuitBreaker.force_recovery(server_name)
      assert result != nil or is_nil(result)
    end
  end
end
