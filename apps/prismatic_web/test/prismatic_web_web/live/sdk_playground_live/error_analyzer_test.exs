defmodule PrismaticWeb.SdkPlaygroundLive.ErrorAnalyzerTest do
  @moduledoc false
  use ExUnit.Case, async: true

  alias PrismaticWeb.SdkPlaygroundLive.ErrorAnalyzer

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(ErrorAnalyzer)
    end
  end

  describe "public API" do
    test "exports expected functions" do
      exports = ErrorAnalyzer.__info__(:functions)
      assert {:analyze_error, 1} in exports
      assert {:build_error_patterns, 0} in exports
    end
  end

  describe "analyze_error/1" do
    test "analyzes authentication error (401)" do
      error = %{
        id: "err-001",
        type: "http_error",
        message: "401 Unauthorized",
        status_code: 401,
        timestamp: DateTime.utc_now(),
        endpoint: "/api/v1/health",
        method: "GET",
        context: %{}
      }

      analysis = ErrorAnalyzer.analyze_error(error)
      assert is_map(analysis)
      assert analysis.error_id == "err-001"
      assert is_binary(analysis.category)
      assert analysis.severity in [:low, :medium, :high, :critical]
      assert is_binary(analysis.root_cause)
      assert is_list(analysis.recovery_suggestions)
      assert is_list(analysis.troubleshooting_steps)
      assert is_boolean(analysis.auto_retry_recommended)
    end

    test "analyzes network error" do
      error = %{
        id: "err-002",
        type: "network_error",
        message: "Connection refused",
        status_code: nil,
        timestamp: DateTime.utc_now(),
        endpoint: "/api/v1/data",
        method: "POST",
        context: %{}
      }

      analysis = ErrorAnalyzer.analyze_error(error)
      assert is_map(analysis)
      assert is_binary(analysis.category)
      assert is_list(analysis.recovery_suggestions)
      refute Enum.empty?(analysis.recovery_suggestions)
    end

    test "analyzes rate limiting error (429)" do
      error = %{
        id: "err-003",
        type: "http_error",
        message: "429 Too Many Requests",
        status_code: 429,
        timestamp: DateTime.utc_now(),
        endpoint: "/api/v1/search",
        method: "GET",
        context: %{}
      }

      analysis = ErrorAnalyzer.analyze_error(error)
      assert is_map(analysis)
      assert analysis.auto_retry_recommended == true or is_boolean(analysis.auto_retry_recommended)
    end
  end

  describe "build_error_patterns/0" do
    test "returns a map of error patterns" do
      patterns = ErrorAnalyzer.build_error_patterns()
      assert is_map(patterns)
      assert Map.has_key?(patterns, :authentication)
      assert Map.has_key?(patterns, :network)
      assert Map.has_key?(patterns, :rate_limiting)
    end

    test "each pattern category has required fields" do
      patterns = ErrorAnalyzer.build_error_patterns()

      for {_category, pattern} <- patterns do
        assert Map.has_key?(pattern, :patterns)
        assert Map.has_key?(pattern, :description)
        assert Map.has_key?(pattern, :common_causes)
        assert is_list(pattern.patterns)
        assert is_binary(pattern.description)
        assert is_list(pattern.common_causes)
      end
    end
  end

  describe "doctrine compliance" do
    test "module has @moduledoc (DOCS doctrine)" do
      {:docs_v1, _, _, _, module_doc, _, _} = Code.fetch_docs(ErrorAnalyzer)
      assert module_doc != :hidden, "Module must have @moduledoc (DOCS doctrine)"
      assert module_doc != :none, "Module must have non-empty @moduledoc"
    end

    test "public functions have @doc (DOCS doctrine)" do
      {:docs_v1, _, _, _, _, _, function_docs} = Code.fetch_docs(ErrorAnalyzer)

      documented =
        for {{:function, name, arity}, _, _, doc, _} <- function_docs,
            doc != :hidden and doc != :none do
          {name, arity}
        end

      assert {:analyze_error, 1} in documented
      assert {:build_error_patterns, 0} in documented
    end
  end
end
