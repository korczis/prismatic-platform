# credo:disable-for-this-file Credo.Check.Regression.StringToAtomMemoryLeak
# Why: Whitelisted domain/complexity/sort filter values from fixed string enums.
defmodule PrismaticWeb.Types.GlossaryTypesTest do
  @moduledoc """
  Comprehensive test suite for PrismaticWeb.Types.GlossaryTypes.

  Tests all type constructors, validators, error cases, and edge cases
  with 100% function coverage following NMND doctrine.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticWeb.Types.GlossaryTypes

  describe "type guards and validators" do
    test "valid_term_slug?/1 validates correct slugs" do
      assert GlossaryTypes.valid_term_slug?("test")
      assert GlossaryTypes.valid_term_slug?("api-security")
      assert GlossaryTypes.valid_term_slug?("oauth2")
      assert GlossaryTypes.valid_term_slug?("machine-learning-ops")
      assert GlossaryTypes.valid_term_slug?("a1b2c3")
      # Regex requires at least 2 chars: ^[a-z0-9][a-z0-9-]*[a-z0-9]$
      assert GlossaryTypes.valid_term_slug?("ab")
      assert GlossaryTypes.valid_term_slug?(String.duplicate("a", 100))
    end

    test "valid_term_slug?/1 rejects invalid slugs" do
      refute GlossaryTypes.valid_term_slug?("")
      # regex requires min 2 chars
      refute GlossaryTypes.valid_term_slug?("a")
      refute GlossaryTypes.valid_term_slug?("-start")
      refute GlossaryTypes.valid_term_slug?("end-")
      refute GlossaryTypes.valid_term_slug?("UPPERCASE")
      refute GlossaryTypes.valid_term_slug?("spaces here")
      refute GlossaryTypes.valid_term_slug?("special@chars")
      refute GlossaryTypes.valid_term_slug?("under_score")
      refute GlossaryTypes.valid_term_slug?(String.duplicate("a", 101))
      refute GlossaryTypes.valid_term_slug?(nil)
      refute GlossaryTypes.valid_term_slug?(123)
      refute GlossaryTypes.valid_term_slug?(%{})
    end

    test "valid_complexity?/1 validates complexity levels" do
      assert GlossaryTypes.valid_complexity?(:beginner)
      assert GlossaryTypes.valid_complexity?(:intermediate)
      assert GlossaryTypes.valid_complexity?(:advanced)
      assert GlossaryTypes.valid_complexity?(:expert)

      refute GlossaryTypes.valid_complexity?(:novice)
      refute GlossaryTypes.valid_complexity?("beginner")
      refute GlossaryTypes.valid_complexity?(nil)
      refute GlossaryTypes.valid_complexity?({})
    end

    test "valid_chart_type?/1 validates chart types" do
      assert GlossaryTypes.valid_chart_type?(:line)
      assert GlossaryTypes.valid_chart_type?(:bar)
      assert GlossaryTypes.valid_chart_type?(:pie)
      assert GlossaryTypes.valid_chart_type?(:doughnut)
      assert GlossaryTypes.valid_chart_type?(:scatter)
      assert GlossaryTypes.valid_chart_type?(:bubble)
      assert GlossaryTypes.valid_chart_type?(:radar)

      refute GlossaryTypes.valid_chart_type?(:histogram)
      refute GlossaryTypes.valid_chart_type?("bar")
      refute GlossaryTypes.valid_chart_type?(nil)
      refute GlossaryTypes.valid_chart_type?(:invalid)
    end
  end

  describe "new_term_slug/1" do
    test "creates valid term slug from string" do
      {:ok, slug} = GlossaryTypes.new_term_slug("API-Security")

      assert %GlossaryTypes.TermSlug{} = slug
      assert slug.value == "API-Security"
      assert slug.normalized == "api-security"
    end

    test "handles edge cases for valid slugs" do
      {:ok, slug} = GlossaryTypes.new_term_slug("ab")
      assert slug.normalized == "ab"

      {:ok, slug} = GlossaryTypes.new_term_slug("  machine-learning  ")
      assert slug.normalized == "machine-learning"
    end

    test "returns error for invalid slugs" do
      assert {:error, "Invalid term slug: must be 1-100 lowercase alphanumeric characters with hyphens"} =
               GlossaryTypes.new_term_slug("")

      assert {:error, "Invalid term slug: must be 1-100 lowercase alphanumeric characters with hyphens"} =
               GlossaryTypes.new_term_slug("-invalid")

      assert {:error, "Invalid term slug: must be 1-100 lowercase alphanumeric characters with hyphens"} =
               GlossaryTypes.new_term_slug("invalid-")

      assert {:error, "Invalid term slug: must be 1-100 lowercase alphanumeric characters with hyphens"} =
               GlossaryTypes.new_term_slug("invalid@slug")

      assert {:error, "Invalid term slug: must be 1-100 lowercase alphanumeric characters with hyphens"} =
               GlossaryTypes.new_term_slug(String.duplicate("a", 101))
    end

    test "returns error for non-string input" do
      assert {:error, "Term slug must be a string"} = GlossaryTypes.new_term_slug(nil)
      assert {:error, "Term slug must be a string"} = GlossaryTypes.new_term_slug(123)
      assert {:error, "Term slug must be a string"} = GlossaryTypes.new_term_slug(%{})
      assert {:error, "Term slug must be a string"} = GlossaryTypes.new_term_slug([:invalid])
    end

    property "new_term_slug/1 is consistent with valid_term_slug?/1" do
      check all(
              slug_string <- string(:alphanumeric, min_length: 2, max_length: 50),
              valid_slug = Regex.replace(~r/[^a-z0-9-]/, String.downcase(slug_string), ""),
              String.length(valid_slug) >= 2,
              not String.starts_with?(valid_slug, "-"),
              not String.ends_with?(valid_slug, "-")
            ) do
        case GlossaryTypes.new_term_slug(valid_slug) do
          {:ok, result} ->
            assert result.normalized == valid_slug
            assert GlossaryTypes.valid_term_slug?(result.normalized)

          {:error, _} ->
            refute GlossaryTypes.valid_term_slug?(valid_slug)
        end
      end
    end
  end

  describe "new_search_query/1" do
    test "creates search query with valid parameters" do
      params = %{
        "text" => "machine learning",
        "domain" => "ai",
        "complexity" => "intermediate",
        "sort_field" => "title",
        "sort_direction" => "asc",
        "page" => "1",
        "per_page" => "20"
      }

      {:ok, query} = GlossaryTypes.new_search_query(params)

      assert %GlossaryTypes.SearchQuery{} = query
      assert %GlossaryTypes.TextQuery{value: "machine learning"} = query.text
      assert %GlossaryTypes.FilterQuery{domain: :ai, complexity: :intermediate} = query.filters
      assert %GlossaryTypes.SortQuery{field: :title, direction: :asc} = query.sort
      assert %GlossaryTypes.PaginationQuery{page: 1, per_page: 20} = query.pagination
      assert query.context == %{}
    end

    test "handles minimal parameters" do
      {:ok, query} = GlossaryTypes.new_search_query(%{})

      assert query.text == nil
      assert %GlossaryTypes.FilterQuery{domain: nil, complexity: nil} = query.filters
      assert %GlossaryTypes.SortQuery{field: :title, direction: :asc} = query.sort
      assert %GlossaryTypes.PaginationQuery{page: 1, per_page: 20} = query.pagination
    end

    test "handles empty text query" do
      {:ok, query} = GlossaryTypes.new_search_query(%{"text" => ""})
      assert query.text == nil

      {:ok, query} = GlossaryTypes.new_search_query(%{"text" => "   "})
      assert query.text == nil
    end

    test "validates domain filter" do
      {:ok, query} = GlossaryTypes.new_search_query(%{"domain" => "security"})
      assert query.filters.domain == :security

      {:ok, query} = GlossaryTypes.new_search_query(%{"domain" => "invalid"})
      assert query.filters.domain == nil
    end

    test "validates complexity filter" do
      {:ok, query} = GlossaryTypes.new_search_query(%{"complexity" => "advanced"})
      assert query.filters.complexity == :advanced

      {:ok, query} = GlossaryTypes.new_search_query(%{"complexity" => "invalid"})
      assert query.filters.complexity == nil
    end

    test "validates tags" do
      {:ok, query} = GlossaryTypes.new_search_query(%{"tags" => ["api", "security", ""]})
      assert query.filters.tags == ["api", "security"]

      {:ok, query} = GlossaryTypes.new_search_query(%{"tags" => "invalid"})
      assert query.filters.tags == []
    end

    test "validates date range" do
      valid_range = %{"from" => "2023-01-01", "to" => "2023-12-31"}
      {:ok, query} = GlossaryTypes.new_search_query(%{"date_range" => valid_range})
      assert %{from: ~D[2023-01-01], to: ~D[2023-12-31]} = query.filters.date_range

      invalid_range = %{"from" => "invalid", "to" => "2023-12-31"}
      {:ok, query} = GlossaryTypes.new_search_query(%{"date_range" => invalid_range})
      assert query.filters.date_range == nil

      backwards_range = %{"from" => "2023-12-31", "to" => "2023-01-01"}
      {:ok, query} = GlossaryTypes.new_search_query(%{"date_range" => backwards_range})
      assert query.filters.date_range == nil
    end

    test "validates boolean filters" do
      {:ok, query} = GlossaryTypes.new_search_query(%{"beam_related" => true})
      assert query.filters.beam_related == true

      {:ok, query} = GlossaryTypes.new_search_query(%{"beam_related" => "true"})
      assert query.filters.beam_related == true

      {:ok, query} = GlossaryTypes.new_search_query(%{"beam_related" => "false"})
      assert query.filters.beam_related == false

      {:ok, query} = GlossaryTypes.new_search_query(%{"beam_related" => "invalid"})
      assert query.filters.beam_related == nil
    end

    test "validates per_page parameter" do
      {:ok, query} = GlossaryTypes.new_search_query(%{"per_page" => "50"})
      assert query.pagination.per_page == 50

      {:ok, query} = GlossaryTypes.new_search_query(%{"per_page" => 100})
      assert query.pagination.per_page == 100

      {:ok, query} = GlossaryTypes.new_search_query(%{"per_page" => "invalid"})
      assert query.pagination.per_page == 20

      {:ok, query} = GlossaryTypes.new_search_query(%{"per_page" => "999"})
      assert query.pagination.per_page == 20
    end

    test "validates sort parameters" do
      {:ok, query} =
        GlossaryTypes.new_search_query(%{
          "sort_field" => "complexity",
          "sort_direction" => "desc"
        })

      assert query.sort.field == :complexity
      assert query.sort.direction == :desc

      {:ok, query} =
        GlossaryTypes.new_search_query(%{
          "sort_field" => "invalid",
          "sort_direction" => "invalid"
        })

      assert query.sort.field == :title
      assert query.sort.direction == :asc
    end

    test "handles context parameter" do
      context = %{"source" => "api", "user_id" => "123"}
      {:ok, query} = GlossaryTypes.new_search_query(%{"context" => context})
      assert query.context == context
    end

    test "returns error for non-map input" do
      assert {:error, "Search query parameters must be a map"} =
               GlossaryTypes.new_search_query("invalid")

      assert {:error, "Search query parameters must be a map"} =
               GlossaryTypes.new_search_query(nil)

      assert {:error, "Search query parameters must be a map"} =
               GlossaryTypes.new_search_query(123)
    end

    property "new_search_query/1 always succeeds for map input" do
      check all(
              text <- one_of([string(:printable), constant(nil)]),
              page <- positive_integer(),
              per_page <- member_of([10, 20, 50, 100])
            ) do
        params = %{
          "text" => text,
          "page" => to_string(page),
          "per_page" => to_string(per_page)
        }

        case GlossaryTypes.new_search_query(params) do
          {:ok, query} ->
            assert %GlossaryTypes.SearchQuery{} = query
            assert query.pagination.page >= 1
            assert query.pagination.per_page in [10, 20, 50, 100]

          {:error, reason} ->
            flunk("Unexpected error: #{reason}")
        end
      end
    end
  end

  describe "new_chart_data/1" do
    test "creates valid chart data with minimal configuration" do
      config = %{
        "type" => "line",
        "datasets" => [
          %{
            "label" => "Test Data",
            "data" => [1, 2, 3, 4, 5]
          }
        ],
        "labels" => ["A", "B", "C", "D", "E"]
      }

      {:ok, chart} = GlossaryTypes.new_chart_data(config)

      assert %GlossaryTypes.ChartData{} = chart
      assert chart.type == :line
      assert length(chart.datasets) == 1
      assert chart.labels == ["A", "B", "C", "D", "E"]
      assert %GlossaryTypes.ChartOptions{} = chart.options
      assert %GlossaryTypes.ChartMetadata{} = chart.metadata
      assert chart.metadata.data_points == 5
    end

    test "validates chart type" do
      config = %{
        "type" => "bar",
        "datasets" => [%{"label" => "Test", "data" => [1, 2, 3]}],
        "labels" => ["A", "B", "C"]
      }

      {:ok, chart} = GlossaryTypes.new_chart_data(config)
      assert chart.type == :bar
    end

    test "returns error for invalid chart type" do
      config = %{
        "type" => "invalid",
        "datasets" => [%{"label" => "Test", "data" => [1, 2, 3]}],
        "labels" => ["A", "B", "C"]
      }

      assert {:error, "Invalid chart type: invalid"} =
               GlossaryTypes.new_chart_data(config)
    end

    test "validates datasets" do
      config = %{
        "type" => "line",
        "datasets" => [
          %{"label" => "Dataset 1", "data" => [1, 2, 3]},
          %{"label" => "Dataset 2", "data" => [4, 5, 6]}
        ],
        "labels" => ["A", "B", "C"]
      }

      {:ok, chart} = GlossaryTypes.new_chart_data(config)
      assert length(chart.datasets) == 2

      [dataset1, dataset2] = chart.datasets
      assert dataset1.label == "Dataset 1"
      assert dataset1.data == [1, 2, 3]
      assert dataset2.label == "Dataset 2"
      assert dataset2.data == [4, 5, 6]
    end

    test "returns error for invalid datasets" do
      config = %{
        "type" => "line",
        "datasets" => "invalid",
        "labels" => ["A", "B", "C"]
      }

      assert {:error, "Datasets must be a list"} =
               GlossaryTypes.new_chart_data(config)
    end

    test "returns error for dataset with non-numeric data" do
      config = %{
        "type" => "line",
        "datasets" => [%{"label" => "Test", "data" => [1, "invalid", 3]}],
        "labels" => ["A", "B", "C"]
      }

      {:error, error_msg} = GlossaryTypes.new_chart_data(config)
      assert error_msg =~ "Dataset validation failed"
    end

    test "returns error for dataset missing required fields" do
      config = %{
        "type" => "line",
        "datasets" => [%{"label" => "Test"}],
        "labels" => ["A", "B", "C"]
      }

      {:error, error_msg} = GlossaryTypes.new_chart_data(config)
      assert error_msg =~ "Dataset validation failed"
    end

    test "handles empty labels" do
      config = %{
        "type" => "line",
        "datasets" => [%{"label" => "Test", "data" => [1, 2, 3]}]
      }

      {:ok, chart} = GlossaryTypes.new_chart_data(config)
      assert chart.labels == []
    end

    test "sets default chart options" do
      config = %{
        "type" => "line",
        "datasets" => [%{"label" => "Test", "data" => [1, 2, 3]}],
        "labels" => ["A", "B", "C"]
      }

      {:ok, chart} = GlossaryTypes.new_chart_data(config)

      assert chart.options.responsive == true
      assert chart.options.maintain_aspect_ratio == false
      assert is_map(chart.options.animation)
      assert is_map(chart.options.plugins)
      assert is_map(chart.options.scales)
      assert is_map(chart.options.interaction)
    end

    test "calculates metadata correctly" do
      config = %{
        "type" => "line",
        "datasets" => [
          %{"label" => "Dataset 1", "data" => [1, 2, 3, 4, 5]},
          %{"label" => "Dataset 2", "data" => [6, 7, 8]}
        ],
        "labels" => ["A", "B", "C", "D", "E"]
      }

      {:ok, chart} = GlossaryTypes.new_chart_data(config)

      assert chart.metadata.data_points == 8
      assert %DateTime{} = chart.metadata.created_at
      assert chart.metadata.estimated_render_time in [:fast, :slow]
    end

    test "returns error for non-map input" do
      assert {:error, "Chart data must be a map"} =
               GlossaryTypes.new_chart_data("invalid")

      assert {:error, "Chart data must be a map"} =
               GlossaryTypes.new_chart_data(nil)

      assert {:error, "Chart data must be a map"} =
               GlossaryTypes.new_chart_data(123)
    end

    property "new_chart_data/1 handles various data sizes" do
      check all(
              chart_type <- member_of([:line, :bar, :pie, :doughnut, :scatter, :bubble, :radar]),
              data_size <- integer(1..100),
              label_count <- integer(1..20)
            ) do
        data = Enum.to_list(1..data_size)
        labels = Enum.map(1..label_count, &"Label #{&1}")

        config = %{
          "type" => to_string(chart_type),
          "datasets" => [%{"label" => "Test", "data" => data}],
          "labels" => labels
        }

        case GlossaryTypes.new_chart_data(config) do
          {:ok, chart} ->
            assert chart.type == chart_type
            assert chart.metadata.data_points == data_size
            assert length(chart.labels) == label_count

          {:error, reason} ->
            flunk("Unexpected error: #{reason}")
        end
      end
    end
  end

  describe "regression tests" do
    test "handles very long valid slug at boundary" do
      long_slug = String.duplicate("a", 100)
      {:ok, result} = GlossaryTypes.new_term_slug(long_slug)
      assert result.normalized == long_slug
    end

    test "handles pagination edge cases" do
      {:ok, query} = GlossaryTypes.new_search_query(%{"page" => "0"})
      assert query.pagination.page == 1

      {:ok, query} = GlossaryTypes.new_search_query(%{"page" => "-5"})
      assert query.pagination.page == 1
    end

    test "handles date range edge cases" do
      same_date_range = %{"from" => "2023-01-01", "to" => "2023-01-01"}
      {:ok, query} = GlossaryTypes.new_search_query(%{"date_range" => same_date_range})
      assert %{from: ~D[2023-01-01], to: ~D[2023-01-01]} = query.filters.date_range

      invalid_date_range = %{"from" => "2023-13-45", "to" => "2023-12-31"}
      {:ok, query} = GlossaryTypes.new_search_query(%{"date_range" => invalid_date_range})
      assert query.filters.date_range == nil
    end

    test "handles chart data with zero datasets" do
      config = %{
        "type" => "line",
        "datasets" => [],
        "labels" => ["A", "B", "C"]
      }

      {:ok, chart} = GlossaryTypes.new_chart_data(config)
      assert chart.datasets == []
      assert chart.metadata.data_points == 0
    end

    test "handles chart data with empty dataset" do
      config = %{
        "type" => "line",
        "datasets" => [%{"label" => "Empty", "data" => []}],
        "labels" => []
      }

      {:ok, chart} = GlossaryTypes.new_chart_data(config)
      assert chart.metadata.data_points == 0
    end

    test "validates tag limits to 10" do
      many_tags = Enum.map(1..15, &"tag#{&1}")
      {:ok, query} = GlossaryTypes.new_search_query(%{"tags" => many_tags})
      assert length(query.filters.tags) == 10
    end

    test "handles unicode in search text" do
      {:ok, query} = GlossaryTypes.new_search_query(%{"text" => "测试 тест πρόβλημα"})
      assert query.text.value == "测试 тест πρόβλημα"
    end

    test "handles all valid domain filters" do
      for domain <- ["security", "osint", "architecture", "ai", "general", "development"] do
        {:ok, query} = GlossaryTypes.new_search_query(%{"domain" => domain})
        assert query.filters.domain == String.to_atom(domain)
      end
    end

    test "handles all valid complexity filters" do
      for level <- ["beginner", "intermediate", "advanced", "expert"] do
        {:ok, query} = GlossaryTypes.new_search_query(%{"complexity" => level})
        assert query.filters.complexity == String.to_atom(level)
      end
    end

    test "handles all valid sort fields" do
      for field <- ["title", "domain", "complexity", "date_updated", "weight", "relevance"] do
        {:ok, query} = GlossaryTypes.new_search_query(%{"sort_field" => field})
        assert query.sort.field == String.to_atom(field)
      end
    end
  end

  describe "performance characteristics" do
    @tag :performance
    test "term slug validation is fast" do
      slugs = Enum.map(1..1000, &"test-slug-#{&1}")

      {time, _results} =
        :timer.tc(fn ->
          Enum.map(slugs, &GlossaryTypes.valid_term_slug?/1)
        end)

      # Should complete 1000 validations in under 10ms
      assert time < 10_000
    end

    @tag :performance
    test "search query creation is fast" do
      params = %{
        "text" => "test query",
        "domain" => "security",
        "complexity" => "intermediate",
        "page" => "1",
        "per_page" => "20"
      }

      {time, _results} =
        :timer.tc(fn ->
          Enum.map(1..1000, fn _ -> GlossaryTypes.new_search_query(params) end)
        end)

      # Should complete 1000 query creations in under 50ms
      assert time < 50_000
    end
  end
end
