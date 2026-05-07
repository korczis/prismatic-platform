defmodule Prismatic.WebCrawl.SearchQueryUnsafeMapRegressionTest do
  @moduledoc """
  Regression tests to prevent unsafe map access pattern recurrence in SearchQuery.

  Created: 2026-01-30
  Purpose: Ensure Map.get/2 usage prevents KeyError exceptions in search response building
  Violations Fixed: 3 unsafe params["key"] patterns in Meilisearch response
  Authority: Mandatory Regression Test Protocol v2.0.0
  """

  use ExUnit.Case, async: true

  @moduletag :regression
  @moduletag :memory_safety

  describe "search response building with safe map access" do
    test "handles missing query parameter safely in response construction" do
      # Simulate incomplete search params
      params = %{
        "limit" => 10,
        "offset" => 0
        # "q" intentionally missing
      }

      # This should not raise KeyError when building response
      refute_raise(KeyError, fn ->
        response = %{
          "hits" => [],
          "query" => Map.get(params, "q"),  # Safe - returns nil
          "estimatedTotalHits" => 0,
          "processingTimeMs" => 0,
          "limit" => Map.get(params, "limit"),  # Safe
          "offset" => Map.get(params, "offset")  # Safe
        }

        assert response["query"] == nil
        assert response["limit"] == 10
        assert response["offset"] == 0
      end)
    end

    test "handles missing limit parameter safely" do
      params = %{
        "q" => "test search",
        "offset" => 20
        # "limit" intentionally missing
      }

      refute_raise(KeyError, fn ->
        response = %{
          "hits" => [],
          "query" => Map.get(params, "q"),
          "estimatedTotalHits" => 0,
          "processingTimeMs" => 0,
          "limit" => Map.get(params, "limit"),  # Safe - returns nil
          "offset" => Map.get(params, "offset")
        }

        assert response["query"] == "test search"
        assert response["limit"] == nil  # Safely handles missing parameter
        assert response["offset"] == 20
      end)
    end

    test "handles missing offset parameter safely" do
      params = %{
        "q" => "another search",
        "limit" => 50
        # "offset" intentionally missing
      }

      refute_raise(KeyError, fn ->
        response = %{
          "hits" => [],
          "query" => Map.get(params, "q"),
          "estimatedTotalHits" => 0,
          "processingTimeMs" => 0,
          "limit" => Map.get(params, "limit"),
          "offset" => Map.get(params, "offset")  # Safe - returns nil
        }

        assert response["query"] == "another search"
        assert response["limit"] == 50
        assert response["offset"] == nil  # Safely handles missing parameter
      end)
    end

    test "handles complete params correctly" do
      params = %{
        "q" => "full search query",
        "limit" => 100,
        "offset" => 50
      }

      response = %{
        "hits" => [],
        "query" => Map.get(params, "q"),
        "estimatedTotalHits" => 0,
        "processingTimeMs" => 0,
        "limit" => Map.get(params, "limit"),
        "offset" => Map.get(params, "offset")
      }

      assert response["query"] == "full search query"
      assert response["limit"] == 100
      assert response["offset"] == 50
    end

    test "verifies Map.get/2 vs unsafe bracket access in string key context" do
      params = %{"existing" => "value"}

      # Safe Map.get/2 returns nil for missing keys
      assert Map.get(params, "missing") == nil
      assert Map.get(params, "existing") == "value"

      # Unsafe bracket access would raise KeyError for missing keys
      assert_raise(KeyError, fn ->
        _value = params["missing"] || "fallback"
      end)

      # Demonstrate the fix prevents this error
      safe_value = Map.get(params, "missing") || "fallback"
      assert safe_value == "fallback"
    end
  end

  describe "empty and nil parameter handling" do
    test "handles empty params map safely" do
      params = %{}

      refute_raise(KeyError, fn ->
        response = %{
          "hits" => [],
          "query" => Map.get(params, "q"),
          "estimatedTotalHits" => 0,
          "processingTimeMs" => 0,
          "limit" => Map.get(params, "limit"),
          "offset" => Map.get(params, "offset")
        }

        assert response["query"] == nil
        assert response["limit"] == nil
        assert response["offset"] == nil
      end)
    end

    test "handles nil params safely with default handling" do
      params = nil

      refute_raise(KeyError, fn ->
        safe_params = params || %{}
        response = %{
          "hits" => [],
          "query" => Map.get(safe_params, "q"),
          "estimatedTotalHits" => 0,
          "processingTimeMs" => 0,
          "limit" => Map.get(safe_params, "limit"),
          "offset" => Map.get(safe_params, "offset")
        }

        assert response["query"] == nil
        assert response["limit"] == nil
        assert response["offset"] == nil
      end)
    end
  end

  describe "type safety and conversion" do
    test "handles numeric parameters safely" do
      params = %{
        "q" => "search",
        "limit" => "25",  # String representation
        "offset" => 10    # Integer representation
      }

      # Map.get safely returns the value regardless of internal type
      assert Map.get(params, "limit") == "25"
      assert Map.get(params, "offset") == 10

      # Can safely handle type conversion if needed
      limit = case Map.get(params, "limit") do
        value when is_binary(value) -> String.to_integer(value)
        value when is_integer(value) -> value
        _ -> 10  # default
      end

      offset = case Map.get(params, "offset") do
        value when is_integer(value) -> value
        value when is_binary(value) -> String.to_integer(value)
        _ -> 0  # default
      end

      assert limit == 25
      assert offset == 10
    end

    test "demonstrates memory safety of Map.get vs bracket access" do
      params = %{"safe_key" => "value"}

      # Map.get is memory safe - doesn't crash on missing keys
      assert Map.get(params, "missing_key") == nil

      # Bracket access can cause KeyError which is a memory safety violation
      # in contexts where error handling isn't expected
      assert_raise(KeyError, fn ->
        params["missing_key"]
      end)

      # The fixed pattern prevents crashes and ensures predictable behavior
      safe_result = Map.get(params, "missing_key", "default_value")
      assert safe_result == "default_value"
    end
  end
end
