defmodule PrismaticWeb.SdkPlaygroundLive.CodeGeneratorTest do
  @moduledoc false
  use ExUnit.Case, async: true

  alias PrismaticWeb.SdkPlaygroundLive.CodeGenerator

  @sample_endpoint %{
    path: "/health",
    method: "GET",
    description: "Health check endpoint",
    parameters: [],
    responses: %{},
    tags: ["health"]
  }

  @sample_auth %{method: :bearer, token: "test-token", api_key: "", oauth: %{}}

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(CodeGenerator)
    end
  end

  describe "public API" do
    test "exports expected functions" do
      exports = CodeGenerator.__info__(:functions)
      assert {:generate, 4} in exports
    end
  end

  describe "generate/4" do
    test "generates TypeScript code" do
      result = CodeGenerator.generate("typescript", @sample_endpoint, %{}, @sample_auth)
      assert is_binary(result)
      assert result =~ "PrismaticClient"
    end

    test "generates JavaScript code" do
      result = CodeGenerator.generate("javascript", @sample_endpoint, %{}, @sample_auth)
      assert is_binary(result)
    end

    test "generates Python code" do
      result = CodeGenerator.generate("python", @sample_endpoint, %{}, @sample_auth)
      assert is_binary(result)
    end

    test "generates Elixir code" do
      result = CodeGenerator.generate("elixir", @sample_endpoint, %{}, @sample_auth)
      assert is_binary(result)
    end

    test "generates Go code" do
      result = CodeGenerator.generate("go", @sample_endpoint, %{}, @sample_auth)
      assert is_binary(result)
    end

    test "generates cURL code" do
      result = CodeGenerator.generate("curl", @sample_endpoint, %{}, @sample_auth)
      assert is_binary(result)
      assert result =~ "curl"
    end

    test "returns unsupported message for unknown language" do
      result = CodeGenerator.generate("rust", @sample_endpoint, %{}, @sample_auth)
      assert is_binary(result)
      assert result =~ "Unsupported language"
    end

    test "includes bearer auth in generated code" do
      result = CodeGenerator.generate("typescript", @sample_endpoint, %{}, @sample_auth)
      assert result =~ "bearer" or result =~ "token"
    end

    test "handles empty auth config" do
      empty_auth = %{method: :bearer, token: "", api_key: "", oauth: %{}}
      result = CodeGenerator.generate("typescript", @sample_endpoint, %{}, empty_auth)
      assert is_binary(result)
    end
  end

  describe "doctrine compliance" do
    test "module has @moduledoc (DOCS doctrine)" do
      {:docs_v1, _, _, _, module_doc, _, _} = Code.fetch_docs(CodeGenerator)
      assert module_doc != :hidden, "Module must have @moduledoc (DOCS doctrine)"
      assert module_doc != :none, "Module must have non-empty @moduledoc"
    end

    test "generate/4 has @doc (DOCS doctrine)" do
      {:docs_v1, _, _, _, _, _, function_docs} = Code.fetch_docs(CodeGenerator)

      documented =
        for {{:function, name, arity}, _, _, doc, _} <- function_docs,
            doc != :hidden and doc != :none do
          {name, arity}
        end

      assert {:generate, 4} in documented
    end
  end
end
