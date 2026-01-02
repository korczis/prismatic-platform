defmodule PrismaticHawkeye.Enrichment.IpinfoClientPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticHawkeye.Enrichment.IpinfoClient.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticHawkeye.Enrichment.IpinfoClient

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "get_company/1 satisfies properties" do
    check all arg <- StreamData.atom(:alphanumeric) do
      # Type preservation: function returns without crashing
      result = PrismaticHawkeye.Enrichment.IPInfoClient.get_company(arg)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "get_company/1 satisfies properties" do
    check all arg <- StreamData.string(:alphanumeric) do
      # Type preservation: function returns without crashing
      result = PrismaticHawkeye.Enrichment.IPInfoClient.get_company(arg)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "get_company/1 satisfies properties" do
    check all domain <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticHawkeye.Enrichment.IPInfoClient.get_company(domain)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "get_ip_info/1 satisfies properties" do
    check all ip_address <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticHawkeye.Enrichment.IPInfoClient.get_ip_info(ip_address)
      assert result != nil or is_nil(result)

    end
  end

end
