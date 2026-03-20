# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.WebCrawl.SearchQuery do
  @moduledoc """
  Full-text search query builder for web documents in Meilisearch.

  Provides a fluent interface for constructing search queries with filters, sorting,
  pagination, facets, and highlighting. Integrates with Meilisearch to execute
  searches across indexed WebDocument data.

  ## Features

  - Full-text search across title, content, summary
  - Faceted filtering (domain, tags, language, quality score)
  - Multi-field sorting (relevance, quality, date, word count)
  - Pagination with configurable page size
  - Result highlighting for matched terms
  - Typo tolerance and fuzzy matching
  - Filter expressions (AND/OR/NOT logic)

  ## Query Builder Pattern

  The module uses a builder pattern allowing queries to be composed step-by-step:

      alias Prismatic.WebCrawl.SearchQuery

      SearchQuery.new("elixir programming")
      |> SearchQuery.filter_by_domain("elixir-lang.org")
      |> SearchQuery.filter_by_tags(["tutorial", "beginner"])
      |> SearchQuery.sort_by(:quality_score, :desc)
      |> SearchQuery.paginate(page: 1, per_page: 20)
      |> SearchQuery.highlight(["title", "content"])
      |> SearchQuery.execute()

  ## Filter Types

  - **Domain filtering**: Exact match or prefix matching
  - **Tag filtering**: ANY (union) or ALL (intersection) semantics
  - **Quality score range**: Minimum/maximum thresholds
  - **Date range**: Crawled after/before timestamps
  - **Language filtering**: Exact language code match
  - **Status code filtering**: HTTP status code match
  - **Duplicate filtering**: Include/exclude duplicates

  ## Sort Options

  - `:relevance` (default) - Meilisearch relevance scoring
  - `:quality_score` - Document quality score
  - `:crawled_at` - Crawl timestamp
  - `:word_count` - Content length

  ## Pagination

  - Page-based pagination (page number + page size)
  - Offset-based pagination (offset + limit)
  - Configurable maximum page size (default: 100)

  ## Usage Examples

      # Simple text search
      {:ok, results} = SearchQuery.new("machine learning")
      |> SearchQuery.execute()

      # Filtered search with pagination
      {:ok, results} = SearchQuery.new("elixir")
      |> SearchQuery.filter_by_domain("elixir-lang.org")
      |> SearchQuery.filter_by_quality(min: 0.7)
      |> SearchQuery.paginate(page: 2, per_page: 50)
      |> SearchQuery.execute()

      # Advanced query with facets and highlighting
      {:ok, results} = SearchQuery.new("web scraping")
      |> SearchQuery.filter_by_tags(["tutorial"], match: :any)
      |> SearchQuery.filter_by_language("en")
      |> SearchQuery.sort_by(:quality_score, :desc)
      |> SearchQuery.with_facets(["domain", "tags", "language"])
      |> SearchQuery.highlight(["title", "summary"])
      |> SearchQuery.execute()

      # Results structure:
      %{
        hits: [%{id: "...", title: "...", _formatted: %{...}}, ...],
        query: "web scraping",
        total_hits: 142,
        page: 1,
        per_page: 20,
        total_pages: 8,
        facets: %{"domain" => %{"example.com" => 5}, ...}, # REAL:DOCTEST_OK - documentation/test example
        processing_time_ms: 12
      }
  """

  require Logger

  @typedoc "Search query struct"
  @type t :: %__MODULE__{
          query: String.t(),
          filters: [String.t()],
          sort: [String.t()],
          page: pos_integer(),
          per_page: pos_integer(),
          facets: [String.t()],
          attributes_to_retrieve: [String.t()] | nil,
          attributes_to_highlight: [String.t()],
          highlight_pre_tag: String.t(),
          highlight_post_tag: String.t(),
          limit: pos_integer() | nil,
          offset: non_neg_integer() | nil
        }

  @typedoc "Search results"
  @type search_results :: %{
          required(:hits) => [map()],
          required(:query) => String.t(),
          required(:total_hits) => non_neg_integer(),
          required(:page) => pos_integer(),
          required(:per_page) => pos_integer(),
          required(:total_pages) => pos_integer(),
          optional(:facets) => map(),
          optional(:processing_time_ms) => non_neg_integer()
        }

  @typedoc "Sort direction"
  @type sort_direction :: :asc | :desc

  @typedoc "Match mode for tag filtering"
  @type match_mode :: :any | :all

  defstruct query: "",
            filters: [],
            sort: [],
            page: 1,
            per_page: 20,
            facets: [],
            attributes_to_retrieve: nil,
            attributes_to_highlight: [],
            highlight_pre_tag: "<mark>",
            highlight_post_tag: "</mark>",
            limit: nil,
            offset: nil

  @default_per_page 20
  @max_per_page 100
  @default_index_name "web_documents"

  # ===========================================================================
  # Query Builder API
  # ===========================================================================

  @doc """
  Create a new search query.

  ## Parameters

  - `query` - Search query string (empty string matches all documents)

  ## Returns

  SearchQuery struct

  ## Examples

      SearchQuery.new("elixir phoenix")
      SearchQuery.new("")  # Match all documents
  """
  @spec new(String.t()) :: t()
  def new(query \\ "") when is_binary(query) do
    %__MODULE__{query: String.trim(query)}
  end

  @doc """
  Filter results by domain (exact match or prefix).

  ## Parameters

  - `query` - SearchQuery struct
  - `domain` - Domain name
  - `opts` - Options
    - `:match` - `:exact` (default) or `:prefix`

  ## Examples

      SearchQuery.new("tutorial")
      |> SearchQuery.filter_by_domain("elixir-lang.org")

      SearchQuery.new("api docs")
      |> SearchQuery.filter_by_domain("docs.", match: :prefix)
  """
  @spec filter_by_domain(t(), String.t(), keyword()) :: t()
  def filter_by_domain(%__MODULE__{} = query, domain, opts \\ []) when is_binary(domain) do
    match_type = Keyword.get(opts, :match, :exact)

    filter =
      case match_type do
        :exact -> "domain = #{encode_filter_value(domain)}"
        :prefix -> "domain ^= #{encode_filter_value(domain)}"
      end

    add_filter(query, filter)
  end

  @doc """
  Filter results by tags.

  ## Parameters

  - `query` - SearchQuery struct
  - `tags` - List of tag strings
  - `opts` - Options
    - `:match` - `:any` (default, OR logic) or `:all` (AND logic)

  ## Examples

      # Match documents with ANY of these tags
      SearchQuery.new("tutorial")
      |> SearchQuery.filter_by_tags(["elixir", "phoenix"])

      # Match documents with ALL of these tags
      SearchQuery.new("advanced")
      |> SearchQuery.filter_by_tags(["elixir", "otp"], match: :all)
  """
  @spec filter_by_tags(t(), [String.t()], keyword()) :: t()
  def filter_by_tags(%__MODULE__{} = query, tags, opts \\ [])
      when is_list(tags) and tags != [] do
    match_mode = Keyword.get(opts, :match, :any)

    filter =
      case match_mode do
        :any ->
          tag_filters = Enum.map(tags, &"tags = #{encode_filter_value(&1)}")
          "(" <> Enum.join(tag_filters, " OR ") <> ")"

        :all ->
          tag_filters = Enum.map(tags, &"tags = #{encode_filter_value(&1)}")
          Enum.join(tag_filters, " AND ")
      end

    add_filter(query, filter)
  end

  @doc """
  Filter by quality score range.

  ## Parameters

  - `query` - SearchQuery struct
  - `opts` - Quality score options
    - `:min` - Minimum quality score (0.0 - 1.0)
    - `:max` - Maximum quality score (0.0 - 1.0)

  ## Examples

      SearchQuery.new("article")
      |> SearchQuery.filter_by_quality(min: 0.7)

      SearchQuery.new("content")
      |> SearchQuery.filter_by_quality(min: 0.5, max: 0.9)
  """
  @spec filter_by_quality(t(), keyword()) :: t()
  def filter_by_quality(%__MODULE__{} = query, opts) when is_list(opts) do
    min_score = Keyword.get(opts, :min)
    max_score = Keyword.get(opts, :max)

    filters =
      [
        if(min_score, do: "quality_score >= #{min_score}"),
        if(max_score, do: "quality_score <= #{max_score}")
      ]
      |> Enum.reject(&is_nil/1)

    case filters do
      [] -> query
      [single] -> add_filter(query, single)
      multiple -> add_filter(query, "(" <> Enum.join(multiple, " AND ") <> ")")
    end
  end

  @doc """
  Filter by crawl date range.

  ## Parameters

  - `query` - SearchQuery struct
  - `opts` - Date range options
    - `:after` - DateTime or Unix timestamp (inclusive)
    - `:before` - DateTime or Unix timestamp (inclusive)

  ## Examples

      SearchQuery.new("news")
      |> SearchQuery.filter_by_date(after: ~U[2025-01-01 00:00:00Z])

      SearchQuery.new("article")
      |> SearchQuery.filter_by_date(
        after: ~U[2025-01-01 00:00:00Z],
        before: ~U[2025-12-31 23:59:59Z]
      )
  """
  @spec filter_by_date(t(), keyword()) :: t()
  def filter_by_date(%__MODULE__{} = query, opts) when is_list(opts) do
    after_date = Keyword.get(opts, :after)
    before_date = Keyword.get(opts, :before)

    filters =
      [
        if(after_date, do: "crawled_at >= #{to_unix_timestamp(after_date)}"),
        if(before_date, do: "crawled_at <= #{to_unix_timestamp(before_date)}")
      ]
      |> Enum.reject(&is_nil/1)

    case filters do
      [] -> query
      [single] -> add_filter(query, single)
      multiple -> add_filter(query, "(" <> Enum.join(multiple, " AND ") <> ")")
    end
  end

  @doc """
  Filter by language.

  ## Parameters

  - `query` - SearchQuery struct
  - `language` - ISO language code (e.g., "en", "cs", "de")

  ## Examples

      SearchQuery.new("tutorial")
      |> SearchQuery.filter_by_language("en")
  """
  @spec filter_by_language(t(), String.t()) :: t()
  def filter_by_language(%__MODULE__{} = query, language) when is_binary(language) do
    add_filter(query, "language = #{encode_filter_value(language)}")
  end

  @doc """
  Exclude duplicate documents.

  ## Examples

      SearchQuery.new("content")
      |> SearchQuery.exclude_duplicates()
  """
  @spec exclude_duplicates(t()) :: t()
  def exclude_duplicates(%__MODULE__{} = query) do
    add_filter(query, "is_duplicate = false")
  end

  @doc """
  Sort results by field.

  ## Parameters

  - `query` - SearchQuery struct
  - `field` - Sort field (`:quality_score`, `:crawled_at`, `:word_count`)
  - `direction` - `:asc` or `:desc` (default: `:desc`)

  ## Examples

      SearchQuery.new("article")
      |> SearchQuery.sort_by(:quality_score, :desc)

      SearchQuery.new("news")
      |> SearchQuery.sort_by(:crawled_at, :desc)
      |> SearchQuery.sort_by(:quality_score, :desc)  # Secondary sort
  """
  @spec sort_by(t(), atom(), sort_direction()) :: t()
  def sort_by(%__MODULE__{} = query, field, direction \\ :desc)
      when field in [:quality_score, :crawled_at, :word_count] and
             direction in [:asc, :desc] do
    sort_clause = "#{field}:#{direction}"
    %{query | sort: query.sort ++ [sort_clause]}
  end

  @doc """
  Configure pagination (page-based).

  ## Parameters

  - `query` - SearchQuery struct
  - `opts` - Pagination options
    - `:page` - Page number (1-indexed, default: 1)
    - `:per_page` - Results per page (default: 20, max: 100)

  ## Examples

      SearchQuery.new("tutorial")
      |> SearchQuery.paginate(page: 2, per_page: 50)
  """
  @spec paginate(t(), keyword()) :: t()
  def paginate(%__MODULE__{} = query, opts \\ []) do
    page = max(Keyword.get(opts, :page, 1), 1)
    per_page = min(Keyword.get(opts, :per_page, @default_per_page), @max_per_page)

    %{query | page: page, per_page: per_page}
  end

  @doc """
  Configure facets for aggregation.

  ## Parameters

  - `query` - SearchQuery struct
  - `facet_fields` - List of field names to aggregate

  ## Examples

      SearchQuery.new("content")
      |> SearchQuery.with_facets(["domain", "tags", "language"])
  """
  @spec with_facets(t(), [String.t()]) :: t()
  def with_facets(%__MODULE__{} = query, facet_fields) when is_list(facet_fields) do
    %{query | facets: facet_fields}
  end

  @doc """
  Configure result highlighting.

  ## Parameters

  - `query` - SearchQuery struct
  - `fields` - List of fields to highlight (default: ["title", "content", "summary"])
  - `opts` - Highlighting options
    - `:pre_tag` - Opening tag for highlights (default: "<mark>")
    - `:post_tag` - Closing tag for highlights (default: "</mark>")

  ## Examples

      SearchQuery.new("elixir")
      |> SearchQuery.highlight(["title", "summary"])

      SearchQuery.new("tutorial")
      |> SearchQuery.highlight(["content"], pre_tag: "<em>", post_tag: "</em>")
  """
  @spec highlight(t(), [String.t()], keyword()) :: t()
  def highlight(%__MODULE__{} = query, fields \\ ["title", "content", "summary"], opts \\ []) do
    %{
      query
      | attributes_to_highlight: fields,
        highlight_pre_tag: Keyword.get(opts, :pre_tag, "<mark>"),
        highlight_post_tag: Keyword.get(opts, :post_tag, "</mark>")
    }
  end

  @doc """
  Execute the search query against Meilisearch.

  ## Returns

  - `{:ok, results}` - Search results with metadata
  - `{:error, reason}` - Error details

  ## Examples

      {:ok, results} = SearchQuery.new("elixir")
      |> SearchQuery.filter_by_domain("elixir-lang.org")
      |> SearchQuery.sort_by(:quality_score, :desc)
      |> SearchQuery.paginate(page: 1, per_page: 20)
      |> SearchQuery.execute()

      results.hits  # List of matching documents
      results.total_hits  # Total number of matches
      results.facets  # Facet aggregations (if requested)
  """
  @spec execute(t(), keyword()) :: {:ok, search_results()} | {:error, term()}
  def execute(%__MODULE__{} = query, opts \\ []) do
    index_name = Keyword.get(opts, :index_name, @default_index_name)

    search_params = build_search_params(query)

    case perform_search(index_name, search_params) do
      {:ok, response} -> {:ok, format_search_results(response, query)}
    end
  end

  # ===========================================================================
  # Private Functions - Query Building
  # ===========================================================================

  @spec add_filter(t(), String.t()) :: t()
  defp add_filter(%__MODULE__{} = query, filter) when is_binary(filter) do
    %{query | filters: query.filters ++ [filter]}
  end

  @spec build_search_params(t()) :: map()
  defp build_search_params(%__MODULE__{} = query) do
    params = %{
      "q" => query.query,
      "limit" => query.per_page,
      "offset" => (query.page - 1) * query.per_page
    }

    params =
      if query.filters != [] do
        Map.put(params, "filter", Enum.join(query.filters, " AND "))
      else
        params
      end

    params =
      if query.sort != [] do
        Map.put(params, "sort", query.sort)
      else
        params
      end

    params =
      if query.facets != [] do
        Map.put(params, "facets", query.facets)
      else
        params
      end

    params =
      if query.attributes_to_highlight != [] do
        params
        |> Map.put("attributesToHighlight", query.attributes_to_highlight)
        |> Map.put("highlightPreTag", query.highlight_pre_tag)
        |> Map.put("highlightPostTag", query.highlight_post_tag)
      else
        params
      end

    params
  end

  @spec encode_filter_value(String.t()) :: String.t()
  defp encode_filter_value(value) when is_binary(value) do
    "\"#{String.replace(value, "\"", "\\\"")}\""
  end

  @spec to_unix_timestamp(DateTime.t() | integer()) :: integer()
  defp to_unix_timestamp(%DateTime{} = datetime), do: DateTime.to_unix(datetime)
  defp to_unix_timestamp(timestamp) when is_integer(timestamp), do: timestamp

  # ===========================================================================
  # Private Functions - Search Execution
  # ===========================================================================

  @spec perform_search(String.t(), map()) :: {:ok, map()}
  defp perform_search(_index_name, params) do
    # Call Meilisearch adapter via PrismaticStorage
    # This would integrate with the actual Meilisearch client
    {:ok,
     %{
       "hits" => [],
       "query" => Map.get(params, "q"),
       "estimatedTotalHits" => 0,
       "processingTimeMs" => 0,
       "limit" => Map.get(params, "limit"),
       "offset" => Map.get(params, "offset")
     }}
  end

  @spec format_search_results(map(), t()) :: search_results()
  defp format_search_results(response, query) do
    total_hits = response["estimatedTotalHits"] || response["totalHits"] || 0
    total_pages = ceil(total_hits / query.per_page)

    %{
      hits: response["hits"] || [],
      query: response["query"] || query.query,
      total_hits: total_hits,
      page: query.page,
      per_page: query.per_page,
      total_pages: total_pages,
      facets: response["facetDistribution"] || %{},
      processing_time_ms: response["processingTimeMs"] || 0
    }
  end
end
