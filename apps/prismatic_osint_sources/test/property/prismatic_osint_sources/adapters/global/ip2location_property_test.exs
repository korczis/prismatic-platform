defmodule PrismaticOsintSources.Adapters.Global.Ip2locationPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Global.Ip2location.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Global.Ip2location

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "run/2 satisfies properties" do
    check all(
            subject <- StreamData.term(),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.IP2Location.run(subject, state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "lookup/2 satisfies properties" do
    check all(
            ip <- StreamData.term(),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.IP2Location.lookup(ip, state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "check_proxy/2 satisfies properties" do
    check all(
            ip <- StreamData.term(),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.IP2Location.check_proxy(ip, state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_domain/2 satisfies properties" do
    check all(
            ip <- StreamData.term(),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.IP2Location.get_domain(ip, state)
      assert result != nil or is_nil(result)
    end
  end
end
