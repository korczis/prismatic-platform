defmodule PrismaticOsintSources.Adapters.Czech.DatoveSchrankyPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Czech.DatoveSchranky.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Runs by default, unlike the RZP and RES property files.
  #
  # It was excluded here too, on the reasoning that its assertions —
  # `result != nil or is_nil(result)`, true for every value — proved nothing.
  # That reasoning was wrong: a property that asserts nothing still *runs* the
  # code, and a crash fails the test whatever the assertion says. Excluding it
  # hid a real FunctionClauseError, raised because several public functions were
  # guarded on a binary with no fallback clause.
  #
  # It also stays offline in practice. This adapter's name path refuses without
  # issuing a request, and neither StreamData.term() nor a random alphanumeric
  # string realistically produces the eight digits the IČO path needs, so the
  # whole file completes in under two seconds without touching the network.

  alias PrismaticOsintSources.Adapters.Czech.DatoveSchranky

  @tag :property
  property "search/2 satisfies properties" do
    check all(
            query <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.DatoveSchranky.search(query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_details/2 satisfies properties" do
    check all(
            source_id <- StreamData.string(:alphanumeric, min_length: 1),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.DatoveSchranky.get_details(source_id, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_mailbox/2 satisfies properties" do
    check all(
            query <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.DatoveSchranky.search_mailbox(query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_by_id/1 satisfies properties" do
    check all(isds_id <- StreamData.string(:alphanumeric, min_length: 1)) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.DatoveSchranky.get_by_id(isds_id)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticOsintSources.Adapters.Czech.DatoveSchranky.get_by_id(isds_id)

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end

  @tag :property
  property "search_by_ico/2 satisfies properties" do
    check all(
            ico <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.DatoveSchranky.search_by_ico(ico, opts)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticOsintSources.Adapters.Czech.DatoveSchranky.search_by_ico(ico, opts)

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end

  @tag :property
  property "search_by_name/2 satisfies properties" do
    check all(
            name <- StreamData.string(:alphanumeric, min_length: 1),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.DatoveSchranky.search_by_name(name, opts)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticOsintSources.Adapters.Czech.DatoveSchranky.search_by_name(name, opts)

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end

  @tag :property
  property "search_by_id/1 satisfies properties" do
    check all(isds_id <- StreamData.string(:alphanumeric, min_length: 1)) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.DatoveSchranky.search_by_id(isds_id)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticOsintSources.Adapters.Czech.DatoveSchranky.search_by_id(isds_id)

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end

  @tag :property
  property "get_status/1 satisfies properties" do
    check all(isds_id <- StreamData.string(:alphanumeric, min_length: 1)) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.DatoveSchranky.get_status(isds_id)
      assert result != nil or is_nil(result)
    end
  end
end
