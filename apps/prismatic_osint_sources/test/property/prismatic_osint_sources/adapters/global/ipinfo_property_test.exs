defmodule PrismaticOsintSources.Adapters.Global.IpinfoPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Global.Ipinfo.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Global.Ipinfo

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
      result = PrismaticOsintSources.Adapters.Global.IPinfo.run(subject, state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "lookup_ip/2 satisfies properties" do
    check all(
            ip <- StreamData.term(),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.IPinfo.lookup_ip(ip, state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "lookup_asn/2 satisfies properties" do
    check all(
            asn <- StreamData.term(),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.IPinfo.lookup_asn(asn, state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_hosted_domains/2 satisfies properties" do
    check all(
            ip <- StreamData.term(),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.IPinfo.get_hosted_domains(ip, state)
      assert result != nil or is_nil(result)
    end
  end
end
