defmodule PrismaticWeb.SdkPlaygroundLive.ApiClientTest do
  @moduledoc false
  use ExUnit.Case, async: true

  alias PrismaticWeb.SdkPlaygroundLive.ApiClient

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(ApiClient)
    end
  end

  describe "public API" do
    test "exports expected functions" do
      exports = ApiClient.__info__(:functions)
      assert {:discover_endpoints, 0} in exports
      assert {:execute_request, 3} in exports
      assert {:health_check, 0} in exports
    end
  end

  describe "discover_endpoints/0" do
    test "returns a list" do
      result = ApiClient.discover_endpoints()
      assert is_list(result)
    end

    test "fallback endpoints have required keys" do
      # When API is not running, discover_endpoints falls back to built-in endpoints
      endpoints = ApiClient.discover_endpoints()

      for endpoint <- endpoints do
        assert Map.has_key?(endpoint, :path)
        assert Map.has_key?(endpoint, :method)
        assert Map.has_key?(endpoint, :description)
        assert is_binary(endpoint.path)
        assert is_binary(endpoint.method)
      end
    end
  end

  describe "execute_request/3" do
    test "returns error tuple for unreachable endpoint" do
      endpoint = %{
        path: "/nonexistent",
        method: "GET",
        description: "test",
        parameters: [],
        responses: %{},
        tags: []
      }

      auth_config = %{method: :bearer, token: "", api_key: "", oauth: %{}}

      result = ApiClient.execute_request(endpoint, %{}, auth_config)
      assert {:error, _reason} = result
    end
  end

  describe "health_check/0" do
    test "returns ok or error tuple" do
      result = ApiClient.health_check()
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "doctrine compliance" do
    test "module has @moduledoc (DOCS doctrine)" do
      {:docs_v1, _, _, _, module_doc, _, _} = Code.fetch_docs(ApiClient)
      assert module_doc != :hidden, "Module must have @moduledoc (DOCS doctrine)"
      assert module_doc != :none, "Module must have non-empty @moduledoc"
    end

    test "public functions have @doc (DOCS doctrine)" do
      {:docs_v1, _, _, _, _, _, function_docs} = Code.fetch_docs(ApiClient)

      documented =
        for {{:function, name, arity}, _, _, doc, _} <- function_docs,
            doc != :hidden and doc != :none do
          {name, arity}
        end

      assert {:discover_endpoints, 0} in documented
      assert {:execute_request, 3} in documented
      assert {:health_check, 0} in documented
    end
  end
end
