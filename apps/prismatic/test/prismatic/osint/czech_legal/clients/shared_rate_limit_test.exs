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
  # Interval of the dead-caller tests; see their describe block.
  @dead_interval 10_000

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
      test_pid = self()

      # Each caller stays alive until every caller has its slot, as a caller of
      # Base.rate_limit/2 does while it waits: a caller that dies before its
      # slot comes gives the slot back (GitLab #2115), so callers that exited
      # right after reserving would hand their slots on to the next one.
      callers =
        for _caller <- 1..@callers do
          Task.async(fn ->
            assert {:ok, wait_ms} = RateLimiter.reserve(source, @interval)
            send(test_pid, {:reserved, self()})

            receive do
              :release -> wait_ms
            end
          end)
        end

      for %Task{pid: pid} <- callers, do: assert_receive({:reserved, ^pid}, 10_000)
      for %Task{pid: pid} <- callers, do: send(pid, :release)

      sorted = callers |> Task.await_many(10_000) |> Enum.sort()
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

  # Regression (GitLab #2115, item 2): a slot reserved by a caller that was
  # killed while it waited stayed taken, so every later caller of the source
  # waited one interval longer than it needed to.
  #
  # reserve/2 only computes a wait and nothing here sleeps, so the interval can
  # be long: the bounds below leave half an interval (5 s) for the machine to
  # be slow between two reservations.
  describe "RateLimiter.reserve/2 and a caller that dies" do
    test "a caller killed while it waits does not keep its slot", %{source: source} do
      assert {:ok, 0} = RateLimiter.reserve(source, @dead_interval)
      waiter = start_waiter(source, @dead_interval)
      assert_receive {:reserved, ^waiter, {:ok, waiter_wait}}, 5_000
      assert waiter_wait > div(@dead_interval, 2)

      kill(waiter)

      # The dead waiter's slot, one interval after the first, goes to the next
      # caller instead of the slot after it.
      assert {:ok, wait_ms} = RateLimiter.reserve(source, @dead_interval)
      assert wait_ms <= @dead_interval
      assert wait_ms > div(@dead_interval, 2)
    end

    test "a caller still waiting keeps its slot", %{source: source} do
      assert {:ok, 0} = RateLimiter.reserve(source, @dead_interval)
      waiter = start_waiter(source, @dead_interval)
      on_exit(fn -> Process.exit(waiter, :kill) end)
      assert_receive {:reserved, ^waiter, {:ok, _waiter_wait}}, 5_000

      assert {:ok, wait_ms} = RateLimiter.reserve(source, @dead_interval)
      assert wait_ms > div(@dead_interval * 3, 2)
    end

    test "a caller that dies after its slot came keeps it for one interval", %{source: source} do
      # Its slot is now, so its request may already have gone out.
      waiter = start_waiter(source, @dead_interval)
      assert_receive {:reserved, ^waiter, {:ok, 0}}, 5_000

      kill(waiter)

      assert {:ok, wait_ms} = RateLimiter.reserve(source, @dead_interval)
      assert wait_ms > div(@dead_interval, 2)
    end

    test "a freed slot too short for the next interval is not taken", %{source: source} do
      # Slots at 0, 1 and 2 intervals; the one at 1 is freed. A request that
      # needs two intervals would overlap the slot at 2, so it goes after it.
      assert {:ok, 0} = RateLimiter.reserve(source, @dead_interval)
      freed = start_waiter(source, @dead_interval)
      assert_receive {:reserved, ^freed, {:ok, _freed_wait}}, 5_000
      kept = start_waiter(source, @dead_interval)
      on_exit(fn -> Process.exit(kept, :kill) end)
      assert_receive {:reserved, ^kept, {:ok, _kept_wait}}, 5_000

      kill(freed)

      assert {:ok, wait_ms} = RateLimiter.reserve(source, @dead_interval * 2)
      assert wait_ms > div(@dead_interval * 5, 2)
    end

    test "the refill tick drops the slots of dead callers", %{source: source} do
      waiter = start_waiter(source, @dead_interval)
      assert_receive {:reserved, ^waiter, {:ok, 0}}, 5_000
      later = start_waiter(source, @dead_interval)
      assert_receive {:reserved, ^later, {:ok, _later_wait}}, 5_000

      kill(later)

      # The tick runs on a copy of the limiter's state, in a task: a
      # :refill_tokens sent to the shared limiter would leave it a second
      # refill timer for the rest of the run.
      state = :sys.get_state(RateLimiter)

      assert {:noreply, %{reservations: reservations}} =
               Task.await(Task.async(fn -> RateLimiter.handle_info(:refill_tokens, state) end))

      # The slot that has come stays; the dead caller's future slot is gone.
      assert [{_slot, @dead_interval, ^waiter}] = Map.fetch!(reservations, source)
    end
  end

  # Reserves a slot of `source`, reports it to the test and then waits to be
  # killed, as a caller of Base.rate_limit/2 waits for its slot. Not linked, so
  # killing it does not take the test down.
  defp start_waiter(source, interval_ms) do
    test_pid = self()

    spawn(fn ->
      send(test_pid, {:reserved, self(), RateLimiter.reserve(source, interval_ms)})

      receive do
        :never_sent -> :ok
      end
    end)
  end

  # Returns once `pid` is dead, so the reservation that follows sees it dead.
  defp kill(pid) do
    ref = Process.monitor(pid)
    Process.exit(pid, :kill)
    assert_receive {:DOWN, ^ref, :process, ^pid, :killed}, 5_000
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
