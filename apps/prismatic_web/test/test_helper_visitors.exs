# Test Helper for Visitors Dashboard Tests
# Ensures all necessary test support modules are available

# Load authentication helpers if not already loaded
Code.require_file("support/auth_helpers.ex", __DIR__)

# Configure test environment for visitor tests
Application.put_env(:prismatic_web, :demo_customer_id, "test_demo_customer")
Application.put_env(:prismatic_web, :test_auth_email, "test@example.com")
Application.put_env(:prismatic_web, :test_auth_password, "secure_test_password_123")

# Configure Wallaby for E2E tests (if available)
if Code.ensure_loaded?(Wallaby) do
  Application.put_env(:wallaby, :base_url, "http://localhost:4002")
  Application.put_env(:wallaby, :screenshot_on_failure, true)
  Application.put_env(:wallaby, :max_wait_time, 5_000)
end

# Configure property test settings
ExUnit.configure(
  max_runs: "PROPERTY_TEST_RUNS" |> System.get_env("100") |> String.to_integer(),
  seed: "TEST_SEED" |> System.get_env("0") |> String.to_integer()
)

IO.puts("\n🏹 ARCHER SUPREME: Visitors Dashboard Test Suite Initialized")
IO.puts("   - Unit Tests: ✅ Ready")
IO.puts("   - Integration Tests: ✅ Ready")
IO.puts("   - E2E Tests: #{if Code.ensure_loaded?(Wallaby), do: "✅ Ready", else: "⚠️  Wallaby not available"}")
IO.puts("   - Property Tests: ✅ Ready (#{Application.get_env(:ex_unit, :max_runs, 100)} runs)")
IO.puts("   - Benchmarks: ✅ Ready\n")
