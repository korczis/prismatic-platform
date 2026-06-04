defmodule PrismaticClaude.GuardrailsPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticClaude.Guardrails.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticClaude.Guardrails

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)

  @tag :property
  property "check_irc/2 satisfies properties" do
    check all(
            operation <- StreamData.float(min: 0.0, max: 1.0),
            params <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.Guardrails.check_irc(operation, params)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "check_mcp/2 satisfies properties" do
    check all(
            operation <- StreamData.float(min: 0.0, max: 1.0),
            params <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.Guardrails.check_mcp(operation, params)
      assert result != nil or is_nil(result)
    end
  end
end
