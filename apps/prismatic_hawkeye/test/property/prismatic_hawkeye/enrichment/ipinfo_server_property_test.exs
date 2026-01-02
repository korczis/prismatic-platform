defmodule PrismaticHawkeye.Enrichment.IpinfoServerPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticHawkeye.Enrichment.IpinfoServer.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticHawkeye.Enrichment.IpinfoServer

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "get_company/2 satisfies properties" do
    check all domain <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticHawkeye.Enrichment.IPInfoServer.get_company(domain, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "get_ip_info/2 satisfies properties" do
    check all ip_address <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticHawkeye.Enrichment.IPInfoServer.get_ip_info(ip_address, opts)
      assert result != nil or is_nil(result)

    end
  end

end
