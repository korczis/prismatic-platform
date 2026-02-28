defmodule PrismaticWeb.AuthHelpers do
  @moduledoc """
  Authentication helpers for testing protected LiveView routes.

  Provides utilities to bypass authentication for test purposes while
  maintaining realistic session data for comprehensive testing.
  """

  import Plug.Conn

  @doc """
  Bypass authentication by setting required session data.

  This simulates an authenticated user for testing protected routes
  without going through the actual authentication flow.
  """
  def bypass_auth(conn) do
    # Generate unique IDs for parallel test isolation
    unique_id = System.unique_integer([:positive])

    conn
    |> put_session(:user_id, "test_user_#{unique_id}")
    |> put_session(:customer_id, "test_customer_#{unique_id}")
    |> put_session(:user_email, "test_#{unique_id}@example.com")
    |> put_session(:authenticated_at, DateTime.utc_now())
    |> put_session(:roles, ["admin", "user"])
  end

  @doc """
  Create a fully authenticated connection for testing.

  This initializes the test session with all required authentication data,
  ready for use with LiveView and controller tests.
  """
  def create_authenticated_conn(conn) do
    conn
    |> Plug.Test.init_test_session(%{})
    |> bypass_auth()
  end

  @doc """
  Create an authenticated connection with specific customer ID.

  Useful for testing customer-specific data isolation.
  """
  def create_authenticated_conn(conn, customer_id) when is_binary(customer_id) do
    unique_id = System.unique_integer([:positive])

    conn
    |> Plug.Test.init_test_session(%{})
    |> put_session(:user_id, "test_user_#{unique_id}")
    |> put_session(:customer_id, customer_id)
    |> put_session(:user_email, "test_#{unique_id}@example.com")
    |> put_session(:authenticated_at, DateTime.utc_now())
    |> put_session(:roles, ["admin", "user"])
  end

  @doc """
  Create an authenticated connection with specific role permissions.

  Useful for testing role-based access control.
  """
  def create_authenticated_conn_with_role(conn, role) when is_binary(role) do
    unique_id = System.unique_integer([:positive])

    conn
    |> Plug.Test.init_test_session(%{})
    |> put_session(:user_id, "test_user_#{unique_id}")
    |> put_session(:customer_id, "test_customer_#{unique_id}")
    |> put_session(:user_email, "test_#{unique_id}@example.com")
    |> put_session(:authenticated_at, DateTime.utc_now())
    |> put_session(:roles, [role])
  end

  @doc """
  Simulate session expiry for testing session timeout handling.
  """
  def expire_session(conn) do
    conn
    |> clear_session()
    |> Plug.Test.init_test_session(%{})
  end

  @doc """
  Add CSRF token to connection for forms and actions.
  """
  def with_csrf_token(conn) do
    token = Phoenix.Controller.get_csrf_token()

    conn
    |> put_session(:csrf_token, token)
    |> put_req_header("x-csrf-token", token)
  end
end
