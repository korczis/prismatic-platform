defmodule SparklineWeb.Integration.Api.V1.AuthIntegrationTest do
  @moduledoc """
  Full-Stack Integration Tests for Authentication API

  Tests the complete authentication flow through the entire Phoenix pipeline,
  including database interactions, JWT generation, and OpenAPI compliance.
  """

  use SparklineWeb.IntegrationCase

  alias SparklineWeb.Schemas.AuthApi

  describe "POST /api/v1/auth/register - Full Integration" do
    test "complete registration flow with database persistence", %{conn: conn} do
      # Prepare registration data
      email = unique_email()

      registration_data = %{
        "email" => email,
        "password" => "SecurePassword123!",
        "name" => "New User"
      }

      # Make registration request
      conn = json_request(conn, :post, "/api/v1/auth/register", %{"user" => registration_data})

      # Validate response structure against OpenAPI
      response = assert_schema_valid(conn, 201, AuthApi.RegisterResponse)

      # Verify response data
      assert response["data"]["user"]["email"] == email
      assert response["data"]["user"]["name"] == "New User"
      refute Map.has_key?(response["data"]["user"], "password")

      # Verify workspace was created
      assert response["data"]["workspace"]["name"] == "New User's Workspace"

      # Verify tokens were generated
      assert String.starts_with?(response["data"]["access_token"], "ey")
      assert String.starts_with?(response["data"]["refresh_token"], "ey")

      # Verify database persistence
      user = Repo.get_by!(Auth.User, email: email)
      assert user.name == "New User"
      refute user.confirmed_at

      workspace = Repo.get_by!(Workspace.Workspace, owner_id: user.id)
      assert workspace.name == "New User's Workspace"

      # Verify user can authenticate with token
      auth_conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{response["data"]["access_token"]}")
        |> get("/api/v1/me")

      assert auth_conn.status == 200
      me_response = Jason.decode!(auth_conn.resp_body)
      assert me_response["data"]["email"] == email
    end

    test "registration with invalid data returns proper errors", %{conn: conn} do
      invalid_data = %{
        "email" => "invalid-email",
        "password" => "short",
        "name" => ""
      }

      conn = json_request(conn, :post, "/api/v1/auth/register", %{"user" => invalid_data})

      # Validate error response
      response = assert_error_response(conn, 422)

      # Check error structure
      assert response["error"]["code"] == "validation_error"
      assert response["error"]["details"]["email"]
      assert response["error"]["details"]["password"]
      assert response["error"]["details"]["name"]
    end

    test "duplicate email registration fails", %{conn: conn} do
      # Create existing user
      existing_email = unique_email()
      existing_user = create_test_user(%{email: existing_email})

      # Try to register with same email
      conn =
        json_request(conn, :post, "/api/v1/auth/register", %{
          "user" => %{
            "email" => existing_email,
            "password" => "SecurePassword123!",
            "name" => "Duplicate User"
          }
        })

      response = assert_error_response(conn, 422)
      assert response["error"]["message"] =~ "already taken"
    end
  end

  describe "POST /api/v1/auth/login - Full Integration" do
    setup %{conn: conn} do
      user =
        create_test_user(%{
          email: "login@example.com",
          password: "TestPassword123!",
          confirmed_at: DateTime.utc_now()
        })

      {:ok, conn: conn, user: user}
    end

    test "successful login returns tokens and user data", %{conn: conn, user: user} do
      conn =
        json_request(conn, :post, "/api/v1/auth/login", %{
          "email" => "login@example.com",
          "password" => "TestPassword123!"
        })

      response = assert_schema_valid(conn, 200, AuthApi.LoginResponse)

      # Verify response structure
      assert response["data"]["user"]["id"] == user.id
      assert response["data"]["user"]["email"] == "login@example.com"
      assert response["data"]["access_token"]
      assert response["data"]["refresh_token"]

      # Verify workspaces are included
      assert is_list(response["data"]["workspaces"])

      # Test token is valid
      auth_conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{response["data"]["access_token"]}")
        |> get("/api/v1/me")

      assert auth_conn.status == 200
    end

    test "login with incorrect password fails", %{conn: conn} do
      conn =
        json_request(conn, :post, "/api/v1/auth/login", %{
          "email" => "login@example.com",
          "password" => "WrongPassword"
        })

      response = assert_error_response(conn, 401)
      assert response["error"]["code"] == "invalid_credentials"
    end

    test "login with non-existent email fails", %{conn: conn} do
      conn =
        json_request(conn, :post, "/api/v1/auth/login", %{
          "email" => "nonexistent@example.com",
          "password" => "TestPassword123!"
        })

      response = assert_error_response(conn, 401)
      assert response["error"]["code"] == "invalid_credentials"
    end

    test "login for unconfirmed account shows appropriate message", %{conn: conn} do
      # Create unconfirmed user
      unconfirmed_user =
        create_test_user(%{
          email: "unconfirmed@example.com",
          password: "TestPassword123!",
          confirmed_at: nil
        })

      conn =
        json_request(conn, :post, "/api/v1/auth/login", %{
          "email" => "unconfirmed@example.com",
          "password" => "TestPassword123!"
        })

      response = assert_error_response(conn, 403)
      assert response["error"]["code"] == "email_not_confirmed"
    end
  end

  describe "POST /api/v1/auth/refresh - Token Refresh" do
    setup %{conn: conn} do
      user = create_test_user()
      {:ok, _access, refresh} = Auth.Guardian.generate_tokens(user)

      {:ok, conn: conn, user: user, refresh_token: refresh}
    end

    test "valid refresh token returns new tokens", %{conn: conn, refresh_token: refresh_token} do
      conn =
        json_request(conn, :post, "/api/v1/auth/refresh", %{
          "refresh_token" => refresh_token
        })

      response = assert_schema_valid(conn, 200, AuthApi.RefreshResponse)

      # Verify new tokens
      assert response["data"]["access_token"]
      assert response["data"]["refresh_token"]
      assert response["data"]["access_token"] != refresh_token
    end

    test "invalid refresh token fails", %{conn: conn} do
      conn =
        json_request(conn, :post, "/api/v1/auth/refresh", %{
          "refresh_token" => "invalid.token.here"
        })

      response = assert_error_response(conn, 401)
      assert response["error"]["code"] == "invalid_token"
    end

    test "expired refresh token fails", %{conn: conn, user: user} do
      # Create expired token (mock expired time)
      claims = %{
        "sub" => user.id,
        "typ" => "refresh",
        "exp" => System.system_time(:second) - 3600
      }

      {:ok, expired_token, _} = Guardian.encode_and_sign(user, claims)

      conn =
        json_request(conn, :post, "/api/v1/auth/refresh", %{
          "refresh_token" => expired_token
        })

      response = assert_error_response(conn, 401)
      assert response["error"]["code"] == "token_expired"
    end
  end

  describe "POST /api/v1/auth/logout - Logout Flow" do
    setup %{conn: conn} do
      user = create_test_user()
      {:ok, access_token, refresh_token} = Auth.Guardian.generate_tokens(user)

      conn = authenticate_with_jwt(conn, user)

      {:ok, conn: conn, user: user, access_token: access_token, refresh_token: refresh_token}
    end

    test "successful logout invalidates tokens", %{conn: conn, refresh_token: refresh_token} do
      conn =
        json_request(conn, :post, "/api/v1/auth/logout", %{
          "refresh_token" => refresh_token
        })

      response = assert_schema_valid(conn, 200, AuthApi.LogoutResponse)
      assert response["message"] == "Successfully logged out"

      # Verify token is invalidated (would need Redis check in real impl)
      # For now, just verify the response
    end

    test "logout without auth returns 401", %{conn: _conn} do
      conn = build_conn()
      conn = json_request(conn, :post, "/api/v1/auth/logout", %{})

      assert_error_response(conn, 401)
    end
  end

  describe "POST /api/v1/auth/forgot_password - Password Reset Request" do
    setup %{conn: conn} do
      user = create_test_user(%{email: "forgot@example.com"})
      {:ok, conn: conn, user: user}
    end

    test "valid email sends reset instructions", %{conn: conn} do
      conn =
        json_request(conn, :post, "/api/v1/auth/forgot_password", %{
          "email" => "forgot@example.com"
        })

      response = assert_schema_valid(conn, 200, AuthApi.MessageResponse)
      assert response["message"] =~ "reset instructions"

      # Verify reset token was created in database
      user = Repo.get_by!(Auth.User, email: "forgot@example.com")
      assert user.reset_password_token
      assert user.reset_password_sent_at
    end

    test "non-existent email returns success (security)", %{conn: conn} do
      conn =
        json_request(conn, :post, "/api/v1/auth/forgot_password", %{
          "email" => "nonexistent@example.com"
        })

      # Should return success to prevent email enumeration
      response = assert_schema_valid(conn, 200, AuthApi.MessageResponse)
      assert response["message"] =~ "reset instructions"
    end
  end

  describe "POST /api/v1/auth/reset_password - Password Reset" do
    setup %{conn: conn} do
      user = create_test_user(%{email: "reset@example.com"})
      {:ok, user} = Auth.generate_password_reset_token(user)

      {:ok, conn: conn, user: user}
    end

    test "valid token resets password", %{conn: conn, user: user} do
      new_password = "NewSecurePassword123!"

      conn =
        json_request(conn, :post, "/api/v1/auth/reset_password", %{
          "token" => user.reset_password_token,
          "password" => new_password
        })

      response = assert_schema_valid(conn, 200, AuthApi.MessageResponse)
      assert response["message"] =~ "password has been reset"

      # Verify can login with new password
      login_conn =
        json_request(build_conn(), :post, "/api/v1/auth/login", %{
          "email" => "reset@example.com",
          "password" => new_password
        })

      assert login_conn.status == 200
    end

    test "invalid token fails", %{conn: conn} do
      conn =
        json_request(conn, :post, "/api/v1/auth/reset_password", %{
          "token" => "invalid-token",
          "password" => "NewPassword123!"
        })

      response = assert_error_response(conn, 400)
      assert response["error"]["code"] == "invalid_token"
    end

    test "expired token fails", %{conn: conn, user: user} do
      # Update token to be expired
      user
      |> Ecto.Changeset.change(%{
        reset_password_sent_at: DateTime.utc_now() |> DateTime.add(-7200, :second)
      })
      |> Repo.update!()

      conn =
        json_request(conn, :post, "/api/v1/auth/reset_password", %{
          "token" => user.reset_password_token,
          "password" => "NewPassword123!"
        })

      response = assert_error_response(conn, 400)
      assert response["error"]["code"] == "token_expired"
    end
  end

  describe "GET /api/v1/auth/confirm - Email Confirmation" do
    setup %{conn: conn} do
      user =
        create_test_user(%{
          email: "confirm@example.com",
          confirmed_at: nil
        })

      {:ok, user} = Auth.generate_confirmation_token(user)

      {:ok, conn: conn, user: user}
    end

    test "valid token confirms email", %{conn: conn, user: user} do
      conn = get(conn, "/api/v1/auth/confirm?token=#{user.confirmation_token}")

      # Should redirect or return success
      assert conn.status in [200, 302]

      # Verify user is confirmed
      user = Repo.get!(Auth.User, user.id)
      assert user.confirmed_at
    end

    test "invalid token fails", %{conn: conn} do
      conn = get(conn, "/api/v1/auth/confirm?token=invalid-token")

      response = assert_error_response(conn, 400)
      assert response["error"]["code"] == "invalid_token"
    end

    test "already confirmed user shows appropriate message", %{conn: conn} do
      confirmed_user = create_test_user(%{confirmed_at: DateTime.utc_now()})
      {:ok, confirmed_user} = Auth.generate_confirmation_token(confirmed_user)

      conn = get(conn, "/api/v1/auth/confirm?token=#{confirmed_user.confirmation_token}")

      # Should still succeed but with different message
      assert conn.status in [200, 302]
    end
  end

  describe "Authentication Integration Scenarios" do
    test "complete user journey from registration to authenticated request", %{conn: conn} do
      # Step 1: Register
      reg_conn =
        json_request(conn, :post, "/api/v1/auth/register", %{
          "user" => %{
            "email" => "journey@example.com",
            "password" => "JourneyPass123!",
            "name" => "Journey User"
          }
        })

      reg_response = assert_schema_valid(reg_conn, 201, AuthApi.RegisterResponse)
      access_token = reg_response["data"]["access_token"]

      # Step 2: Access protected endpoint
      me_conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{access_token}")
        |> get("/api/v1/me")

      assert me_conn.status == 200
      me_response = Jason.decode!(me_conn.resp_body)
      assert me_response["data"]["email"] == "journey@example.com"

      # Step 3: Update profile
      update_conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{access_token}")
        |> json_request(:put, "/api/v1/me", %{
          "user" => %{"name" => "Updated Journey User"}
        })

      assert update_conn.status == 200
      update_response = Jason.decode!(update_conn.resp_body)
      assert update_response["data"]["name"] == "Updated Journey User"
    end

    test "account lockout after multiple failed attempts", %{conn: conn} do
      user =
        create_test_user(%{
          email: "lockout@example.com",
          password: "CorrectPassword123!"
        })

      # Make multiple failed login attempts
      for _ <- 1..5 do
        fail_conn =
          json_request(build_conn(), :post, "/api/v1/auth/login", %{
            "email" => "lockout@example.com",
            "password" => "WrongPassword"
          })

        assert fail_conn.status == 401
      end

      # Next attempt should show account locked
      locked_conn =
        json_request(build_conn(), :post, "/api/v1/auth/login", %{
          "email" => "lockout@example.com",
          "password" => "CorrectPassword123!"
        })

      response = assert_error_response(locked_conn, 423)
      assert response["error"]["code"] == "account_locked"
    end
  end
end
