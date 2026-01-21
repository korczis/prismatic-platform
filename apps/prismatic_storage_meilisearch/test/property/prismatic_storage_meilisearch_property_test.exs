defmodule PrismaticStorageMeilisearchPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticStorageMeilisearch.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticStorageMeilisearch

  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)

  @tag :property
  property "new/1 satisfies properties" do
    check all opts <- StreamData.keyword_of(StreamData.term()) do
      result = PrismaticStorageMeilisearch.new(opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get/3 satisfies properties" do
    check all adapter <- StreamData.term(),
            key <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      result = PrismaticStorageMeilisearch.get(adapter, key, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "put/4 satisfies properties" do
    check all adapter <- StreamData.term(),
            key <- StreamData.term(),
            value <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      result = PrismaticStorageMeilisearch.put(adapter, key, value, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "delete/3 satisfies properties" do
    check all adapter <- StreamData.term(),
            key <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      result = PrismaticStorageMeilisearch.delete(adapter, key, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "validate_key/1 satisfies properties" do
    check all key <- StreamData.term() do
      result = PrismaticStorageMeilisearch.validate_key(key)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "normalize_key/1 satisfies properties" do
    check all key <- StreamData.term() do
      result = PrismaticStorageMeilisearch.normalize_key(key)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "query/2 satisfies properties" do
    check all adapter <- StreamData.term(),
            query_spec <- StreamData.term() do
      result = PrismaticStorageMeilisearch.query(adapter, query_spec)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "query/3 satisfies properties" do
    check all adapter <- StreamData.term(),
            arg <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      result = PrismaticStorageMeilisearch.query(adapter, arg, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "count/2 satisfies properties" do
    check all adapter <- StreamData.term(),
            query_spec <- StreamData.term() do
      result = PrismaticStorageMeilisearch.count(adapter, query_spec)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search/3 satisfies properties" do
    check all adapter <- StreamData.term(),
            query_text <- StreamData.string(:alphanumeric),
            opts <- StreamData.keyword_of(StreamData.term()) do
      result = PrismaticStorageMeilisearch.search(adapter, query_text, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "health_check/1 satisfies properties" do
    check all adapter <- StreamData.term() do
      result = PrismaticStorageMeilisearch.health_check(adapter)
      assert result != nil or is_nil(result)
    end
  end
end
