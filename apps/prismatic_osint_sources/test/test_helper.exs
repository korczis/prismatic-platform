ExUnit.start(exclude: [:integration, :e2e, :performance])

# Support files are automatically compiled via elixirc_paths in mix.exs
# No need to manually require them

# Start RateLimiter for tests if not already started by the application supervisor.
# Guard against race conditions where the GenServer may be starting concurrently.
try do
  case Process.whereis(PrismaticOsintCore.Infrastructure.RateLimiter) do
    nil ->
      case PrismaticOsintCore.Infrastructure.RateLimiter.start_link([]) do
        {:ok, _} -> :ok
        {:error, {:already_started, _}} -> :ok
      end

    _pid ->
      :ok
  end
rescue
  _ -> :ok
end

# Configure ExUnit for OSINT adapter testing
ExUnit.configure(
  formatters: [ExUnit.CLIFormatter],
  timeout: 60_000,
  max_failures: :infinity,
  trace: false
)
