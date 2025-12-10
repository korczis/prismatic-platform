defmodule PrismaticWeb.RouteTestTypes do
  @moduledoc """
  Type definitions and specifications for comprehensive route testing.

  This module provides a complete type system for route testing infrastructure,
  enabling property-based testing and ensuring type safety across all 636 routes.

  ## Route Categories

  Routes are categorized by:
  - Authentication requirements (public, authenticated, admin)
  - HTTP method (GET, POST, PUT, DELETE, PATCH, live)
  - Scope (/api, /admin, /mcp, etc.)
  - Feature domain (osint, investigation, llm, etc.)

  ## Usage

      iex> route = %RouteSpec{
      ...>   method: :get,
      ...>   path: "/health",
      ...>   controller: PrismaticWeb.ApiController,
      ...>   action: :health,
      ...>   auth_required: false
      ...> }
      iex> RouteTestTypes.validate_route_spec(route)
      :ok
  """

  @typedoc """
  HTTP methods supported by the router.
  """
  @type http_method :: :get | :post | :put | :delete | :patch | :head | :options

  @typedoc """
  Route types including LiveView routes.
  """
  @type route_type :: :http | :live | :live_session | :forward | :match

  @typedoc """
  Authentication levels for routes.
  """
  @type auth_level :: :public | :authenticated | :admin | :api_key | :mcp | :cer | :webhook

  @typedoc """
  Test categories for organizing route tests.
  """
  @type test_category ::
          :public_browser
          | :authenticated_browser
          | :admin_browser
          | :public_api
          | :authenticated_api
          | :protected_api
          | :mcp_api
          | :cer_api
          | :webhook
          | :sse

  @typedoc """
  Pipeline configurations used in the router.
  """
  @type pipeline ::
          :browser
          | :public_browser
          | :authenticated_browser
          | :api
          | :sse_api
          | :authenticated_api
          | :sse_authenticated_api
          | :protected_browser
          | :protected_api
          | :secure_browser
          | :secure_api
          | :secure_sse_api
          | :webhook
          | :secure_authenticated_browser
          | :secure_authenticated_api
          | :secure_sse_authenticated_api
          | :secure_protected_browser
          | :secure_protected_api
          | :llm_protected
          | :secure_sse_protected_api
          | :mcp_protected
          | :orchestration_api
          | :cer_api

  @typedoc """
  Route scope prefixes.
  """
  @type scope ::
          String.t()
          | nil

  @typedoc """
  Path parameter definition.
  """
  @type path_param :: %{
          name: atom(),
          type: :string | :integer | :uuid | :email | :slug,
          required: boolean(),
          pattern: Regex.t() | nil
        }

  @typedoc """
  Expected response for route testing.
  """
  @type expected_response :: %{
          status: 100..599,
          content_type: String.t() | nil,
          body_contains: [String.t()] | nil,
          body_excludes: [String.t()] | nil,
          headers: [{String.t(), String.t()}] | nil,
          redirect_to: String.t() | nil
        }

  @typedoc """
  Complete route specification for testing.
  """
  @type route_spec :: %{
          # Route identification
          id: String.t(),
          method: http_method() | :live,
          path: String.t(),
          path_pattern: Regex.t(),

          # Handler
          controller: module() | nil,
          live_view: module() | nil,
          action: atom(),

          # Configuration
          pipeline: [pipeline()],
          scope: scope(),
          auth_level: auth_level(),
          test_category: test_category(),

          # Parameters
          path_params: [path_param()],
          query_params: [path_param()],
          body_params: map() | nil,

          # Testing
          expected_responses: %{
            success: expected_response(),
            unauthorized: expected_response() | nil,
            not_found: expected_response() | nil,
            validation_error: expected_response() | nil
          },

          # Metadata
          description: String.t(),
          tags: [atom()],
          line_number: pos_integer() | nil
        }

  @typedoc """
  Test result for a single route.
  """
  @type test_result :: %{
          route_id: String.t(),
          passed: boolean(),
          assertions: pos_integer(),
          failures: [String.t()],
          duration_ms: float(),
          coverage: float()
        }

  @typedoc """
  Property-based test configuration.
  """
  @type property_test_config :: %{
          num_tests: pos_integer(),
          max_shrinks: pos_integer(),
          seed: integer() | nil,
          generators: %{atom() => (-> any())}
        }

  # ============================================
  # STRUCT DEFINITIONS
  # ============================================

  defmodule RouteSpec do
    @moduledoc """
    Struct representing a complete route specification for testing.
    """

    @enforce_keys [:method, :path, :action]
    defstruct [
      :id,
      :method,
      :path,
      :path_pattern,
      :controller,
      :live_view,
      :action,
      :scope,
      :description,
      :line_number,
      pipeline: [],
      auth_level: :public,
      test_category: :public_browser,
      path_params: [],
      query_params: [],
      body_params: nil,
      expected_responses: %{},
      tags: []
    ]

    @type t :: %__MODULE__{
            id: String.t() | nil,
            method: PrismaticWeb.RouteTestTypes.http_method() | :live,
            path: String.t(),
            path_pattern: Regex.t() | nil,
            controller: module() | nil,
            live_view: module() | nil,
            action: atom(),
            pipeline: [PrismaticWeb.RouteTestTypes.pipeline()],
            scope: String.t() | nil,
            auth_level: PrismaticWeb.RouteTestTypes.auth_level(),
            test_category: PrismaticWeb.RouteTestTypes.test_category(),
            path_params: [map()],
            query_params: [map()],
            body_params: map() | nil,
            expected_responses: map(),
            description: String.t() | nil,
            tags: [atom()],
            line_number: pos_integer() | nil
          }
  end

  defmodule TestResult do
    @moduledoc """
    Struct representing the result of testing a single route.
    """

    defstruct [
      :route_id,
      :passed,
      :duration_ms,
      assertions: 0,
      failures: [],
      coverage: 0.0
    ]

    @type t :: %__MODULE__{
            route_id: String.t() | nil,
            passed: boolean() | nil,
            assertions: non_neg_integer(),
            failures: [String.t()],
            duration_ms: float() | nil,
            coverage: float()
          }
  end

  # ============================================
  # VALIDATION FUNCTIONS
  # ============================================

  @doc """
  Validates a route specification.

  ## Examples

      iex> spec = %RouteSpec{method: :get, path: "/health", action: :health}
      iex> RouteTestTypes.validate_route_spec(spec)
      :ok

      iex> spec = %RouteSpec{method: :invalid, path: "/health", action: :health}
      iex> RouteTestTypes.validate_route_spec(spec)
      {:error, "Invalid HTTP method: :invalid"}
  """
  @spec validate_route_spec(RouteSpec.t()) :: :ok | {:error, String.t()}
  def validate_route_spec(%RouteSpec{} = spec) do
    with :ok <- validate_method(spec.method),
         :ok <- validate_path(spec.path),
         :ok <- validate_action(spec.action),
         :ok <- validate_auth_level(spec.auth_level) do
      validate_test_category(spec.test_category)
    end
  end

  @spec validate_method(atom()) :: :ok | {:error, String.t()}
  defp validate_method(method) when method in [:get, :post, :put, :delete, :patch, :head, :options, :live] do
    :ok
  end

  defp validate_method(method), do: {:error, "Invalid HTTP method: #{inspect(method)}"}

  @spec validate_path(String.t()) :: :ok | {:error, String.t()}
  defp validate_path(path) when is_binary(path) and byte_size(path) > 0 do
    if String.starts_with?(path, "/") do
      :ok
    else
      {:error, "Path must start with /: #{path}"}
    end
  end

  defp validate_path(path), do: {:error, "Invalid path: #{inspect(path)}"}

  @spec validate_action(atom()) :: :ok | {:error, String.t()}
  defp validate_action(action) when is_atom(action), do: :ok
  defp validate_action(action), do: {:error, "Invalid action: #{inspect(action)}"}

  @spec validate_auth_level(atom()) :: :ok | {:error, String.t()}
  defp validate_auth_level(level) when level in [:public, :authenticated, :admin, :api_key, :mcp, :cer, :webhook] do
    :ok
  end

  defp validate_auth_level(level), do: {:error, "Invalid auth level: #{inspect(level)}"}

  @spec validate_test_category(atom()) :: :ok | {:error, String.t()}
  defp validate_test_category(cat)
       when cat in [
              :public_browser,
              :authenticated_browser,
              :admin_browser,
              :public_api,
              :authenticated_api,
              :protected_api,
              :mcp_api,
              :cer_api,
              :webhook,
              :sse
            ] do
    :ok
  end

  defp validate_test_category(cat), do: {:error, "Invalid test category: #{inspect(cat)}"}

  # ============================================
  # HELPER FUNCTIONS
  # ============================================

  @doc """
  Generates a unique route ID from method and path.

  ## Examples

      iex> RouteTestTypes.generate_route_id(:get, "/api/health")
      "get_api_health"

      iex> RouteTestTypes.generate_route_id(:live, "/dashboard/:id")
      "live_dashboard_id"
  """
  @spec generate_route_id(atom(), String.t()) :: String.t()
  def generate_route_id(method, path) do
    clean_path =
      path
      |> String.replace(~r/[:\*]/, "")
      |> String.replace(~r/[\/\-]+/, "_")
      |> String.trim("_")
      |> String.downcase()

    "#{method}_#{clean_path}"
  end

  @doc """
  Extracts path parameters from a route path.

  ## Examples

      iex> RouteTestTypes.extract_path_params("/users/:id/posts/:post_id")
      [:id, :post_id]

      iex> RouteTestTypes.extract_path_params("/static/path")
      []
  """
  @spec extract_path_params(String.t()) :: [atom()]
  def extract_path_params(path) do
    ~r/:([a-z_]+)/
    |> Regex.scan(path)
    |> Enum.map(fn [_, param] -> String.to_atom(param) end)
  end

  @doc """
  Converts a route path to a regex pattern for matching.

  ## Examples

      iex> RouteTestTypes.path_to_pattern("/users/:id")
      ~r"^/users/[^/]+$"

      iex> RouteTestTypes.path_to_pattern("/files/*path")
      ~r"^/files/.*$"
  """
  @spec path_to_pattern(String.t()) :: Regex.t()
  def path_to_pattern(path) do
    pattern =
      path
      |> String.replace(~r/:[a-z_]+/, "[^/]+")
      |> String.replace(~r/\*[a-z_]+/, ".*")
      |> then(&"^#{&1}$")

    Regex.compile!(pattern)
  end

  @doc """
  Determines the auth level based on pipeline configuration.

  ## Examples

      iex> RouteTestTypes.pipeline_to_auth_level([:browser])
      :public

      iex> RouteTestTypes.pipeline_to_auth_level([:secure_authenticated_browser])
      :authenticated
  """
  @spec pipeline_to_auth_level([pipeline()]) :: auth_level()
  def pipeline_to_auth_level(pipelines) do
    cond do
      :mcp_protected in pipelines -> :mcp
      :cer_api in pipelines -> :cer
      :webhook in pipelines -> :webhook
      :secure_protected_browser in pipelines -> :admin
      :secure_protected_api in pipelines -> :admin
      :protected_browser in pipelines -> :admin
      :protected_api in pipelines -> :admin
      :secure_authenticated_browser in pipelines -> :authenticated
      :secure_authenticated_api in pipelines -> :authenticated
      :authenticated_browser in pipelines -> :authenticated
      :authenticated_api in pipelines -> :authenticated
      :api in pipelines -> :api_key
      true -> :public
    end
  end

  @doc """
  Maps auth level to test category.
  """
  @spec auth_level_to_test_category(auth_level(), route_type()) :: test_category()
  def auth_level_to_test_category(auth_level, route_type) do
    case {auth_level, route_type} do
      {:public, :http} -> :public_api
      {:public, :live} -> :public_browser
      {:authenticated, :http} -> :authenticated_api
      {:authenticated, :live} -> :authenticated_browser
      {:admin, :http} -> :protected_api
      {:admin, :live} -> :admin_browser
      {:api_key, _} -> :authenticated_api
      {:mcp, _} -> :mcp_api
      {:cer, _} -> :cer_api
      {:webhook, _} -> :webhook
      _ -> :public_browser
    end
  end
end
