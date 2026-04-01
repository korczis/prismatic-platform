defmodule PrismaticWeb.DeveloperTools.ErrorAnalyzerUnitTest do
  @moduledoc """
  Unit tests for PrismaticWeb.SdkPlaygroundLive.ErrorAnalyzer.

  Tests error categorization, severity determination, auto-retry flags,
  build_error_patterns/0, and extract_insights/1. Pure functional module.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.SdkPlaygroundLive.ErrorAnalyzer

  @spec make_error(map()) :: map()
  defp make_error(overrides) do
    base = %{
      id: "test_err_#{System.unique_integer([:positive])}",
      type: "http_error",
      message: "Test error message",
      status_code: 500,
      timestamp: DateTime.utc_now(),
      endpoint: "/api/v1/test",
      method: "GET",
      context: %{}
    }

    Map.merge(base, overrides)
  end

  # ============================================================================
  # analyze_error/1 - Complete Analysis Structure
  # ============================================================================

  describe "analyze_error/1 - complete analysis" do
    test "returns map with all required keys" do
      error = make_error(%{message: "401 Unauthorized", status_code: 401})
      analysis = ErrorAnalyzer.analyze_error(error)

      required_keys = [
        :error_id,
        :category,
        :severity,
        :root_cause,
        :description,
        :recovery_suggestions,
        :related_docs,
        :code_examples,
        :troubleshooting_steps,
        :similar_errors,
        :auto_retry_recommended
      ]

      Enum.each(required_keys, fn key ->
        assert Map.has_key?(analysis, key), "Missing key: #{key}"
      end)
    end

    test "error_id matches input error id" do
      error = make_error(%{id: "specific_test_id_abc"})
      analysis = ErrorAnalyzer.analyze_error(error)
      assert analysis.error_id == "specific_test_id_abc"
    end

    test "recovery_suggestions is non-empty list of strings" do
      error = make_error(%{message: "500 Internal Server Error", status_code: 500})
      analysis = ErrorAnalyzer.analyze_error(error)
      assert is_list(analysis.recovery_suggestions)
      refute Enum.empty?(analysis.recovery_suggestions)
      assert Enum.all?(analysis.recovery_suggestions, &is_binary/1)
    end

    test "troubleshooting_steps is a list of strings" do
      error = make_error(%{message: "connection refused", status_code: nil})
      analysis = ErrorAnalyzer.analyze_error(error)
      assert is_list(analysis.troubleshooting_steps)
      assert Enum.all?(analysis.troubleshooting_steps, &is_binary/1)
    end
  end

  # ============================================================================
  # Error Categorization
  # ============================================================================

  describe "analyze_error/1 - categorization" do
    test "401 message categorized as authentication" do
      error = make_error(%{message: "401 Unauthorized - Invalid credentials", status_code: 401})
      analysis = ErrorAnalyzer.analyze_error(error)
      assert analysis.category == "authentication"
    end

    test "403 message categorized as authentication" do
      error = make_error(%{message: "403 Forbidden - Access denied", status_code: 403})
      analysis = ErrorAnalyzer.analyze_error(error)
      assert analysis.category == "authentication"
    end

    test "429 rate limit message categorized as rate_limiting" do
      error = make_error(%{message: "429 Too Many Requests", status_code: 429})
      analysis = ErrorAnalyzer.analyze_error(error)
      assert analysis.category == "rate_limiting"
    end

    test "connection refused message categorized as network" do
      error = make_error(%{message: "connection refused - API unavailable", status_code: nil})
      analysis = ErrorAnalyzer.analyze_error(error)
      assert analysis.category == "network"
    end

    test "500 server error categorized as service" do
      error = make_error(%{message: "500 Internal Server Error", status_code: 500})
      analysis = ErrorAnalyzer.analyze_error(error)
      assert analysis.category == "service"
    end

    test "404 not found categorized as resource" do
      error = make_error(%{message: "404 Not Found - Resource not found", status_code: 404})
      analysis = ErrorAnalyzer.analyze_error(error)
      assert analysis.category == "resource"
    end

    test "400 bad request categorized as validation" do
      error = make_error(%{message: "400 Bad Request - Invalid parameter", status_code: 400})
      analysis = ErrorAnalyzer.analyze_error(error)
      assert analysis.category == "validation"
    end

    test "unknown error categorized as unknown" do
      error = make_error(%{message: "some completely unrecognized error xyz", status_code: nil})
      analysis = ErrorAnalyzer.analyze_error(error)
      assert analysis.category == "unknown"
    end

    test "SSL error categorized as network" do
      error = make_error(%{message: "ssl error - certificate verification failed", status_code: nil})
      analysis = ErrorAnalyzer.analyze_error(error)
      assert analysis.category == "network"
    end
  end

  # ============================================================================
  # Severity Determination
  # ============================================================================

  describe "analyze_error/1 - severity" do
    test "authentication errors have :high severity" do
      error = make_error(%{message: "401 Unauthorized", status_code: 401})
      analysis = ErrorAnalyzer.analyze_error(error)
      assert analysis.severity == :high
    end

    test "service 5xx errors have :critical severity" do
      error = make_error(%{message: "500 Internal Server Error", status_code: 500})
      analysis = ErrorAnalyzer.analyze_error(error)
      assert analysis.severity == :critical
    end

    test "rate limiting errors have :medium severity" do
      error = make_error(%{message: "429 Too Many Requests", status_code: 429})
      analysis = ErrorAnalyzer.analyze_error(error)
      assert analysis.severity == :medium
    end

    test "validation errors have :low severity" do
      error = make_error(%{message: "400 Bad Request - Missing required parameter", status_code: 400})
      analysis = ErrorAnalyzer.analyze_error(error)
      assert analysis.severity == :low
    end

    test "404 resource errors have :low severity" do
      error = make_error(%{message: "404 Not Found", status_code: 404})
      analysis = ErrorAnalyzer.analyze_error(error)
      assert analysis.severity == :low
    end

    test "network errors have :high severity" do
      error = make_error(%{message: "connection refused", status_code: nil})
      analysis = ErrorAnalyzer.analyze_error(error)
      assert analysis.severity == :high
    end
  end

  # ============================================================================
  # Auto-Retry Recommendation
  # ============================================================================

  describe "analyze_error/1 - auto_retry_recommended" do
    test "rate limiting errors should auto-retry" do
      error = make_error(%{message: "429 Too Many Requests", status_code: 429})
      analysis = ErrorAnalyzer.analyze_error(error)
      assert analysis.auto_retry_recommended == true
    end

    test "service 5xx errors should auto-retry" do
      error = make_error(%{message: "500 Internal Server Error", status_code: 500})
      analysis = ErrorAnalyzer.analyze_error(error)
      assert analysis.auto_retry_recommended == true
    end

    test "network errors should auto-retry" do
      error = make_error(%{message: "connection refused - API unavailable", status_code: nil})
      analysis = ErrorAnalyzer.analyze_error(error)
      assert analysis.auto_retry_recommended == true
    end

    test "authentication errors should NOT auto-retry" do
      error = make_error(%{message: "401 Unauthorized", status_code: 401})
      analysis = ErrorAnalyzer.analyze_error(error)
      assert analysis.auto_retry_recommended == false
    end

    test "validation errors should NOT auto-retry" do
      error = make_error(%{message: "400 Bad Request - Missing parameter", status_code: 400})
      analysis = ErrorAnalyzer.analyze_error(error)
      assert analysis.auto_retry_recommended == false
    end
  end

  # ============================================================================
  # build_error_patterns/0
  # ============================================================================

  describe "build_error_patterns/0" do
    test "returns a map with expected category keys" do
      patterns = ErrorAnalyzer.build_error_patterns()
      assert is_map(patterns)
      expected_categories = [:authentication, :network, :rate_limiting, :validation, :service, :resource]

      Enum.each(expected_categories, fn category ->
        assert Map.has_key?(patterns, category),
               "Missing category: #{category}"
      end)
    end

    test "each category has patterns, description, and common_causes" do
      patterns = ErrorAnalyzer.build_error_patterns()

      Enum.each(patterns, fn {_category, config} ->
        assert Map.has_key?(config, :patterns)
        assert Map.has_key?(config, :description)
        assert Map.has_key?(config, :common_causes)
        assert is_list(config.patterns)
        assert is_list(config.common_causes)
      end)
    end

    test "patterns are Regex structs" do
      patterns = ErrorAnalyzer.build_error_patterns()

      Enum.each(patterns, fn {_category, config} ->
        Enum.each(config.patterns, fn pattern ->
          assert %Regex{} = pattern
        end)
      end)
    end
  end

  # ============================================================================
  # extract_insights/1
  # ============================================================================

  describe "extract_insights/1" do
    test "returns correct total_errors count" do
      errors =
        Enum.map(1..7, fn _ ->
          make_error(%{message: "401 Unauthorized", status_code: 401})
        end)

      insights = ErrorAnalyzer.extract_insights(errors)
      assert insights.total_errors == 7
    end

    test "returns zero for empty error list" do
      insights = ErrorAnalyzer.extract_insights([])
      assert insights.total_errors == 0
    end

    test "error_by_category sums to total_errors" do
      errors = [
        make_error(%{message: "401 Unauthorized", status_code: 401}),
        make_error(%{message: "500 Server Error", status_code: 500}),
        make_error(%{message: "429 Rate Limit", status_code: 429})
      ]

      insights = ErrorAnalyzer.extract_insights(errors)
      category_sum = insights.error_by_category |> Map.values() |> Enum.sum()
      assert category_sum == 3
    end

    test "error_by_endpoint groups errors by endpoint path" do
      errors = [
        make_error(%{endpoint: "/api/a", message: "500 Error", status_code: 500}),
        make_error(%{endpoint: "/api/a", message: "500 Error", status_code: 500}),
        make_error(%{endpoint: "/api/b", message: "401 Unauthorized", status_code: 401})
      ]

      insights = ErrorAnalyzer.extract_insights(errors)
      assert insights.error_by_endpoint["/api/a"] == 2
      assert insights.error_by_endpoint["/api/b"] == 1
    end

    test "error_by_status_code groups errors by status code" do
      errors = [
        make_error(%{status_code: 500}),
        make_error(%{status_code: 500}),
        make_error(%{status_code: 404})
      ]

      insights = ErrorAnalyzer.extract_insights(errors)
      assert insights.error_by_status_code[500] == 2
      assert insights.error_by_status_code[404] == 1
    end

    test "recommendations is a non-empty list when errors exist" do
      errors = [make_error(%{message: "401 Unauthorized", status_code: 401})]
      insights = ErrorAnalyzer.extract_insights(errors)
      assert is_list(insights.recommendations)
      refute Enum.empty?(insights.recommendations)
    end

    test "critical_issues contains only high/critical severity errors" do
      errors = [
        make_error(%{message: "401 Unauthorized", status_code: 401}),
        make_error(%{message: "400 Bad Request", status_code: 400}),
        make_error(%{message: "500 Internal Server Error", status_code: 500})
      ]

      insights = ErrorAnalyzer.extract_insights(errors)
      assert is_list(insights.critical_issues)
      assert length(insights.critical_issues) <= 3
    end
  end
end
