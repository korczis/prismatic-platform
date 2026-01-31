defmodule PrismaticApi.AI.DocGeneratorTest do
  @moduledoc """
  Tests for AI-powered documentation generation.
  """

  use ExUnit.Case, async: true

  alias PrismaticApi.AI.DocGenerator
  alias PrismaticApi.Discovery.EndpointDef

  describe "generate_for_endpoint/1" do
    test "generates documentation for an endpoint" do
      endpoint = %EndpointDef{
        app_name: "storage",
        action_name: "list_adapters",
        module: PrismaticStorage,
        function: :list_adapters,
        arity: 0,
        http_method: :get,
        doc: "Lists all registered storage adapters.",
        spec_ast: nil,
        param_specs: [],
        return_spec: nil
      }

      doc = DocGenerator.generate_for_endpoint(endpoint)

      assert doc.endpoint == endpoint
      assert is_binary(doc.summary)
      assert is_binary(doc.description)
      assert is_list(doc.parameter_docs)
      assert is_list(doc.response_docs)
      assert is_list(doc.examples)
      assert %DateTime{} = doc.generated_at
    end

    test "infers summary from function name when doc is missing" do
      endpoint = %EndpointDef{
        app_name: "storage",
        action_name: "get_adapter",
        module: PrismaticStorage,
        function: :get_adapter,
        arity: 1,
        http_method: :get,
        doc: nil,
        spec_ast: nil,
        param_specs: [%{name: :name, type: :binary, type_schema: %{type: :string}, required: true, default: nil, doc: nil}],
        return_spec: nil
      }

      doc = DocGenerator.generate_for_endpoint(endpoint)

      # Summary contains "Adapter" (capitalized) when inferred from function name
      assert String.contains?(String.downcase(doc.summary), "adapter")
    end

    test "generates parameter documentation" do
      endpoint = %EndpointDef{
        app_name: "storage",
        action_name: "create_item",
        module: PrismaticStorage,
        function: :create_item,
        arity: 2,
        http_method: :post,
        doc: "Creates a new storage item.",
        spec_ast: nil,
        param_specs: [
          %{name: :name, type: :binary, type_schema: %{type: :string}, required: true, default: nil, doc: nil},
          %{name: :data, type: :map, type_schema: %{type: :object}, required: true, default: nil, doc: nil}
        ],
        return_spec: nil
      }

      doc = DocGenerator.generate_for_endpoint(endpoint)

      assert length(doc.parameter_docs) == 2

      name_doc = Enum.find(doc.parameter_docs, &(&1.name == :name))
      assert name_doc.required == true
      assert is_binary(name_doc.type)
      assert is_binary(name_doc.description)
    end

    test "generates response documentation" do
      endpoint = %EndpointDef{
        app_name: "storage",
        action_name: "get_item",
        module: PrismaticStorage,
        function: :get_item,
        arity: 1,
        http_method: :get,
        doc: nil,
        spec_ast: nil,
        param_specs: [],
        return_spec: nil
      }

      doc = DocGenerator.generate_for_endpoint(endpoint)

      assert length(doc.response_docs) >= 1

      success_response = Enum.find(doc.response_docs, &(&1.status == 200))
      assert success_response != nil
      assert is_binary(success_response.description)
    end
  end

  describe "export/2" do
    test "exports to markdown format" do
      endpoint = %EndpointDef{
        app_name: "test",
        action_name: "example",
        module: TestModule,
        function: :example,
        arity: 0,
        http_method: :get,
        doc: "Example endpoint.",
        spec_ast: nil,
        param_specs: [],
        return_spec: nil
      }

      doc = DocGenerator.generate_for_endpoint(endpoint)
      markdown = DocGenerator.export(doc, :markdown)

      assert is_binary(markdown)
      assert String.contains?(markdown, "GET")
      assert String.contains?(markdown, "/api/v1/test/example")
    end

    test "exports to JSON format" do
      endpoint = %EndpointDef{
        app_name: "test",
        action_name: "example",
        module: TestModule,
        function: :example,
        arity: 0,
        http_method: :get,
        doc: "Example endpoint.",
        spec_ast: nil,
        param_specs: [],
        return_spec: nil
      }

      doc = DocGenerator.generate_for_endpoint(endpoint)
      json = DocGenerator.export(doc, :json)

      assert is_binary(json)
      assert {:ok, _} = Jason.decode(json)
    end

    test "exports to HTML format" do
      endpoint = %EndpointDef{
        app_name: "test",
        action_name: "example",
        module: TestModule,
        function: :example,
        arity: 0,
        http_method: :get,
        doc: "Example endpoint.",
        spec_ast: nil,
        param_specs: [],
        return_spec: nil
      }

      doc = DocGenerator.generate_for_endpoint(endpoint)
      html = DocGenerator.export(doc, :html)

      assert is_binary(html)
      assert String.contains?(html, "<html")
      assert String.contains?(html, "</html>")
    end
  end
end
