# credo:disable-for-this-file Credo.Check.Regression.StringToAtomMemoryLeak
# Why: EndpointDef fixture builder for fixed test action_name strings.
defmodule PrismaticApi.GraphQL.TypeTranslatorComprehensiveTest do
  @moduledoc """
  Comprehensive tests for GraphQL TypeTranslator.
  NO MERCY, NO DOUBTS - 100% coverage mandate.

  This test module covers:
  - All elixir_to_graphql/1 type mappings
  - All openapi_to_graphql/1 type mappings
  - All type_to_sdl/1 conversions
  - scalar?/1 function
  - custom_scalars/0 function
  - generate_return_type/1 function
  - generate_input_type/1 function
  - generate_type_name/1 function
  - generate_input_type_name/1 function
  - Edge cases and error handling
  """

  use ExUnit.Case, async: true

  alias PrismaticApi.Discovery.EndpointDef
  alias PrismaticApi.GraphQL.TypeTranslator

  # ===========================================================================
  # elixir_to_graphql/1 - Atom Types
  # ===========================================================================

  describe "elixir_to_graphql/1 - atom types" do
    test "translates :string to :string" do
      assert :string = TypeTranslator.elixir_to_graphql(:string)
    end

    test "translates :binary to :string" do
      assert :string = TypeTranslator.elixir_to_graphql(:binary)
    end

    test "translates :atom to :string" do
      assert :string = TypeTranslator.elixir_to_graphql(:atom)
    end

    test "translates :integer to :integer" do
      assert :integer = TypeTranslator.elixir_to_graphql(:integer)
    end

    test "translates :float to :float" do
      assert :float = TypeTranslator.elixir_to_graphql(:float)
    end

    test "translates :number to :float" do
      assert :float = TypeTranslator.elixir_to_graphql(:number)
    end

    test "translates :boolean to :boolean" do
      assert :boolean = TypeTranslator.elixir_to_graphql(:boolean)
    end

    test "translates :any to :json" do
      assert :json = TypeTranslator.elixir_to_graphql(:any)
    end

    test "translates :map to :json" do
      assert :json = TypeTranslator.elixir_to_graphql(:map)
    end

    test "translates :term to :json" do
      assert :json = TypeTranslator.elixir_to_graphql(:term)
    end

    test "translates unknown atoms to :json" do
      assert :json = TypeTranslator.elixir_to_graphql(:unknown_type)
      assert :json = TypeTranslator.elixir_to_graphql(:custom_type)
    end
  end

  # ===========================================================================
  # elixir_to_graphql/1 - Tuple Types
  # ===========================================================================

  describe "elixir_to_graphql/1 - tuple types" do
    test "translates {:list, inner_type}" do
      assert {:list, :string} = TypeTranslator.elixir_to_graphql({:list, :string})
      assert {:list, :integer} = TypeTranslator.elixir_to_graphql({:list, :integer})
      assert {:list, :json} = TypeTranslator.elixir_to_graphql({:list, :map})
    end

    test "translates nested list types" do
      assert {:list, {:list, :string}} =
               TypeTranslator.elixir_to_graphql({:list, {:list, :string}})
    end

    test "translates {:map, key_type, value_type}" do
      assert {:non_null, :string} = TypeTranslator.elixir_to_graphql({:map, :string, :string})
      assert {:non_null, :integer} = TypeTranslator.elixir_to_graphql({:map, :atom, :integer})
    end

    test "translates {:tuple, types}" do
      assert {:list, :json} = TypeTranslator.elixir_to_graphql({:tuple, [:string, :integer]})
    end

    test "translates {:union, types}" do
      assert :json = TypeTranslator.elixir_to_graphql({:union, [:string, :integer]})
    end

    test "translates {:struct, module_name}" do
      assert {:object, "User"} = TypeTranslator.elixir_to_graphql({:struct, User})

      assert {:object, "MyModule"} =
               TypeTranslator.elixir_to_graphql({:struct, Some.Namespace.MyModule})
    end

    test "handles unknown tuple patterns as :json" do
      assert :json = TypeTranslator.elixir_to_graphql({:unknown, :pattern})
    end
  end

  # ===========================================================================
  # openapi_to_graphql/1 - Basic Types
  # ===========================================================================

  describe "openapi_to_graphql/1 - basic types" do
    test "translates string type" do
      assert :string = TypeTranslator.openapi_to_graphql(%{type: "string"})
    end

    test "translates integer type" do
      assert :integer = TypeTranslator.openapi_to_graphql(%{type: "integer"})
    end

    test "translates number type" do
      assert :float = TypeTranslator.openapi_to_graphql(%{type: "number"})
    end

    test "translates boolean type" do
      assert :boolean = TypeTranslator.openapi_to_graphql(%{type: "boolean"})
    end

    test "translates object type" do
      assert :json = TypeTranslator.openapi_to_graphql(%{type: "object"})
    end

    test "translates array type without items" do
      # Array without items specification
      assert {:list, :json} = TypeTranslator.openapi_to_graphql(%{type: "array"})
    end

    test "handles unknown types as :json" do
      assert :json = TypeTranslator.openapi_to_graphql(%{type: "unknown"})
    end
  end

  # ===========================================================================
  # openapi_to_graphql/1 - Format Types
  # ===========================================================================

  describe "openapi_to_graphql/1 - format types" do
    test "translates date-time format to :datetime" do
      assert :datetime = TypeTranslator.openapi_to_graphql(%{type: "string", format: "date-time"})
    end

    test "translates date format to :datetime" do
      assert :datetime = TypeTranslator.openapi_to_graphql(%{type: "string", format: "date"})
    end

    test "translates time format to :string" do
      assert :string = TypeTranslator.openapi_to_graphql(%{type: "string", format: "time"})
    end

    test "translates uuid format to :uuid" do
      assert :uuid = TypeTranslator.openapi_to_graphql(%{type: "string", format: "uuid"})
    end

    test "translates uri format to :string" do
      assert :string = TypeTranslator.openapi_to_graphql(%{type: "string", format: "uri"})
    end

    test "translates email format to :string" do
      assert :string = TypeTranslator.openapi_to_graphql(%{type: "string", format: "email"})
    end

    test "translates binary format to :string" do
      assert :string = TypeTranslator.openapi_to_graphql(%{type: "string", format: "binary"})
    end

    test "translates byte format to :string" do
      assert :string = TypeTranslator.openapi_to_graphql(%{type: "string", format: "byte"})
    end

    test "translates int32 format to :integer" do
      assert :integer = TypeTranslator.openapi_to_graphql(%{type: "integer", format: "int32"})
    end

    test "translates int64 format to :integer" do
      assert :integer = TypeTranslator.openapi_to_graphql(%{type: "integer", format: "int64"})
    end

    test "translates float format to :float" do
      assert :float = TypeTranslator.openapi_to_graphql(%{type: "number", format: "float"})
    end

    test "translates double format to :float" do
      assert :float = TypeTranslator.openapi_to_graphql(%{type: "number", format: "double"})
    end
  end

  # ===========================================================================
  # openapi_to_graphql/1 - Array Types
  # ===========================================================================

  describe "openapi_to_graphql/1 - array types" do
    test "translates array type with string items" do
      assert {:list, :string} =
               TypeTranslator.openapi_to_graphql(%{type: "array", items: %{type: "string"}})
    end

    test "translates array type with integer items" do
      assert {:list, :integer} =
               TypeTranslator.openapi_to_graphql(%{type: "array", items: %{type: "integer"}})
    end

    test "translates array type with boolean items" do
      assert {:list, :boolean} =
               TypeTranslator.openapi_to_graphql(%{type: "array", items: %{type: "boolean"}})
    end

    test "translates nested array types" do
      assert {:list, {:list, :string}} =
               TypeTranslator.openapi_to_graphql(%{
                 type: "array",
                 items: %{type: "array", items: %{type: "string"}}
               })
    end

    test "translates array with formatted items" do
      assert {:list, :datetime} =
               TypeTranslator.openapi_to_graphql(%{
                 type: "array",
                 items: %{type: "string", format: "date-time"}
               })
    end
  end

  # ===========================================================================
  # openapi_to_graphql/1 - Object and Reference Types
  # ===========================================================================

  describe "openapi_to_graphql/1 - object and reference types" do
    test "translates object type with properties to named object" do
      assert {:object, "AnonymousObject"} =
               TypeTranslator.openapi_to_graphql(%{
                 type: "object",
                 properties: %{
                   "name" => %{type: "string"},
                   "age" => %{type: "integer"}
                 }
               })
    end

    test "translates object with title to named object" do
      assert {:object, "User"} =
               TypeTranslator.openapi_to_graphql(%{
                 type: "object",
                 title: "User",
                 properties: %{
                   "name" => %{type: "string"}
                 }
               })
    end

    test "translates $ref to object type" do
      assert {:object, "UserResponse"} =
               TypeTranslator.openapi_to_graphql(%{"$ref" => "#/components/schemas/UserResponse"})
    end

    test "handles complex $ref paths" do
      assert {:object, "DeepSchema"} =
               TypeTranslator.openapi_to_graphql(%{
                 "$ref" => "#/definitions/nested/path/DeepSchema"
               })
    end
  end

  # ===========================================================================
  # openapi_to_graphql/1 - Union and Enum Types
  # ===========================================================================

  describe "openapi_to_graphql/1 - union and enum types" do
    test "translates oneOf to :json" do
      assert :json =
               TypeTranslator.openapi_to_graphql(%{
                 oneOf: [
                   %{type: "string"},
                   %{type: "integer"}
                 ]
               })
    end

    test "translates enum to enum type" do
      assert {:enum, "GeneratedEnum", [:active, :inactive, :pending]} =
               TypeTranslator.openapi_to_graphql(%{
                 enum: ["active", "inactive", "pending"]
               })
    end
  end

  # ===========================================================================
  # openapi_to_graphql/1 - Nullable Types
  # ===========================================================================

  describe "openapi_to_graphql/1 - nullable types" do
    test "handles nullable string" do
      assert :string = TypeTranslator.openapi_to_graphql(%{type: "string", nullable: true})
    end

    test "handles nullable integer" do
      assert :integer = TypeTranslator.openapi_to_graphql(%{type: "integer", nullable: true})
    end
  end

  # ===========================================================================
  # openapi_to_graphql/1 - Fallback
  # ===========================================================================

  describe "openapi_to_graphql/1 - fallback" do
    test "handles empty map as :json" do
      assert :json = TypeTranslator.openapi_to_graphql(%{})
    end

    test "handles map without type as :json" do
      assert :json = TypeTranslator.openapi_to_graphql(%{description: "some field"})
    end

    test "handles unexpected input as :json" do
      assert :json = TypeTranslator.openapi_to_graphql(%{unknown_key: "unknown_value"})
    end
  end

  # ===========================================================================
  # type_to_sdl/1 - Basic Types
  # ===========================================================================

  describe "type_to_sdl/1 - basic types" do
    test "converts :string to String" do
      assert "String" = TypeTranslator.type_to_sdl(:string)
    end

    test "converts :integer to Int" do
      assert "Int" = TypeTranslator.type_to_sdl(:integer)
    end

    test "converts :float to Float" do
      assert "Float" = TypeTranslator.type_to_sdl(:float)
    end

    test "converts :boolean to Boolean" do
      assert "Boolean" = TypeTranslator.type_to_sdl(:boolean)
    end

    test "converts :id to ID" do
      assert "ID" = TypeTranslator.type_to_sdl(:id)
    end

    test "converts :json to JSON" do
      assert "JSON" = TypeTranslator.type_to_sdl(:json)
    end

    test "converts :datetime to DateTime" do
      assert "DateTime" = TypeTranslator.type_to_sdl(:datetime)
    end

    test "converts :uuid to UUID" do
      assert "UUID" = TypeTranslator.type_to_sdl(:uuid)
    end
  end

  # ===========================================================================
  # type_to_sdl/1 - Wrapper Types
  # ===========================================================================

  describe "type_to_sdl/1 - wrapper types" do
    test "converts {:non_null, type} to Type!" do
      assert "String!" = TypeTranslator.type_to_sdl({:non_null, :string})
      assert "Int!" = TypeTranslator.type_to_sdl({:non_null, :integer})
      assert "Boolean!" = TypeTranslator.type_to_sdl({:non_null, :boolean})
    end

    test "converts {:list, type} to [Type]" do
      assert "[String]" = TypeTranslator.type_to_sdl({:list, :string})
      assert "[Int]" = TypeTranslator.type_to_sdl({:list, :integer})
    end

    test "converts nested list types" do
      assert "[[String]]" = TypeTranslator.type_to_sdl({:list, {:list, :string}})
    end

    test "converts non-null list types" do
      assert "[String]!" = TypeTranslator.type_to_sdl({:non_null, {:list, :string}})
    end

    test "converts list of non-null types" do
      assert "[String!]" = TypeTranslator.type_to_sdl({:list, {:non_null, :string}})
    end
  end

  # ===========================================================================
  # type_to_sdl/1 - Named Types
  # ===========================================================================

  describe "type_to_sdl/1 - named types" do
    test "converts {:object, name} to name" do
      assert "User" = TypeTranslator.type_to_sdl({:object, "User"})
      assert "MyCustomType" = TypeTranslator.type_to_sdl({:object, "MyCustomType"})
    end

    test "converts {:enum, name, values} to name" do
      assert "Status" = TypeTranslator.type_to_sdl({:enum, "Status", [:active, :inactive]})
    end

    test "converts {:input, name} to name" do
      assert "UserInput" = TypeTranslator.type_to_sdl({:input, "UserInput"})
    end
  end

  # ===========================================================================
  # type_to_sdl/1 - Fallback
  # ===========================================================================

  describe "type_to_sdl/1 - fallback" do
    test "converts unknown types to JSON" do
      assert "JSON" = TypeTranslator.type_to_sdl(:unknown)
      assert "JSON" = TypeTranslator.type_to_sdl({:unknown, :pattern})
    end
  end

  # ===========================================================================
  # scalar?/1 Function
  # ===========================================================================

  describe "scalar?/1" do
    test "returns true for :string" do
      assert TypeTranslator.scalar?(:string)
    end

    test "returns true for :integer" do
      assert TypeTranslator.scalar?(:integer)
    end

    test "returns true for :float" do
      assert TypeTranslator.scalar?(:float)
    end

    test "returns true for :boolean" do
      assert TypeTranslator.scalar?(:boolean)
    end

    test "returns true for :id" do
      assert TypeTranslator.scalar?(:id)
    end

    test "returns true for :json" do
      assert TypeTranslator.scalar?(:json)
    end

    test "returns true for :datetime" do
      assert TypeTranslator.scalar?(:datetime)
    end

    test "returns true for :uuid" do
      assert TypeTranslator.scalar?(:uuid)
    end

    test "returns false for {:list, type}" do
      refute TypeTranslator.scalar?({:list, :string})
    end

    test "returns false for {:non_null, type}" do
      refute TypeTranslator.scalar?({:non_null, :string})
    end

    test "returns false for {:object, name}" do
      refute TypeTranslator.scalar?({:object, "User"})
    end

    test "returns false for {:enum, name, values}" do
      refute TypeTranslator.scalar?({:enum, "Status", [:active]})
    end

    test "returns false for {:input, name}" do
      refute TypeTranslator.scalar?({:input, "UserInput"})
    end

    test "returns false for unknown types" do
      refute TypeTranslator.scalar?(:unknown)
      refute TypeTranslator.scalar?({:unknown, :type})
    end
  end

  # ===========================================================================
  # custom_scalars/0 Function
  # ===========================================================================

  describe "custom_scalars/0" do
    test "returns list of custom scalar definitions" do
      scalars = TypeTranslator.custom_scalars()
      assert is_list(scalars)
      assert length(scalars) == 3
    end

    test "includes JSON scalar" do
      scalars = TypeTranslator.custom_scalars()
      json_scalar = Enum.find(scalars, &(&1.name == "JSON"))

      assert json_scalar != nil
      assert json_scalar.kind == :scalar
      assert json_scalar.description == "Arbitrary JSON value"
    end

    test "includes DateTime scalar" do
      scalars = TypeTranslator.custom_scalars()
      datetime_scalar = Enum.find(scalars, &(&1.name == "DateTime"))

      assert datetime_scalar != nil
      assert datetime_scalar.kind == :scalar
      assert datetime_scalar.description == "ISO 8601 datetime string"
    end

    test "includes UUID scalar" do
      scalars = TypeTranslator.custom_scalars()
      uuid_scalar = Enum.find(scalars, &(&1.name == "UUID"))

      assert uuid_scalar != nil
      assert uuid_scalar.kind == :scalar
      assert uuid_scalar.description == "UUID string in standard format"
    end

    test "all scalars have required fields" do
      scalars = TypeTranslator.custom_scalars()

      for scalar <- scalars do
        assert Map.has_key?(scalar, :name)
        assert Map.has_key?(scalar, :kind)
        assert Map.has_key?(scalar, :description)
        assert scalar.kind == :scalar
        assert scalar.fields == nil
        assert scalar.values == nil
      end
    end
  end

  # ===========================================================================
  # generate_return_type/1 Function
  # ===========================================================================

  describe "generate_return_type/1" do
    test "generates type definition for endpoint" do
      endpoint = build_endpoint("prismatic_api", "get_user")

      type_def = TypeTranslator.generate_return_type(endpoint)

      assert type_def.name == "PrismaticApiGetUserResponse"
      assert type_def.kind == :object
      assert is_list(type_def.fields)
    end

    test "includes standard response fields" do
      endpoint = build_endpoint("prismatic_api", "list_items")

      type_def = TypeTranslator.generate_return_type(endpoint)
      field_names = Enum.map(type_def.fields, & &1.name)

      assert "ok" in field_names
      assert "data" in field_names
      assert "error" in field_names
      assert "code" in field_names
    end

    test "ok field is non-null boolean" do
      endpoint = build_endpoint("test", "action")

      type_def = TypeTranslator.generate_return_type(endpoint)
      ok_field = Enum.find(type_def.fields, &(&1.name == "ok"))

      assert ok_field.type == {:non_null, :boolean}
      assert ok_field.description == "Whether the operation succeeded"
    end

    test "data field is json type" do
      endpoint = build_endpoint("test", "action")

      type_def = TypeTranslator.generate_return_type(endpoint)
      data_field = Enum.find(type_def.fields, &(&1.name == "data"))

      assert data_field.type == :json
      assert data_field.description == "The response data"
    end

    test "error field is string type" do
      endpoint = build_endpoint("test", "action")

      type_def = TypeTranslator.generate_return_type(endpoint)
      error_field = Enum.find(type_def.fields, &(&1.name == "error"))

      assert error_field.type == :string
      assert error_field.description == "Error message if ok is false"
    end

    test "code field is string type" do
      endpoint = build_endpoint("test", "action")

      type_def = TypeTranslator.generate_return_type(endpoint)
      code_field = Enum.find(type_def.fields, &(&1.name == "code"))

      assert code_field.type == :string
      assert code_field.description == "Error code if ok is false"
    end

    test "extracts description from endpoint doc" do
      endpoint = build_endpoint_with_doc("test", "action", "This is a test action")

      type_def = TypeTranslator.generate_return_type(endpoint)

      assert type_def.description != nil
      assert String.contains?(type_def.description, "This is a test action")
    end

    test "handles endpoint with nil doc" do
      endpoint = build_endpoint_with_doc("test", "action", nil)

      type_def = TypeTranslator.generate_return_type(endpoint)

      assert type_def.description == nil
    end

    test "truncates long descriptions" do
      long_doc = """
      This is line one of the documentation.
      This is line two of the documentation.
      This is line three of the documentation.
      This is line four which should be excluded.
      This is line five which should be excluded.
      """

      endpoint = build_endpoint_with_doc("test", "action", long_doc)

      type_def = TypeTranslator.generate_return_type(endpoint)

      # Should include only first 3 lines
      assert type_def.description != nil
      refute String.contains?(type_def.description, "line four")
      refute String.contains?(type_def.description, "line five")
    end
  end

  # ===========================================================================
  # generate_input_type/1 Function
  # ===========================================================================

  describe "generate_input_type/1" do
    test "returns nil for endpoint with no params" do
      endpoint = build_endpoint_with_params("test", "action", [])

      input_type = TypeTranslator.generate_input_type(endpoint)

      assert input_type == nil
    end

    test "generates input type for endpoint with params" do
      params = [
        %{name: :user_id, type: :string, doc: "The user ID", default: nil},
        %{name: :age, type: :integer, doc: "User age", default: nil}
      ]

      endpoint = build_endpoint_with_params("test", "create_user", params)

      input_type = TypeTranslator.generate_input_type(endpoint)

      assert input_type != nil
      assert input_type.name == "TestCreateUserInput"
      assert input_type.kind == :input
      assert input_type.description == "Input for create_user"
    end

    test "includes all params as fields" do
      params = [
        %{name: :name, type: :string, doc: "Name", default: nil},
        %{name: :count, type: :integer, doc: "Count", default: nil},
        %{name: :active, type: :boolean, doc: "Active flag", default: nil}
      ]

      endpoint = build_endpoint_with_params("test", "action", params)

      input_type = TypeTranslator.generate_input_type(endpoint)
      field_names = Enum.map(input_type.fields, & &1.name)

      assert "name" in field_names
      assert "count" in field_names
      assert "active" in field_names
    end

    test "converts param types correctly" do
      params = [
        %{name: :str, type: :string, doc: nil, default: nil},
        %{name: :num, type: :integer, doc: nil, default: nil},
        %{name: :flag, type: :boolean, doc: nil, default: nil},
        %{name: :dec, type: :float, doc: nil, default: nil}
      ]

      endpoint = build_endpoint_with_params("test", "action", params)

      input_type = TypeTranslator.generate_input_type(endpoint)

      str_field = Enum.find(input_type.fields, &(&1.name == "str"))
      num_field = Enum.find(input_type.fields, &(&1.name == "num"))
      flag_field = Enum.find(input_type.fields, &(&1.name == "flag"))
      dec_field = Enum.find(input_type.fields, &(&1.name == "dec"))

      assert str_field.type == :string
      assert num_field.type == :integer
      assert flag_field.type == :boolean
      assert dec_field.type == :float
    end

    test "preserves param documentation" do
      params = [
        %{name: :user_id, type: :string, doc: "The unique user identifier", default: nil}
      ]

      endpoint = build_endpoint_with_params("test", "action", params)

      input_type = TypeTranslator.generate_input_type(endpoint)
      field = Enum.find(input_type.fields, &(&1.name == "user_id"))

      assert field.description == "The unique user identifier"
    end

    test "preserves default values" do
      params = [
        %{name: :limit, type: :integer, doc: nil, default: 10}
      ]

      endpoint = build_endpoint_with_params("test", "action", params)

      input_type = TypeTranslator.generate_input_type(endpoint)
      field = Enum.find(input_type.fields, &(&1.name == "limit"))

      assert field.default_value == 10
    end
  end

  # ===========================================================================
  # generate_type_name/1 Function
  # ===========================================================================

  describe "generate_type_name/1" do
    test "generates PascalCase name from app and action" do
      endpoint = build_endpoint("prismatic_api", "get_user")

      name = TypeTranslator.generate_type_name(endpoint)

      assert name == "PrismaticApiGetUserResponse"
    end

    test "handles underscore app names" do
      endpoint = build_endpoint("my_cool_app", "do_something")

      name = TypeTranslator.generate_type_name(endpoint)

      assert name == "MyCoolAppDoSomethingResponse"
    end

    test "handles single word names" do
      endpoint = build_endpoint("app", "action")

      name = TypeTranslator.generate_type_name(endpoint)

      assert name == "AppActionResponse"
    end
  end

  # ===========================================================================
  # generate_input_type_name/1 Function
  # ===========================================================================

  describe "generate_input_type_name/1" do
    test "generates PascalCase input name from app and action" do
      endpoint = build_endpoint("prismatic_api", "create_user")

      name = TypeTranslator.generate_input_type_name(endpoint)

      assert name == "PrismaticApiCreateUserInput"
    end

    test "handles underscore app names" do
      endpoint = build_endpoint("my_cool_app", "submit_form")

      name = TypeTranslator.generate_input_type_name(endpoint)

      assert name == "MyCoolAppSubmitFormInput"
    end

    test "handles single word names" do
      endpoint = build_endpoint("app", "action")

      name = TypeTranslator.generate_input_type_name(endpoint)

      assert name == "AppActionInput"
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp build_endpoint(app_name, action_name) do
    %EndpointDef{
      app_name: app_name,
      action_name: action_name,
      module: TestModule,
      function: String.to_atom(action_name),
      arity: 0,
      http_method: :get,
      spec_ast: nil,
      doc: nil,
      param_specs: []
    }
  end

  defp build_endpoint_with_doc(app_name, action_name, doc) do
    %EndpointDef{
      app_name: app_name,
      action_name: action_name,
      module: TestModule,
      function: String.to_atom(action_name),
      arity: 0,
      http_method: :get,
      spec_ast: nil,
      doc: doc,
      param_specs: []
    }
  end

  defp build_endpoint_with_params(app_name, action_name, params) do
    %EndpointDef{
      app_name: app_name,
      action_name: action_name,
      module: TestModule,
      function: String.to_atom(action_name),
      arity: length(params),
      http_method: :post,
      spec_ast: nil,
      doc: nil,
      param_specs: params
    }
  end
end
