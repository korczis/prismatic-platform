defmodule SparklineWeb.Api.V1.DevControllerTest do
  @moduledoc """
  Tests for development-only API endpoints.

  These tests verify that DEV endpoints work correctly in test environment
  (which has dev_routes enabled) and provide the expected functionality.
  """
  use SparklineWeb.ConnCase, async: true

  alias Sparkline.Auth
  alias Sparkline.Auth.User
  alias Sparkline.Repo

  describe "GET /api/v1/dev/confirmation_token" do
    test "returns 404 for non-existent user", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/dev/confirmation_token?email=nonexistent@example.com")

      assert json_response(conn, 404) == %{
               "error" => "not_found",
               "message" => "No user found with email: nonexistent@example.com"
             }
    end

    test "generates new confirmation token for unconfirmed user", %{conn: conn} do
      # Create an unconfirmed user with unique email
      unique_email = "test_#{System.unique_integer([:positive])}@example.com"

      {:ok, user} =
        Auth.register_user(%{
          email: unique_email,
          password: "Password123!"
        })

      # Get confirmation token
      conn = get(conn, ~p"/api/v1/dev/confirmation_token?email=#{unique_email}")

      response = json_response(conn, 200)
      assert response["confirmation_token"]
      assert response["expires_at"]
      assert response["message"] == "New confirmation token generated"
      assert response["confirmation_url"] =~ "/api/v1/auth/confirm?token="

      # Token should be base64url encoded
      assert {:ok, _decoded} = Base.url_decode64(response["confirmation_token"], padding: false)
    end

    test "returns error for already confirmed user", %{conn: conn} do
      # Create and confirm a user with unique email
      unique_email = "confirmed_#{System.unique_integer([:positive])}@example.com"

      {:ok, user} =
        Auth.register_user(%{
          email: unique_email,
          password: "Password123!"
        })

      # Confirm the user
      user
      |> User.confirm_changeset()
      |> Repo.update!()

      # Try to get confirmation token
      conn = get(conn, ~p"/api/v1/dev/confirmation_token?email=#{unique_email}")

      response = json_response(conn, 500)
      assert response["error"] == "token_generation_failed"
      assert response["message"] =~ "already_confirmed"
    end
  end

  describe "GET /api/v1/dev/reset_token" do
    test "returns 404 for non-existent user", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/dev/reset_token?email=nonexistent@example.com")

      assert json_response(conn, 404) == %{
               "error" => "not_found",
               "message" => "No user found with email: nonexistent@example.com"
             }
    end

    test "generates reset token for existing user", %{conn: conn} do
      # Create a user with unique email
      unique_email = "reset_#{System.unique_integer([:positive])}@example.com"

      {:ok, user} =
        Auth.register_user(%{
          email: unique_email,
          password: "OldPassword123!"
        })

      # Get reset token
      conn = get(conn, ~p"/api/v1/dev/reset_token?email=#{unique_email}")

      response = json_response(conn, 200)
      assert response["reset_token"]
      assert response["expires_at"]
      assert response["message"] == "Password reset token generated"
      assert response["reset_url"] =~ "/api/v1/auth/reset_password?token="

      # Token should be base64url encoded
      assert {:ok, _decoded} = Base.url_decode64(response["reset_token"], padding: false)
    end
  end

  describe "email confirmation flow integration" do
    test "full flow: register -> get token -> confirm email", %{conn: conn} do
      # Step 1: Register a new user with unique email (using timestamp for uniqueness)
      unique_email =
        "flow_#{:os.system_time(:millisecond)}_#{System.unique_integer([:positive])}@example.com"

      register_conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(~p"/api/v1/auth/register", %{
          "user" => %{
            "email" => unique_email,
            "password" => "FlowPassword123!"
          }
        })

      assert %{"data" => %{"user" => user_data}} = json_response(register_conn, 201)
      assert user_data["email"] == unique_email
      assert is_nil(user_data["confirmed_at"])

      # Step 2: Get confirmation token via dev endpoint
      token_conn = get(conn, ~p"/api/v1/dev/confirmation_token?email=#{unique_email}")
      token_response = json_response(token_conn, 200)
      token = token_response["confirmation_token"]

      # Step 3: Confirm email using the token
      # Use a fresh connection without content-type header from previous POST
      confirm_conn =
        build_conn()
        |> get(~p"/api/v1/auth/confirm?token=#{token}")

      assert json_response(confirm_conn, 200) == %{
               "message" => "Email confirmed successfully"
             }

      # Step 4: Verify user is now confirmed
      user = Auth.get_user_by_email(unique_email)
      assert user.confirmed_at != nil
    end
  end

  describe "password reset flow integration" do
    test "full flow: register -> get reset token -> reset password", %{conn: conn} do
      # Step 1: Register and confirm a user with unique email (using timestamp for uniqueness)
      unique_email =
        "resetflow_#{:os.system_time(:millisecond)}_#{System.unique_integer([:positive])}@example.com"

      {:ok, user} =
        Auth.register_user(%{
          email: unique_email,
          password: "OldPassword123!"
        })

      user
      |> User.confirm_changeset()
      |> Repo.update!()

      # Step 2: Get reset token via dev endpoint
      token_conn = get(conn, ~p"/api/v1/dev/reset_token?email=#{unique_email}")
      token_response = json_response(token_conn, 200)
      reset_token = token_response["reset_token"]

      # Step 3: Reset password using the token
      reset_conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(~p"/api/v1/auth/reset_password", %{
          "token" => reset_token,
          "password" => "NewPassword456!"
        })

      assert json_response(reset_conn, 200) == %{
               "message" => "Password reset successfully"
             }

      # Step 4: Verify can login with new password
      login_conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(~p"/api/v1/auth/login", %{
          "email" => unique_email,
          "password" => "NewPassword456!"
        })

      assert %{"data" => %{"tokens" => %{"access_token" => _}}} = json_response(login_conn, 200)
    end
  end
end
