ExUnit.start(exclude: [:integration, :e2e, :performance])

# Load test support files
Code.require_file("support/adapter_test_case.ex", __DIR__)
Code.require_file("support/contract_test.ex", __DIR__)
Code.require_file("support/mock_http.ex", __DIR__)
Code.require_file("support/fixtures/adapter_registry.ex", __DIR__)
Code.require_file("support/fixtures/test_data.ex", __DIR__)

# Start RateLimiter for tests
case Process.whereis(PrismaticOsintCore.Infrastructure.RateLimiter) do
  nil ->
    {:ok, _} = PrismaticOsintCore.Infrastructure.RateLimiter.start_link([])

  _pid ->
    :ok
end

# Configure ExUnit for OSINT adapter testing
ExUnit.configure(
  formatters: [ExUnit.CLIFormatter],
  timeout: 60_000,
  max_failures: :infinity,
  trace: false
)
