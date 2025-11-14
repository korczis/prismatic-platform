defmodule Prismatic.WebCrawl.SearchQueryTest do
  use ExUnit.Case, async: true

  alias Prismatic.WebCrawl.SearchQuery

  describe "new/1" do
    test "creates query with search text" do
      query = SearchQuery.new("elixir programming")

      assert query.query == "elixir programming"
      assert query.filters == []
      assert query.sort == []
      assert query.page == 1
      assert query.per_page == 20
    end

    test "creates query with empty search text" do
      query = SearchQuery.new("")

      assert query.query == ""
    end

    test "trims whitespace from query" do
      query = SearchQuery.new("  elixir  ")

      assert query.query == "elixir"
    end

    test "creates query with default parameters" do
      query = SearchQuery.new()

      assert query.query == ""
      assert query.filters == []
      assert query.sort == []
      assert query.page == 1
      assert query.per_page == 20
      assert query.facets == []
      assert query.attributes_to_highlight == []
      assert query.highlight_pre_tag == "<mark>"
      assert query.highlight_post_tag == "</mark>"
    end
  end

  describe "filter_by_domain/3" do
    test "adds exact domain filter" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.filter_by_domain("example.com")

      assert query.filters == ["domain = \"example.com\""]
    end

    test "adds prefix domain filter" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.filter_by_domain("docs.", match: :prefix)

      assert query.filters == ["domain ^= \"docs.\""]
    end

    test "escapes quotes in domain" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.filter_by_domain("exam\"ple.com")

      assert query.filters == ["domain = \"exam\\\"ple.com\""]
    end

    test "chains multiple domain filters" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.filter_by_domain("example.com")
        |> SearchQuery.filter_by_domain("test.com")

      assert length(query.filters) == 2
      assert "domain = \"example.com\"" in query.filters
      assert "domain = \"test.com\"" in query.filters
    end
  end

  describe "filter_by_tags/3" do
    test "adds ANY tag filter (default)" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.filter_by_tags(["elixir", "phoenix"])

      assert query.filters == ["(tags = \"elixir\" OR tags = \"phoenix\")"]
    end

    test "adds ALL tag filter" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.filter_by_tags(["elixir", "otp"], match: :all)

      assert query.filters == ["tags = \"elixir\" AND tags = \"otp\""]
    end

    test "handles single tag" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.filter_by_tags(["tutorial"])

      assert query.filters == ["(tags = \"tutorial\")"]
    end

    test "chains tag filters" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.filter_by_tags(["elixir"])
        |> SearchQuery.filter_by_tags(["beginner"], match: :all)

      assert length(query.filters) == 2
    end
  end

  describe "filter_by_quality/2" do
    test "adds minimum quality filter" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.filter_by_quality(min: 0.7)

      assert query.filters == ["quality_score >= 0.7"]
    end

    test "adds maximum quality filter" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.filter_by_quality(max: 0.9)

      assert query.filters == ["quality_score <= 0.9"]
    end

    test "adds range quality filter" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.filter_by_quality(min: 0.5, max: 0.9)

      assert query.filters == ["(quality_score >= 0.5 AND quality_score <= 0.9)"]
    end

    test "returns unchanged query when no options provided" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.filter_by_quality([])

      assert query.filters == []
    end
  end

  describe "filter_by_date/2" do
    test "adds after date filter with DateTime" do
      after_date = ~U[2025-01-01 00:00:00Z]

      query =
        SearchQuery.new("test")
        |> SearchQuery.filter_by_date(after: after_date)

      expected_timestamp = DateTime.to_unix(after_date)
      assert query.filters == ["crawled_at >= #{expected_timestamp}"]
    end

    test "adds before date filter with DateTime" do
      before_date = ~U[2025-12-31 23:59:59Z]

      query =
        SearchQuery.new("test")
        |> SearchQuery.filter_by_date(before: before_date)

      expected_timestamp = DateTime.to_unix(before_date)
      assert query.filters == ["crawled_at <= #{expected_timestamp}"]
    end

    test "adds date range filter" do
      after_date = ~U[2025-01-01 00:00:00Z]
      before_date = ~U[2025-12-31 23:59:59Z]

      query =
        SearchQuery.new("test")
        |> SearchQuery.filter_by_date(after: after_date, before: before_date)

      after_ts = DateTime.to_unix(after_date)
      before_ts = DateTime.to_unix(before_date)

      assert query.filters == [
               "(crawled_at >= #{after_ts} AND crawled_at <= #{before_ts})"
             ]
    end

    test "accepts Unix timestamps" do
      timestamp = 1_704_067_200

      query =
        SearchQuery.new("test")
        |> SearchQuery.filter_by_date(after: timestamp)

      assert query.filters == ["crawled_at >= #{timestamp}"]
    end
  end

  describe "filter_by_language/2" do
    test "adds language filter" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.filter_by_language("en")

      assert query.filters == ["language = \"en\""]
    end

    test "handles multiple language filters" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.filter_by_language("en")
        |> SearchQuery.filter_by_language("cs")

      assert length(query.filters) == 2
    end
  end

  describe "exclude_duplicates/1" do
    test "adds duplicate exclusion filter" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.exclude_duplicates()

      assert query.filters == ["is_duplicate = false"]
    end
  end

  describe "sort_by/3" do
    test "adds quality score sort descending" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.sort_by(:quality_score, :desc)

      assert query.sort == ["quality_score:desc"]
    end

    test "adds crawled_at sort ascending" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.sort_by(:crawled_at, :asc)

      assert query.sort == ["crawled_at:asc"]
    end

    test "adds word_count sort" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.sort_by(:word_count, :desc)

      assert query.sort == ["word_count:desc"]
    end

    test "defaults to descending order" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.sort_by(:quality_score)

      assert query.sort == ["quality_score:desc"]
    end

    test "chains multiple sorts for secondary sorting" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.sort_by(:quality_score, :desc)
        |> SearchQuery.sort_by(:crawled_at, :desc)

      assert query.sort == ["quality_score:desc", "crawled_at:desc"]
    end
  end

  describe "paginate/2" do
    test "sets page and per_page" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.paginate(page: 3, per_page: 50)

      assert query.page == 3
      assert query.per_page == 50
    end

    test "uses default per_page when not specified" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.paginate(page: 2)

      assert query.page == 2
      assert query.per_page == 20
    end

    test "enforces minimum page number" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.paginate(page: 0)

      assert query.page == 1
    end

    test "enforces maximum per_page" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.paginate(per_page: 200)

      assert query.per_page == 100
    end

    test "handles negative page number" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.paginate(page: -5)

      assert query.page == 1
    end
  end

  describe "with_facets/2" do
    test "sets facet fields" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.with_facets(["domain", "tags", "language"])

      assert query.facets == ["domain", "tags", "language"]
    end

    test "replaces existing facets" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.with_facets(["domain"])
        |> SearchQuery.with_facets(["tags"])

      assert query.facets == ["tags"]
    end

    test "accepts empty facet list" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.with_facets([])

      assert query.facets == []
    end
  end

  describe "highlight/3" do
    test "sets highlight fields" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.highlight(["title", "content"])

      assert query.attributes_to_highlight == ["title", "content"]
      assert query.highlight_pre_tag == "<mark>"
      assert query.highlight_post_tag == "</mark>"
    end

    test "uses default fields when not specified" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.highlight()

      assert query.attributes_to_highlight == ["title", "content", "summary"]
    end

    test "sets custom highlight tags" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.highlight(["title"], pre_tag: "<em>", post_tag: "</em>")

      assert query.highlight_pre_tag == "<em>"
      assert query.highlight_post_tag == "</em>"
    end

    test "replaces existing highlight configuration" do
      query =
        SearchQuery.new("test")
        |> SearchQuery.highlight(["title"])
        |> SearchQuery.highlight(["content"])

      assert query.attributes_to_highlight == ["content"]
    end
  end

  describe "build_search_params/1 (integration)" do
    test "builds complete search parameters" do
      query =
        SearchQuery.new("elixir programming")
        |> SearchQuery.filter_by_domain("elixir-lang.org")
        |> SearchQuery.filter_by_tags(["tutorial"])
        |> SearchQuery.filter_by_quality(min: 0.7)
        |> SearchQuery.sort_by(:quality_score, :desc)
        |> SearchQuery.paginate(page: 2, per_page: 30)
        |> SearchQuery.with_facets(["domain", "tags"])
        |> SearchQuery.highlight(["title", "content"])

      params = :erlang.apply(SearchQuery, :build_search_params, [query])

      assert params["q"] == "elixir programming"
      assert params["limit"] == 30
      # (page 2 - 1) * 30
      assert params["offset"] == 30
      assert String.contains?(params["filter"], "domain = \"elixir-lang.org\"")
      assert String.contains?(params["filter"], "tags = \"tutorial\"")
      assert String.contains?(params["filter"], "quality_score >= 0.7")
      assert params["sort"] == ["quality_score:desc"]
      assert params["facets"] == ["domain", "tags"]
      assert params["attributesToHighlight"] == ["title", "content"]
      assert params["highlightPreTag"] == "<mark>"
      assert params["highlightPostTag"] == "</mark>"
    end

    test "omits empty filters" do
      query = SearchQuery.new("test")

      params = :erlang.apply(SearchQuery, :build_search_params, [query])

      refute Map.has_key?(params, "filter")
    end

    test "omits empty sorts" do
      query = SearchQuery.new("test")

      params = :erlang.apply(SearchQuery, :build_search_params, [query])

      refute Map.has_key?(params, "sort")
    end

    test "omits empty facets" do
      query = SearchQuery.new("test")

      params = :erlang.apply(SearchQuery, :build_search_params, [query])

      refute Map.has_key?(params, "facets")
    end

    test "omits highlight when no fields specified" do
      query = SearchQuery.new("test")

      params = :erlang.apply(SearchQuery, :build_search_params, [query])

      refute Map.has_key?(params, "attributesToHighlight")
      refute Map.has_key?(params, "highlightPreTag")
      refute Map.has_key?(params, "highlightPostTag")
    end
  end

  describe "complex filter combinations" do
    test "combines multiple filter types with AND logic" do
      query =
        SearchQuery.new("tutorial")
        |> SearchQuery.filter_by_domain("example.com")
        |> SearchQuery.filter_by_tags(["elixir"])
        |> SearchQuery.filter_by_quality(min: 0.8)
        |> SearchQuery.filter_by_language("en")
        |> SearchQuery.exclude_duplicates()

      assert length(query.filters) == 5

      params = :erlang.apply(SearchQuery, :build_search_params, [query])

      filter_string = params["filter"]
      assert String.contains?(filter_string, "domain = \"example.com\"")
      assert String.contains?(filter_string, "tags = \"elixir\"")
      assert String.contains?(filter_string, "quality_score >= 0.8")
      assert String.contains?(filter_string, "language = \"en\"")
      assert String.contains?(filter_string, "is_duplicate = false")
      assert String.contains?(filter_string, " AND ")
    end

    test "builds pagination offset correctly for various pages" do
      pages = [
        {1, 20, 0},
        {2, 20, 20},
        {5, 50, 200},
        {10, 10, 90}
      ]

      Enum.each(pages, fn {page, per_page, expected_offset} ->
        query = SearchQuery.new("test") |> SearchQuery.paginate(page: page, per_page: per_page)

        params = :erlang.apply(SearchQuery, :build_search_params, [query])

        assert params["offset"] == expected_offset
        assert params["limit"] == per_page
      end)
    end
  end

  describe "format_search_results/2" do
    test "formats Meilisearch response correctly" do
      response = %{
        "hits" => [
          %{"id" => "1", "title" => "Test 1"},
          %{"id" => "2", "title" => "Test 2"}
        ],
        "query" => "test",
        "estimatedTotalHits" => 42,
        "processingTimeMs" => 12
      }

      query = SearchQuery.new("test") |> SearchQuery.paginate(page: 1, per_page: 20)

      result = :erlang.apply(SearchQuery, :format_search_results, [response, query])

      assert result.hits == response["hits"]
      assert result.query == "test"
      assert result.total_hits == 42
      assert result.page == 1
      assert result.per_page == 20
      # ceil(42 / 20)
      assert result.total_pages == 3
      assert result.processing_time_ms == 12
    end

    test "calculates total pages correctly" do
      test_cases = [
        {100, 20, 5},
        {101, 20, 6},
        {50, 20, 3},
        {10, 20, 1},
        {0, 20, 0}
      ]

      Enum.each(test_cases, fn {total_hits, per_page, expected_pages} ->
        response = %{"estimatedTotalHits" => total_hits}
        query = SearchQuery.new("test") |> SearchQuery.paginate(per_page: per_page)

        result = :erlang.apply(SearchQuery, :format_search_results, [response, query])

        assert result.total_pages == expected_pages
      end)
    end

    test "handles facet distribution" do
      response = %{
        "hits" => [],
        "query" => "test",
        "estimatedTotalHits" => 0,
        "facetDistribution" => %{
          "domain" => %{"example.com" => 5, "test.com" => 3},
          "tags" => %{"elixir" => 10, "tutorial" => 7}
        }
      }

      query = SearchQuery.new("test")

      result = :erlang.apply(SearchQuery, :format_search_results, [response, query])

      assert result.facets["domain"]["example.com"] == 5
      assert result.facets["tags"]["elixir"] == 10
    end

    test "handles missing optional fields" do
      response = %{
        "hits" => [],
        "query" => "test"
      }

      query = SearchQuery.new("test")

      result = :erlang.apply(SearchQuery, :format_search_results, [response, query])

      assert result.total_hits == 0
      assert result.facets == %{}
      assert result.processing_time_ms == 0
    end
  end

  describe "execute/2 integration" do
    # Skip until Meilisearch is available
    @tag :skip
    test "executes search query successfully" do
      query =
        SearchQuery.new("elixir")
        |> SearchQuery.filter_by_domain("elixir-lang.org")
        |> SearchQuery.paginate(page: 1, per_page: 20)

      assert {:ok, results} = SearchQuery.execute(query)
      assert is_list(results.hits)
      assert is_integer(results.total_hits)
      assert results.page == 1
      assert results.per_page == 20
    end

    @tag :skip
    test "handles empty results" do
      query = SearchQuery.new("nonexistent_query_xyz_123")

      assert {:ok, results} = SearchQuery.execute(query)
      assert results.hits == []
      assert results.total_hits == 0
    end

    @tag :skip
    test "uses custom index name" do
      query = SearchQuery.new("test")

      assert {:ok, _results} = SearchQuery.execute(query, index_name: "custom_index")
    end

    @tag :skip
    test "returns error on Meilisearch failure" do
      query = SearchQuery.new("test")

      assert {:error, _reason} = SearchQuery.execute(query)
    end
  end
end
