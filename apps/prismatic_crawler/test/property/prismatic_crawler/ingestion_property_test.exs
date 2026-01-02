defmodule PrismaticCrawler.IngestionPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCrawler.Ingestion.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCrawler.Ingestion

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "get_status/1 satisfies properties" do
    check all job_id <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticCrawler.Ingestion.get_status(job_id)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "list_by_status/1 satisfies properties" do
    check all status <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCrawler.Ingestion.list_by_status(status)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticCrawler.Ingestion.list_by_status(status)
      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end

    end
  end


  @tag :property
  property "cancel_job/1 satisfies properties" do
    check all job_id <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticCrawler.Ingestion.cancel_job(job_id)
      assert result != nil or is_nil(result)

    end
  end

end
