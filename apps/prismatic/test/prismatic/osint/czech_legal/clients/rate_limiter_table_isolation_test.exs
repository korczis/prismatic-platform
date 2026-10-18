defmodule Prismatic.OSINT.CzechLegal.Clients.RateLimiterTableIsolationTest do
  @moduledoc """
  Regression (GitLab #2094, item 8): `Prismatic.OSINT.CzechLegal.Clients.RateLimiter`
  and `Prismatic.OSINT.RateLimiter` both created the named ETS table
  `:osint_rate_limits`. Whichever started second failed in `init/1`, and the
  client limiter's `check_rate/2` wrote its 4-tuples into the general limiter's
  table, whose refill expects 5-tuples and crashed with a `FunctionClauseError`.

  Since GitLab #2102 the general limiter process is
  `PrismaticOsintCore.Infrastructure.RateLimiter`; `Prismatic.OSINT.RateLimiter`
  only delegates to it, so the general side here is the core module.

  Both limiters register under their module names, so this module runs
  synchronously.
  """
  use ExUnit.Case, async: false

  alias Prismatic.OSINT.CzechLegal.Clients.RateLimiter, as: ClientRateLimiter
  alias PrismaticOsintCore.Infrastructure.RateLimiter, as: GeneralRateLimiter

  @general_table :osint_rate_limits
  @client_table :osint_czech_legal_rate_limits
  @osint_supervisor Prismatic.Supervisors.OSINTSupervisor

  setup do
    general = Process.whereis(GeneralRateLimiter) || start_supervised!(GeneralRateLimiter)
    %{general: general}
  end

  # OSINTSupervisor runs the client limiter in the application tree; outside it
  # the test starts its own.
  defp client_limiter do
    Process.whereis(ClientRateLimiter) || start_supervised!(ClientRateLimiter)
  end

  # Takes the application's client limiter down for one test and brings it back
  # afterwards, so the rest of the suite still finds it.
  defp stop_client_limiter do
    if Process.whereis(ClientRateLimiter) do
      :ok = Supervisor.terminate_child(@osint_supervisor, ClientRateLimiter)

      on_exit(fn ->
        {:ok, _pid} = Supervisor.restart_child(@osint_supervisor, ClientRateLimiter)
      end)
    end
  end

  # Returns once :refill_tokens has been handled; exits if it killed the limiter.
  defp refill_general(general) do
    ref = Process.monitor(general)
    send(general, :refill_tokens)
    _state = :sys.get_state(general)
    refute_received {:DOWN, ^ref, :process, ^general, _reason}
    assert Process.whereis(GeneralRateLimiter) == general
  end

  test "both limiters run side by side", %{general: general} do
    client = client_limiter()

    assert Process.alive?(general)
    assert Process.alive?(client)
  end

  test "client rows stay out of the general table and survive the general refill",
       %{general: general} do
    client_limiter()
    # The application's table outlives a single test; start from no bucket.
    :ets.delete(@client_table, __MODULE__)

    assert :ok = ClientRateLimiter.check_rate(__MODULE__, {5, :second})
    # A first check fills the bucket and spends nothing, so the row is at its
    # maximum and the client limiter's own refill cannot change it either.
    expected = {:ok, %{tokens: 10, max_tokens: 10, refill_rate: 5, refill_unit: :second}}
    assert ClientRateLimiter.get_stats(__MODULE__) == expected

    assert :ets.lookup(@general_table, __MODULE__) == []

    refill_general(general)
    assert ClientRateLimiter.get_stats(__MODULE__) == expected
  end

  # The production shape: the Czech legal clients call check_rate/2 while the
  # client limiter is not running and the general limiter is.
  test "without its process the client limiter refuses and leaves the general table alone",
       %{general: general} do
    stop_client_limiter()
    refute Process.whereis(ClientRateLimiter)

    assert {:error, :rate_limiter_not_started} =
             ClientRateLimiter.check_rate(__MODULE__, {5, :second})

    assert {:error, :rate_limiter_not_started} = ClientRateLimiter.get_stats(__MODULE__)
    assert :ets.lookup(@general_table, __MODULE__) == []

    refill_general(general)
  end
end
