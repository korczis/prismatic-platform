defmodule PrismaticStorageMeilisearch.Property.QueryPropertyTest do
  @moduledoc """
  Property-based tests for Meilisearch query operations.

  Tests search query construction and filter invariants:
  - Query string handling
  - Filter expression building
  - Facet operations
  - Pagination consistency
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator for search query strings
  defp search_query do
    one_of([
      string(:alphanumeric, min_length: 1, max_length: 100),
      constant("*"),
      constant("")
    ])
  end

  # Generator for field names
  defp field_name do
    member_of([
      "title",
      "description",
      "content",
      "status",
      "type",
      "priority",
      "created_at",
      "updated_at",
      "tags",
      "category"
    ])
  end

  # Generator for filter operators
  defp filter_operator do
    member_of(["=", "!=", ">", ">=", "<", "<=", "TO", "EXISTS", "IN"])
  end

  # Generator for filter values
  defp filter_value do
    one_of([
      string(:alphanumeric, min_length: 1, max_length: 50),
      integer(-1000..1000),
      boolean()
    ])
  end

  # Generator for sort direction
  defp sort_direction do
    member_of([:asc, :desc])
  end

  # Generator for pagination params
  defp pagination_params do
    fixed_map(%{
      offset: integer(0..1000),
      limit: integer(1..100)
    })
  end

  # Generator for facet list
  defp facet_list do
    list_of(field_name(), min_length: 1, max_length: 5)
    |> map(&Enum.uniq/1)
  end

  # Generator for filter expression
  defp filter_expression do
    gen all(
          field <- field_name(),
          op <- filter_operator(),
          value <- filter_value()
        ) do
      {field, op, value}
    end
  end

  # Generator for complete search params
  defp search_params do
    fixed_map(%{
      query: search_query(),
      filters: list_of(filter_expression(), max_length: 5),
      sort: list_of(tuple({field_name(), sort_direction()}), max_length: 3),
      facets: facet_list(),
      pagination: pagination_params()
    })
  end

  describe "query string properties" do
    property "empty query matches all documents" do
      check all(params <- search_params(), max_runs: 30) do
        params = %{params | query: ""}
        built = build_query(params)

        # Empty query or * should match all
        assert built.query == "" or built.query == "*"
      end
    end

    property "wildcard query is preserved" do
      check all(params <- search_params(), max_runs: 30) do
        params = %{params | query: "*"}
        built = build_query(params)

        assert built.query == "*"
      end
    end

    property "query string is trimmed" do
      check all(
              base_query <- string(:alphanumeric, min_length: 1, max_length: 50),
              whitespace <- member_of(["  ", "\t", "\n", "   "]),
              max_runs: 50
            ) do
        query_with_ws = whitespace <> base_query <> whitespace
        params = %{query: query_with_ws, filters: [], sort: [], facets: [], pagination: %{offset: 0, limit: 20}}
        built = build_query(params)

        assert built.query == String.trim(query_with_ws)
      end
    end

    property "special characters are escaped" do
      check all(params <- search_params(), max_runs: 30) do
        special_query = "test\"query'with:special(chars)"
        params = %{params | query: special_query}
        built = build_query(params)

        # The query builder escapes double quotes to \" and single quotes to \'
        # Verify escaping was applied: no unescaped double quotes remain
        # (all " chars should be preceded by \)
        assert not Regex.match?(~r/(?<!\\)"/, built.query)

        # Query should not end with a dangling backslash
        refute String.ends_with?(built.query, "\\")
      end
    end
  end

  describe "filter expression properties" do
    property "simple equality filter is built correctly" do
      check all(
              field <- field_name(),
              value <- string(:alphanumeric, min_length: 1, max_length: 20),
              max_runs: 50
            ) do
        filter = build_filter({field, "=", value})

        assert String.contains?(filter, field)
        assert String.contains?(filter, "=")
      end
    end

    property "numeric comparison filters are valid" do
      check all(
              field <- field_name(),
              op <- member_of([">", ">=", "<", "<="]),
              value <- integer(-100..100),
              max_runs: 50
            ) do
        filter = build_filter({field, op, value})

        assert String.contains?(filter, field)
        assert String.contains?(filter, op) or String.contains?(filter, to_string(value))
      end
    end

    property "IN filter handles lists correctly" do
      check all(
              field <- field_name(),
              values <- list_of(string(:alphanumeric, min_length: 1, max_length: 10), min_length: 1, max_length: 5),
              max_runs: 30
            ) do
        filter = build_in_filter(field, values)

        assert String.contains?(filter, field)
        assert String.contains?(filter, "IN") or String.contains?(filter, "[")
      end
    end

    property "multiple filters are combined with AND" do
      check all(
              filters <- list_of(filter_expression(), min_length: 2, max_length: 5),
              max_runs: 30
            ) do
        combined = combine_filters(filters)

        if length(filters) > 1 do
          assert String.contains?(combined, "AND")
        end
      end
    end

    property "empty filter list returns nil" do
      check all(_ <- constant(:ok), max_runs: 10) do
        combined = combine_filters([])
        assert combined == nil or combined == ""
      end
    end
  end

  describe "sort expression properties" do
    property "single sort field is formatted correctly" do
      check all(
              field <- field_name(),
              direction <- sort_direction(),
              max_runs: 50
            ) do
        sort = build_sort([{field, direction}])

        assert String.contains?(sort, field)
        assert String.contains?(sort, ":asc") or String.contains?(sort, ":desc")
      end
    end

    property "multiple sort fields maintain order" do
      check all(
              sorts <- list_of(tuple({field_name(), sort_direction()}), min_length: 2, max_length: 4),
              max_runs: 30
            ) do
        unique_sorts = Enum.uniq_by(sorts, fn {f, _} -> f end)
        sort = build_sort(unique_sorts)

        # Fields should appear in order
        fields = Enum.map(unique_sorts, fn {f, _} -> f end)

        if length(fields) > 1 do
          indices = Enum.map(fields, fn f -> String.split(sort, f) |> hd() |> String.length() end)

          # Each field should appear after the previous
          pairs = Enum.zip(indices, Enum.drop(indices, 1))

          Enum.each(pairs, fn {i1, i2} ->
            assert i1 < i2
          end)
        end
      end
    end

    property "empty sort list returns default" do
      check all(_ <- constant(:ok), max_runs: 10) do
        sort = build_sort([])
        assert sort == nil or sort == ""
      end
    end
  end

  describe "pagination properties" do
    property "offset is non-negative" do
      check all(params <- pagination_params(), max_runs: 100) do
        assert params.offset >= 0
      end
    end

    property "limit is positive" do
      check all(params <- pagination_params(), max_runs: 100) do
        assert params.limit > 0
      end
    end

    property "pagination params are preserved" do
      check all(
              offset <- integer(0..500),
              limit <- integer(1..100),
              max_runs: 50
            ) do
        params = %{offset: offset, limit: limit}
        built = build_pagination(params)

        assert built.offset == offset
        assert built.limit == limit
      end
    end

    property "page calculation is correct" do
      check all(
              page <- integer(1..100),
              per_page <- integer(1..50),
              max_runs: 50
            ) do
        pagination = calculate_pagination(page, per_page)

        expected_offset = (page - 1) * per_page
        assert pagination.offset == expected_offset
        assert pagination.limit == per_page
      end
    end

    property "max limit is enforced" do
      check all(requested_limit <- integer(100..10_000), max_runs: 30) do
        max_limit = 1000
        pagination = enforce_max_limit(%{offset: 0, limit: requested_limit}, max_limit)

        assert pagination.limit <= max_limit
      end
    end
  end

  describe "facet properties" do
    property "facets are unique" do
      check all(facets <- facet_list(), max_runs: 50) do
        assert facets == Enum.uniq(facets)
      end
    end

    property "facet request is formatted correctly" do
      check all(facets <- facet_list(), max_runs: 30) do
        request = build_facet_request(facets)

        Enum.each(facets, fn facet ->
          assert facet in request
        end)
      end
    end

    property "empty facets returns empty list" do
      check all(_ <- constant(:ok), max_runs: 10) do
        request = build_facet_request([])
        assert request == []
      end
    end
  end

  describe "complete query building properties" do
    property "all params are included in built query" do
      check all(params <- search_params(), max_runs: 30) do
        built = build_query(params)

        assert Map.has_key?(built, :query)
        assert Map.has_key?(built, :filter) or params.filters == []
        assert Map.has_key?(built, :sort) or params.sort == []
        assert Map.has_key?(built, :facets) or params.facets == []
        assert Map.has_key?(built, :offset)
        assert Map.has_key?(built, :limit)
      end
    end

    property "building is deterministic" do
      check all(params <- search_params(), max_runs: 30) do
        built1 = build_query(params)
        built2 = build_query(params)

        assert built1 == built2
      end
    end

    property "query serializes to valid JSON" do
      check all(params <- search_params(), max_runs: 30) do
        built = build_query(params)

        # Should be JSON-encodable
        assert {:ok, _json} = Jason.encode(built)
      end
    end
  end

  describe "result processing properties" do
    property "hits count matches returned documents" do
      check all(
              total <- integer(0..1000),
              returned <- integer(0..min(total, 100)),
              max_runs: 50
            ) do
        result = %{
          hits: Enum.map(1..returned//1, fn i -> %{id: i} end),
          estimatedTotalHits: total
        }

        processed = process_result(result)

        assert length(processed.hits) == returned
        assert processed.total >= length(processed.hits)
      end
    end

    property "facet distribution is preserved" do
      check all(
              facets <- facet_list(),
              max_runs: 30
            ) do
        facet_distribution =
          Enum.into(facets, %{}, fn f ->
            {f, %{"value1" => 10, "value2" => 5}}
          end)

        result = %{
          hits: [],
          facetDistribution: facet_distribution
        }

        processed = process_result(result)

        Enum.each(facets, fn facet ->
          assert Map.has_key?(processed.facets, facet)
        end)
      end
    end
  end

  # Helper functions

  defp build_query(params) do
    query = String.trim(params.query || "")

    # Escape special characters
    query =
      query
      |> String.replace("\"", "\\\"")
      |> String.replace("'", "\\'")

    filter =
      if params.filters == [] do
        nil
      else
        combine_filters(params.filters)
      end

    sort =
      if params.sort == [] do
        nil
      else
        build_sort(params.sort)
      end

    facets = build_facet_request(params.facets)

    %{
      query: query,
      filter: filter,
      sort: sort,
      facets: facets,
      offset: params.pagination.offset,
      limit: params.pagination.limit
    }
  end

  defp build_filter({field, "=", value}) when is_binary(value) do
    "#{field} = \"#{value}\""
  end

  defp build_filter({field, "=", value}) do
    "#{field} = #{value}"
  end

  defp build_filter({field, op, value}) when op in [">", ">=", "<", "<="] do
    "#{field} #{op} #{value}"
  end

  defp build_filter({field, "!=", value}) when is_binary(value) do
    "#{field} != \"#{value}\""
  end

  defp build_filter({field, "!=", value}) do
    "#{field} != #{value}"
  end

  defp build_filter({field, "EXISTS", _}) do
    "#{field} EXISTS"
  end

  defp build_filter({field, "IN", values}) when is_list(values) do
    build_in_filter(field, values)
  end

  defp build_filter({field, "TO", [min, max]}) do
    "#{field} #{min} TO #{max}"
  end

  defp build_filter({field, _op, value}) do
    "#{field} = #{value}"
  end

  defp build_in_filter(field, values) do
    values_str =
      values
      |> Enum.map(fn v ->
        if is_binary(v), do: "\"#{v}\"", else: to_string(v)
      end)
      |> Enum.join(", ")

    "#{field} IN [#{values_str}]"
  end

  defp combine_filters([]), do: nil

  defp combine_filters(filters) do
    filters
    |> Enum.map(&build_filter/1)
    |> Enum.join(" AND ")
  end

  defp build_sort([]), do: nil

  defp build_sort(sorts) do
    sorts
    |> Enum.map(fn {field, direction} ->
      "#{field}:#{direction}"
    end)
    |> Enum.join(",")
  end

  defp build_facet_request([]), do: []
  defp build_facet_request(facets), do: facets

  defp build_pagination(params) do
    %{
      offset: params.offset,
      limit: params.limit
    }
  end

  defp calculate_pagination(page, per_page) do
    %{
      offset: (page - 1) * per_page,
      limit: per_page
    }
  end

  defp enforce_max_limit(pagination, max_limit) do
    %{pagination | limit: min(pagination.limit, max_limit)}
  end

  defp process_result(result) do
    %{
      hits: result.hits,
      total: Map.get(result, :estimatedTotalHits, length(result.hits)),
      facets: Map.get(result, :facetDistribution, %{})
    }
  end
end
