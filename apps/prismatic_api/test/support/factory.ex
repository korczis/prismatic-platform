defmodule PrismaticApi.Factory do
  @moduledoc """
  Test data factories for prismatic_api tests.

  Provides helpers to generate test data for:
  - EndpointDef structs
  - HTTP request params
  - OpenAPI schema structures
  - Type spec ASTs
  """

  alias PrismaticApi.Discovery.EndpointDef

  @doc """
  Builds an EndpointDef struct with optional overrides.
  """
  @spec build_endpoint_def(keyword()) :: EndpointDef.t()
  def build_endpoint_def(attrs \\ []) do
    defaults = %{
      module: PrismaticApi.TestFacade,
      function: :get_item,
      arity: 1,
      app_name: "test_facade",
      action_name: "get_item",
      http_method: :get,
      doc: "Gets an item by its ID.",
      spec_ast: nil,
      param_specs: [],
      return_spec: nil,
      has_opts_param: false
    }

    struct!(EndpointDef, Map.merge(defaults, Map.new(attrs)))
  end

  @doc """
  Builds a GET endpoint definition.
  """
  @spec build_get_endpoint(keyword()) :: EndpointDef.t()
  def build_get_endpoint(attrs \\ []) do
    build_endpoint_def(Keyword.merge([http_method: :get, arity: 1], attrs))
  end

  @doc """
  Builds a POST endpoint definition.
  """
  @spec build_post_endpoint(keyword()) :: EndpointDef.t()
  def build_post_endpoint(attrs \\ []) do
    build_endpoint_def(
      Keyword.merge(
        [
          http_method: :post,
          arity: 2,
          function: :create_item,
          action_name: "create_item"
        ],
        attrs
      )
    )
  end

  @doc """
  Builds a param spec map.
  """
  @spec build_param_spec(keyword()) :: EndpointDef.param_spec()
  def build_param_spec(attrs \\ []) do
    defaults = %{
      name: :id,
      type: :string,
      type_schema: %{type: :string},
      required: true,
      doc: nil,
      default: nil
    }

    Map.merge(defaults, Map.new(attrs))
  end

  @doc """
  Builds sample HTTP params for testing dispatch.
  """
  @spec build_dispatch_params(keyword()) :: map()
  def build_dispatch_params(attrs \\ []) do
    defaults = %{
      "app" => "test_facade",
      "action" => "get_item",
      "id" => "test-123"
    }

    Map.merge(defaults, Map.new(attrs, fn {k, v} -> {to_string(k), v} end))
  end

  @doc """
  Builds a simple type spec AST for integer type.
  """
  @spec build_integer_type_ast() :: tuple()
  def build_integer_type_ast do
    {:type, 0, :integer, []}
  end

  @doc """
  Builds a simple type spec AST for string type.
  """
  @spec build_string_type_ast() :: tuple()
  def build_string_type_ast do
    {:remote_type, 0, [{:atom, 0, String}, {:atom, 0, :t}, []]}
  end

  @doc """
  Builds a list type spec AST.
  """
  @spec build_list_type_ast(tuple()) :: tuple()
  def build_list_type_ast(inner_type) do
    {:type, 0, :list, [inner_type]}
  end

  @doc """
  Builds a map type spec AST.
  """
  @spec build_map_type_ast() :: tuple()
  def build_map_type_ast do
    {:type, 0, :map, :any}
  end

  @doc """
  Builds a union type spec AST (a | b).
  """
  @spec build_union_type_ast(tuple(), tuple()) :: tuple()
  def build_union_type_ast(type_a, type_b) do
    {:type, 0, :union, [type_a, type_b]}
  end

  @doc """
  Builds an {:ok, T} | {:error, reason} result type AST.
  """
  @spec build_result_type_ast(tuple()) :: tuple()
  def build_result_type_ast(success_type) do
    ok_tuple = {:type, 0, :tuple, [{:atom, 0, :ok}, success_type]}
    error_tuple = {:type, 0, :tuple, [{:atom, 0, :error}, {:type, 0, :atom, []}]}
    {:type, 0, :union, [ok_tuple, error_tuple]}
  end

  @doc """
  Builds a function spec AST with given params and return type.
  """
  @spec build_function_spec_ast(list(tuple()), tuple()) :: tuple()
  def build_function_spec_ast(param_types, return_type) do
    {:type, 0, :fun, [{:type, 0, :product, param_types}, return_type]}
  end

  @doc """
  Generates a unique ID for testing.
  """
  @spec unique_id(String.t()) :: String.t()
  def unique_id(prefix \\ "test") do
    "#{prefix}-#{System.unique_integer([:positive, :monotonic])}"
  end

  @doc """
  Builds a mock module name for testing.
  """
  @spec mock_module_name(String.t()) :: atom()
  def mock_module_name(suffix \\ "Test") do
    String.to_atom("Elixir.PrismaticTest#{suffix}#{System.unique_integer([:positive])}")
  end

  @doc """
  Builds sample docs structure from Code.fetch_docs/1 format.
  """
  @spec build_docs_structure(list(map())) :: tuple()
  def build_docs_structure(function_docs \\ []) do
    docs =
      Enum.map(function_docs, fn %{name: name, arity: arity, doc: doc} ->
        {{:function, name, arity}, [], ["#{name}/#{arity}"], %{"en" => doc}, %{}}
      end)

    {:docs_v1, [], :elixir, "text/markdown", %{"en" => "Module doc"}, %{}, docs}
  end

  @doc """
  Builds sample specs structure from Code.Typespec.fetch_specs/1 format.
  """
  @spec build_specs_structure(list(map())) :: list()
  def build_specs_structure(function_specs \\ []) do
    Enum.map(function_specs, fn %{name: name, arity: arity, spec: spec} ->
      {{name, arity}, [spec]}
    end)
  end
end
