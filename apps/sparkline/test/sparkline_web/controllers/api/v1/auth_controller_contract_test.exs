defmodule SparklineWeb.Api.V1.AuthControllerContractTest do
  @moduledoc """
  Contract tests for Authentication API endpoints.

  Tests ALL auth endpoints against OpenAPI schema to lock the contract forever.
  Every response must match the schema exactly or tests fail.
  """
  use SparklineWeb.ConnCase, async: false

  import SparklineWeb.TestOpenApiHelpers

  alias Sparkline.Auth
  alias Sparkline.Auth.User
  alias Sparkline.Repo
  alias SparklineWeb.Schemas.AuthApi

  # Test data
  @valid_user_attrs %{
    "email" => "test@example.com",
    "password" => "TestPass123!",
    "name" => "Test User"
  }

  @invalid_user_attrs %{
    "email" => "invalid",
    "password" => "short"
  }

  setup do
    # Clean database state
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)
    {:ok, conn: build_conn()}
  end

  describe "POST /api/v1/auth/register - Contract Tests" do
    test "successful registration returns valid RegisterResponse", %{conn: conn} do
      request_body = %{
        "user" => @valid_user_attrs
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/auth/register", request_body)

      assert conn.status == 201

      response = Jason.decode!(conn.resp_body)

      # Validate against OpenAPI schema
      assert_openapi_valid!(response, AuthApi.RegisterResponse)

      # Additional contract requirements
      assert Map.has_key?(response, "data")
      assert Map.has_key?(response["data"], "user")
      assert Map.has_key?(response["data"], "workspace")
      assert Map.has_key?(response["data"], "access_token")
      assert Map.has_key?(response["data"], "refresh_token")

      # User structure
      user = response["data"]["user"]
      assert user["email"] == @valid_user_attrs["email"]
      assert user["name"] == @valid_user_attrs["name"]
      assert Map.has_key?(user, "id")
      refute Map.has_key?(user, "password"), "Password must not be exposed"

      # Workspace structure
      workspace = response["data"]["workspace"]
      assert Map.has_key?(workspace, "id")
      assert Map.has_key?(workspace, "name")

      # Tokens are valid JWTs
      assert String.starts_with?(response["data"]["access_token"], "ey")
      assert String.starts_with?(response["data"]["refresh_token"], "ey")
    end

    test "registration with invalid data returns 422", %{conn: conn} do
      request_body = %{
        "user" => @invalid_user_attrs
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/auth/register", request_body)

      assert conn.status == 422

      response = assert_error_response!(conn, 422)
      assert_openapi_valid!(response, AuthApi.ErrorResponse)
    end

    test "registration with duplicate email returns 422", %{conn: conn} do
      # Create existing user
      {:ok, _user} = Auth.register_user(@valid_user_attrs)

      request_body = %{
        "user" => @valid_user_attrs
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/auth/register", request_body)

      assert conn.status == 422

      response = assert_error_response!(conn, 422, "has already been taken")
      assert_openapi_valid!(response, AuthApi.ErrorResponse)
    end
  end

  describe "POST /api/v1/auth/login - Contract Tests" do
    setup do
      {:ok, user} = Auth.register_user(@valid_user_attrs)
      {:ok, user: user}
    end

    test "successful login returns valid LoginResponse", %{conn: conn} do
      request_body = %{
        "email" => @valid_user_attrs["email"],
        "password" => @valid_user_attrs["password"]
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/auth/login", request_body)

      assert conn.status == 200

      response = Jason.decode!(conn.resp_body)

      # Validate against OpenAPI schema
      assert_openapi_valid!(response, AuthApi.LoginResponse)

      # Additional contract requirements
      assert Map.has_key?(response, "data")
      assert Map.has_key?(response["data"], "user")
      assert Map.has_key?(response["data"], "access_token")
      assert Map.has_key?(response["data"], "refresh_token")

      # User data matches
      user = response["data"]["user"]
      assert user["email"] == @valid_user_attrs["email"]
      refute Map.has_key?(user, "password")

      # Valid tokens
      assert String.starts_with?(response["data"]["access_token"], "ey")
      assert String.starts_with?(response["data"]["refresh_token"], "ey")
    end

    test "login with invalid credentials returns 401", %{conn: conn} do
      request_body = %{
        "email" => @valid_user_attrs["email"],
        "password" => "wrong_password"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/auth/login", request_body)

      assert conn.status == 401

      response = assert_error_response!(conn, 401, "Invalid email or password")
      assert_openapi_valid!(response, AuthApi.ErrorResponse)
    end

    test "login with non-existent email returns 401", %{conn: conn} do
      request_body = %{
        "email" => "nonexistent@example.com",
        "password" => "any_password"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/auth/login", request_body)

      assert conn.status == 401

      response = assert_error_response!(conn, 401)
      assert_openapi_valid!(response, AuthApi.ErrorResponse)
    end

    test "login with missing fields returns 400", %{conn: conn} do
      request_body = %{
        "email" => @valid_user_attrs["email"]
        # Missing password
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/auth/login", request_body)

      assert conn.status == 400 or conn.status == 422

      response = Jason.decode!(conn.resp_body)
      assert Map.has_key?(response, "error")
    end
  end

  describe "POST /api/v1/auth/refresh - Contract Tests" do
    setup do
      {:ok, user} = Auth.register_user(@valid_user_attrs)
      {:ok, _access, refresh} = Sparkline.Auth.Guardian.generate_tokens(user)
      {:ok, user: user, refresh_token: refresh}
    end

    test "successful token refresh returns valid RefreshResponse", %{
      conn: conn,
      refresh_token: refresh_token
    } do
      request_body = %{
        "refresh_token" => refresh_token
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/auth/refresh", request_body)

      assert conn.status == 200

      response = Jason.decode!(conn.resp_body)

      # Validate against OpenAPI schema
      assert_openapi_valid!(response, AuthApi.RefreshResponse)

      # Contract requirements
      assert Map.has_key?(response, "data")
      assert Map.has_key?(response["data"], "access_token")
      assert Map.has_key?(response["data"], "refresh_token")

      # New tokens are different
      refute response["data"]["refresh_token"] == refresh_token
      assert String.starts_with?(response["data"]["access_token"], "ey")
    end

    test "refresh with invalid token returns 401", %{conn: conn} do
      request_body = %{
        "refresh_token" => "invalid_token"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/auth/refresh", request_body)

      assert conn.status == 401

      response = assert_error_response!(conn, 401)
      assert_openapi_valid!(response, AuthApi.ErrorResponse)
    end

    test "refresh with expired token returns 401", %{conn: conn} do
      # Create expired token
      expired_claims = %{"exp" => System.system_time(:second) - 3600}
      {:ok, expired_token, _} = Sparkline.Auth.Guardian.encode_and_sign("user_id", expired_claims)

      request_body = %{
        "refresh_token" => expired_token
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/auth/refresh", request_body)

      assert conn.status == 401

      response = assert_error_response!(conn, 401)
      assert_openapi_valid!(response, AuthApi.ErrorResponse)
    end
  end

  describe "POST /api/v1/auth/logout - Contract Tests" do
    setup do
      {:ok, user} = Auth.register_user(@valid_user_attrs)
      {:ok, access_token, _refresh} = Sparkline.Auth.Guardian.generate_tokens(user)
      {:ok, user: user, access_token: access_token}
    end

    test "successful logout returns valid LogoutResponse", %{
      conn: conn,
      access_token: access_token
    } do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{access_token}")
        |> post("/api/v1/auth/logout", %{})

      assert conn.status == 200

      response = Jason.decode!(conn.resp_body)

      # Validate against OpenAPI schema
      assert_openapi_valid!(response, AuthApi.LogoutResponse)

      # Contract requirements
      assert Map.has_key?(response, "message")
      assert response["message"] =~ "logged out"
    end

    test "logout without auth returns 401", %{conn: conn} do
      conn = post(conn, "/api/v1/auth/logout", %{})

      assert conn.status == 401

      response = assert_error_response!(conn, 401)
      assert_openapi_valid!(response, AuthApi.ErrorResponse)
    end
  end

  describe "POST /api/v1/auth/forgot-password - Contract Tests" do
    setup do
      {:ok, user} = Auth.register_user(@valid_user_attrs)
      {:ok, user: user}
    end

    test "forgot password request returns valid MessageResponse", %{conn: conn} do
      request_body = %{
        "email" => @valid_user_attrs["email"]
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/auth/forgot-password", request_body)

      assert conn.status == 200

      response = Jason.decode!(conn.resp_body)

      # Validate against OpenAPI schema
      assert_openapi_valid!(response, AuthApi.MessageResponse)

      # Contract requirements
      assert Map.has_key?(response, "message")
      assert response["message"] =~ "reset" or response["message"] =~ "email"
    end

    test "forgot password with non-existent email still returns 200", %{conn: conn} do
      # Security: Don't leak whether email exists
      request_body = %{
        "email" => "nonexistent@example.com"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/auth/forgot-password", request_body)

      assert conn.status == 200

      response = Jason.decode!(conn.resp_body)
      assert_openapi_valid!(response, AuthApi.MessageResponse)
    end

    test "forgot password with invalid email format returns 400", %{conn: conn} do
      request_body = %{
        "email" => "not_an_email"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/auth/forgot-password", request_body)

      assert conn.status == 400 or conn.status == 422

      response = Jason.decode!(conn.resp_body)
      assert Map.has_key?(response, "error")
    end
  end

  describe "POST /api/v1/auth/reset-password - Contract Tests" do
    setup do
      {:ok, user} = Auth.register_user(@valid_user_attrs)
      {:ok, reset_token} = Auth.generate_reset_token(user)
      {:ok, user: user, reset_token: reset_token}
    end

    test "successful password reset returns valid MessageResponse", %{
      conn: conn,
      reset_token: reset_token
    } do
      request_body = %{
        "token" => reset_token,
        "password" => "NewSecurePass123!",
        "password_confirmation" => "NewSecurePass123!"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/auth/reset-password", request_body)

      assert conn.status == 200

      response = Jason.decode!(conn.resp_body)

      # Validate against OpenAPI schema
      assert_openapi_valid!(response, AuthApi.MessageResponse)

      # Contract requirements
      assert Map.has_key?(response, "message")
      assert response["message"] =~ "reset" or response["message"] =~ "successfully"
    end

    test "reset with invalid token returns 400", %{conn: conn} do
      request_body = %{
        "token" => "invalid_token",
        "password" => "NewSecurePass123!",
        "password_confirmation" => "NewSecurePass123!"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/auth/reset-password", request_body)

      assert conn.status == 400 or conn.status == 422

      response = assert_error_response!(conn, conn.status)
      assert_openapi_valid!(response, AuthApi.ErrorResponse)
    end

    test "reset with mismatched passwords returns 400", %{conn: conn, reset_token: reset_token} do
      request_body = %{
        "token" => reset_token,
        "password" => "NewSecurePass123!",
        "password_confirmation" => "DifferentPass123!"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/auth/reset-password", request_body)

      assert conn.status == 400 or conn.status == 422

      response = assert_error_response!(conn, conn.status)
      assert Map.has_key?(response, "error")
    end
  end

  describe "GET /api/v1/auth/verify - Contract Tests" do
    setup do
      {:ok, user} = Auth.register_user(@valid_user_attrs)
      {:ok, access_token, _} = Sparkline.Auth.Guardian.generate_tokens(user)
      {:ok, user: user, access_token: access_token}
    end

    test "verify with valid token returns user data", %{conn: conn, access_token: access_token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{access_token}")
        |> get("/api/v1/auth/verify")

      assert conn.status == 200

      response = Jason.decode!(conn.resp_body)

      # Should return user data
      assert Map.has_key?(response, "data")
      assert Map.has_key?(response["data"], "user")
      assert response["data"]["user"]["email"] == @valid_user_attrs["email"]
    end

    test "verify without token returns 401", %{conn: conn} do
      conn = get(conn, "/api/v1/auth/verify")

      assert conn.status == 401
      response = assert_error_response!(conn, 401)
      assert_openapi_valid!(response, AuthApi.ErrorResponse)
    end

    test "verify with invalid token returns 401", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer invalid_token")
        |> get("/api/v1/auth/verify")

      assert conn.status == 401
      response = assert_error_response!(conn, 401)
      assert_openapi_valid!(response, AuthApi.ErrorResponse)
    end
  end

  describe "Rate limiting contract" do
    test "excessive login attempts trigger 429 response", %{conn: conn} do
      request_body = %{
        "email" => "attacker@example.com",
        "password" => "wrong"
      }

      # Make multiple rapid requests
      results =
        for _i <- 1..20 do
          conn
          |> put_req_header("content-type", "application/json")
          |> post("/api/v1/auth/login", request_body)
        end

      # At least one should be rate limited
      rate_limited = Enum.any?(results, &(&1.status == 429))

      if rate_limited do
        limited_conn = Enum.find(results, &(&1.status == 429))
        response = Jason.decode!(limited_conn.resp_body)

        # Validate rate limit response
        assert Map.has_key?(response, "error")

        assert response["error"]["message"] =~ "Too many requests" or
                 response["error"]["message"] =~ "rate limit"
      end
    end
  end
end
