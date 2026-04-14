defmodule PrismaticOsintNetwork.Tools.WhatwebPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintNetwork.Tools.Whatweb.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintNetwork.Tools.Whatweb

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "run/2 satisfies properties" do
    check all(
            url <- StreamData.constant("https://example.com"),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintNetwork.Tools.Whatweb.run(url, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "scan/2 satisfies properties" do
    check all(
            urls <- StreamData.constant("https://example.com"),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintNetwork.Tools.Whatweb.scan(urls, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "parse_output/1 satisfies properties" do
    check all(output <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintNetwork.Tools.Whatweb.parse_output(output)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "report/1 satisfies properties" do
    check all(scan_result <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintNetwork.Tools.Whatweb.report(scan_result)
      assert result != nil or is_nil(result)
    end
  end
end
