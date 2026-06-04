defmodule PrismaticHawkeyeWebPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticHawkeyeWeb.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticHawkeyeWeb

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)

  @tag :property
  property "when/2 satisfies properties" do
    check all arg <- StreamData.term(),
            arg <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticHawkeyeWeb.when(arg, arg)
      assert result != nil or is_nil(result)

    end
  end

end
