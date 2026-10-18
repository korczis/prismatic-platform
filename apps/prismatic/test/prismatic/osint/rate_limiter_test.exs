defmodule Prismatic.OSINT.RateLimiterTest do
  @moduledoc """
  Regression (GitLab #2102): `Prismatic.OSINT.RateLimiter` and
  `PrismaticOsintCore.Infrastructure.RateLimiter` were two copies of one GenServer,
  and both created the named ETS table `:osint_rate_limits`. Only the prismatic
  copy was supervised, so the core module's callers (EU institution and
  osint_sources adapters) worked only because the prismatic copy happened to own
  and refill the same table, and a second start either crashed or reset every
  bucket.

  Now the core limiter is the one process, supervised by `OSINTSupervisor`, and
  the prismatic module delegates to it. The previous doctest-only file ran
  `doctest Prismatic.OSINT.RateLimiter` over iex examples with illustrative
  values that could not pass; the facade has no such examples.

  The limiter and its table are named and shared by the whole VM, so this module
  runs synchronously.
  """
  use ExUnit.Case, async: false

  alias Prismatic.OSINT.RateLimiter
  alias Prismatic.Supervisors.OSINTSupervisor
  alias PrismaticOsintCore.Infrastructure.RateLimiter, as: CoreRateLimiter

  @table :osint_rate_limits

  describe "ownership of :osint_rate_limits" do
    test "the core limiter under OSINTSupervisor is the table's only owner" do
      children = Supervisor.which_children(OSINTSupervisor)

      assert {CoreRateLimiter, pid, :worker, _modules} =
               List.keyfind(children, CoreRateLimiter, 0)

      assert is_pid(pid)
      assert Process.whereis(CoreRateLimiter) == pid
      assert :ets.info(@table, :owner) == pid

      refute List.keymember?(children, RateLimiter, 0)
      refute Process.whereis(RateLimiter)
    end

    test "the prismatic module has no process or init/1 that could own a second table" do
      Code.ensure_loaded!(RateLimiter)

      refute function_exported?(RateLimiter, :start_link, 1)
      refute function_exported?(RateLimiter, :child_spec, 1)
      refute function_exported?(RateLimiter, :init, 1)
    end
  end

  describe "delegation to the core limiter" do
    # The core limiter's 1 s refill snapshots and rewrites every row, so it could
    # undo a spent token or turn 10 into 10.0 mid-test. All limiter functions
    # read and write ETS directly, so suspending the process only stops refills.
    setup do
      source = "rate_limiter_test_#{System.unique_integer([:positive])}"
      limiter = Process.whereis(CoreRateLimiter)
      assert is_pid(limiter), "OSINTSupervisor must run the core limiter"
      :ok = :sys.suspend(limiter)

      on_exit(fn ->
        delete_bucket(source)
        if Process.alive?(limiter), do: :sys.resume(limiter)
      end)

      %{source: source}
    end

    # A refill rate of 0 is a second guard on the bucket's token count.
    defp put_bucket(source, tokens) do
      :ets.insert(@table, {source, tokens, 10, 0, System.monotonic_time(:millisecond)})
    end

    defp delete_bucket(source) do
      if :ets.whereis(@table) != :undefined, do: :ets.delete(@table, source)
    end

    test "check_rate_limit/1 spends the core bucket", %{source: source} do
      put_bucket(source, 1.0)

      assert :ok = RateLimiter.check_rate_limit(source)
      assert %{current_tokens: +0.0} = CoreRateLimiter.get_status(source)
      assert {:error, :rate_limited} = RateLimiter.check_rate_limit(source)
    end

    test "wait_for_rate_limit/2 times out on an empty core bucket", %{source: source} do
      put_bucket(source, 0.0)

      assert {:error, :timeout} =
               RateLimiter.wait_for_rate_limit(source, timeout: 50, poll_interval: 10)
    end

    test "get_status/1, reset/1 and list_all/0 read and write the same bucket",
         %{source: source} do
      put_bucket(source, 0.0)

      assert RateLimiter.get_status(source) == CoreRateLimiter.get_status(source)
      assert :ok = RateLimiter.reset(source)
      assert %{current_tokens: 10, max_tokens: 10} = CoreRateLimiter.get_status(source)
      assert Enum.any?(RateLimiter.list_all(), &(&1.source == source))
    end
  end
end
