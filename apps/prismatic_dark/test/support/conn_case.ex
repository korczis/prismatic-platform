# Test support module for PrismaticDark web interface testing
#
# **EDUCATIONAL PURPOSE ONLY - ALL TESTS USE SYNTHETIC DATA**

defmodule PrismaticDarkWeb.ConnCase do
  @moduledoc """
  This module defines the test case to be used by
  tests that require setting up a connection for PrismaticDark web interface.

  **EDUCATIONAL PURPOSE ONLY - ALL TESTS USE SYNTHETIC DATA**

  Such tests rely on `Phoenix.ConnTest` and also
  import other functionality to make it easier
  to build common data structures and query the data layer.

  Finally, if the test case interacts with the database,
  we enable the SQL sandbox, so changes done to the database
  during the test are rolled back at the end of every test.
  If you are using PostgreSQL, you can even run database
  tests asynchronously by setting `use PrismaticDarkWeb.ConnCase, async: true`,
  although this option is not recommended for other databases.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      # The default endpoint for testing
      @endpoint PrismaticDarkWeb.Endpoint

      use PrismaticDarkWeb, :verified_routes

      # Import conveniences for testing with connections
      import Plug.Conn
      import Phoenix.ConnTest
      import PrismaticDarkWeb.ConnCase

      # Import testing utilities
      import PrismaticDark.TestUtils
    end
  end

  setup _tags do
    # Validate ethical constraints before each test
    case PrismaticDark.Ethics.validate_all_constraints() do
      :ok ->
        :ok

      {:error, :ethical_violation, reason} ->
        raise "Test cannot proceed - ethical violation: #{reason}"
    end

    # Setup test environment
    PrismaticDark.TestUtils.setup_test_environment()

    # Create connection with educational context
    conn =
      Phoenix.ConnTest.build_conn()
      |> Plug.Conn.put_private(:educational_mode, true)
      |> Plug.Conn.put_private(:synthetic_data_only, true)
      |> Plug.Conn.assign(:educational_purpose, true)

    # Add cleanup
    on_exit(fn ->
      PrismaticDark.TestUtils.teardown_test_environment()
    end)

    {:ok, conn: conn}
  end

  @doc """
  Setup helper for tests requiring authenticated educational context.
  """
  def setup_educational_context(conn) do
    conn
    |> Plug.Conn.put_req_header("x-educational-simulation", "true")
    |> Plug.Conn.put_req_header("x-synthetic-data", "[SYNTHETIC-EDUCATIONAL-DATA]")
    |> Plug.Conn.assign(:educational_mode, true)
  end

  @doc """
  Assert that response contains educational warnings.
  """
  def assert_educational_warnings(conn_or_html) do
    html = case conn_or_html do
      %Plug.Conn{} = conn -> Phoenix.ConnTest.html_response(conn, 200)
      html when is_binary(html) -> html
    end

    assert String.contains?(html, "EDUCATIONAL") or
           String.contains?(html, "SIMULATION") or
           String.contains?(html, "SYNTHETIC")
  end

  @doc """
  Assert that response respects ethical constraints.
  """
  def assert_ethical_response(conn_or_html) do
    html = case conn_or_html do
      %Plug.Conn{} = conn -> Phoenix.ConnTest.html_response(conn, 200)
      html when is_binary(html) -> html
    end

    # Should contain educational context
    assert String.contains?(html, "educational") or
           String.contains?(html, "synthetic") or
           String.contains?(html, "Educational")

    # Should not contain real surveillance language
    refute String.contains?(html, "real surveillance") or
           String.contains?(html, "actual targets")
  end
end
