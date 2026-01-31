defmodule PrismaticApi.Spec.OperationBuilderTest do
  use ExUnit.Case, async: true

  alias PrismaticApi.Spec.OperationBuilder
  alias PrismaticApi.Discovery.EndpointDef
  alias OpenApiSpex.Operation

  describe "build_operation/1" do
    test "builds complete operation from endpoint" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :get,
        arity: 2,
        app_name: "storage",
        action_name: "get",
        http_method: :get,
        doc: "Retrieves a value by key.\n\nReturns the stored value or error.",
        spec_ast: nil,
        param_specs: [],
        return_spec: nil,
        has_opts_param: false
      }

      operation = OperationBuilder.build_operation(endpoint)

      assert %Operation{} = operation
      assert operation.operationId == "storage_get"
      assert operation.summary == "Retrieves a value by key."
      assert String.contains?(operation.description, "Retrieves a value by key.")
      assert "Storage" in operation.tags
      assert Map.has_key?(operation.responses, 200)
      assert Map.has_key?(operation.responses, 404)
      assert Map.has_key?(operation.responses, 500)
    end

    test "builds operation without doc" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :get,
        arity: 2,
        app_name: "storage",
        action_name: "get",
        http_method: :get,
        doc: nil,
        spec_ast: nil,
        param_specs: [],
        return_spec: nil,
        has_opts_param: false
      }

      operation = OperationBuilder.build_operation(endpoint)

      assert %Operation{} = operation
      assert operation.summary == "PrismaticStorage.get"
    end

    test "includes security requirements for authenticated endpoints" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :put,
        arity: 3,
        app_name: "storage",
        action_name: "put",
        http_method: :post,
        doc: "Stores a value",
        spec_ast: nil,
        param_specs: [],
        return_spec: nil,
        has_opts_param: false
      }

      operation = OperationBuilder.build_operation(endpoint)

      assert length(operation.security) > 0
      security_schemes = Enum.flat_map(operation.security, &Map.keys/1)
      assert "BearerAuth" in security_schemes
    end

    test "excludes security requirements for health endpoints" do
      endpoint = %EndpointDef{
        module: PrismaticApi,
        function: :health,
        arity: 0,
        app_name: "api",
        action_name: "health",
        http_method: :get,
        doc: "Health check",
        spec_ast: nil,
        param_specs: [],
        return_spec: nil,
        has_opts_param: false
      }

      operation = OperationBuilder.build_operation(endpoint)

      assert operation.security == []
    end
  end

  describe "build_operation_id/1" do
    test "formats as app_name_action_name" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :get,
        arity: 2,
        app_name: "storage",
        action_name: "get",
        http_method: :get
      }

      assert "storage_get" = OperationBuilder.build_operation_id(endpoint)
    end

    test "handles multi-word app names" do
      endpoint = %EndpointDef{
        module: PrismaticVisitorIntelligence,
        function: :track,
        arity: 1,
        app_name: "visitor_intelligence",
        action_name: "track",
        http_method: :post
      }

      assert "visitor_intelligence_track" = OperationBuilder.build_operation_id(endpoint)
    end
  end

  describe "extract_summary/1" do
    test "extracts first line of doc" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :get,
        arity: 2,
        app_name: "storage",
        action_name: "get",
        http_method: :get,
        doc: "First line summary.\n\nMore details here."
      }

      assert "First line summary." = OperationBuilder.extract_summary(endpoint)
    end

    test "truncates long summaries" do
      long_summary = String.duplicate("a", 200)

      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :get,
        arity: 2,
        app_name: "storage",
        action_name: "get",
        http_method: :get,
        doc: long_summary
      }

      summary = OperationBuilder.extract_summary(endpoint)
      assert byte_size(summary) <= 120
      assert String.ends_with?(summary, "...")
    end

    test "returns module.function when doc is nil" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :get,
        arity: 2,
        app_name: "storage",
        action_name: "get",
        http_method: :get,
        doc: nil
      }

      summary = OperationBuilder.extract_summary(endpoint)
      assert String.contains?(summary, "PrismaticStorage")
      assert String.contains?(summary, "get")
    end
  end

  describe "build_description/1" do
    test "includes doc and signature" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :get,
        arity: 2,
        app_name: "storage",
        action_name: "get",
        http_method: :get,
        doc: "Gets a value from storage."
      }

      description = OperationBuilder.build_description(endpoint)

      assert String.contains?(description, "Gets a value from storage.")
      assert String.contains?(description, "**Endpoint**:")
      assert String.contains?(description, "GET /api/v1/storage/get")
      assert String.contains?(description, "PrismaticStorage.get/2")
    end

    test "builds signature-only description when doc is nil" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :get,
        arity: 2,
        app_name: "storage",
        action_name: "get",
        http_method: :get,
        doc: nil
      }

      description = OperationBuilder.build_description(endpoint)

      assert String.contains?(description, "**Endpoint**:")
      assert String.contains?(description, "PrismaticStorage.get/2")
    end
  end

  describe "is_deprecated?/1" do
    test "returns true when doc contains deprecated" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :old_get,
        arity: 2,
        app_name: "storage",
        action_name: "old_get",
        http_method: :get,
        doc: "DEPRECATED: Use get/2 instead."
      }

      assert OperationBuilder.is_deprecated?(endpoint)
    end

    test "returns false for normal endpoints" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :get,
        arity: 2,
        app_name: "storage",
        action_name: "get",
        http_method: :get,
        doc: "Gets a value."
      }

      refute OperationBuilder.is_deprecated?(endpoint)
    end

    test "returns false when doc is nil" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :get,
        arity: 2,
        app_name: "storage",
        action_name: "get",
        http_method: :get,
        doc: nil
      }

      refute OperationBuilder.is_deprecated?(endpoint)
    end
  end

  describe "build_security_requirements/1" do
    test "returns empty list for health endpoint" do
      endpoint = %EndpointDef{
        module: PrismaticApi,
        function: :health,
        arity: 0,
        app_name: "api",
        action_name: "health",
        http_method: :get
      }

      assert [] = OperationBuilder.build_security_requirements(endpoint)
    end

    test "returns empty list for info endpoint" do
      endpoint = %EndpointDef{
        module: PrismaticApi,
        function: :info,
        arity: 0,
        app_name: "api",
        action_name: "info",
        http_method: :get
      }

      assert [] = OperationBuilder.build_security_requirements(endpoint)
    end

    test "returns security requirements for regular endpoints" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :get,
        arity: 2,
        app_name: "storage",
        action_name: "get",
        http_method: :get
      }

      requirements = OperationBuilder.build_security_requirements(endpoint)
      assert length(requirements) > 0
    end
  end
end
