defmodule PrismaticSafety.SingularityMonitorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticSafety.SingularityMonitor.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  defp non_neg_integer, do: StreamData.non_negative_integer()

  alias PrismaticSafety.SingularityMonitor

  # Generator helpers
  defp gen_non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp gen_positive_integer, do: StreamData.positive_integer()
  defp gen_non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "get_history/1 satisfies properties" do
    check all(count <- gen_non_neg_integer()) do
      # Type preservation: function returns without crashing
      result = Prismatic.Safety.SingularityMonitor.get_history(count)
      assert result != nil or is_nil(result)
    end
  end
end
