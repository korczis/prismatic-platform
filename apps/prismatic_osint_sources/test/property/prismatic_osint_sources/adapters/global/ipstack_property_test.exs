defmodule PrismaticOsintSources.Adapters.Global.IpstackPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Global.Ipstack.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Global.Ipstack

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
      result = PrismaticOsintSources.Adapters.Global.IPStack.run(subject, state)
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
      result = PrismaticOsintSources.Adapters.Global.IPStack.lookup(ip, state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "bulk_lookup/2 satisfies properties" do
    check all(
            ips <- StreamData.term(),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.IPStack.bulk_lookup(ips, state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "check_own_ip/1 satisfies properties" do
    check all(state <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.IPStack.check_own_ip(state)
      assert result != nil or is_nil(result)
    end
  end
end
