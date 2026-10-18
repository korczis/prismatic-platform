defmodule PrismaticOsintCore.Infrastructure.RateLimiterTest do
  # The limiter registers under its module name and owns the named table
  # :osint_rate_limits. In an umbrella run that includes `prismatic` the
  # application already runs it (Prismatic.Supervisors.OSINTSupervisor); alone,
  # this app does not start it (auto_start is false in test), so the test starts
  # it under the test supervisor. Either way there is one shared owner, so this
  # module is synchronous. The previous setup stopped a limiter it had started
  # with GenServer.stop/1 from an async test, deleting the table under any test
  # running beside it.
  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  # Doctests disabled - module examples in @moduledoc use shorthand module names
  # (e.g., RateLimiter.check_rate_limit instead of PrismaticOsintCore.Infrastructure.RateLimiter.check_rate_limit)
  # for readability. The functionality is fully tested via explicit unit tests below.
  # doctest PrismaticOsintCore.Infrastructure.RateLimiter

  alias PrismaticOsintCore.Infrastructure.RateLimiter

  @table :osint_rate_limits

  setup do
    limiter = Process.whereis(RateLimiter) || start_supervised!(RateLimiter)
    %{limiter: limiter}
  end

  describe "check_rate_limit/1" do
    test "returns :ok for unknown sources (initializes with defaults)" do
      # Unknown sources get initialized with default config
      assert :ok = RateLimiter.check_rate_limit("test_source_#{System.unique_integer()}")
    end
  end

  # Regression (GitLab #2102): init/1 used to adopt an :osint_rate_limits table
  # that another process owned and re-seed every configured bucket in it. With
  # two limiter modules declaring the same table, the second one to start reset
  # the running limiter's buckets and depended on a table that died with its
  # real owner.
  describe "a second owner of :osint_rate_limits" do
    test "is refused by init/1, which leaves the running limiter's buckets alone",
         %{limiter: limiter} do
      assert :ets.info(@table, :owner) == limiter

      [original] = :ets.lookup(@table, "default")

      on_exit(fn ->
        if :ets.whereis(@table) != :undefined, do: :ets.insert(@table, original)
      end)

      # An emptied bucket that the 1 s refill cannot change (refill rate 0).
      drained = {"default", +0.0, 10, 0, System.monotonic_time(:millisecond)}
      :ets.insert(@table, drained)

      capture_log(fn ->
        assert {:stop, {:table_owned_by, ^limiter}} = RateLimiter.init([])
      end)

      assert [{"default", +0.0, 10, 0, _refilled_at}] = :ets.lookup(@table, "default")
    end

    test "cannot start as a second, unnamed limiter process", %{limiter: limiter} do
      capture_log(fn ->
        assert {:error, {:table_owned_by, ^limiter}} = GenServer.start(RateLimiter, [])
      end)

      assert Process.alive?(limiter)
      assert :ets.info(@table, :owner) == limiter
    end

    test "start_link/1 reports the running limiter instead of starting a second one",
         %{limiter: limiter} do
      assert {:error, {:already_started, ^limiter}} = RateLimiter.start_link([])
    end
  end
end
