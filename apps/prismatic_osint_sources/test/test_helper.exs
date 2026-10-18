ExUnit.start(exclude: [:integration, :e2e, :performance])

# Support files are automatically compiled via elixirc_paths in mix.exs
# No need to manually require them

# `PrismaticOsintCore` does not auto-start (see its Application module), so the
# infrastructure that adapters reach for is absent under `mix test` unless it is
# started here. Two pieces are needed:
#
#   * RateLimiter — owns the `:osint_rate_limits` ETS table that every adapter
#     consults before issuing a request. In production
#     `Prismatic.Supervisors.OSINTSupervisor` runs it, but `prismatic` depends on
#     this app, so an umbrella `mix test` runs this suite first, in the same VM.
#     The limiter started here is stopped after the suite, so that OSINTSupervisor
#     can start its own when `prismatic` boots (GitLab #2102). A start while
#     another process owns the table returns `{:error, {:table_owned_by, pid}}`
#     and is warned about below;
#   * CircuitBreakerRegistry — the `:via` registry that `CircuitBreakerMixin`
#     looks up. Without it any adapter using the mixin raises
#     `ArgumentError: unknown registry` on its first call, which made every
#     integration-tagged adapter test unrunnable rather than merely skipped.
#
# Both are started idempotently: `{:error, {:already_started, _}}` is a success,
# because the application supervisor may have started them concurrently.
start_result = fn
  {:ok, _pid} -> :ok
  {:error, {:already_started, _pid}} -> :ok
  {:error, reason} -> {:error, reason}
end

unless Process.whereis(PrismaticOsintCore.Infrastructure.RateLimiter) do
  case PrismaticOsintCore.Infrastructure.RateLimiter.start_link([]) do
    {:ok, limiter} ->
      ExUnit.after_suite(fn _result ->
        if Process.alive?(limiter), do: GenServer.stop(limiter)
      end)

    {:error, {:already_started, _pid}} ->
      :ok

    {:error, reason} ->
      IO.warn("test_helper: RateLimiter did not start: #{inspect(reason)}")
  end
end

unless Process.whereis(PrismaticOsintCore.CircuitBreakerRegistry) do
  registry_spec = [keys: :unique, name: PrismaticOsintCore.CircuitBreakerRegistry]

  case start_result.(Registry.start_link(registry_spec)) do
    :ok ->
      :ok

    {:error, reason} ->
      IO.warn("test_helper: CircuitBreakerRegistry did not start: #{inspect(reason)}")
  end
end

# The registry alone is not enough: the mixin starts each breaker as a child of
# this dynamic supervisor. Both are required together, as the supervisor's own
# moduledoc documents.
unless Process.whereis(PrismaticOsintCore.CircuitBreakerSupervisor) do
  case start_result.(PrismaticOsintCore.CircuitBreakerSupervisor.start_link([])) do
    :ok ->
      :ok

    {:error, reason} ->
      IO.warn("test_helper: CircuitBreakerSupervisor did not start: #{inspect(reason)}")
  end
end

# Configure ExUnit for OSINT adapter testing
ExUnit.configure(
  formatters: [ExUnit.CLIFormatter],
  timeout: 60_000,
  max_failures: :infinity,
  trace: false
)
