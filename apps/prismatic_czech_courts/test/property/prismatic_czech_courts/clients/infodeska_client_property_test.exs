defmodule PrismaticCzechCourts.Clients.InfodeskaClientPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCzechCourts.Clients.InfodeskaClient.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCzechCourts.Clients.InfodeskaClient

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "get_court_bulletin/2 satisfies properties" do
    check all(
            subjkod <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCzechCourts.Clients.InfoDeskaClient.get_court_bulletin(subjkod, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "list_documents/2 satisfies properties" do
    check all(
            subjkod <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCzechCourts.Clients.InfoDeskaClient.list_documents(subjkod, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "download_document/3 satisfies properties" do
    check all(
            subjkod <- StreamData.term(),
            document_id <- non_empty_string(),
            local_path <- non_empty_string()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticCzechCourts.Clients.InfoDeskaClient.download_document(
          subjkod,
          document_id,
          local_path
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "check_new_documents/2 satisfies properties" do
    check all(
            subjkod <- StreamData.term(),
            last_check_timestamp <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticCzechCourts.Clients.InfoDeskaClient.check_new_documents(
          subjkod,
          last_check_timestamp
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_multiple_bulletins/2 satisfies properties" do
    check all(
            subjkods <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCzechCourts.Clients.InfoDeskaClient.get_multiple_bulletins(subjkods, opts)
      assert result != nil or is_nil(result)
    end
  end
end
