defmodule PrismaticApi.Spec.SchemaBuilderTest do
  use ExUnit.Case, async: true

  alias OpenApiSpex.MediaType
  alias OpenApiSpex.Parameter
  alias OpenApiSpex.RequestBody
  alias OpenApiSpex.Response
  alias OpenApiSpex.Schema
  alias PrismaticApi.Discovery.EndpointDef
  alias PrismaticApi.Spec.SchemaBuilder

  describe "build_request_body/1" do
    test "returns nil for GET requests" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :get,
        arity: 2,
        app_name: "storage",
        action_name: "get",
        http_method: :get,
        param_specs: [%{name: :key, type: :string, required: true, doc: nil}]
      }

      assert nil == SchemaBuilder.build_request_body(endpoint)
    end

    test "returns nil for DELETE requests" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :delete,
        arity: 1,
        app_name: "storage",
        action_name: "delete",
        http_method: :delete,
        param_specs: []
      }

      assert nil == SchemaBuilder.build_request_body(endpoint)
    end

    test "builds request body for POST with arity > 0" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :put,
        arity: 3,
        app_name: "storage",
        action_name: "put",
        http_method: :post,
        param_specs: []
      }

      body = SchemaBuilder.build_request_body(endpoint)

      assert %RequestBody{} = body
      assert body.required == true
      assert Map.has_key?(body.content, "application/json")
    end

    test "builds request body with param specs" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :put,
        arity: 3,
        app_name: "storage",
        action_name: "put",
        http_method: :post,
        param_specs: [
          %{name: :key, type: :string, type_schema: %{}, required: true, doc: nil},
          %{name: :value, type: :map, type_schema: %{}, required: true, doc: nil}
        ]
      }

      body = SchemaBuilder.build_request_body(endpoint)

      assert %RequestBody{} = body
      assert body.required == true
    end

    test "returns nil for POST with arity 0 and no params" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :health,
        arity: 0,
        app_name: "storage",
        action_name: "health",
        http_method: :post,
        param_specs: []
      }

      assert nil == SchemaBuilder.build_request_body(endpoint)
    end
  end

  describe "build_query_parameters/1" do
    test "returns empty list for POST requests" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :put,
        arity: 3,
        app_name: "storage",
        action_name: "put",
        http_method: :post,
        param_specs: []
      }

      assert [] == SchemaBuilder.build_query_parameters(endpoint)
    end

    test "returns default parameters for GET with no param specs" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :list,
        arity: 0,
        app_name: "storage",
        action_name: "list",
        http_method: :get,
        param_specs: []
      }

      params = SchemaBuilder.build_query_parameters(endpoint)

      assert length(params) == 3
      assert Enum.all?(params, &match?(%Parameter{}, &1))

      param_names = Enum.map(params, & &1.name)
      assert "id" in param_names
      assert "page" in param_names
      assert "page_size" in param_names
    end

    test "builds parameters from param specs" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :get,
        arity: 1,
        app_name: "storage",
        action_name: "get",
        http_method: :get,
        param_specs: [
          %{name: :key, type: :string, required: true, doc: "The key to retrieve"}
        ]
      }

      params = SchemaBuilder.build_query_parameters(endpoint)

      assert length(params) == 1
      param = hd(params)
      assert param.name == "key"
      assert param.required == true
      assert param.in == :query
    end
  end

  describe "build_responses/1" do
    test "builds all standard response codes" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :get,
        arity: 2,
        app_name: "storage",
        action_name: "get",
        http_method: :get,
        return_spec: nil,
        doc: nil
      }

      responses = SchemaBuilder.build_responses(endpoint)

      assert Map.has_key?(responses, 200)
      assert Map.has_key?(responses, 400)
      assert Map.has_key?(responses, 401)
      assert Map.has_key?(responses, 403)
      assert Map.has_key?(responses, 404)
      assert Map.has_key?(responses, 422)
      assert Map.has_key?(responses, 429)
      assert Map.has_key?(responses, 500)
    end

    test "success response has ok and data properties" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :get,
        arity: 2,
        app_name: "storage",
        action_name: "get",
        http_method: :get,
        return_spec: nil,
        doc: nil
      }

      responses = SchemaBuilder.build_responses(endpoint)
      success = responses[200]

      assert %Response{} = success
      assert Map.has_key?(success.content, "application/json")

      media_type = success.content["application/json"]
      assert %MediaType{} = media_type
      assert media_type.schema.properties["ok"]
      assert media_type.schema.properties["data"]
    end

    test "error responses have ok and error properties" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :get,
        arity: 2,
        app_name: "storage",
        action_name: "get",
        http_method: :get,
        return_spec: nil,
        doc: nil
      }

      responses = SchemaBuilder.build_responses(endpoint)
      error_400 = responses[400]

      assert %Response{} = error_400
      media_type = error_400.content["application/json"]
      assert media_type.schema.properties["ok"]
      assert media_type.schema.properties["error"]
    end
  end

  describe "build_success_schema/2" do
    test "returns generic object for nil return_spec" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :get,
        arity: 2,
        app_name: "storage",
        action_name: "get",
        http_method: :get,
        return_spec: nil
      }

      schema = SchemaBuilder.build_success_schema(nil, endpoint)

      assert %Schema{type: :object, additionalProperties: true} = schema
    end

    test "converts return spec to schema" do
      return_spec = {:type, 0, :binary, []}

      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :get,
        arity: 2,
        app_name: "storage",
        action_name: "get",
        http_method: :get,
        return_spec: return_spec
      }

      schema = SchemaBuilder.build_success_schema(return_spec, endpoint)

      assert %Schema{type: :string} = schema
    end
  end
end
