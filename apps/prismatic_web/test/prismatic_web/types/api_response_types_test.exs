defmodule PrismaticWeb.Types.ApiResponseTypesTest do
  @moduledoc """
  Comprehensive test suite for PrismaticWeb.Types.ApiResponseTypes.

  Tests all response constructors, error cases, versioning, and transformations
  with 100% function coverage following NMND doctrine.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticWeb.Types.ApiResponseTypes

  describe "success/2" do
    test "creates successful response with data" do
      data = ["term1", "term2", "term3"]
      response = ApiResponseTypes.success(data)

      assert %ApiResponseTypes.ApiResponse{} = response
      assert response.status == :success
      assert response.data == data
      assert response.error == nil
      assert %ApiResponseTypes.ApiMetadata{} = response.metadata
      assert response.version == "1.2.0"
    end

    test "creates response with custom metadata options" do
      data = %{id: 1, name: "test"}

      opts = [
        request_id: "custom-id-123",
        execution_time: 45,
        cache_status: :hit
      ]

      response = ApiResponseTypes.success(data, opts)

      assert response.metadata.request_id == "custom-id-123"
      assert response.metadata.execution_time_ms == 45
      assert response.metadata.cache_status == :hit
    end

    test "generates request_id when not provided" do
      response = ApiResponseTypes.success("data")

      assert is_binary(response.metadata.request_id)
      # UUID format
      assert String.length(response.metadata.request_id) == 36
      assert String.contains?(response.metadata.request_id, "-")
    end

    test "sets timestamp to current time" do
      before = DateTime.utc_now()
      response = ApiResponseTypes.success("data")
      after_time = DateTime.utc_now()

      assert DateTime.compare(response.metadata.timestamp, before) != :lt
      assert DateTime.compare(response.metadata.timestamp, after_time) != :gt
    end

    test "includes debug_info only in dev/test environments" do
      opts = [debug_info: %{query: "SELECT * FROM terms"}]
      response = ApiResponseTypes.success("data", opts)

      # Should include debug info in test environment
      assert response.metadata.debug_info == %{query: "SELECT * FROM terms"}
    end

    test "handles rate_limit information" do
      rate_limit = %ApiResponseTypes.RateLimitInfo{
        remaining: 95,
        limit: 100,
        reset_at: DateTime.utc_now(),
        retry_after: nil
      }

      opts = [rate_limit: rate_limit]
      response = ApiResponseTypes.success("data", opts)

      assert response.metadata.rate_limit == rate_limit
    end

    test "accepts various data types" do
      # Test different data types
      test_cases = [
        nil,
        "string",
        123,
        %{key: "value"},
        [1, 2, 3],
        {:tuple, "data"}
      ]

      Enum.each(test_cases, fn data ->
        response = ApiResponseTypes.success(data)
        assert response.status == :success
        assert response.data == data
      end)
    end

    property "success/2 always creates valid response structure" do
      check all(
              data <- term(),
              execution_time <- integer(0..10_000),
              cache_status <- member_of([:hit, :miss, :bypass])
            ) do
        opts = [execution_time: execution_time, cache_status: cache_status]
        response = ApiResponseTypes.success(data, opts)

        assert response.status == :success
        assert response.data == data
        assert response.error == nil
        assert %ApiResponseTypes.ApiMetadata{} = response.metadata
        assert response.metadata.execution_time_ms == execution_time
        assert response.metadata.cache_status == cache_status
      end
    end
  end

  describe "paginated_success/2" do
    test "creates paginated response with items and pagination" do
      items = ["term1", "term2", "term3"]
      opts = [pagination: %{page: 1, per_page: 20, total: 150}]

      response = ApiResponseTypes.paginated_success(items, opts)

      assert response.status == :success
      assert %ApiResponseTypes.GlossarySearchResponse{} = response.data
      assert response.data.terms == items
      assert %ApiResponseTypes.PaginationMeta{} = response.data.pagination

      pagination = response.data.pagination
      assert pagination.page == 1
      assert pagination.per_page == 20
      assert pagination.total_count == 150
      # ceil(150/20)
      assert pagination.total_pages == 8
      assert pagination.has_next == true
      assert pagination.has_prev == false
      assert pagination.next_page == 2
      assert pagination.prev_page == nil
    end

    test "calculates pagination metadata correctly" do
      # Test various pagination scenarios
      test_cases = [
        # {total, per_page, page, expected_total_pages, expected_has_next, expected_has_prev}
        # First page
        {100, 20, 1, 5, true, false},
        # Middle page
        {100, 20, 3, 5, true, true},
        # Last page
        {100, 20, 5, 5, false, true},
        # Last page with partial
        {99, 20, 5, 5, false, true},
        # Single page
        {20, 20, 1, 1, false, false},
        # Empty results
        {0, 20, 1, 1, false, false}
      ]

      Enum.each(test_cases, fn {total, per_page, page, expected_pages, has_next, has_prev} ->
        opts = [pagination: %{page: page, per_page: per_page, total: total}]
        response = ApiResponseTypes.paginated_success([], opts)

        pagination = response.data.pagination
        assert pagination.total_pages == expected_pages
        assert pagination.has_next == has_next
        assert pagination.has_prev == has_prev
      end)
    end

    test "handles search metadata" do
      search_meta = %{
        query_time_ms: 15,
        index_used: "glossary_index",
        total_hits: 42,
        max_score: 0.95
      }

      opts = [
        pagination: %{page: 1, per_page: 10, total: 42},
        search_metadata: search_meta
      ]

      response = ApiResponseTypes.paginated_success(["term1"], opts)
      assert response.data.search_metadata == search_meta
    end

    test "handles aggregations" do
      aggregations = %{
        domains: %{security: 15, ai: 10, osint: 5},
        complexity_levels: %{beginner: 12, intermediate: 10, advanced: 8}
      }

      opts = [
        pagination: %{page: 1, per_page: 10, total: 30},
        aggregations: aggregations
      ]

      response = ApiResponseTypes.paginated_success([], opts)
      assert response.data.aggregations == aggregations
    end

    test "uses defaults for missing pagination data" do
      response = ApiResponseTypes.paginated_success(["term1"])

      pagination = response.data.pagination
      assert pagination.page == 1
      assert pagination.per_page == 20
      assert pagination.total_count == 0
      assert pagination.total_pages == 1
    end

    property "paginated_success/2 pagination math is correct" do
      check all(
              total <- integer(0..1000),
              per_page <- member_of([10, 20, 50, 100]),
              page <- integer(1..20)
            ) do
        opts = [pagination: %{page: page, per_page: per_page, total: total}]
        response = ApiResponseTypes.paginated_success([], opts)

        pagination = response.data.pagination
        expected_pages = max(1, ceil(total / per_page))

        assert pagination.total_pages == expected_pages
        assert pagination.has_next == page < expected_pages
        assert pagination.has_prev == page > 1

        if page < expected_pages do
          assert pagination.next_page == page + 1
        else
          assert pagination.next_page == nil
        end

        if page > 1 do
          assert pagination.prev_page == page - 1
        else
          assert pagination.prev_page == nil
        end
      end
    end
  end

  describe "error/3" do
    test "creates error response with standard error codes" do
      response = ApiResponseTypes.error(:validation_error, "Invalid input")

      assert response.status == :error
      assert response.data == nil
      assert %ApiResponseTypes.ApiError{} = response.error
      assert response.error.code == "VALIDATION_ERROR"
      assert response.error.message == "Invalid input"
      assert is_binary(response.error.request_id)
      assert %DateTime{} = response.error.timestamp
    end

    test "handles all defined error types" do
      error_types = [
        :validation_error,
        :not_found,
        :unauthorized,
        :forbidden,
        :rate_limited,
        :internal_error,
        :service_unavailable,
        :bad_request,
        :conflict,
        :unprocessable_entity
      ]

      Enum.each(error_types, fn error_type ->
        response = ApiResponseTypes.error(error_type, "Test message")

        assert response.status == :error
        assert is_binary(response.error.code)
        # Should be uppercase with underscores
        assert response.error.code =~ ~r/[A-Z_]+/
      end)
    end

    test "includes optional error details" do
      details = %{validation_errors: ["field is required", "invalid format"]}
      opts = [field: "email", details: details]

      response = ApiResponseTypes.error(:validation_error, "Validation failed", opts)

      assert response.error.field == "email"
      assert response.error.details == details
    end

    test "generates documentation URL based on error type" do
      response = ApiResponseTypes.error(:validation_error, "Test")

      assert is_binary(response.error.documentation_url)
      assert response.error.documentation_url =~ "validation_error"
    end

    test "uses custom request_id when provided" do
      opts = [request_id: "custom-request-123"]
      response = ApiResponseTypes.error(:not_found, "Not found", opts)

      assert response.error.request_id == "custom-request-123"
    end

    test "raises for unknown error types" do
      assert_raise KeyError, fn ->
        ApiResponseTypes.error(:unknown_error, "Test")
      end
    end

    property "error/3 creates consistent error structure" do
      check all(
              error_type <-
                member_of([
                  :validation_error,
                  :not_found,
                  :unauthorized,
                  :forbidden,
                  :rate_limited,
                  :internal_error,
                  :service_unavailable,
                  :bad_request,
                  :conflict,
                  :unprocessable_entity
                ]),
              message <- string(:printable, min_length: 1)
            ) do
        response = ApiResponseTypes.error(error_type, message)

        assert response.status == :error
        assert response.data == nil
        assert %ApiResponseTypes.ApiError{} = response.error
        assert response.error.message == message
        assert is_binary(response.error.code)
        assert is_binary(response.error.request_id)
        assert %DateTime{} = response.error.timestamp
      end
    end
  end

  describe "validation_error/2" do
    test "creates validation error from validation results" do
      validation_errors = [
        %{field: "email", message: "is required"},
        %{field: "age", message: "must be a positive integer"}
      ]

      response = ApiResponseTypes.validation_error(validation_errors)

      assert response.status == :error
      assert response.error.code == "VALIDATION_ERROR"
      assert response.error.message == "Validation failed"
      # First field
      assert response.error.field == "email"
      assert response.error.details.violations == validation_errors
      assert response.error.details.error_count == 2
    end

    test "handles empty validation errors" do
      response = ApiResponseTypes.validation_error([])

      assert response.error.field == nil
      assert response.error.details.error_count == 0
      assert response.error.details.violations == []
    end

    test "handles validation errors without field" do
      validation_errors = [%{message: "general validation error"}]
      response = ApiResponseTypes.validation_error(validation_errors)

      assert response.error.field == nil
    end

    test "accepts additional options" do
      validation_errors = [%{field: "name", message: "is required"}]
      opts = [request_id: "validation-123"]

      response = ApiResponseTypes.validation_error(validation_errors, opts)

      assert response.error.request_id == "validation-123"
    end
  end

  describe "not_found/2" do
    test "creates not found error with default resource" do
      response = ApiResponseTypes.not_found()

      assert response.error.code == "NOT_FOUND"
      assert response.error.message == "Resource not found"
    end

    test "creates not found error with custom resource" do
      response = ApiResponseTypes.not_found("User")

      assert response.error.message == "User not found"
    end

    test "accepts additional options" do
      opts = [request_id: "not-found-123"]
      response = ApiResponseTypes.not_found("Document", opts)

      assert response.error.message == "Document not found"
      assert response.error.request_id == "not-found-123"
    end
  end

  describe "rate_limited/2" do
    test "creates rate limited error with retry information" do
      response = ApiResponseTypes.rate_limited(60)

      assert response.error.code == "RATE_LIMITED"
      assert response.error.message == "Rate limit exceeded"
      assert %ApiResponseTypes.RateLimitInfo{} = response.metadata.rate_limit

      rate_limit = response.metadata.rate_limit
      assert rate_limit.remaining == 0
      # default
      assert rate_limit.limit == 100
      assert rate_limit.retry_after == 60
      assert %DateTime{} = rate_limit.reset_at
    end

    test "accepts custom rate limit settings" do
      opts = [limit: 1000]
      response = ApiResponseTypes.rate_limited(120, opts)

      assert response.metadata.rate_limit.limit == 1000
      assert response.metadata.rate_limit.retry_after == 120
    end

    test "calculates reset_at correctly" do
      retry_after = 300
      before = DateTime.utc_now()
      response = ApiResponseTypes.rate_limited(retry_after)
      after_time = DateTime.add(before, retry_after + 5, :second)

      reset_at = response.metadata.rate_limit.reset_at
      assert DateTime.after?(reset_at, before)
      assert DateTime.before?(reset_at, after_time)
    end

    property "rate_limited/2 calculates reset time correctly" do
      # 1 second to 1 hour
      check all(retry_after <- integer(1..3600)) do
        before = DateTime.utc_now()
        response = ApiResponseTypes.rate_limited(retry_after)
        expected_reset = DateTime.add(before, retry_after, :second)

        reset_at = response.metadata.rate_limit.reset_at
        diff = DateTime.diff(reset_at, expected_reset, :second)
        # Allow 1 second tolerance for test execution time
        assert abs(diff) <= 1
      end
    end
  end

  describe "internal_error/2" do
    test "creates internal error with default message" do
      response = ApiResponseTypes.internal_error()

      assert response.error.code == "INTERNAL_ERROR"
      assert response.error.message == "Internal server error"
    end

    test "creates internal error with custom message" do
      response = ApiResponseTypes.internal_error("Database connection failed")

      assert response.error.message == "Database connection failed"
    end

    test "accepts additional options" do
      opts = [details: %{error_code: "DB_CONN_001"}]
      response = ApiResponseTypes.internal_error("Database error", opts)

      assert response.error.details == %{error_code: "DB_CONN_001"}
    end
  end

  describe "domain-specific response helpers" do
    test "hover_card_response/2 creates hover card response" do
      card_data = %{
        title: "API Security",
        description: "Comprehensive API security analysis",
        domain: "security",
        complexity: "intermediate",
        slug: "api-security",
        content: "Full content here...",
        related_terms: ["oauth2", "jwt", "rate-limiting"]
      }

      response = ApiResponseTypes.hover_card_response(card_data)

      assert response.status == :success
      assert %ApiResponseTypes.HoverCardResponse{} = response.data

      hover_card = response.data
      assert hover_card.title == "API Security"
      assert hover_card.description == "Comprehensive API security analysis"
      assert hover_card.domain == "security"
      assert hover_card.complexity == "intermediate"
      assert hover_card.slug == "api-security"
      # has content
      assert hover_card.preview_available == true
      assert hover_card.related_count == 3
    end

    test "chart_data_response/2 creates chart response with performance metrics" do
      chart_data = %{
        type: "line",
        datasets: [%{data: [1, 2, 3, 4, 5]}],
        labels: ["A", "B", "C", "D", "E"]
      }

      opts = [
        data_source: "glossary_analytics",
        last_updated: DateTime.from_naive!(~N[2023-01-01 12:00:00], "Etc/UTC"),
        cache_duration: 600
      ]

      response = ApiResponseTypes.chart_data_response(chart_data, opts)

      assert response.status == :success
      assert %ApiResponseTypes.ChartDataResponse{} = response.data

      chart_response = response.data
      assert chart_response.chart_data == chart_data
      assert chart_response.data_source == "glossary_analytics"
      assert chart_response.cache_duration == 600
      assert is_map(chart_response.performance_metrics)
    end

    test "bulk_operation_response/2 creates bulk operation response" do
      operation_id = "bulk_123"

      opts = [
        status: :completed,
        processed_count: 100,
        success_count: 95,
        error_count: 5,
        errors: [
          %{index: 10, item_id: "item_10", error_code: "VALIDATION_ERROR", error_message: "Invalid format"},
          %{index: 25, item_id: "item_25", error_code: "NOT_FOUND", error_message: "Item not found"}
        ]
      ]

      response = ApiResponseTypes.bulk_operation_response(operation_id, opts)

      assert response.status == :success
      assert %ApiResponseTypes.BulkOperationResponse{} = response.data

      bulk_response = response.data
      assert bulk_response.operation_id == "bulk_123"
      assert bulk_response.status == :completed
      assert bulk_response.processed_count == 100
      assert bulk_response.success_count == 95
      assert bulk_response.error_count == 5
      assert length(bulk_response.errors) == 2
    end

    test "export_response/3 creates export response" do
      export_id = "export_456"
      format = :csv

      opts = [
        status: :ready,
        download_url: "https://example.com/exports/export_456.csv",
        expires_at: DateTime.add(DateTime.utc_now(), 24 * 60 * 60, :second),
        file_size: 1_024_000,
        record_count: 5000
      ]

      response = ApiResponseTypes.export_response(export_id, format, opts)

      assert response.status == :success
      assert %ApiResponseTypes.ExportResponse{} = response.data

      export_response = response.data
      assert export_response.export_id == "export_456"
      assert export_response.format == :csv
      assert export_response.status == :ready
      assert export_response.file_size == 1_024_000
      assert export_response.record_count == 5000
    end
  end

  describe "response transformation" do
    test "transform_for_version/2 handles same version" do
      original = ApiResponseTypes.success("data")
      transformed = ApiResponseTypes.transform_for_version(original, "1.2.0")

      assert transformed == original
    end

    test "transform_for_version/2 handles older version" do
      original = ApiResponseTypes.success("data")
      transformed = ApiResponseTypes.transform_for_version(original, "1.1.0")

      # For now, it should return the same response (no downgrades implemented)
      assert transformed == original
    end

    test "transform_for_version/2 handles newer version" do
      original = ApiResponseTypes.success("data")
      transformed = ApiResponseTypes.transform_for_version(original, "1.3.0")

      # For now, it should return the same response (no upgrades implemented)
      assert transformed == original
    end

    test "add_deprecation_warning/2 adds warning to metadata" do
      original = ApiResponseTypes.success("data")
      warning = "This endpoint is deprecated. Use v2 instead."

      updated = ApiResponseTypes.add_deprecation_warning(original, warning)

      assert updated.metadata.deprecation_warning == warning
      # Other metadata should remain unchanged
      assert updated.metadata.request_id == original.metadata.request_id
      assert updated.metadata.timestamp == original.metadata.timestamp
    end
  end

  describe "http_status_code/1" do
    test "returns 200 for successful responses" do
      response = ApiResponseTypes.success("data")
      assert ApiResponseTypes.http_status_code(response) == 200
    end

    test "returns correct status codes for error responses" do
      test_cases = [
        {:validation_error, 422},
        {:not_found, 404},
        {:unauthorized, 401},
        {:forbidden, 403},
        {:rate_limited, 429},
        {:internal_error, 500},
        {:service_unavailable, 503},
        {:bad_request, 400},
        {:conflict, 409},
        {:unprocessable_entity, 422}
      ]

      Enum.each(test_cases, fn {error_type, expected_status} ->
        response = ApiResponseTypes.error(error_type, "Test message")
        assert ApiResponseTypes.http_status_code(response) == expected_status
      end)
    end

    test "returns 500 for unknown error codes" do
      # Manually create a response with unknown error code
      response = %ApiResponseTypes.ApiResponse{
        status: :error,
        data: nil,
        error: %ApiResponseTypes.ApiError{
          code: "UNKNOWN_ERROR",
          message: "Unknown error",
          details: nil,
          field: nil,
          documentation_url: nil,
          request_id: "test",
          timestamp: DateTime.utc_now()
        },
        metadata: %ApiResponseTypes.ApiMetadata{
          request_id: "test",
          timestamp: DateTime.utc_now(),
          execution_time_ms: 0,
          cache_status: :miss,
          rate_limit: nil,
          api_version: "1.2.0",
          deprecation_warning: nil,
          debug_info: nil
        },
        version: "1.2.0"
      }

      assert ApiResponseTypes.http_status_code(response) == 500
    end

    property "http_status_code/1 returns valid HTTP status codes" do
      check all(
              error_type <-
                member_of([
                  :validation_error,
                  :not_found,
                  :unauthorized,
                  :forbidden,
                  :rate_limited,
                  :internal_error,
                  :service_unavailable,
                  :bad_request,
                  :conflict,
                  :unprocessable_entity
                ]),
              message <- string(:printable, min_length: 1)
            ) do
        response = ApiResponseTypes.error(error_type, message)
        status_code = ApiResponseTypes.http_status_code(response)

        assert is_integer(status_code)
        assert status_code >= 400
        assert status_code < 600
      end
    end
  end

  describe "private helper functions integration" do
    test "build_pagination_meta handles edge cases" do
      # Test via paginated_success which uses build_pagination_meta
      opts = [pagination: %{page: 1, per_page: 25, total: 0}]
      response = ApiResponseTypes.paginated_success([], opts)

      pagination = response.data.pagination
      # Should be at least 1
      assert pagination.total_pages == 1
      assert pagination.has_next == false
      assert pagination.has_prev == false
    end

    test "generates valid UUID format for request IDs" do
      response = ApiResponseTypes.success("test")
      request_id = response.metadata.request_id

      # UUID v4 format: 8-4-4-4-12 hexadecimal characters
      assert Regex.match?(~r/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/, request_id)
    end

    test "builds documentation URLs correctly" do
      response = ApiResponseTypes.error(:validation_error, "Test")

      assert response.error.documentation_url =~ "validation_error"
      assert response.error.documentation_url =~ "https://"
    end

    test "chart performance metrics calculation" do
      # Test via chart_data_response which calls build_chart_performance_metrics
      chart_data = %{
        type: "line",
        datasets: [
          # 50 data points
          %{data: Enum.to_list(1..50)},
          # 100 data points
          %{data: Enum.to_list(1..100)}
        ]
      }

      response = ApiResponseTypes.chart_data_response(chart_data)
      metrics = response.data.performance_metrics

      # 50 + 100
      assert metrics.data_points == 150
      assert metrics.render_complexity in [:low, :medium, :high]
      assert is_integer(metrics.estimated_render_time_ms)
      assert is_integer(metrics.memory_usage_estimate)
    end
  end

  describe "regression tests" do
    test "handles nil data gracefully" do
      response = ApiResponseTypes.success(nil)
      assert response.data == nil
      assert response.status == :success
    end

    test "handles very large pagination totals" do
      opts = [pagination: %{page: 1, per_page: 20, total: 1_000_000}]
      response = ApiResponseTypes.paginated_success([], opts)

      pagination = response.data.pagination
      # 1,000,000 / 20
      assert pagination.total_pages == 50_000
      assert pagination.has_next == true
    end

    test "handles empty chart datasets gracefully" do
      chart_data = %{type: "line", datasets: []}
      response = ApiResponseTypes.chart_data_response(chart_data)

      assert response.data.performance_metrics.data_points == 0
    end

    test "handles malformed hover card data" do
      # Empty card data
      card_data = %{}
      response = ApiResponseTypes.hover_card_response(card_data)

      hover_card = response.data
      assert hover_card.title == ""
      assert hover_card.description == ""
      assert hover_card.slug == ""
      assert hover_card.related_count == 0
      assert hover_card.preview_available == false
    end

    test "handles unicode in error messages" do
      unicode_message = "Erreur de validation: caractères spéciaux éçà"
      response = ApiResponseTypes.error(:validation_error, unicode_message)

      assert response.error.message == unicode_message
    end

    test "preserves original data structure in success responses" do
      complex_data = %{
        nested: %{
          array: [1, 2, %{deep: "value"}],
          unicode: "测试数据",
          atoms: [:test, :data]
        }
      }

      response = ApiResponseTypes.success(complex_data)
      assert response.data == complex_data
    end

    test "handles very long error details" do
      long_details = %{
        stack_trace: String.duplicate("very long stack trace line\n", 100),
        query: String.duplicate("SELECT ", 1000)
      }

      response = ApiResponseTypes.error(:internal_error, "Error", details: long_details)
      assert response.error.details == long_details
    end
  end

  describe "performance characteristics" do
    @tag :performance
    test "success response creation is fast" do
      data = Enum.map(1..1000, &"item_#{&1}")

      {time, _responses} =
        :timer.tc(fn ->
          Enum.map(1..1000, fn _ -> ApiResponseTypes.success(data) end)
        end)

      # Should complete 1000 response creations in under 50ms
      assert time < 50_000
    end

    @tag :performance
    test "error response creation is fast" do
      {time, _responses} =
        :timer.tc(fn ->
          Enum.map(1..1000, fn i ->
            ApiResponseTypes.error(:validation_error, "Error #{i}")
          end)
        end)

      # Should complete 1000 error creations in under 30ms
      assert time < 30_000
    end

    @tag :performance
    test "pagination calculation is efficient for large datasets" do
      {time, _response} =
        :timer.tc(fn ->
          opts = [pagination: %{page: 500, per_page: 100, total: 1_000_000}]
          ApiResponseTypes.paginated_success([], opts)
        end)

      # Should complete pagination calculation in under 1ms
      assert time < 1_000
    end
  end
end
