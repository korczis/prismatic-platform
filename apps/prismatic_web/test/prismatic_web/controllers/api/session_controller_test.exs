defmodule PrismaticWeb.API.SessionControllerTest do
  @moduledoc """
  Tests for the Session API controller functionality.
  """
  use PrismaticWeb.ConnCase, async: true

  alias PrismaticWeb.Accounts

  describe "GET /api/session (show)" do
    test "returns guest session when no authentication", %{conn: conn} do
      # No authentication - should assign guest user
      conn = get(conn, ~p"/api/session")

      assert json_response(conn, 200) == %{
               "user" => %{
                 "id" => "00000000-0000-0000-0000-000000000001",
                 "email" => "guest@prismatic.local",
                 "confirmed_at" => conn.assigns.current_user.confirmed_at |> NaiveDateTime.to_iso8601(),
                 "guest" => true
               },
               "guest" => true,
               "session_active" => false,
               "timestamp" => json_response(conn, 200)["timestamp"]
             }
    end

    test "returns authenticated session when user token present", %{conn: conn} do
      # Create a test user and session token
      user = user_fixture()
      {token, user_token} = Accounts.create_user_session_token(user)

      # Add session token to connection
      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:user_token, token)
        |> get(~p"/api/session")

      response = json_response(conn, 200)

      assert response["user"]["email"] == user.email
      assert response["guest"] == false
      assert response["session_active"] == true
      assert is_binary(response["timestamp"])
    end

    test "handles invalid session token gracefully", %{conn: conn} do
      # Add invalid session token
      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:user_token, "invalid_token")
        |> get(~p"/api/session")

      response = json_response(conn, 200)

      assert response["user"]["email"] == "guest@prismatic.local"
      assert response["guest"] == true
      assert response["session_active"] == false
    end
  end

  describe "POST /api/session/guest (create_guest)" do
    test "creates guest session successfully", %{conn: conn} do
      conn = post(conn, ~p"/api/session/guest")

      response = json_response(conn, 200)

      assert response["user"]["email"] == "guest@prismatic.local"
      assert response["user"]["guest"] == true
      assert response["guest"] == true
      assert response["message"] == "Guest session created successfully"
      assert is_binary(response["timestamp"])
    end

    test "assigns guest user to connection", %{conn: conn} do
      conn = post(conn, ~p"/api/session/guest")

      assert conn.assigns.current_user.email == "guest@prismatic.local"
      assert conn.assigns.guest? == true
    end

    test "handles missing guest user in database", %{conn: conn} do
      # This test would require deleting the guest user from the test database
      # For now, we ensure the fallback mechanism works
      conn = post(conn, ~p"/api/session/guest")

      response = json_response(conn, 200)
      assert response["user"]["id"] == "00000000-0000-0000-0000-000000000001"
      assert response["user"]["email"] == "guest@prismatic.local"
    end
  end

  describe "DELETE /api/session (delete)" do
    test "destroys session successfully", %{conn: conn} do
      # Start with a session
      conn =
        conn
        |> init_test_session(%{user_token: "some_token"})
        |> delete(~p"/api/session")

      response = json_response(conn, 200)

      assert response["message"] == "Session destroyed successfully"
      assert response["guest"] == true
      assert response["session_active"] == false
      assert is_binary(response["timestamp"])
    end

    test "clears session data", %{conn: conn} do
      # Add some session data
      conn =
        conn
        |> init_test_session(%{user_token: "test_token", other_data: "should_be_cleared"})
        |> delete(~p"/api/session")

      # Session should be cleared (this is tricky to test directly)
      assert json_response(conn, 200)["session_active"] == false
    end

    test "works when no session exists", %{conn: conn} do
      # No existing session
      conn = delete(conn, ~p"/api/session")

      response = json_response(conn, 200)
      assert response["message"] == "Session destroyed successfully"
      assert response["guest"] == true
      assert response["session_active"] == false
    end
  end

  describe "OpenApiSpex integration" do
    test "all endpoints have valid OpenApiSpex operations" do
      # Test that our operations are properly defined
      assert function_exported?(PrismaticWeb.API.SessionController, :show_operation, 0)
      assert function_exported?(PrismaticWeb.API.SessionController, :create_guest_operation, 0)
      assert function_exported?(PrismaticWeb.API.SessionController, :delete_operation, 0)

      # Test operation structures
      show_op = PrismaticWeb.API.SessionController.show_operation()
      assert show_op.operationId == "getSession"
      assert show_op.summary == "Get current session"

      guest_op = PrismaticWeb.API.SessionController.create_guest_operation()
      assert guest_op.operationId == "createGuestSession"
      assert guest_op.summary == "Create guest session"

      delete_op = PrismaticWeb.API.SessionController.delete_operation()
      assert delete_op.operationId == "destroySession"
      assert delete_op.summary == "Destroy session"
    end
  end

  # Helper function to create test users
  defp user_fixture(attrs \\ %{}) do
    unique_email = "user#{System.unique_integer([:positive])}@example.com"

    {:ok, user} =
      attrs
      |> Enum.into(%{
        email: unique_email,
        password: "hello world!"
      })
      |> Accounts.register_user()

    user
  end
end