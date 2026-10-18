defmodule Prismatic.OSINT.CzechLegal.Clients.SharedRateLimitTest do
  @moduledoc """
  Regression (GitLab #2094, item 12): `Base.rate_limit/1` waited inside the
  calling process only (`Process.send_after(self(), ...)` and a `receive`), so
  callers running at the same time all waited the same delay and then sent
  their requests together: the public register and ISIR saw bursts, not one
  request per interval.

  `Base.rate_limit/2` now reserves a slot of its source in
  `Clients.RateLimiter`, which hands slots out one at a time, and refuses with
  `{:error, :rate_limiter_not_started}` when the limiter is not running.

  Each test uses a source of its own (`{__MODULE__, ref}`), so slots left by
  other tests or by the application never delay it. The limiter is registered
  under its module name and one test stops it, so the module runs
  synchronously.
  """
  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.OSINT.CzechLegal.Clients.Base
  alias Prismatic.OSINT.CzechLegal.Clients.CommercialRegister
  alias Prismatic.OSINT.CzechLegal.Clients.RateLimiter

  @osint_supervisor Prismatic.Supervisors.OSINTSupervisor
  # Long enough that the five reservations reach the limiter within one
  # interval of each other even on a loaded machine; the lower bound below
  # depends on it.
  @interval 250
  @callers 5

  setup do
    # OSINTSupervisor runs the limiter in the application tree; outside it the
    # test starts its own.
    Process.whereis(RateLimiter) || start_supervised!(RateLimiter)
    %{source: {__MODULE__, make_ref()}}
  end

  # Takes the limiter down for one test. The application's one is brought
  # back afterwards, so the rest of the suite still finds it; the one this
  # module's setup started is simply stopped.
  defp stop_rate_limiter do
    cond do
      is_nil(Process.whereis(RateLimiter)) ->
        :ok

      application_limiter?() ->
        :ok = Supervisor.terminate_child(@osint_supervisor, RateLimiter)

        on_exit(fn ->
          {:ok, _pid} = Supervisor.restart_child(@osint_supervisor, RateLimiter)
        end)

      true ->
        case stop_supervised(RateLimiter) do
          :ok ->
            :ok

          {:error, :not_found} ->
            flunk("RateLimiter runs under neither OSINTSupervisor nor this test")
        end
    end
  end

  defp application_limiter? do
    case Process.whereis(@osint_supervisor) do
      nil ->
        false

      supervisor ->
        supervisor
        |> Supervisor.which_children()
        |> Enum.any?(&match?({RateLimiter, pid, _type, _modules} when is_pid(pid), &1))
    end
  end

  defp concurrently(fun) do
    1..@callers
    |> Enum.map(fn _caller -> Task.async(fun) end)
    |> Task.await_many(10_000)
  end

  describe "RateLimiter.reserve/2" do
    test "callers asking at the same time get slots one interval apart", %{source: source} do
      waits =
        concurrently(fn ->
          assert {:ok, wait_ms} = RateLimiter.reserve(source, @interval)
          wait_ms
        end)

      sorted = Enum.sort(waits)
      assert hd(sorted) == 0

      # Slot k is k intervals after the first; the wait is that, less the few
      # milliseconds between the first reservation and this one.
      for {wait_ms, k} <- Enum.with_index(sorted) do
        assert wait_ms <= k * @interval
        assert wait_ms > (k - 1) * @interval
      end
    end

    test "distinct sources do not wait for each other", %{source: source} do
      other = {__MODULE__, make_ref()}

      assert {:ok, 0} = RateLimiter.reserve(source, 1_000)
      assert {:ok, wait_ms} = RateLimiter.reserve(source, 1_000)
      assert wait_ms > 500

      assert {:ok, 0} = RateLimiter.reserve(other, 1_000)
    end
  end

  describe "Base.rate_limit/2" do
    test "concurrent callers of one source are released one interval apart", %{source: source} do
      started = System.monotonic_time(:millisecond)

      released =
        concurrently(fn ->
          assert :ok = Base.rate_limit(source, @interval)
          System.monotonic_time(:millisecond)
        end)

      # The per-process wait released all of them about one interval after
      # the start. Shared slots release the last no earlier than four
      # intervals after it.
      assert Enum.max(released) - started >= (@callers - 1) * @interval
    end

    test "the first request of a source is not delayed", %{source: source} do
      started = System.monotonic_time(:millisecond)
      assert :ok = Base.rate_limit(source, 5_000)
      assert System.monotonic_time(:millisecond) - started < 1_000
    end

    test "without the limiter it refuses instead of sending unspaced", %{source: source} do
      stop_rate_limiter()
      refute Process.whereis(RateLimiter)

      assert {:error, :rate_limiter_not_started} = Base.rate_limit(source, @interval)
    end
  end

  describe "a client without the limiter" do
    @tag :capture_log
    test "the public register lookup is an error and sends no request" do
      test_pid = self()

      stub(fn conn ->
        send(test_pid, {:request_to, conn.host})
        Plug.Conn.send_resp(conn, 500, "")
      end)

      stop_rate_limiter()

      assert {:error, :rate_limiter_not_started} = CommercialRegister.search_by_ico("27927822")
      refute_received {:request_to, _host}
    end
  end
end
