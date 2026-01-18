ExUnit.start(exclude: [:integration, :e2e, :performance])

# Support files are automatically compiled via elixirc_paths in mix.exs
# No need to manually require them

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
