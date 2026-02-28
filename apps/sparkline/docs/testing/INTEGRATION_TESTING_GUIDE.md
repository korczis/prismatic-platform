# Sparkline Integration Testing Guide

## 🎯 Overview

This guide documents the comprehensive integration testing framework for Sparkline that ensures:
- **Full Stack Testing**: Complete Phoenix pipeline validation (Router → Controller → JSON → Response)
- **OpenAPISpex Compliance**: Every API response validated against OpenAPI schemas
- **Zero Production Bugs**: Catches missing JSON modules and rendering errors before deployment
- **100% API Coverage**: Every endpoint has integration tests

## 🏗️ Architecture

### Testing Layers

```
┌─────────────────────────────────────────────────────────┐
│                   Integration Tests                      │
│  (Full Stack: Database → Controller → JSON → Response)  │
├─────────────────────────────────────────────────────────┤
│                   Contract Tests                         │
│        (OpenAPISpex Schema Validation)                   │
├─────────────────────────────────────────────────────────┤
│                    Unit Tests                            │
│         (Business Logic with Mocks)                      │
└─────────────────────────────────────────────────────────┘
```

### Key Components

1. **IntegrationCase** (`test/support/integration_case.ex`)
   - Base test case for all integration tests
   - Database sandboxing and transaction isolation
   - Authentication helpers
   - OpenAPI validation utilities

2. **OpenApiValidation** (`test/support/openapi_validation.ex`)
   - Strict schema validation
   - Detailed error reporting
   - Type checking and enum validation
   - Nested object validation

3. **Test Suite Runner** (`test/integration/test_suite.exs`)
   - Orchestrates test execution
   - Coverage validation
   - Performance metrics
   - CI/CD integration

## 📁 Directory Structure

```
test/
├── integration/
│   ├── api/
│   │   └── v1/
│   │       ├── auth_integration_test.exs
│   │       ├── billing_integration_test.exs
│   │       ├── sparkline_analyze_integration_test.exs
│   │       ├── user_integration_test.exs
│   │       └── workspace_integration_test.exs
│   └── test_suite.exs
├── support/
│   ├── integration_case.ex
│   ├── openapi_validation.ex
│   └── openapi_helpers.ex
└── sparkline_web/
    └── contract/
        └── *_contract_test.exs
```

## 🚀 Running Tests

### Full Integration Suite

```bash
# Run all integration tests
mix test.integration

# Run with coverage report
mix test.integration --coverage

# Run specific API tests
mix test.integration --api auth
mix test.integration --api billing

# Run contract tests only
mix test.integration --contract

# Run with performance benchmarks
mix test.integration --perf
```

### Individual Test Files

```bash
# Run specific integration test
mix test test/integration/api/v1/auth_integration_test.exs

# Run with specific tags
mix test --only integration
mix test --only contract

# Run in watch mode
mix test.watch test/integration
```

### CI/CD Pipeline

```bash
# GitHub Actions / GitLab CI
mix test.integration --max-failures 1 --seed 0

# With coverage threshold
mix test.integration --coverage --min-coverage 80
```

## 📝 Writing Integration Tests

### Basic Structure

```elixir
defmodule SparklineWeb.Integration.Api.V1.MyApiIntegrationTest do
  use SparklineWeb.IntegrationCase

  alias SparklineWeb.Schemas.MyApi

  describe "POST /api/v1/endpoint" do
    test "successful request with valid data", %{conn: conn} do
      # Setup test data
      user = create_test_user()
      workspace = create_test_workspace(user)

      # Authenticate
      conn = authenticate_with_jwt(conn, user, workspace)

      # Make request
      conn = json_request(conn, :post, "/api/v1/endpoint", %{
        "data" => "value"
      })

      # Validate response against OpenAPI schema
      response = assert_schema_valid(conn, 201, MyApi.Response)

      # Additional assertions
      assert response["data"]["field"] == "expected_value"

      # Verify database changes
      record = Repo.get_by!(MySchema, field: "value")
      assert record.processed == true
    end

    test "handles error cases properly", %{conn: conn} do
      conn = json_request(conn, :post, "/api/v1/endpoint", %{
        "invalid" => "data"
      })

      response = assert_error_response(conn, 422)
      assert response["error"]["code"] == "validation_error"
    end
  end
end
```

### Testing Authentication Flows

```elixir
describe "Authentication Integration" do
  test "complete auth flow from registration to API usage", %{conn: conn} do
    # Register
    reg_conn = json_request(conn, :post, "/api/v1/auth/register", %{
      "user" => %{
        "email" => "test@example.com",
        "password" => "SecurePass123!",
        "name" => "Test User"
      }
    })

    response = assert_schema_valid(reg_conn, 201, AuthApi.RegisterResponse)
    token = response["data"]["access_token"]

    # Use token for authenticated request
    auth_conn = build_conn()
      |> put_req_header("authorization", "Bearer #{token}")
      |> get("/api/v1/me")

    assert auth_conn.status == 200
  end
end
```

### Testing with Images

```elixir
describe "Image Analysis" do
  test "analyzes image from URL", %{conn: conn} do
    conn = json_request(conn, :post, "/api/sparkline/v1/analyze", %{
      "content" => "Check this out!",
      "platform" => "instagram",
      "image_url" => "https://example.com/image.jpg"
    })

    response = assert_schema_valid(conn, 200, SparklineAnalyzeApi.AnalyzeResponse)

    assert response["data"]["result"]["vision_analysis"]
    assert response["data"]["result"]["vision_analysis"]["confidence"] > 0
  end

  test "handles base64 images", %{conn: conn} do
    base64_image = "data:image/png;base64,..."

    conn = json_request(conn, :post, "/api/sparkline/v1/analyze", %{
      "content" => "Visual content",
      "platform" => "instagram",
      "image" => base64_image
    })

    assert_schema_valid(conn, 200, SparklineAnalyzeApi.AnalyzeResponse)
  end
end
```

## ✅ OpenAPI Validation

### Strict Schema Enforcement

```elixir
# Every response MUST match OpenAPI schema exactly
response = assert_schema_valid(conn, 200, BillingApi.SubscriptionResponse)

# This will fail if:
# - Missing required fields
# - Wrong data types
# - Invalid enum values
# - Extra unexpected fields
# - Nested object validation failures
```

### Custom Validations

```elixir
# Validate specific fields
validate_required_fields!(response, ["id", "status", "plan"])
validate_field_types!(response, %{
  "id" => :string,
  "amount" => :integer,
  "active" => :boolean
})

# Validate enums
validate_enum!(response["status"], ["active", "canceled", "past_due"], "status")

# Validate ranges
validate_range!(response["score"], 0, 100, "score")

# Validate formats
validate_format!(response["email"], :email, "email")
validate_format!(response["id"], :uuid, "id")
```

## 🔍 Debugging Failed Tests

### Verbose Output

```bash
# Run with detailed output
mix test test/integration/api/v1/billing_integration_test.exs --trace

# Capture logs
mix test --no-capture-log
```

### Schema Validation Errors

When OpenAPI validation fails, you'll see detailed errors:

```
OpenAPI Schema Validation Failed for BillingApi.SubscriptionResponse

Validation Errors:
  • data.plan: Expected enum value, got "invalid_plan"
  • data.amount: Expected integer, got string
  • data.features: Missing required field

Actual Data:
{
  "data": {
    "id": "sub_123",
    "plan": "invalid_plan",
    "amount": "29.99"
  }
}
```

### Database State

```elixir
# Inspect database state in tests
test "debug database state", %{conn: conn} do
  # ... make requests ...

  # Check what's in the database
  IO.inspect(Repo.all(User), label: "Users")
  IO.inspect(Repo.all(Workspace), label: "Workspaces")

  # Use IEx.pry() for interactive debugging
  require IEx; IEx.pry()
end
```

## 📊 Coverage Reports

### Generate Coverage Report

```bash
# Generate HTML coverage report
MIX_ENV=test mix coveralls.html

# View report
open cover/excoveralls.html
```

### Coverage Requirements

- **Overall**: Minimum 80% coverage
- **Controllers**: 100% coverage required
- **JSON Views**: 100% coverage required
- **OpenAPI Schemas**: 100% coverage required

## 🚨 CI/CD Integration

### GitHub Actions

```yaml
name: Integration Tests

on: [push, pull_request]

jobs:
  integration_tests:
    runs-on: ubuntu-latest

    services:
      postgres:
        image: postgres:14
        env:
          POSTGRES_PASSWORD: postgres
        options: >-
          --health-cmd pg_isready
          --health-interval 10s
          --health-timeout 5s
          --health-retries 5

      redis:
        image: redis:7
        options: >-
          --health-cmd "redis-cli ping"
          --health-interval 10s
          --health-timeout 5s
          --health-retries 5

    steps:
      - uses: actions/checkout@v3

      - name: Setup Elixir
        uses: erlef/setup-beam@v1
        with:
          elixir-version: '1.15'
          otp-version: '26'

      - name: Install dependencies
        run: mix deps.get

      - name: Setup database
        run: |
          mix ecto.create
          mix ecto.migrate

      - name: Run integration tests
        run: mix test.integration --coverage

      - name: Check OpenAPI compliance
        run: mix test.integration --contract
```

### Pre-commit Hook

```bash
#!/bin/bash
# .githooks/pre-commit-integration

# Run fast contract tests before commit
mix test.integration --contract --max-failures 1

if [ $? -ne 0 ]; then
  echo "❌ Integration tests failed. Commit blocked."
  exit 1
fi

echo "✅ Integration tests passed"
```

## 🎯 Best Practices

### 1. Always Test Full Stack

```elixir
# ❌ BAD: Using mocks skips JSON rendering
Mox.expect(BillingMock, :get_subscription, fn _ ->
  {:ok, %{plan: "free"}}
end)

# ✅ GOOD: Test through entire pipeline
conn = get(conn, "/api/v1/billing/subscription")
response = assert_schema_valid(conn, 200, BillingApi.SubscriptionResponse)
```

### 2. Validate OpenAPI Compliance

```elixir
# ❌ BAD: Just checking status code
assert conn.status == 200

# ✅ GOOD: Validate against schema
response = assert_schema_valid(conn, 200, MyApi.Response)
```

### 3. Test Error Scenarios

```elixir
# Test all error cases
test "handles payment failure", %{conn: conn} do
  conn = json_request(conn, :post, "/api/v1/billing/payment", %{
    "card" => "4000000000000002"  # Card that triggers decline
  })

  response = assert_error_response(conn, 402)
  assert response["error"]["code"] == "payment_failed"
end
```

### 4. Use Database Transactions

```elixir
# Each test runs in isolation
setup tags do
  :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)

  unless tags[:async] == false do
    Ecto.Adapters.SQL.Sandbox.mode(Repo, {:shared, self()})
  end

  {:ok, conn: build_conn()}
end
```

### 5. Test Concurrent Scenarios

```elixir
test "handles concurrent updates", %{conn: conn} do
  tasks = for _ <- 1..10 do
    Task.async(fn ->
      json_request(build_conn(), :post, "/api/v1/endpoint", %{})
    end)
  end

  results = Task.await_many(tasks)

  # Verify no race conditions
  assert Enum.all?(results, &(&1.status in [200, 201]))
end
```

## 🔒 Security Testing

### Authentication Tests

```elixir
test "requires authentication", %{conn: conn} do
  # No auth header
  conn = get(conn, "/api/v1/protected")
  assert_error_response(conn, 401, "Authentication required")
end

test "rejects invalid tokens", %{conn: conn} do
  conn = put_req_header(conn, "authorization", "Bearer invalid.token.here")
  conn = get(conn, "/api/v1/protected")
  assert_error_response(conn, 401, "Invalid token")
end
```

### Input Validation

```elixir
test "prevents SQL injection", %{conn: conn} do
  conn = json_request(conn, :post, "/api/v1/search", %{
    "query" => "'; DROP TABLE users; --"
  })

  # Should handle safely
  assert conn.status in [200, 400]

  # Verify database intact
  assert Repo.aggregate(User, :count) > 0
end
```

## 📈 Performance Testing

```elixir
test "handles load efficiently", %{conn: conn} do
  # Measure response times
  times = for _ <- 1..100 do
    {time, _conn} = :timer.tc(fn ->
      get(build_conn(), "/api/v1/health")
    end)
    time / 1000  # Convert to ms
  end

  avg_time = Enum.sum(times) / length(times)
  p95_time = Enum.at(Enum.sort(times), round(length(times) * 0.95))

  # Assert performance requirements
  assert avg_time < 100  # Average under 100ms
  assert p95_time < 200  # P95 under 200ms
end
```

## 🚦 Monitoring Integration Tests

### Test Metrics

- **Pass Rate**: Track percentage of passing tests over time
- **Flaky Tests**: Identify tests that fail intermittently
- **Execution Time**: Monitor test suite duration
- **Coverage Trend**: Track coverage percentage changes

### Alerting

- Alert on test failures in main branch
- Alert on coverage drops below threshold
- Alert on test execution time increases

## 🛠️ Troubleshooting

### Common Issues

1. **Database Connection Errors**
   ```bash
   # Ensure PostgreSQL is running
   pg_ctl status

   # Reset test database
   MIX_ENV=test mix ecto.reset
   ```

2. **Async Test Conflicts**
   ```elixir
   # Use async: false for tests that conflict
   use SparklineWeb.IntegrationCase, async: false
   ```

3. **Mock/Stub Issues**
   ```elixir
   # Ensure mocks are properly configured
   setup do
     Mox.verify_on_exit!()
   end
   ```

4. **Timeout Issues**
   ```elixir
   # Increase timeout for slow tests
   @tag timeout: 60_000
   test "slow operation", %{conn: conn} do
     # ...
   end
   ```

## 📚 Additional Resources

- [ExUnit Documentation](https://hexdocs.pm/ex_unit)
- [Phoenix Testing Guide](https://hexdocs.pm/phoenix/testing.html)
- [OpenAPISpex Documentation](https://hexdocs.pm/open_api_spex)
- [Ecto Sandbox Documentation](https://hexdocs.pm/ecto_sql/Ecto.Adapters.SQL.Sandbox.html)

## 🎯 Success Metrics

The integration testing framework is successful when:

- ✅ 100% of API endpoints have integration tests
- ✅ All responses validate against OpenAPI schemas
- ✅ Zero JSON rendering errors in production
- ✅ Test suite runs in under 5 minutes
- ✅ Coverage exceeds 80% overall
- ✅ No flaky tests in CI/CD pipeline

---

*Last Updated: January 2025*
*Framework Version: 1.0.0*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
