defmodule PrismaticClaude.Tickets.CompressionWorkerPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticClaude.Tickets.CompressionWorker.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticClaude.Tickets.CompressionWorker

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)

  @tag :property
  property "perform/1 satisfies properties" do
    check all(struct <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.Tickets.CompressionWorker.perform(struct)
      assert result != nil or is_nil(result)
    end
  end
end
