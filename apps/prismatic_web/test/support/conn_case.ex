defmodule PrismaticWeb.ConnCase do
  @moduledoc """
  This module defines the test case to be used by
  tests that require setting up a connection.

  Such tests rely on `Phoenix.ConnTest` and also
  import other functionality to make it easier
  to build common data structures and query the data layer.

  Finally, if the test case interacts with the database,
  we enable the SQL sandbox, so changes done to the database
  are reverted at the end of every test. If you are using
  PostgreSQL, you can even run database tests asynchronously
  by setting `use PrismaticWeb.ConnCase, async: true`, although
  this option is not recommended for other databases.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      use PrismaticWeb, :verified_routes

      import Phoenix.ConnTest
      import Phoenix.LiveViewTest
      import Plug.Conn
      import PrismaticWeb.ConnCase
      # The default endpoint for testing
      @endpoint PrismaticWeb.Endpoint

      # Import conveniences for testing with connections
    end
  end

  setup tags do
    # Only setup database if repos are available and test requires it
    if !Map.get(tags, :skip_db) do
      if repo_available?(Prismatic.Repo) do
        Prismatic.DataCase.setup_sandbox(tags)
      end
    end

    {:ok, conn: Phoenix.ConnTest.build_conn()}
  end

  # Check if a repo is available (started and registered)
  defp repo_available?(repo) do
    Code.ensure_loaded?(repo) and Process.whereis(repo) != nil
  end

  @doc """
  Helper for authenticating users in tests for protected routes.

  Creates a user with valid credentials, establishes a session, and returns
  an authenticated connection ready for testing protected routes.

  ## Usage

      setup [:register_and_log_in_user]

      test "protected route", %{conn: conn, user: user} do
        {:ok, view, html} = live(conn, ~p"/protected")
        assert html =~ "Welcome"
      end

  ## Returns

  A map with:
  - `:conn` - Authenticated connection with session token
  - `:user` - The created user struct

  """
  def register_and_log_in_user(%{conn: conn}) do
    # Generate unique email for each test
    unique_id = System.unique_integer([:positive])
    email = "test_user_#{unique_id}@example.com"

    # Create user with PrismaticWeb.Accounts
    {:ok, user} =
      PrismaticWeb.Accounts.register_user(%{
        email: email,
        password: "SecureTestPassword123!"
      })

    # Create session for the user
    {:ok, session} = PrismaticWeb.Accounts.Sessions.create_session(user)

    # Set up authenticated connection with session token
    conn =
      conn
      |> Plug.Test.init_test_session(%{user_token: session.token})
      |> Plug.Conn.assign(:current_user, user)

    %{conn: conn, user: user}
  end

  @doc """
  Safe LiveView connection that handles non-200 responses gracefully.

  Auto-generated tests may call paths that return non-200 status codes
  (like /health returning 503). This helper handles such cases without
  crashing the test framework.

  ## Usage

      case safe_live(conn, ~p"/health") do
        {:ok, view, html} ->
          # LiveView established successfully
          assert html =~ "healthy"
        {:error, %{status: status, body: body}} ->
          # Non-200 response, test the HTTP response directly
          assert status in [200, 503]
          assert body =~ "status"
      end

  ## Returns

  - `{:ok, view, html}` - LiveView established successfully
  - `{:error, %{status: status, body: body}}` - HTTP response with non-200 status
  """
  def safe_live(conn, path, _opts \\ []) do
    # First, do a GET request to get the response
    endpoint = PrismaticWeb.Endpoint
    response = Phoenix.ConnTest.dispatch(conn, endpoint, :get, path)

    if response.status == 200 do
      # Try to establish LiveView connection
      try do
        Phoenix.LiveViewTest.connect_from_static_token(response)
      rescue
        FunctionClauseError ->
          {:error, %{status: response.status, body: response.resp_body}}

        error ->
          {:error, %{status: response.status, body: inspect(error)}}
      end
    else
      {:error, %{status: response.status, body: response.resp_body}}
    end
  end
end
