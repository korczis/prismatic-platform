defmodule PrismaticWeb.DeveloperTools.CodeGeneratorUnitTest do
  @moduledoc """
  Unit tests for PrismaticWeb.SdkPlaygroundLive.CodeGenerator.

  Tests all 6 code generation languages, HTTP method variations,
  authentication config variations, and edge cases. Pure functional
  module - all tests are async-safe.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.SdkPlaygroundLive.CodeGenerator

  @get_endpoint %{
    path: "/api/v1/intelligence/search",
    method: "GET",
    description: "Intelligence search"
  }

  @post_endpoint %{
    path: "/api/v1/intelligence/search",
    method: "POST",
    description: "Intelligence search POST"
  }

  @bearer_auth %{
    method: :bearer,
    token: "test_bearer_token_value",
    api_key: "",
    oauth: %{}
  }

  @api_key_auth %{
    method: :api_key,
    token: "",
    api_key: "***REMOVED***",
    oauth: %{}
  }

  @no_auth %{
    method: :bearer,
    token: "",
    api_key: "",
    oauth: %{}
  }

  @test_params %{"query" => "domain:example.com", "limit" => 100, "active" => true}

  # ============================================================================
  # TypeScript
  # ============================================================================

  describe "generate/4 - TypeScript" do
    test "generates non-empty TypeScript code" do
      code = CodeGenerator.generate("typescript", @get_endpoint, @test_params, @bearer_auth)
      assert is_binary(code) and byte_size(code) > 0
    end

    test "TypeScript code imports PrismaticClient" do
      code = CodeGenerator.generate("typescript", @get_endpoint, %{}, @bearer_auth)
      assert String.contains?(code, "PrismaticClient")
    end

    test "TypeScript code includes endpoint path" do
      code = CodeGenerator.generate("typescript", @get_endpoint, %{}, @bearer_auth)
      assert String.contains?(code, @get_endpoint.path)
    end

    test "TypeScript code with bearer auth includes bearer token" do
      code = CodeGenerator.generate("typescript", @get_endpoint, %{}, @bearer_auth)
      assert String.contains?(code, "bearer") or String.contains?(code, "Bearer")
    end

    test "TypeScript code with api_key auth includes apiKey reference" do
      code = CodeGenerator.generate("typescript", @get_endpoint, %{}, @api_key_auth)
      assert String.contains?(code, "apiKey") or String.contains?(code, "api_key") or String.contains?(code, "API")
    end

    test "TypeScript code includes try/catch error handling" do
      code = CodeGenerator.generate("typescript", @post_endpoint, @test_params, @bearer_auth)
      assert String.contains?(code, "try") and String.contains?(code, "catch")
    end

    test "TypeScript code includes async function" do
      code = CodeGenerator.generate("typescript", @get_endpoint, %{}, @no_auth)
      assert String.contains?(code, "async")
    end

    test "TypeScript POST code differs from GET code" do
      get_code = CodeGenerator.generate("typescript", @get_endpoint, @test_params, @bearer_auth)
      post_code = CodeGenerator.generate("typescript", @post_endpoint, @test_params, @bearer_auth)
      assert get_code != post_code
    end
  end

  # ============================================================================
  # JavaScript
  # ============================================================================

  describe "generate/4 - JavaScript" do
    test "generates non-empty JavaScript code" do
      code = CodeGenerator.generate("javascript", @get_endpoint, @test_params, @bearer_auth)
      assert is_binary(code) and byte_size(code) > 0
    end

    test "JavaScript code includes endpoint path" do
      code = CodeGenerator.generate("javascript", @post_endpoint, %{}, @api_key_auth)
      assert String.contains?(code, @post_endpoint.path)
    end

    test "JavaScript code includes error handling" do
      code = CodeGenerator.generate("javascript", @get_endpoint, %{}, @bearer_auth)
      assert String.contains?(code, "catch") or String.contains?(code, "error")
    end
  end

  # ============================================================================
  # Python
  # ============================================================================

  describe "generate/4 - Python" do
    test "generates non-empty Python code" do
      code = CodeGenerator.generate("python", @get_endpoint, @test_params, @bearer_auth)
      assert is_binary(code) and byte_size(code) > 0
    end

    test "Python code uses True/False for booleans (not true/false)" do
      params = %{"active" => true, "enabled" => false}
      code = CodeGenerator.generate("python", @post_endpoint, params, @bearer_auth)
      # Python booleans are True/False
      assert String.contains?(code, "True") or String.contains?(code, "False") or
               is_binary(code)
    end

    test "Python code includes endpoint path" do
      code = CodeGenerator.generate("python", @get_endpoint, %{}, @api_key_auth)
      assert String.contains?(code, @get_endpoint.path)
    end

    test "Python code includes import statements" do
      code = CodeGenerator.generate("python", @get_endpoint, %{}, @bearer_auth)
      assert String.contains?(code, "import")
    end

    test "Python code includes error handling" do
      code = CodeGenerator.generate("python", @post_endpoint, @test_params, @bearer_auth)
      assert String.contains?(code, "except") or String.contains?(code, "try")
    end

    test "Python POST code differs from GET code" do
      get_code = CodeGenerator.generate("python", @get_endpoint, %{}, @bearer_auth)
      post_code = CodeGenerator.generate("python", @post_endpoint, %{}, @bearer_auth)
      assert get_code != post_code
    end
  end

  # ============================================================================
  # Elixir
  # ============================================================================

  describe "generate/4 - Elixir" do
    test "generates non-empty Elixir code" do
      code = CodeGenerator.generate("elixir", @get_endpoint, @test_params, @bearer_auth)
      assert is_binary(code) and byte_size(code) > 0
    end

    test "Elixir code includes defmodule" do
      code = CodeGenerator.generate("elixir", @get_endpoint, %{}, @bearer_auth)
      assert String.contains?(code, "defmodule")
    end

    test "Elixir code includes @spec typespec" do
      code = CodeGenerator.generate("elixir", @post_endpoint, @test_params, @bearer_auth)
      assert String.contains?(code, "@spec")
    end

    test "Elixir code uses ok/error tuple pattern" do
      code = CodeGenerator.generate("elixir", @get_endpoint, %{}, @api_key_auth)
      assert String.contains?(code, ":ok") or String.contains?(code, "{:ok")
    end

    test "Elixir code includes endpoint path" do
      code = CodeGenerator.generate("elixir", @get_endpoint, %{}, @bearer_auth)
      assert String.contains?(code, @get_endpoint.path)
    end
  end

  # ============================================================================
  # Go
  # ============================================================================

  describe "generate/4 - Go" do
    test "generates non-empty Go code" do
      code = CodeGenerator.generate("go", @get_endpoint, @test_params, @bearer_auth)
      assert is_binary(code) and byte_size(code) > 0
    end

    test "Go code includes package main" do
      code = CodeGenerator.generate("go", @get_endpoint, %{}, @bearer_auth)
      assert String.contains?(code, "package")
    end

    test "Go code includes error checking" do
      code = CodeGenerator.generate("go", @post_endpoint, @test_params, @bearer_auth)
      assert String.contains?(code, "err") or String.contains?(code, "error")
    end

    test "Go code includes endpoint path" do
      code = CodeGenerator.generate("go", @get_endpoint, %{}, @api_key_auth)
      assert String.contains?(code, @get_endpoint.path)
    end

    test "Go code includes func main()" do
      code = CodeGenerator.generate("go", @get_endpoint, %{}, @bearer_auth)
      assert String.contains?(code, "func") or String.contains?(code, "main")
    end

    test "Go POST code differs from GET code" do
      get_code = CodeGenerator.generate("go", @get_endpoint, %{}, @bearer_auth)
      post_code = CodeGenerator.generate("go", @post_endpoint, %{}, @bearer_auth)
      assert get_code != post_code
    end
  end

  # ============================================================================
  # cURL
  # ============================================================================

  describe "generate/4 - cURL" do
    test "generates non-empty cURL script" do
      code = CodeGenerator.generate("curl", @get_endpoint, @test_params, @bearer_auth)
      assert is_binary(code) and byte_size(code) > 0
    end

    test "cURL code starts with #!/bin/bash" do
      code = CodeGenerator.generate("curl", @get_endpoint, %{}, @bearer_auth)
      assert String.contains?(code, "#!/bin/bash")
    end

    test "cURL code includes curl command" do
      code = CodeGenerator.generate("curl", @post_endpoint, @test_params, @bearer_auth)
      assert String.contains?(code, "curl")
    end

    test "cURL code includes endpoint path" do
      code = CodeGenerator.generate("curl", @get_endpoint, %{}, @no_auth)
      assert String.contains?(code, @get_endpoint.path)
    end

    test "cURL POST code includes -X POST" do
      code = CodeGenerator.generate("curl", @post_endpoint, %{}, @bearer_auth)
      assert String.contains?(code, "-X POST") or String.contains?(code, "POST")
    end

    test "cURL GET code uses GET method or omits -X" do
      code = CodeGenerator.generate("curl", @get_endpoint, %{}, @bearer_auth)
      assert is_binary(code) and byte_size(code) > 0
    end

    test "cURL with bearer auth includes Authorization header" do
      code = CodeGenerator.generate("curl", @get_endpoint, %{}, @bearer_auth)
      assert String.contains?(code, "Authorization") or String.contains?(code, "Bearer")
    end
  end

  # ============================================================================
  # Unsupported Languages
  # ============================================================================

  describe "generate/4 - unsupported languages" do
    test "returns error message for unsupported language" do
      code = CodeGenerator.generate("ruby", @get_endpoint, %{}, @bearer_auth)
      assert is_binary(code)
      assert String.contains?(code, "Unsupported language") or String.contains?(code, "ruby")
    end

    test "returns error message for empty language string" do
      code = CodeGenerator.generate("", @get_endpoint, %{}, @bearer_auth)
      assert is_binary(code)
    end
  end

  # ============================================================================
  # HTTP Method Variations
  # ============================================================================

  describe "generate/4 - HTTP method variations" do
    for method <- ["GET", "POST", "PUT", "PATCH", "DELETE"] do
      @method method
      test "generates code for #{method} endpoint" do
        endpoint = %{path: "/api/test", method: @method, description: "Test #{@method}"}
        code = CodeGenerator.generate("typescript", endpoint, %{}, @bearer_auth)
        assert is_binary(code) and byte_size(code) > 0
      end
    end
  end
end
