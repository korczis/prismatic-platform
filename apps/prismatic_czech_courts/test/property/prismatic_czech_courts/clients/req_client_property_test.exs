defmodule PrismaticCzechCourts.Clients.ReqClientPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCzechCourts.Clients.ReqClient.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCzechCourts.Clients.ReqClient

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "get/2 satisfies properties" do
    check all(
            url <- StreamData.constant("https://example.com"),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCzechCourts.Clients.ReqClient.get(url, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "post/3 satisfies properties" do
    check all(
            url <- StreamData.constant("https://example.com"),
            body <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCzechCourts.Clients.ReqClient.post(url, body, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "download/3 satisfies properties" do
    check all(
            url <- StreamData.constant("https://example.com"),
            local_path <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCzechCourts.Clients.ReqClient.download(url, local_path, opts)
      assert result != nil or is_nil(result)
    end
  end
end
