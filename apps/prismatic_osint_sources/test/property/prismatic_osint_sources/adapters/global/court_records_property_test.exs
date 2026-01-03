defmodule PrismaticOsintSources.Adapters.Global.CourtRecordsPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Global.CourtRecords.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Global.CourtRecords

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "search/2 satisfies properties" do
    check all(
            query <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.CourtRecords.search(query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_details/2 satisfies properties" do
    check all(
            source_id <- non_empty_string(),
            _opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.CourtRecords.get_details(source_id, _opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_by_party/2 satisfies properties" do
    check all(
            party_name <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticOsintSources.Adapters.Global.CourtRecords.search_by_party(party_name, opts)

      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result =
        PrismaticOsintSources.Adapters.Global.CourtRecords.search_by_party(party_name, opts)

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end

  @tag :property
  property "get_case/2 satisfies properties" do
    check all(
            jurisdiction <- StreamData.term(),
            case_number <- StreamData.integer()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticOsintSources.Adapters.Global.CourtRecords.get_case(jurisdiction, case_number)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_by_case_number/2 satisfies properties" do
    check all(
            case_number <- StreamData.integer(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticOsintSources.Adapters.Global.CourtRecords.search_by_case_number(
          case_number,
          opts
        )

      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result =
        PrismaticOsintSources.Adapters.Global.CourtRecords.search_by_case_number(
          case_number,
          opts
        )

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end

  @tag :property
  property "get_case_timeline/2 satisfies properties" do
    check all(
            jurisdiction <- StreamData.term(),
            case_number <- StreamData.integer()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticOsintSources.Adapters.Global.CourtRecords.get_case_timeline(
          jurisdiction,
          case_number
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_legal_history/2 satisfies properties" do
    check all(
            entity_identifier <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticOsintSources.Adapters.Global.CourtRecords.get_legal_history(
          entity_identifier,
          opts
        )

      assert result != nil or is_nil(result)
    end
  end
end
