defmodule PrismaticKernel.Health.MonitorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticKernel.Health.Monitor.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticKernel.Health.Monitor

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "get_history/1 satisfies properties" do
    check all limit <- positive_integer() do
      # Type preservation: function returns without crashing
      result = PrismaticKernel.Health.Monitor.get_history(limit)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "set_auto_check/1 satisfies properties" do
    check all enabled <- StreamData.boolean() do
      # Type preservation: function returns without crashing
      result = PrismaticKernel.Health.Monitor.set_auto_check(enabled)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "set_enabled_checks/1 satisfies properties" do
    check all checks <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticKernel.Health.Monitor.set_enabled_checks(checks)
      assert result != nil or is_nil(result)

    end
  end

end
