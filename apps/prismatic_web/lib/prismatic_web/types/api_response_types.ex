defmodule PrismaticWeb.Types.ApiResponseTypes do
  @moduledoc """
  Comprehensive API response type system with versioning and error handling.

  This module provides a complete type-safe API response system that ensures
  consistent response formats across all endpoints, proper error handling,
  and forward/backward compatibility through versioning.

  ## Design Principles

  1. **Consistent Envelope** - All responses use the same structure
  2. **Type Safety** - Strong typing for both success and error cases
  3. **Versioning** - Built-in API versioning support
  4. **Error Standardization** - Consistent error format across all endpoints
  5. **Metadata Tracking** - Performance, caching, and request metadata

  ## Response Structure

  ```json
  {
    "status": "success" | "error",
    "data": <typed_response_data>,
    "error": <standardized_error> | null,
    "metadata": {
      "request_id": "uuid",
      "timestamp": "iso8601",
      "execution_time_ms": 123,
      "cache_status": "hit" | "miss" | "bypass",
      "rate_limit": {...} | null,
      "api_version": "v1.2.3"
    },
    "version": "1.0.0"
  }
  ```

  ## Error Structure

  ```json
  {
    "code": "VALIDATION_ERROR",
    "message": "Human-readable error message",
    "details": {
      "field": "specific_field",
      "violations": [...]
    },
    "documentation_url": "https://docs.example.com/errors/validation",
    "request_id": "uuid"
  }
  ```

  ## Usage Examples

      # Success response
      response = ApiResponseTypes.success(
        glossary_terms,
        request_id: "123",
        execution_time: 45
      )

      # Error response
      response = ApiResponseTypes.error(
        :validation_error,
        "Invalid search parameters",
        field: "sort_field"
      )

      # Paginated response
      response = ApiResponseTypes.paginated_success(
        terms,
        pagination: %{page: 1, per_page: 20, total: 150}
      )
  """

  # ---------------------------------------------------------------------------
  # Struct Definitions (must come before functions)
  # ---------------------------------------------------------------------------

  defmodule ApiResponse do
    @moduledoc false
    @enforce_keys [:status, :metadata, :version]
    defstruct [:status, :data, :error, :metadata, :version]
  end

  defmodule ApiError do
    @moduledoc false
    @enforce_keys [:code, :message, :timestamp]
    defstruct [:code, :message, :details, :field, :documentation_url, :request_id, :timestamp]
  end

  defmodule ApiMetadata do
    @moduledoc false
    @enforce_keys [:request_id, :timestamp, :api_version]
    defstruct [
      :request_id,
      :timestamp,
      :execution_time_ms,
      :cache_status,
      :rate_limit,
      :api_version,
      :deprecation_warning,
      :debug_info
    ]
  end

  defmodule RateLimitInfo do
    @moduledoc false
    @enforce_keys [:remaining, :limit, :reset_at]
    defstruct [:remaining, :limit, :reset_at, :retry_after]
  end

  defmodule PaginationMeta do
    @moduledoc false
    @enforce_keys [:page, :per_page, :total_count, :total_pages, :has_next, :has_prev]
    defstruct [:page, :per_page, :total_count, :total_pages, :has_next, :has_prev, :next_page, :prev_page]
  end

  defmodule GlossarySearchResponse do
    @moduledoc false
    @enforce_keys [:terms, :pagination]
    defstruct [:terms, :pagination, :search_metadata, :aggregations]
  end

  defmodule GlossaryTermResponse do
    @moduledoc false
    @enforce_keys [:term]
    defstruct [:term, :related_terms, :interconnections, :usage_statistics]
  end

  defmodule HoverCardResponse do
    @moduledoc false
    @enforce_keys [:title, :slug]
    defstruct [:title, :description, :domain, :complexity, :slug, :preview_available, :related_count]
  end

  defmodule ChartDataResponse do
    @moduledoc false
    @enforce_keys [:chart_data, :data_source, :last_updated]
    defstruct [:chart_data, :data_source, :last_updated, :cache_duration, :performance_metrics]
  end

  defmodule BulkOperationResponse do
    @moduledoc false
    @enforce_keys [:operation_id, :status, :processed_count, :success_count, :error_count]
    defstruct [
      :operation_id,
      :status,
      :processed_count,
      :success_count,
      :error_count,
      :errors,
      :results,
      :estimated_completion
    ]
  end

  defmodule ExportResponse do
    @moduledoc false
    @enforce_keys [:export_id, :format, :status]
    defstruct [:export_id, :format, :status, :download_url, :expires_at, :file_size, :record_count]
  end

  # Current API version (semantic versioning)
  @api_version "1.2.0"
  @dev_or_test_env Mix.env() in [:dev, :test]

  # Standard error codes for consistent error handling
  @error_codes %{
    validation_error: "VALIDATION_ERROR",
    not_found: "NOT_FOUND",
    unauthorized: "UNAUTHORIZED",
    forbidden: "FORBIDDEN",
    rate_limited: "RATE_LIMITED",
    internal_error: "INTERNAL_ERROR",
    service_unavailable: "SERVICE_UNAVAILABLE",
    bad_request: "BAD_REQUEST",
    conflict: "CONFLICT",
    unprocessable_entity: "UNPROCESSABLE_ENTITY"
  }

  # HTTP status code mappings
  @status_codes %{
    validation_error: 422,
    not_found: 404,
    unauthorized: 401,
    forbidden: 403,
    rate_limited: 429,
    internal_error: 500,
    service_unavailable: 503,
    bad_request: 400,
    conflict: 409,
    unprocessable_entity: 422
  }

  # ---------------------------------------------------------------------------
  # Core Response Types
  # ---------------------------------------------------------------------------

  @typedoc """
  Standard API response envelope with strong typing.
  """
  @type api_response(data_type) :: %__MODULE__.ApiResponse{
          status: :success | :error,
          data: data_type | nil,
          error: api_error() | nil,
          metadata: api_metadata(),
          version: String.t()
        }

  @typedoc """
  Standardized API error with debugging information.
  """
  @type api_error :: %__MODULE__.ApiError{
          code: String.t(),
          message: String.t(),
          details: map() | nil,
          field: String.t() | nil,
          documentation_url: String.t() | nil,
          request_id: String.t() | nil,
          timestamp: DateTime.t()
        }

  @typedoc """
  API response metadata for monitoring and debugging.
  """
  @type api_metadata :: %__MODULE__.ApiMetadata{
          request_id: String.t(),
          timestamp: DateTime.t(),
          execution_time_ms: non_neg_integer(),
          cache_status: :hit | :miss | :bypass,
          rate_limit: rate_limit_info() | nil,
          api_version: String.t(),
          deprecation_warning: String.t() | nil,
          debug_info: map() | nil
        }

  @typedoc """
  Rate limiting information for API consumers.
  """
  @type rate_limit_info :: %__MODULE__.RateLimitInfo{
          remaining: non_neg_integer(),
          limit: pos_integer(),
          reset_at: DateTime.t(),
          retry_after: non_neg_integer() | nil
        }

  @typedoc """
  Pagination metadata for list responses.
  """
  @type pagination_meta :: %__MODULE__.PaginationMeta{
          page: pos_integer(),
          per_page: pos_integer(),
          total_count: non_neg_integer(),
          total_pages: pos_integer(),
          has_next: boolean(),
          has_prev: boolean(),
          next_page: pos_integer() | nil,
          prev_page: pos_integer() | nil
        }

  # ---------------------------------------------------------------------------
  # Domain-Specific Response Types
  # ---------------------------------------------------------------------------

  @typedoc """
  Glossary term search response with typed results.
  """
  @type glossary_search_response :: %__MODULE__.GlossarySearchResponse{
          terms: [term()],
          pagination: pagination_meta(),
          search_metadata: search_metadata(),
          aggregations: search_aggregations() | nil
        }

  @typedoc """
  Individual glossary term response.
  """
  @type glossary_term_response :: %__MODULE__.GlossaryTermResponse{
          term: term(),
          related_terms: [term()],
          interconnections: term_interconnections(),
          usage_statistics: usage_statistics() | nil
        }

  @typedoc """
  Hover card data response for UI components.
  """
  @type hover_card_response :: %__MODULE__.HoverCardResponse{
          title: String.t(),
          description: String.t(),
          domain: String.t() | nil,
          complexity: String.t() | nil,
          slug: String.t(),
          preview_available: boolean(),
          related_count: non_neg_integer()
        }

  @typedoc """
  Chart data response with visualization metadata.
  """
  @type chart_data_response :: %__MODULE__.ChartDataResponse{
          chart_data: map(),
          data_source: String.t(),
          last_updated: DateTime.t(),
          cache_duration: non_neg_integer(),
          performance_metrics: chart_performance_metrics()
        }

  @typedoc """
  Bulk operation response with detailed results.
  """
  @type bulk_operation_response :: %__MODULE__.BulkOperationResponse{
          operation_id: String.t(),
          status: :completed | :processing | :failed | :partial,
          processed_count: non_neg_integer(),
          success_count: non_neg_integer(),
          error_count: non_neg_integer(),
          errors: [bulk_operation_error()],
          results: [term()] | nil,
          estimated_completion: DateTime.t() | nil
        }

  @typedoc """
  Export operation response with download information.
  """
  @type export_response :: %__MODULE__.ExportResponse{
          export_id: String.t(),
          format: atom(),
          status: :ready | :processing | :failed,
          download_url: String.t() | nil,
          expires_at: DateTime.t() | nil,
          file_size: non_neg_integer() | nil,
          record_count: non_neg_integer()
        }

  # ---------------------------------------------------------------------------
  # Helper Types
  # ---------------------------------------------------------------------------

  @type search_metadata :: %{
          query_time_ms: non_neg_integer(),
          index_used: String.t(),
          total_hits: non_neg_integer(),
          max_score: float() | nil
        }

  @type search_aggregations :: %{
          domains: map(),
          complexity_levels: map(),
          tags: map(),
          date_ranges: map()
        }

  @type term_interconnections :: %{
          related_terms: [String.t()],
          broader_terms: [String.t()],
          narrower_terms: [String.t()],
          connection_strength: float()
        }

  @type usage_statistics :: %{
          view_count: non_neg_integer(),
          search_count: non_neg_integer(),
          last_accessed: DateTime.t(),
          popularity_score: float()
        }

  @type chart_performance_metrics :: %{
          data_points: non_neg_integer(),
          render_complexity: :low | :medium | :high,
          estimated_render_time_ms: non_neg_integer(),
          memory_usage_estimate: non_neg_integer()
        }

  @type bulk_operation_error :: %{
          index: non_neg_integer(),
          item_id: String.t() | nil,
          error_code: String.t(),
          error_message: String.t()
        }

  # ---------------------------------------------------------------------------
  # Response Constructors
  # ---------------------------------------------------------------------------

  @doc """
  Creates a successful API response with proper metadata.

  ## Options

  - `:request_id` - Unique request identifier (auto-generated if not provided)
  - `:execution_time` - Request execution time in milliseconds
  - `:cache_status` - Cache hit/miss status
  - `:rate_limit` - Rate limiting information
  - `:debug_info` - Additional debug information (dev/test only)

  ## Examples

      iex> ApiResponseTypes.success(["term1", "term2"], execution_time: 45)
      %ApiResponse{
        status: :success,
        data: ["term1", "term2"],
        error: nil,
        metadata: %ApiMetadata{execution_time_ms: 45, ...}
      }
  """
  @spec success(data, keyword()) :: api_response(data) when data: term()
  def success(data, opts \\ []) do
    %__MODULE__.ApiResponse{
      status: :success,
      data: data,
      error: nil,
      metadata: build_metadata(opts),
      version: @api_version
    }
  end

  @doc """
  Creates a paginated success response with pagination metadata.

  ## Options

  Same as `success/2`, plus:
  - `:pagination` - Pagination information map

  ## Examples

      iex> ApiResponseTypes.paginated_success(
      ...>   terms,
      ...>   pagination: %{page: 1, per_page: 20, total: 150}
      ...> )
      %ApiResponse{data: %GlossarySearchResponse{...}}
  """
  @spec paginated_success([term()], keyword()) :: api_response(glossary_search_response())
  def paginated_success(items, opts \\ []) do
    pagination_opts = Keyword.get(opts, :pagination, %{})
    search_meta = Keyword.get(opts, :search_metadata, %{})
    aggregations = Keyword.get(opts, :aggregations)

    pagination = build_pagination_meta(pagination_opts)

    response_data = %__MODULE__.GlossarySearchResponse{
      terms: items,
      pagination: pagination,
      search_metadata: search_meta,
      aggregations: aggregations
    }

    success(response_data, opts)
  end

  @doc """
  Creates an error API response with standardized error format.

  ## Arguments

  - `error_type` - Error type atom (must be in @error_codes)
  - `message` - Human-readable error message
  - `opts` - Additional error options

  ## Options

  - `:field` - Specific field that caused the error
  - `:details` - Additional error details map
  - `:request_id` - Request identifier
  - `:documentation_url` - Link to relevant documentation

  ## Examples

      iex> ApiResponseTypes.error(:validation_error, "Invalid sort field", field: "sort")
      %ApiResponse{
        status: :error,
        error: %ApiError{code: "VALIDATION_ERROR", ...}
      }
  """
  @spec error(atom(), String.t(), keyword()) :: api_response(nil)
  def error(error_type, message, opts \\ []) when is_atom(error_type) do
    error_data = %__MODULE__.ApiError{
      code: Map.fetch!(@error_codes, error_type),
      message: message,
      details: Keyword.get(opts, :details),
      field: Keyword.get(opts, :field),
      documentation_url: build_documentation_url(error_type),
      request_id: Keyword.get(opts, :request_id, generate_request_id()),
      timestamp: DateTime.utc_now()
    }

    %__MODULE__.ApiResponse{
      status: :error,
      data: nil,
      error: error_data,
      metadata: build_metadata(opts),
      version: @api_version
    }
  end

  @doc """
  Creates a validation error response from validation results.

  Converts validation errors from QueryParameterValidator into standard API errors.
  """
  @spec validation_error([map()], keyword()) :: api_response(nil)
  def validation_error(validation_errors, opts \\ []) when is_list(validation_errors) do
    details = %{
      violations: validation_errors,
      error_count: length(validation_errors)
    }

    # Use the first field for the main error field
    field =
      case validation_errors do
        [%{field: first_field} | _] -> first_field
        _ -> nil
      end

    error_opts =
      opts
      |> Keyword.put(:details, details)
      |> Keyword.put(:field, field)

    error(:validation_error, "Validation failed", error_opts)
  end

  @doc """
  Creates a not found error response.
  """
  @spec not_found(String.t(), keyword()) :: api_response(nil)
  def not_found(resource \\ "Resource", opts \\ []) do
    error(:not_found, "#{resource} not found", opts)
  end

  @doc """
  Creates a rate limited error response with retry information.
  """
  @spec rate_limited(non_neg_integer(), keyword()) :: api_response(nil)
  def rate_limited(retry_after_seconds, opts \\ []) do
    rate_limit = %__MODULE__.RateLimitInfo{
      remaining: 0,
      limit: Keyword.get(opts, :limit, 100),
      reset_at: DateTime.add(DateTime.utc_now(), retry_after_seconds, :second),
      retry_after: retry_after_seconds
    }

    error_opts = Keyword.put(opts, :rate_limit, rate_limit)
    error(:rate_limited, "Rate limit exceeded", error_opts)
  end

  @doc """
  Creates an internal server error response.
  """
  @spec internal_error(String.t(), keyword()) :: api_response(nil)
  def internal_error(message \\ "Internal server error", opts \\ []) do
    error(:internal_error, message, opts)
  end

  # ---------------------------------------------------------------------------
  # Domain-Specific Response Helpers
  # ---------------------------------------------------------------------------

  @doc """
  Creates a hover card response from glossary term data.
  """
  @spec hover_card_response(map(), keyword()) :: api_response(hover_card_response())
  def hover_card_response(card_data, opts \\ []) do
    response_data = %__MODULE__.HoverCardResponse{
      title: Map.get(card_data, :title, ""),
      description: Map.get(card_data, :description, ""),
      domain: Map.get(card_data, :domain),
      complexity: Map.get(card_data, :complexity),
      slug: Map.get(card_data, :slug, ""),
      preview_available: Map.has_key?(card_data, :content),
      related_count: count_related_terms(card_data)
    }

    success(response_data, opts)
  end

  @doc """
  Creates a chart data response with performance metadata.
  """
  @spec chart_data_response(map(), keyword()) :: api_response(chart_data_response())
  def chart_data_response(chart_data, opts \\ []) do
    response_data = %__MODULE__.ChartDataResponse{
      chart_data: chart_data,
      data_source: Keyword.get(opts, :data_source, "glossary"),
      last_updated: Keyword.get(opts, :last_updated, DateTime.utc_now()),
      # 5 minutes default
      cache_duration: Keyword.get(opts, :cache_duration, 300),
      performance_metrics: build_chart_performance_metrics(chart_data)
    }

    success(response_data, opts)
  end

  @doc """
  Creates a bulk operation response with detailed status.
  """
  @spec bulk_operation_response(String.t(), keyword()) :: api_response(bulk_operation_response())
  def bulk_operation_response(operation_id, opts \\ []) do
    response_data = %__MODULE__.BulkOperationResponse{
      operation_id: operation_id,
      status: Keyword.get(opts, :status, :processing),
      processed_count: Keyword.get(opts, :processed_count, 0),
      success_count: Keyword.get(opts, :success_count, 0),
      error_count: Keyword.get(opts, :error_count, 0),
      errors: Keyword.get(opts, :errors, []),
      results: Keyword.get(opts, :results),
      estimated_completion: Keyword.get(opts, :estimated_completion)
    }

    success(response_data, opts)
  end

  @doc """
  Creates an export operation response.
  """
  @spec export_response(String.t(), atom(), keyword()) :: api_response(export_response())
  def export_response(export_id, format, opts \\ []) do
    response_data = %__MODULE__.ExportResponse{
      export_id: export_id,
      format: format,
      status: Keyword.get(opts, :status, :processing),
      download_url: Keyword.get(opts, :download_url),
      expires_at: Keyword.get(opts, :expires_at),
      file_size: Keyword.get(opts, :file_size),
      record_count: Keyword.get(opts, :record_count, 0)
    }

    success(response_data, opts)
  end

  # ---------------------------------------------------------------------------
  # Response Transformation
  # ---------------------------------------------------------------------------

  @doc """
  Transforms a response to match a specific API version.

  Handles backward compatibility by transforming response structure
  to match older API versions.
  """
  @spec transform_for_version(api_response(term()), String.t()) :: api_response(term())
  def transform_for_version(response, target_version) do
    case Version.compare(target_version, @api_version) do
      :lt -> downgrade_response(response, target_version)
      :eq -> response
      :gt -> upgrade_response(response, target_version)
    end
  end

  @doc """
  Adds deprecation warning to response metadata.
  """
  @spec add_deprecation_warning(api_response(term()), String.t()) :: api_response(term())
  def add_deprecation_warning(response, warning_message) do
    updated_metadata = %{response.metadata | deprecation_warning: warning_message}
    %{response | metadata: updated_metadata}
  end

  @doc """
  Extracts HTTP status code from API response.
  """
  @spec http_status_code(api_response(term())) :: pos_integer()
  def http_status_code(%{status: :success}), do: 200

  def http_status_code(%{status: :error, error: %{code: code}}) do
    error_type =
      Enum.find(@error_codes, fn {_type, error_code} ->
        error_code == code
      end)

    case error_type do
      {type, _} -> Map.get(@status_codes, type, 500)
      nil -> 500
    end
  end

  # ---------------------------------------------------------------------------
  # Private Helper Functions
  # ---------------------------------------------------------------------------

  defp build_metadata(opts) do
    %__MODULE__.ApiMetadata{
      request_id: Keyword.get(opts, :request_id, generate_request_id()),
      timestamp: DateTime.utc_now(),
      execution_time_ms: Keyword.get(opts, :execution_time, 0),
      cache_status: Keyword.get(opts, :cache_status, :miss),
      rate_limit: Keyword.get(opts, :rate_limit),
      api_version: @api_version,
      deprecation_warning: Keyword.get(opts, :deprecation_warning),
      debug_info: if(@dev_or_test_env, do: Keyword.get(opts, :debug_info))
    }
  end

  defp build_pagination_meta(pagination_opts) do
    page = Map.get(pagination_opts, :page, 1)
    per_page = Map.get(pagination_opts, :per_page, 20)
    total_count = Map.get(pagination_opts, :total, 0)
    total_pages = max(1, ceil(total_count / per_page))

    %__MODULE__.PaginationMeta{
      page: page,
      per_page: per_page,
      total_count: total_count,
      total_pages: total_pages,
      has_next: page < total_pages,
      has_prev: page > 1,
      next_page: if(page < total_pages, do: page + 1),
      prev_page: if(page > 1, do: page - 1)
    }
  end

  defp build_documentation_url(error_type) do
    base_url = Application.get_env(:prismatic_web, :documentation_base_url, "https://docs.prismatic.dev")
    "#{base_url}/errors/#{error_type}"
  end

  defp generate_request_id do
    # Generate UUID v4 per RFC 4122 using binary pattern matching.
    # NOTE: Elixir's String.replace/3 does NOT support regex backreferences -
    # replacement strings like "\\1" are treated as literals, not capture groups.
    <<s1::32, s2::16, _::4, s3::12, _::2, s4::14, s5::48>> = :crypto.strong_rand_bytes(16)

    hex = fn n, width ->
      n |> Integer.to_string(16) |> String.downcase() |> String.pad_leading(width, "0")
    end

    # Force version nibble to 4, variant bits to 10xx per RFC 4122
    "#{hex.(s1, 8)}-#{hex.(s2, 4)}-#{hex.(Bitwise.bor(0x4000, s3), 4)}-#{hex.(Bitwise.bor(0x8000, s4), 4)}-#{hex.(s5, 12)}"
  end

  defp count_related_terms(card_data) do
    related = Map.get(card_data, :related_terms, [])
    length(related)
  end

  defp build_chart_performance_metrics(%{datasets: datasets, type: chart_type}) do
    data_points =
      Enum.reduce(datasets, 0, fn %{data: data}, acc ->
        acc + length(data)
      end)

    complexity =
      case {chart_type, data_points} do
        {:line, count} when count > 1000 -> :high
        {:bar, count} when count > 500 -> :high
        {:pie, count} when count > 100 -> :medium
        {_, count} when count > 100 -> :medium
        _ -> :low
      end

    estimated_time =
      case complexity do
        :high -> 500
        :medium -> 150
        :low -> 50
      end

    # Rough estimate in bytes
    memory_estimate = data_points * 64

    %{
      data_points: data_points,
      render_complexity: complexity,
      estimated_render_time_ms: estimated_time,
      memory_usage_estimate: memory_estimate
    }
  end

  defp build_chart_performance_metrics(_chart_data) do
    %{
      data_points: 0,
      render_complexity: :low,
      estimated_render_time_ms: 50,
      memory_usage_estimate: 0
    }
  end

  defp downgrade_response(response, _target_version) do
    # Implement version-specific downgrades
    # For now, just remove newer fields
    response
  end

  defp upgrade_response(response, _target_version) do
    # Handle requests for future API versions
    response
  end
end
