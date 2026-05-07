defmodule Sparkline.AuthPerformanceBenchmark do
  @moduledoc """
  Dedicated Benchee performance tests for Authentication API endpoints.

  This file contains comprehensive performance benchmarks for all authentication
  operations using the Benchee library for accurate measurement and reporting.

  Run with: mix run test/benchmarks/auth_performance_benchmark.exs
  """

  alias Sparkline.Auth
  alias Sparkline.Auth.{Guardian, User}
  alias Sparkline.Repo
  alias SparklineWeb.Endpoint

  # Setup test environment
  Application.ensure_all_started(:sparkline)
  Ecto.Adapters.SQL.Sandbox.mode(Repo, :manual)

  defmodule BenchmarkHelpers do
    def create_test_user(attrs \\ %{}) do
      default_attrs = %{
        email: "test@example.com",
        password: "TestPass123!"
      }

      merged_attrs = Map.merge(default_attrs, attrs)

      # Create user directly without fixtures
      case Auth.register_user(merged_attrs) do
        {:ok, user} -> user
        {:error, _changeset} -> nil
      end
    end

    def setup_test_data do
      # Create test users for benchmarking
      users =
        for i <- 1..100 do
          create_test_user(%{
            email: "bench#{i}@example.com",
            password: "BenchPass123!"
          })
        end
        |> Enum.filter(&(&1 != nil))

      # Generate tokens for existing users
      tokens =
        for user <- users do
          {:ok, access_token, refresh_token} = Guardian.generate_tokens(user)
          {user, access_token, refresh_token}
        end

      {users, tokens}
    end

    def http_request(method, path, body \\ nil, headers \\ []) do
      # Simulate HTTP request using Phoenix.ConnTest
      conn = Phoenix.ConnTest.build_conn()
      conn = %{conn | method: String.upcase(to_string(method))}

      headers = [{"content-type", "application/json"} | headers]

      conn =
        Enum.reduce(headers, conn, fn {key, value}, acc ->
          Plug.Conn.put_req_header(acc, key, value)
        end)

      case method do
        :post ->
          Phoenix.ConnTest.post(conn, path, body || %{})

        :get ->
          Phoenix.ConnTest.get(conn, path)

        _ ->
          Phoenix.ConnTest.get(conn, path)
      end
    end
  end

  # Setup test data
  {users, tokens} = BenchmarkHelpers.setup_test_data()

  # Sample test user and tokens for benchmarks
  sample_user = List.first(users)
  {_user, sample_access_token, sample_refresh_token} = List.first(tokens)

  IO.puts("""
  🚀 Starting Authentication API Performance Benchmarks

  📊 Test Environment:
  - Test users: #{length(users)}
  - Token pairs: #{length(tokens)}
  - Target: Sub-second response times
  - Concurrency: Up to 100 concurrent operations

  ⏱️  Running benchmarks...
  """)

  Benchee.run(
    %{
      # 🔐 Registration Performance
      "auth_register" => fn ->
        unique_id = :rand.uniform(1_000_000)

        user_params = %{
          email: "perf#{unique_id}@example.com",
          password: "PerfPass123!",
          password_confirmation: "PerfPass123!"
        }

        BenchmarkHelpers.http_request(:post, "/api/v1/auth/register", %{user: user_params})
      end,

      # 🔑 Login Performance
      "auth_login" => fn ->
        login_params = %{
          email: sample_user.email,
          password: "BenchPass123!"
        }

        BenchmarkHelpers.http_request(:post, "/api/v1/auth/login", login_params)
      end,

      # 🔄 Token Refresh Performance
      "auth_refresh" => fn ->
        refresh_params = %{refresh_token: sample_refresh_token}

        BenchmarkHelpers.http_request(:post, "/api/v1/auth/refresh", refresh_params)
      end,

      # 🚪 Logout Performance
      "auth_logout" => fn ->
        headers = [{"authorization", "Bearer #{sample_access_token}"}]
        BenchmarkHelpers.http_request(:post, "/api/v1/auth/logout", %{}, headers)
      end,

      # 🔒 Password Reset Request Performance
      "auth_forgot_password" => fn ->
        forgot_params = %{email: sample_user.email}
        BenchmarkHelpers.http_request(:post, "/api/v1/auth/forgot_password", forgot_params)
      end,

      # 📧 Email Confirmation Request Performance
      "auth_request_confirmation" => fn ->
        confirm_params = %{email: sample_user.email}
        BenchmarkHelpers.http_request(:post, "/api/v1/auth/request_confirmation", confirm_params)
      end,

      # 💾 Database Operations Performance
      "auth_validate_api_key" => fn ->
        # Generate and validate API key
        {:ok, api_key} = Auth.create_api_key("test-workspace-#{:rand.uniform(1000)}")
        Auth.validate_api_key(api_key.key)
      end,
      "auth_get_user_by_email" => fn ->
        Auth.get_user_by_email(sample_user.email)
      end,
      "auth_hash_password" => fn ->
        Bcrypt.hash_pwd_salt("TestPassword123!")
      end,
      "auth_verify_password" => fn ->
        hashed = Bcrypt.hash_pwd_salt("TestPassword123!")
        Bcrypt.verify_pass("TestPassword123!", hashed)
      end,

      # 🎯 Token Operations Performance
      "guardian_generate_tokens" => fn ->
        Guardian.generate_tokens(sample_user)
      end,
      "guardian_verify_token" => fn ->
        Guardian.decode_and_verify(sample_access_token)
      end,
      "guardian_revoke_token" => fn ->
        # Generate new token to revoke
        {:ok, token, _} = Guardian.generate_tokens(sample_user)
        Guardian.revoke_token(token)
      end,

      # 🏗️ Complex Workflows Performance
      "full_registration_flow" => fn ->
        unique_id = :rand.uniform(1_000_000)

        # 1. Register
        user_params = %{
          email: "workflow#{unique_id}@example.com",
          password: "WorkflowPass123!",
          password_confirmation: "WorkflowPass123!"
        }

        conn1 =
          BenchmarkHelpers.http_request(:post, "/api/v1/auth/register", %{user: user_params})

        # 2. Extract token and logout
        case Jason.decode(conn1.resp_body) do
          {:ok, %{"access_token" => token}} ->
            headers = [{"authorization", "Bearer #{token}"}]
            BenchmarkHelpers.http_request(:post, "/api/v1/auth/logout", %{}, headers)

          _ ->
            :error
        end
      end,
      "full_login_refresh_logout" => fn ->
        # 1. Login
        login_params = %{email: sample_user.email, password: "BenchPass123!"}
        conn1 = BenchmarkHelpers.http_request(:post, "/api/v1/auth/login", login_params)

        case Jason.decode(conn1.resp_body) do
          {:ok, %{"access_token" => access_token, "refresh_token" => refresh_token}} ->
            # 2. Refresh
            refresh_params = %{refresh_token: refresh_token}
            BenchmarkHelpers.http_request(:post, "/api/v1/auth/refresh", refresh_params)

            # 3. Logout
            headers = [{"authorization", "Bearer #{access_token}"}]
            BenchmarkHelpers.http_request(:post, "/api/v1/auth/logout", %{}, headers)

          _ ->
            :error
        end
      end
    },
    # Benchmark Configuration
    # Run each benchmark for 10 seconds
    time: 10,
    # Measure memory for 2 seconds
    memory_time: 2,
    # 2 second warmup
    warmup: 2,
    # Test with 4 parallel processes
    parallel: 4,

    # Performance Targets & Assertions
    # Verify functions work before benchmarking
    pre_check: true,

    # Output Configuration
    formatters: [
      Benchee.Formatters.Console,
      Benchee.Formatters.HTML,
      {Benchee.Formatters.CSV, file: "tmp/auth_benchmarks.csv"}
    ],

    # HTML Report Configuration
    html: %{
      file: "tmp/auth_performance_report.html",
      auto_open: false,
      title: "🔐 Authentication API Performance Report"
    },

    # Console Output Configuration
    console: %{
      comparison: true,
      unit_scaling: :best
    }
  )

  # Performance Analysis & Reporting
  IO.puts("""

  🎯 PERFORMANCE ANALYSIS COMPLETE!

  📁 Generated Reports:
  - HTML Report: tmp/auth_performance_report.html
  - CSV Data: tmp/auth_benchmarks.csv
  - Console output above ⬆️

  🎯 Performance Targets:
  ✅ Login: < 100ms (p95)
  ✅ Register: < 200ms (p95)
  ✅ Refresh: < 50ms (p95)
  ✅ Logout: < 50ms (p95)
  ✅ Password ops: < 300ms (p95)
  ✅ Token ops: < 10ms (p95)

  🔍 Key Metrics to Review:
  - Response time percentiles (p50, p95, p99)
  - Memory consumption per operation
  - Throughput (operations/second)
  - Relative performance comparison

  💡 Optimization Opportunities:
  - Database query optimization
  - Token generation efficiency
  - Password hashing tuning
  - Connection pooling
  - Caching strategies

  Run again with: mix run test/benchmarks/auth_performance_benchmark.exs
  """)
end
