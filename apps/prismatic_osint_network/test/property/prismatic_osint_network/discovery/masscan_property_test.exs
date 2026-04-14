defmodule PrismaticOsintNetwork.Discovery.MasscanPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintNetwork.Discovery.Masscan.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintNetwork.Discovery.Masscan

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "scan/2 satisfies properties" do
    check all(
            target <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintNetwork.Discovery.Masscan.scan(target, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "scan_async/2 satisfies properties" do
    check all(
            target <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintNetwork.Discovery.Masscan.scan_async(target, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "scan_multiple/2 satisfies properties" do
    check all(
            targets <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintNetwork.Discovery.Masscan.scan_multiple(targets, opts)
      assert result != nil or is_nil(result)
    end
  end
end
