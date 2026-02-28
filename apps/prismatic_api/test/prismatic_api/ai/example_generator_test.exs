defmodule PrismaticApi.AI.ExampleGeneratorTest do
  @moduledoc """
  Comprehensive tests for AI Example Generator.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: true

  alias PrismaticApi.AI.ExampleGenerator
  alias PrismaticApi.Discovery.EndpointDef

  defp build_endpoint(overrides \\ %{}) do
    default = %EndpointDef{
      app_name: "test_app",
      action_name: "test_action",
      module: TestModule,
      function: :test_action,
      arity: 1,
      http_method: :post,
      doc: "Test documentation",
      spec_ast: nil,
      return_spec: nil,
      param_specs: []
    }

    struct(default, overrides)
  end

  describe "generate/1" do
    test "generates example set for endpoint" do
      endpoint = build_endpoint()
      result = ExampleGenerator.generate(endpoint)

      assert is_map(result)
      assert Map.has_key?(result, :request)
      assert Map.has_key?(result, :response)
      assert Map.has_key?(result, :metadata)
    end

    test "metadata has required fields" do
      endpoint = build_endpoint()
      result = ExampleGenerator.generate(endpoint)

      assert result.metadata.title == "Basic Usage Example"
      assert result.metadata.scenario == :basic
    end
  end

  describe "generate_multiple/2" do
    test "generates multiple examples" do
      endpoint = build_endpoint()
      results = ExampleGenerator.generate_multiple(endpoint, 3)

      assert is_list(results)
      assert length(results) == 3
    end

    test "default count is 3" do
      endpoint = build_endpoint()
      results = ExampleGenerator.generate_multiple(endpoint)

      assert length(results) == 3
    end
  end

  describe "generate_request/1" do
    test "generates map for endpoint" do
      endpoint = build_endpoint()
      request = ExampleGenerator.generate_request(endpoint)
      assert is_map(request)
    end
  end

  describe "generate_response/1" do
    test "returns response with ok: true" do
      endpoint = build_endpoint()
      response = ExampleGenerator.generate_response(endpoint)
      assert response["ok"] == true
    end

    test "includes data field" do
      endpoint = build_endpoint()
      response = ExampleGenerator.generate_response(endpoint)
      assert Map.has_key?(response, "data")
    end

    test "list action returns paginated response" do
      endpoint = build_endpoint(%{action_name: "list_users"})
      response = ExampleGenerator.generate_response(endpoint)

      data = response["data"]
      assert Map.has_key?(data, "items")
      assert Map.has_key?(data, "total")
    end

    test "delete action returns deleted confirmation" do
      endpoint = build_endpoint(%{action_name: "delete_user"})
      response = ExampleGenerator.generate_response(endpoint)

      data = response["data"]
      assert Map.has_key?(data, "deleted")
    end
  end

  describe "generate_error_response/1" do
    test "validation error has correct structure" do
      response = ExampleGenerator.generate_error_response(:validation)
      assert response["ok"] == false
      assert response["code"] == "VALIDATION_ERROR"
    end

    test "not_found error" do
      response = ExampleGenerator.generate_error_response(:not_found)
      assert response["code"] == "NOT_FOUND"
    end

    test "unauthorized error" do
      response = ExampleGenerator.generate_error_response(:unauthorized)
      assert response["code"] == "UNAUTHORIZED"
    end

    test "rate_limited error" do
      response = ExampleGenerator.generate_error_response(:rate_limited)
      assert response["code"] == "RATE_LIMITED"
    end
  end

  describe "generate_curl/1" do
    test "generates valid curl command for GET endpoint" do
      endpoint = build_endpoint(%{http_method: :get})
      curl = ExampleGenerator.generate_curl(endpoint)

      assert is_binary(curl)
      assert String.contains?(curl, "curl")
      assert String.contains?(curl, "-X GET")
    end

    test "generates valid curl command for POST endpoint" do
      endpoint = build_endpoint(%{http_method: :post})
      curl = ExampleGenerator.generate_curl(endpoint)
      assert String.contains?(curl, "-X POST")
    end
  end

  describe "generate_javascript/1" do
    test "generates fetch example" do
      endpoint = build_endpoint()
      js = ExampleGenerator.generate_javascript(endpoint)

      assert is_binary(js)
      assert String.contains?(js, "fetch")
      assert String.contains?(js, "await")
    end
  end

  describe "generate_python/1" do
    test "generates requests example" do
      endpoint = build_endpoint()
      python = ExampleGenerator.generate_python(endpoint)

      assert is_binary(python)
      assert String.contains?(python, "import requests")
    end
  end

  describe "generate_elixir/1" do
    test "generates HTTPoison and Req examples" do
      endpoint = build_endpoint()
      elixir = ExampleGenerator.generate_elixir(endpoint)

      assert is_binary(elixir)
      assert String.contains?(elixir, "HTTPoison")
      assert String.contains?(elixir, "Req")
    end
  end
end
