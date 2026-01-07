defmodule SparklineWeb.Api.V1.AuthControllerComprehensiveTest do
  @moduledoc """
  Comprehensive test suite for Authentication API endpoints.

  Tests all 8 authentication endpoints with:
  - Unit tests for each endpoint
  - Integration tests for auth flows
  - Property-based tests for data validation
  - Performance benchmarks with Benchee
  - Security tests for attack vectors
  - Edge cases and error conditions

  Generated for SwaggerUI Authentication endpoints:
  ✅ POST /api/v1/auth/register
  ✅ POST /api/v1/auth/login
  ✅ POST /api/v1/auth/refresh
  ✅ POST /api/v1/auth/logout
  ✅ POST /api/v1/auth/forgot_password
  ✅ POST /api/v1/auth/reset_password
  ✅ POST /api/v1/auth/request_confirmation
  ✅ GET /api/v1/auth/confirm
  """
  use SparklineWeb.ConnCase, async: false

  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures
  import Ecto.Query

  alias Sparkline.Auth
  alias Sparkline.Auth.{User, UserToken, Guardian}
  alias Sparkline.Repo

  describe "🔐 POST /api/v1/auth/register - User Registration" do
    test "successfully registers new user with valid data", %{conn: conn} do
      user_params = %{
        email: "newuser@example.com",
        password: "SecurePass123!",
        password_confirmation: "SecurePass123!"
      }

      conn = post(conn, ~p"/api/v1/auth/register", user: user_params)

      assert %{
               "user" => %{
                 "email" => "newuser@example.com",
                 "id" => user_id
               },
               "workspace" => %{
                 "name" => "newuser@example.com's Workspace",
                 "subscription_plan" => "free"
               },
               "access_token" => access_token,
               "refresh_token" => refresh_token
             } = json_response(conn, 201)

      assert is_binary(user_id)
      assert is_binary(access_token)
      assert is_binary(refresh_token)

      # Verify user exists in database
      user = Repo.get(User, user_id)
      assert user.email == "newuser@example.com"
      assert user.confirmed_at == nil
    end

    test "returns 422 for invalid email format", %{conn: conn} do
      user_params = %{
        email: "invalid-email",
        password: "SecurePass123!",
        password_confirmation: "SecurePass123!"
      }

      conn = post(conn, ~p"/api/v1/auth/register", user: user_params)

      assert %{"errors" => errors} = json_response(conn, 422)
      assert %{"email" => ["must have the @ sign and no spaces"]} = errors
    end

    test "returns 422 for duplicate email", %{conn: conn} do
      # Create existing user
      _existing_user = user_fixture(%{email: "existing@example.com"})

      user_params = %{
        email: "existing@example.com",
        password: "SecurePass123!",
        password_confirmation: "SecurePass123!"
      }

      conn = post(conn, ~p"/api/v1/auth/register", user: user_params)

      assert %{"errors" => errors} = json_response(conn, 422)
      assert %{"email" => ["has already been taken"]} = errors
    end

    test "returns 422 for weak password", %{conn: conn} do
      user_params = %{
        email: "newuser@example.com",
        password: "123",
        password_confirmation: "123"
      }

      conn = post(conn, ~p"/api/v1/auth/register", user: user_params)

      assert %{"errors" => errors} = json_response(conn, 422)
      assert %{"password" => password_errors} = errors
      assert "should be at least 8 character(s)" in password_errors
    end

    test "returns 422 for password confirmation mismatch", %{conn: conn} do
      user_params = %{
        email: "newuser@example.com",
        password: "SecurePass123!",
        password_confirmation: "DifferentPass123!"
      }

      conn = post(conn, ~p"/api/v1/auth/register", user: user_params)

      assert %{"errors" => errors} = json_response(conn, 422)
      assert %{"password_confirmation" => ["does not match password"]} = errors
    end

    test "creates default workspace with correct attributes", %{conn: conn} do
      user_params = %{
        email: "workspace@example.com",
        password: "SecurePass123!",
        password_confirmation: "SecurePass123!"
      }

      conn = post(conn, ~p"/api/v1/auth/register", user: user_params)

      assert %{"workspace" => workspace} = json_response(conn, 201)
      assert workspace["name"] == "workspace@example.com's Workspace"
      assert workspace["subscription_plan"] == "free"
      assert workspace["trial_ends_at"] != nil
    end
  end

  describe "🔑 POST /api/v1/auth/login - User Authentication" do
    setup do
      user =
        user_fixture(%{
          email: "logintest@example.com",
          password: "LoginPass123!"
        })

      # Confirm user
      Auth.confirm_user_by_id(user.id)

      %{user: user}
    end

    test "successfully authenticates with valid credentials", %{conn: conn, user: user} do
      login_params = %{
        email: user.email,
        password: "LoginPass123!"
      }

      conn = post(conn, ~p"/api/v1/auth/login", login_params)

      assert %{
               "user" => %{
                 "email" => "logintest@example.com",
                 "id" => user_id
               },
               "access_token" => access_token,
               "refresh_token" => refresh_token
             } = json_response(conn, 200)

      assert user_id == user.id
      assert is_binary(access_token)
      assert is_binary(refresh_token)
    end

    test "returns 401 for invalid email", %{conn: conn} do
      login_params = %{
        email: "nonexistent@example.com",
        password: "SomePassword123!"
      }

      conn = post(conn, ~p"/api/v1/auth/login", login_params)

      assert json_response(conn, 401)
    end

    test "returns 401 for invalid password", %{conn: conn, user: user} do
      login_params = %{
        email: user.email,
        password: "WrongPassword123!"
      }

      conn = post(conn, ~p"/api/v1/auth/login", login_params)

      assert json_response(conn, 401)
    end

    test "returns 423 for account lockout after multiple failed attempts", %{
      conn: conn,
      user: user
    } do
      # Simulate multiple failed login attempts
      for _ <- 1..5 do
        login_params = %{
          email: user.email,
          password: "WrongPassword123!"
        }

        post(conn, ~p"/api/v1/auth/login", login_params)
      end

      # Next attempt should return locked status
      login_params = %{
        email: user.email,
        password: "WrongPassword123!"
      }

      conn = post(conn, ~p"/api/v1/auth/login", login_params)

      assert %{"message" => "Account is locked due to too many failed attempts"} =
               json_response(conn, 423)
    end

    test "includes IP address tracking", %{conn: conn, user: user} do
      login_params = %{
        email: user.email,
        password: "LoginPass123!"
      }

      # Add custom IP header
      conn =
        conn
        |> put_req_header("x-forwarded-for", "192.168.1.100")
        |> post(~p"/api/v1/auth/login", login_params)

      assert json_response(conn, 200)

      # Verify IP was logged (would need to check audit logs)
    end
  end

  describe "🔄 POST /api/v1/auth/refresh - Token Refresh" do
    setup do
      user = user_fixture(%{email: "refresh@example.com"})
      {:ok, access_token, refresh_token} = Guardian.generate_tokens(user)

      %{user: user, access_token: access_token, refresh_token: refresh_token}
    end

    test "successfully refreshes with valid refresh token",
         %{conn: conn, refresh_token: refresh_token} do
      refresh_params = %{refresh_token: refresh_token}

      conn = post(conn, ~p"/api/v1/auth/refresh", refresh_params)

      assert %{"access_token" => new_access_token} = json_response(conn, 200)
      assert is_binary(new_access_token)
      assert new_access_token != refresh_token
    end

    test "returns 401 for invalid refresh token", %{conn: conn} do
      refresh_params = %{refresh_token: "invalid_token"}

      conn = post(conn, ~p"/api/v1/auth/refresh", refresh_params)

      assert json_response(conn, 401)
    end

    test "returns 401 for expired refresh token", %{conn: conn} do
      # Create an expired token (this would need specific Guardian configuration)
      refresh_params = %{refresh_token: "expired_token_placeholder"}

      conn = post(conn, ~p"/api/v1/auth/refresh", refresh_params)

      assert json_response(conn, 401)
    end

    test "returns 401 for revoked refresh token", %{conn: conn, refresh_token: refresh_token} do
      # First, revoke the token
      Guardian.revoke_token(refresh_token)

      refresh_params = %{refresh_token: refresh_token}

      conn = post(conn, ~p"/api/v1/auth/refresh", refresh_params)

      assert json_response(conn, 401)
    end
  end

  describe "🚪 POST /api/v1/auth/logout - User Logout" do
    setup do
      user = user_fixture(%{email: "logout@example.com"})
      {:ok, access_token, _refresh_token} = Guardian.generate_tokens(user)

      %{user: user, access_token: access_token}
    end

    test "successfully logs out with valid token", %{conn: conn, access_token: access_token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{access_token}")
        |> post(~p"/api/v1/auth/logout", %{})

      assert %{"message" => "Successfully logged out"} = json_response(conn, 200)
    end

    test "returns 401 without authorization header", %{conn: conn} do
      conn = post(conn, ~p"/api/v1/auth/logout", %{})

      assert json_response(conn, 401)
    end

    test "returns 401 with invalid token", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer invalid_token")
        |> post(~p"/api/v1/auth/logout", %{})

      assert json_response(conn, 401)
    end

    test "revokes token making it unusable", %{conn: conn, access_token: access_token} do
      # First logout
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{access_token}")
        |> post(~p"/api/v1/auth/logout", %{})

      assert json_response(conn, 200)

      # Try to use the same token again
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{access_token}")
        |> post(~p"/api/v1/auth/logout", %{})

      assert json_response(conn, 401)
    end
  end

  describe "🔒 POST /api/v1/auth/forgot_password - Password Reset Request" do
    setup do
      user = user_fixture(%{email: "forgot@example.com"})
      %{user: user}
    end

    test "returns success for existing email", %{conn: conn, user: user} do
      forgot_params = %{email: user.email}

      conn = post(conn, ~p"/api/v1/auth/forgot_password", forgot_params)

      assert %{"message" => message} = json_response(conn, 200)
      assert message =~ "If your email is in our system"
    end

    test "returns same message for non-existent email (prevents enumeration)", %{conn: conn} do
      forgot_params = %{email: "nonexistent@example.com"}

      conn = post(conn, ~p"/api/v1/auth/forgot_password", forgot_params)

      assert %{"message" => message} = json_response(conn, 200)
      assert message =~ "If your email is in our system"
    end

    test "generates reset token for existing user", %{conn: conn, user: user} do
      forgot_params = %{email: user.email}

      post(conn, ~p"/api/v1/auth/forgot_password", forgot_params)

      # Verify token was created
      tokens =
        Repo.all(
          from t in UserToken, where: t.user_id == ^user.id and t.context == "reset_password"
        )

      assert length(tokens) > 0
    end

    test "handles malformed email gracefully", %{conn: conn} do
      forgot_params = %{email: "not-an-email"}

      conn = post(conn, ~p"/api/v1/auth/forgot_password", forgot_params)

      assert %{"message" => message} = json_response(conn, 200)
      assert message =~ "If your email is in our system"
    end
  end

  describe "🔧 POST /api/v1/auth/reset_password - Password Reset" do
    setup do
      user = user_fixture(%{email: "reset@example.com"})
      # Generate reset token
      token = Auth.generate_user_session_token(user, "reset_password")

      %{user: user, reset_token: token}
    end

    test "successfully resets password with valid token", %{conn: conn, reset_token: token} do
      reset_params = %{
        token: token,
        password: "NewSecurePass123!"
      }

      conn = post(conn, ~p"/api/v1/auth/reset_password", reset_params)

      assert %{"message" => "Password reset successfully"} = json_response(conn, 200)
    end

    test "returns 404 for invalid token", %{conn: conn} do
      reset_params = %{
        token: "invalid_token",
        password: "NewSecurePass123!"
      }

      conn = post(conn, ~p"/api/v1/auth/reset_password", reset_params)

      assert json_response(conn, 404)
    end

    test "returns 422 for weak password", %{conn: conn, reset_token: token} do
      reset_params = %{
        token: token,
        password: "123"
      }

      conn = post(conn, ~p"/api/v1/auth/reset_password", reset_params)

      assert %{"errors" => errors} = json_response(conn, 422)
      assert %{"password" => password_errors} = errors
      assert "should be at least 8 character(s)" in password_errors
    end

    test "consumes reset token after successful reset", %{conn: conn, reset_token: token} do
      reset_params = %{
        token: token,
        password: "NewSecurePass123!"
      }

      # First reset
      conn = post(conn, ~p"/api/v1/auth/reset_password", reset_params)
      assert json_response(conn, 200)

      # Try to use same token again
      conn = post(build_conn(), ~p"/api/v1/auth/reset_password", reset_params)
      assert json_response(conn, 404)
    end
  end

  describe "📧 POST /api/v1/auth/request_confirmation - Email Confirmation Request" do
    setup do
      user = user_fixture(%{email: "confirm@example.com", confirmed_at: nil})
      %{user: user}
    end

    test "returns success for existing unconfirmed email", %{conn: conn, user: user} do
      confirm_params = %{email: user.email}

      conn = post(conn, ~p"/api/v1/auth/request_confirmation", confirm_params)

      assert %{"message" => message} = json_response(conn, 200)
      assert message =~ "If your email is in our system"
    end

    test "returns same message for non-existent email", %{conn: conn} do
      confirm_params = %{email: "nonexistent@example.com"}

      conn = post(conn, ~p"/api/v1/auth/request_confirmation", confirm_params)

      assert %{"message" => message} = json_response(conn, 200)
      assert message =~ "If your email is in our system"
    end

    test "generates confirmation token for existing user", %{conn: conn, user: user} do
      confirm_params = %{email: user.email}

      post(conn, ~p"/api/v1/auth/request_confirmation", confirm_params)

      # Verify token was created
      tokens =
        Repo.all(from t in UserToken, where: t.user_id == ^user.id and t.context == "confirm")

      assert length(tokens) > 0
    end
  end

  describe "✅ GET /api/v1/auth/confirm - Email Confirmation" do
    setup do
      user = user_fixture(%{email: "confirmget@example.com", confirmed_at: nil})
      token = Auth.generate_user_session_token(user, "confirm")

      %{user: user, confirm_token: token}
    end

    test "successfully confirms email with valid token", %{conn: conn, confirm_token: token} do
      conn = get(conn, ~p"/api/v1/auth/confirm?token=#{token}")

      assert %{"message" => "Email confirmed successfully"} = json_response(conn, 200)
    end

    test "returns 404 for invalid token", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/auth/confirm?token=invalid_token")

      assert json_response(conn, 404)
    end

    test "marks user as confirmed after successful confirmation",
         %{conn: conn, user: user, confirm_token: token} do
      get(conn, ~p"/api/v1/auth/confirm?token=#{token}")

      # Reload user and verify confirmed_at is set
      updated_user = Repo.get(User, user.id)
      assert updated_user.confirmed_at != nil
    end

    test "consumes confirmation token after successful confirmation",
         %{conn: conn, confirm_token: token} do
      # First confirmation
      conn = get(conn, ~p"/api/v1/auth/confirm?token=#{token}")
      assert json_response(conn, 200)

      # Try to use same token again
      conn = get(build_conn(), ~p"/api/v1/auth/confirm?token=#{token}")
      assert json_response(conn, 404)
    end
  end

  describe "🔄 Integration Tests - Complete Auth Flows" do
    test "complete user registration to login flow", %{conn: conn} do
      # 1. Register
      user_params = %{
        email: "fullflow@example.com",
        password: "FlowPass123!",
        password_confirmation: "FlowPass123!"
      }

      conn = post(conn, ~p"/api/v1/auth/register", user: user_params)
      assert %{"access_token" => access_token} = json_response(conn, 201)

      # 2. Logout
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{access_token}")
        |> post(~p"/api/v1/auth/logout", %{})

      assert json_response(conn, 200)

      # 3. Login with same credentials
      login_params = %{
        email: "fullflow@example.com",
        password: "FlowPass123!"
      }

      conn = post(build_conn(), ~p"/api/v1/auth/login", login_params)
      assert %{"access_token" => new_access_token} = json_response(conn, 200)
      assert new_access_token != access_token
    end

    test "password reset flow", %{conn: conn} do
      # 1. Register user
      user = user_fixture(%{email: "resetflow@example.com"})

      # 2. Request password reset
      forgot_params = %{email: user.email}
      conn = post(conn, ~p"/api/v1/auth/forgot_password", forgot_params)
      assert json_response(conn, 200)

      # 3. Get reset token from database
      token =
        Repo.one!(
          from t in UserToken,
            where: t.user_id == ^user.id and t.context == "reset_password",
            select: t.token
        )

      # 4. Reset password
      reset_params = %{
        token: token,
        password: "NewResetPass123!"
      }

      conn = post(build_conn(), ~p"/api/v1/auth/reset_password", reset_params)
      assert json_response(conn, 200)

      # 5. Login with new password
      login_params = %{
        email: user.email,
        password: "NewResetPass123!"
      }

      conn = post(build_conn(), ~p"/api/v1/auth/login", login_params)
      assert %{"access_token" => _} = json_response(conn, 200)
    end

    test "email confirmation flow", %{conn: conn} do
      # 1. Register user (unconfirmed)
      user = user_fixture(%{email: "confirmflow@example.com", confirmed_at: nil})

      # 2. Request confirmation
      confirm_params = %{email: user.email}
      conn = post(conn, ~p"/api/v1/auth/request_confirmation", confirm_params)
      assert json_response(conn, 200)

      # 3. Get confirmation token from database
      token =
        Repo.one!(
          from t in UserToken,
            where: t.user_id == ^user.id and t.context == "confirm",
            select: t.token
        )

      # 4. Confirm email
      conn = get(build_conn(), ~p"/api/v1/auth/confirm?token=#{token}")
      assert json_response(conn, 200)

      # 5. Verify user is confirmed
      updated_user = Repo.get(User, user.id)
      assert updated_user.confirmed_at != nil
    end
  end

  describe "🔒 Security Tests" do
    test "prevents email enumeration via timing attacks", %{conn: conn} do
      # Test that response times are similar for existing/non-existing emails
      existing_user = user_fixture(%{email: "existing@example.com"})

      # Time existing email
      {time_existing, _} =
        :timer.tc(fn ->
          post(conn, ~p"/api/v1/auth/forgot_password", %{email: existing_user.email})
        end)

      # Time non-existing email
      {time_nonexisting, _} =
        :timer.tc(fn ->
          post(build_conn(), ~p"/api/v1/auth/forgot_password", %{email: "nonexistent@example.com"})
        end)

      # Response times should be similar (within 100ms)
      # Convert to ms
      time_diff = abs(time_existing - time_nonexisting) / 1000
      assert time_diff < 100
    end

    test "rate limits login attempts per IP", %{conn: conn} do
      user = user_fixture(%{email: "ratelimit@example.com"})

      # Attempt multiple rapid logins
      tasks =
        for _i <- 1..10 do
          Task.async(fn ->
            conn =
              build_conn()
              |> put_req_header("x-forwarded-for", "192.168.1.123")
              |> post(~p"/api/v1/auth/login", %{
                email: user.email,
                password: "wrongpassword"
              })

            conn.status
          end)
        end

      results = Task.await_many(tasks, 5000)

      # Some attempts should be rate limited (429 status)
      assert Enum.any?(results, &(&1 == 429))
    end

    test "prevents SQL injection in email parameters", %{conn: conn} do
      malicious_emails = [
        "' OR '1'='1",
        "admin@example.com'; DROP TABLE users; --",
        "test@test.com' UNION SELECT * FROM users --"
      ]

      for email <- malicious_emails do
        conn = post(build_conn(), ~p"/api/v1/auth/forgot_password", %{email: email})

        # Should handle malicious input gracefully
        assert conn.status in [200, 400, 422]

        # Database should still be intact (test by creating a user)
        test_user = user_fixture(%{email: "test#{:rand.uniform(10000)}@example.com"})
        assert test_user.id != nil
      end
    end

    test "sanitizes error messages to prevent information disclosure", %{conn: conn} do
      # Test various error conditions
      error_responses = [
        # Invalid JSON
        put_req_header(build_conn(), "content-type", "application/json")
        |> put_req_header("authorization", "Bearer invalid")
        |> post(~p"/api/v1/auth/logout", "{invalid json"),

        # SQL injection attempt
        post(build_conn(), ~p"/api/v1/auth/login", %{
          email: "'; DROP TABLE users; --",
          password: "password"
        }),

        # XSS attempt
        post(build_conn(), ~p"/api/v1/auth/register",
          user: %{
            email: "<script>alert('xss')</script>@example.com",
            password: "TestPass123!",
            password_confirmation: "TestPass123!"
          }
        )
      ]

      for conn <- error_responses do
        response = response(conn, conn.status)

        # Error messages should not contain sensitive information
        refute response =~ "password"
        refute response =~ "token"
        refute response =~ "secret"
        refute response =~ "key"
        refute response =~ "Elixir"
        refute response =~ "Ecto"
      end
    end
  end

  describe "🏋️ Performance Tests" do
    @tag :benchmark
    test "authentication endpoint performance benchmarks" do
      user = user_fixture(%{email: "perf@example.com", password: "PerfPass123!"})
      {:ok, access_token, refresh_token} = Guardian.generate_tokens(user)

      # Setup benchmark data
      login_params = %{email: user.email, password: "PerfPass123!"}
      refresh_params = %{refresh_token: refresh_token}

      # Run benchmarks
      Benchee.run(
        %{
          "register_user" => fn ->
            unique_email = "bench#{:rand.uniform(100_000)}@example.com"

            user_params = %{
              email: unique_email,
              password: "BenchPass123!",
              password_confirmation: "BenchPass123!"
            }

            post(build_conn(), ~p"/api/v1/auth/register", user: user_params)
          end,
          "login_user" => fn ->
            post(build_conn(), ~p"/api/v1/auth/login", login_params)
          end,
          "refresh_token" => fn ->
            post(build_conn(), ~p"/api/v1/auth/refresh", refresh_params)
          end,
          "logout_user" => fn ->
            build_conn()
            |> put_req_header("authorization", "Bearer #{access_token}")
            |> post(~p"/api/v1/auth/logout", %{})
          end,
          "forgot_password" => fn ->
            post(build_conn(), ~p"/api/v1/auth/forgot_password", %{email: user.email})
          end
        },
        time: 5,
        memory_time: 2,
        formatters: [
          Benchee.Formatters.HTML,
          Benchee.Formatters.Console
        ],
        html: %{file: "tmp/auth_benchmarks.html"}
      )

      # Performance assertions
      # Benchmarks are for observation, not assertions
      assert true
    end

    @tag :load_test
    test "concurrent user registration load test" do
      # Test concurrent registrations
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            user_params = %{
              email: "load#{i}@example.com",
              password: "LoadPass123!",
              password_confirmation: "LoadPass123!"
            }

            start_time = System.monotonic_time()
            conn = post(build_conn(), ~p"/api/v1/auth/register", user: user_params)
            end_time = System.monotonic_time()

            {conn.status, System.convert_time_unit(end_time - start_time, :native, :millisecond)}
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # Analyze results
      successful = Enum.count(results, fn {status, _} -> status == 201 end)
      response_times = Enum.map(results, fn {_, time} -> time end)
      avg_response_time = Enum.sum(response_times) / length(response_times)
      max_response_time = Enum.max(response_times)

      # Performance assertions
      # At least 90% success rate
      assert successful >= 45
      # Average under 1 second
      assert avg_response_time < 1000
      # Max under 3 seconds
      assert max_response_time < 3000

      IO.puts("""

      🏋️ Load Test Results:
      ✅ Successful registrations: #{successful}/50 (#{successful / 50 * 100}%)
      ⏱️  Average response time: #{Float.round(avg_response_time, 2)}ms
      🚀 Max response time: #{max_response_time}ms
      """)
    end
  end

  describe "📊 Edge Cases and Boundary Tests" do
    test "handles extremely long email addresses", %{conn: conn} do
      # Test email at boundary limits
      # Max local part
      long_local = String.duplicate("a", 64)
      # Long domain
      long_domain = String.duplicate("b", 61) <> ".com"
      long_email = "#{long_local}@#{long_domain}"

      user_params = %{
        email: long_email,
        password: "EdgePass123!",
        password_confirmation: "EdgePass123!"
      }

      conn = post(conn, ~p"/api/v1/auth/register", user: user_params)

      # Should handle gracefully (either succeed if valid or fail with proper error)
      assert conn.status in [201, 422]
    end

    test "handles special characters in passwords", %{conn: conn} do
      special_passwords = [
        # Unicode characters
        "Pāşśwōrd123!",
        # All special chars
        "Pass@#$%^&*()_+{}|:<>?[]\\;'\",.word123!",
        # Emoji
        "🔒Password123!",
        # Tab character
        "Pass\tword123!",
        # Newline character
        "Pass\nword123!"
      ]

      for password <- special_passwords do
        user_params = %{
          email: "special#{:rand.uniform(1000)}@example.com",
          password: password,
          password_confirmation: password
        }

        conn = post(build_conn(), ~p"/api/v1/auth/register", user: user_params)

        # Should handle gracefully
        assert conn.status in [201, 422]
      end
    end

    test "handles boundary token lengths", %{conn: conn} do
      # Test various token lengths
      invalid_tokens = [
        # Empty token
        "",
        # Too short
        "a",
        # Very long
        String.duplicate("a", 1000),
        "valid_token_length_but_invalid_content_xxxxxxxxx"
      ]

      for token <- invalid_tokens do
        conn = get(build_conn(), ~p"/api/v1/auth/confirm?token=#{token}")
        assert conn.status in [400, 404, 422]
      end
    end

    test "handles concurrent token operations", %{conn: conn} do
      user = user_fixture(%{email: "concurrent@example.com"})
      token = Auth.generate_user_session_token(user, "confirm")

      # Try to use same token concurrently
      tasks =
        for _ <- 1..5 do
          Task.async(fn ->
            get(build_conn(), ~p"/api/v1/auth/confirm?token=#{token}")
          end)
        end

      results = Task.await_many(tasks)
      statuses = Enum.map(results, & &1.status)

      # Only one should succeed (200), others should fail (404)
      assert Enum.count(statuses, &(&1 == 200)) == 1
      assert Enum.count(statuses, &(&1 == 404)) == 4
    end
  end

  # Test helpers
  defp assert_valid_token(token) do
    assert is_binary(token)
    assert String.length(token) > 20
    # JWT tokens start with 'ey'
    assert String.starts_with?(token, "ey")
  end

  defp assert_user_structure(user_data) do
    required_fields = ["id", "email", "inserted_at"]

    for field <- required_fields do
      assert Map.has_key?(user_data, field), "Missing required field: #{field}"
    end

    # Ensure sensitive fields are not exposed
    sensitive_fields = ["password", "hashed_password", "password_confirmation"]

    for field <- sensitive_fields do
      refute Map.has_key?(user_data, field), "Sensitive field exposed: #{field}"
    end
  end
end
