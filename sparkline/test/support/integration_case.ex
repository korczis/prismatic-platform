defmodule SparklineWeb.IntegrationCase do
  @moduledoc """
  Integration Test Case for Full-Stack API Testing

  This module provides the foundation for integration tests that:
  - Test the complete Phoenix pipeline (Router → Controller → JSON → Response)
  - Use real database connections with proper transaction handling
  - Validate OpenAPISpex contract compliance
  - Support authentication flows (JWT and API Key)
  - Provide fixtures and factories for test data

  ## Key Features

  1. **Database Sandboxing**: Each test runs in an isolated transaction
  2. **Authentication Helpers**: Easy setup for authenticated requests
  3. **OpenAPI Validation**: Automatic schema validation against specs
  4. **Response Assertions**: Comprehensive response validation helpers
  5. **Fixture Management**: Consistent test data creation

  ## Usage Example

      defmodule MyControllerIntegrationTest do
        use SparklineWeb.IntegrationCase

        test "complete user flow", %{conn: conn} do
          user = create_user()
          conn = authenticate(conn, user)

          conn = post(conn, "/api/v1/resource", %{"data" => "value"})

          assert_schema_valid(conn, 201, MySchema.Response)
          assert json_response(conn, 201)["data"]["field"] == "value"
        end
      end
  """

  use ExUnit.CaseTemplate

  # Import Phoenix.ConnTest for this module's helper functions
  import Phoenix.ConnTest
  import Plug.Conn

  # Aliases for helper functions in this module
  alias Sparkline.{Auth, Workspace, Billing, Analysis}

  using do
    quote do
      # Phoenix testing helpers
      use SparklineWeb.ConnCase, async: false
      import Phoenix.ConnTest
      import Plug.Conn

      # Integration testing helpers
      import SparklineWeb.IntegrationCase
      import SparklineWeb.OpenApiValidation

      # Database and fixtures
      alias Sparkline.Repo
      import Ecto.Query

      # Common aliases
      alias Sparkline.{Auth, Workspace, Billing, Analysis}
      alias SparklineWeb.Schemas

      # Endpoint for Phoenix.ConnTest
      @endpoint SparklineWeb.Endpoint
    end
  end

  # Module-level endpoint for helper functions
  @endpoint SparklineWeb.Endpoint

  setup tags do
    # Start database transaction
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Sparkline.Repo)

    # Allow concurrent tests when safe
    unless tags[:async] == false do
      Ecto.Adapters.SQL.Sandbox.mode(Sparkline.Repo, {:shared, self()})
    end

    # Create base connection
    conn = Phoenix.ConnTest.build_conn()

    # Setup common test data if requested
    context = %{conn: conn}

    context =
      if tags[:with_user] do
        user = create_test_user()
        Map.put(context, :user, user)
      else
        context
      end

    context =
      if tags[:with_workspace] do
        user = context[:user] || create_test_user()
        workspace = create_test_workspace(user)

        context
        |> Map.put(:user, user)
        |> Map.put(:workspace, workspace)
      else
        context
      end

    context =
      if tags[:with_api_key] do
        workspace =
          context[:workspace] || create_test_workspace(context[:user] || create_test_user())

        api_key = create_test_api_key(workspace)

        context
        |> Map.put(:workspace, workspace)
        |> Map.put(:api_key, api_key)
      else
        context
      end

    {:ok, context}
  end

  # ============================================================================
  # Test Data Creation Helpers
  # ============================================================================

  @doc """
  Generates a unique email for testing to avoid constraint violations.
  """
  def unique_email do
    timestamp = System.system_time(:microsecond)
    unique_int = System.unique_integer([:positive, :monotonic])
    "test_#{timestamp}_#{unique_int}@example.com"
  end

  @doc """
  Creates a test user with confirmed email.
  """
  def create_test_user(attrs \\ %{}) do
    default_attrs = %{
      email: unique_email(),
      password: "SecurePassword123!",
      name: "Test User",
      confirmed_at: NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)
    }

    attrs = Map.merge(default_attrs, attrs)

    # Extract confirmed_at since register_user doesn't handle it
    confirmed_at = attrs[:confirmed_at]
    # Convert DateTime to NaiveDateTime if needed and truncate to seconds
    confirmed_at =
      case confirmed_at do
        %DateTime{} = dt -> DateTime.to_naive(dt) |> NaiveDateTime.truncate(:second)
        %NaiveDateTime{} = ndt -> NaiveDateTime.truncate(ndt, :second)
        other -> other
      end

    registration_attrs = Map.drop(attrs, [:confirmed_at])

    {:ok, user} = Auth.register_user(registration_attrs)

    # Update confirmed_at if provided
    if confirmed_at do
      user
      |> Ecto.Changeset.change(confirmed_at: confirmed_at)
      |> Sparkline.Repo.update!()
    else
      user
    end
  end

  @doc """
  Creates a test workspace for a user.
  """
  def create_test_workspace(user, attrs \\ %{}) do
    unique_id = System.unique_integer([:positive, :monotonic])

    default_attrs = %{
      name: "Test Workspace #{unique_id}",
      slug: "test-workspace-#{unique_id}"
    }

    attrs = Map.merge(default_attrs, attrs)

    {:ok, workspace} = Workspace.create_workspace(user, attrs)
    workspace
  end

  @doc """
  Creates a test API key for a workspace.
  """
  def create_test_api_key(workspace, attrs \\ %{}) do
    default_attrs = %{
      name: "Test API Key",
      scopes: ["read", "write", "billing"]
    }

    attrs = Map.merge(default_attrs, attrs)

    {:ok, api_key, _raw_key} = Workspace.create_api_key(workspace, attrs)
    api_key
  end

  @doc """
  Creates a test subscription for a workspace.
  """
  def create_test_subscription(workspace, attrs \\ %{}) do
    default_attrs = %{
      plan: "standard",
      status: "active",
      current_period_start: DateTime.utc_now() |> DateTime.add(-15, :day),
      current_period_end: DateTime.utc_now() |> DateTime.add(15, :day),
      stripe_subscription_id: "sub_test_#{Ecto.UUID.generate()}"
    }

    attrs = Map.merge(default_attrs, attrs)

    {:ok, subscription} = Billing.create_subscription(workspace, attrs)
    subscription
  end

  # ============================================================================
  # Authentication Helpers
  # ============================================================================

  @doc """
  Authenticates a connection with JWT token for a user.
  """
  def authenticate_with_jwt(conn, user, workspace \\ nil) do
    {:ok, access_token, _refresh_token} = Auth.Guardian.generate_tokens(user, workspace)

    conn
    |> put_req_header("authorization", "Bearer #{access_token}")
  end

  @doc """
  Authenticates a connection with API key.
  """
  def authenticate_with_api_key(conn, api_key) when is_binary(api_key) do
    conn
    |> put_req_header("x-api-key", api_key)
  end

  def authenticate_with_api_key(conn, %{key: key}) do
    authenticate_with_api_key(conn, key)
  end

  # ============================================================================
  # OpenAPI Validation Helpers
  # ============================================================================

  @doc """
  Asserts that a response matches the OpenAPI schema.

  ## Examples

      assert_schema_valid(conn, 200, MySchema.Response)
      assert_schema_valid(conn, 201, MySchema.CreatedResponse)
  """
  def assert_schema_valid(conn, expected_status, schema_module) do
    assert conn.status == expected_status,
           "Expected status #{expected_status}, got #{conn.status}. Response: #{conn.resp_body}"

    response = Jason.decode!(conn.resp_body)

    # Unwrap any OpenApiSpex.Cast structs before validation (FIX #3)
    # This ensures test validation works with JSON responses that contain Cast structs
    unwrapped_response = SparklineWeb.JsonUtils.unwrap_for_validation(response)

    # Validate against OpenAPI schema
    case OpenApiSpex.cast_value(unwrapped_response, schema_module.schema()) do
      {:ok, _} ->
        :ok

      {:error, errors} ->
        flunk("""
        OpenAPI schema validation failed for #{inspect(schema_module)}

        Errors:
        #{format_schema_errors(errors)}

        Response:
        #{Jason.encode!(response, pretty: true)}
        """)
    end

    response
  end

  @doc """
  Validates error response structure.
  """
  def assert_error_response(conn, expected_status, expected_message \\ nil) do
    assert conn.status == expected_status

    response = Jason.decode!(conn.resp_body)

    # Standard error structure validation
    assert Map.has_key?(response, "error"), "Response missing 'error' key"

    error = response["error"]
    assert Map.has_key?(error, "message"), "Error missing 'message' key"
    assert Map.has_key?(error, "code"), "Error missing 'code' key"

    if expected_message do
      assert error["message"] =~ expected_message,
             "Expected error message to contain '#{expected_message}', got: #{error["message"]}"
    end

    response
  end

  @doc """
  Validates paginated response structure.
  """
  def assert_paginated_response(conn, expected_status \\ 200) do
    assert conn.status == expected_status

    response = Jason.decode!(conn.resp_body)

    # Pagination structure validation
    assert Map.has_key?(response, "data"), "Response missing 'data' key"
    assert Map.has_key?(response, "metadata"), "Response missing 'metadata' key"
    assert is_list(response["data"]), "Data must be a list"

    metadata = response["metadata"]

    for key <- ["page", "per_page", "total_pages", "total_entries"] do
      assert Map.has_key?(metadata, key), "Metadata missing '#{key}'"
    end

    response
  end

  # ============================================================================
  # Request Helpers
  # ============================================================================

  @doc """
  Makes a JSON API request with proper headers.
  """
  def json_request(conn, method, path, params \\ nil) do
    conn = put_req_header(conn, "content-type", "application/json")

    case method do
      :get -> get(conn, path)
      :post -> post(conn, path, params || %{})
      :put -> put(conn, path, params || %{})
      :patch -> patch(conn, path, params || %{})
      :delete -> delete(conn, path)
    end
  end

  @doc """
  Makes a multipart request (for file uploads).
  """
  def multipart_request(conn, path, params) do
    conn
    |> put_req_header("content-type", "multipart/form-data")
    |> post(path, params)
  end

  # ============================================================================
  # Response Helpers
  # ============================================================================

  @doc """
  Extracts data from a successful response.
  """
  def response_data(conn) do
    response = Jason.decode!(conn.resp_body)
    response["data"] || response
  end

  @doc """
  Extracts error from an error response.
  """
  def response_error(conn) do
    response = Jason.decode!(conn.resp_body)
    response["error"]
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp format_schema_errors(errors) when is_list(errors) do
    errors
    |> Enum.map(&format_single_error/1)
    |> Enum.join("\n")
  end

  defp format_schema_errors(error), do: format_single_error(error)

  defp format_single_error(%{path: path, message: message}) do
    "  - #{Enum.join(path, ".")}: #{message}"
  end

  defp format_single_error(error) do
    "  - #{inspect(error)}"
  end
end
