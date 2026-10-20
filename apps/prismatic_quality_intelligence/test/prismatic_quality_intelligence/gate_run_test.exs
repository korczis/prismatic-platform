defmodule PrismaticQualityIntelligence.GateRunTest do
  @moduledoc """
  Guards #2126: heal and GitLab sync used to run the quality gates inside the
  PrismaticQualityIntelligence GenServer. Once the gates really executed (#2088) a run held
  the process for up to about ten minutes, and every other call, including `get_status/0`
  with its 5 s timeout, exited in its caller meanwhile.

  Each test starts its own unnamed instance under its own `Task.Supervisor`; the app-level
  singleton is never touched. The gate run is a `:quality_gates_runner` function that
  reports `{:gates_started, pid}` and then blocks until it receives `:release`, so a run
  stays "in flight" for exactly as long as a test needs it to. Nothing spawns `mix`.
  """

  use ExUnit.Case, async: true

  import ExUnit.CaptureLog

  alias PrismaticQualityIntelligence, as: QI

  defmodule GateCrash do
    defexception message: "injected gate-run crash"
  end

  # Shorter than get_status/0's own 5 s timeout: an answer must not depend on the gate run.
  @status_timeout 1_000

  setup do
    {:ok, task_supervisor: start_supervised!(Task.Supervisor)}
  end

  defp clean_gates do
    {:ok, %{gates: [%{name: :format, status: :pass, output: "", metadata: %{}}]}}
  end

  # Reports the gate-run task to the test process, then blocks until released.
  defp blocking_runner(test_pid) do
    fn ->
      send(test_pid, {:gates_started, self()})

      receive do
        :release -> clean_gates()
      end
    end
  end

  defp qi_opts(context, extra_opts) do
    Keyword.merge(
      [
        name: nil,
        task_supervisor: context.task_supervisor,
        scheduled_evolution_enabled: false,
        scheduled_healing_enabled: false,
        scheduled_gitlab_sync_enabled: false,
        gitlab_config: %{token: nil, project_id: "x", base_url: "x"},
        quality_gates_runner: blocking_runner(self()),
        formatter: fn -> flunk("no test here may run the formatter") end
      ],
      extra_opts
    )
  end

  defp start_qi(context, extra_opts) do
    opts = qi_opts(context, extra_opts)
    start_supervised!(%{id: make_ref(), start: {QI, :start_link, [opts]}, restart: :temporary})
  end

  defp status(pid) do
    assert {:ok, status} = GenServer.call(pid, :get_status, @status_timeout)
    status
  end

  # A heal or sync whose caller waits in a separate process, as heal/2 and sync_gitlab/1 do.
  defp async_call(pid, request) do
    Task.async(fn -> GenServer.call(pid, request, 10_000) end)
  end

  describe "get_status/0 while a gate run is in flight" do
    test "answers within its timeout and reports the run", context do
      pid = start_qi(context, [])

      caller = async_call(pid, {:heal, [], [dry_run: true]})
      assert_receive {:gates_started, gate_pid}, 2_000

      status = status(pid)
      assert status.gate_run_in_progress
      assert %{kind: :heal, origin: :explicit, started_at: %DateTime{}} = status.gate_run
      assert is_integer(status.gate_run.running_ms)
      assert status.last_gate_run == nil

      # The other calls answer too.
      assert {:ok, _predictions} = GenServer.call(pid, {:predict, 24}, @status_timeout)

      send(gate_pid, :release)

      # The waiting caller still gets the heal result itself.
      assert {:ok, result} = Task.await(caller)
      assert result.gate_verdict == :complete
      assert result.origin == :explicit

      status = status(pid)
      refute status.gate_run_in_progress
      assert status.gate_run == nil
      assert %{kind: :heal, outcome: :ok, gate_verdict: :complete} = status.last_gate_run
      assert status.metrics.healings_count == 1
      assert %DateTime{} = status.last_healing
    end
  end

  describe "one gate run at a time" do
    test "a second heal or sync during a run is refused, not run in parallel", context do
      pid = start_qi(context, gitlab_config: %{token: "t", project_id: "x", base_url: "x"})

      first = async_call(pid, {:heal, [], [dry_run: true]})
      assert_receive {:gates_started, gate_pid}, 2_000

      assert {:error, :already_running} =
               GenServer.call(pid, {:heal, [], [dry_run: true]}, @status_timeout)

      assert {:error, :already_running} =
               GenServer.call(pid, {:sync_gitlab, []}, @status_timeout)

      refute_received {:gates_started, _second}

      send(gate_pid, :release)
      assert {:ok, %{gate_verdict: :complete}} = Task.await(first)

      # The slot is free again: a sync now runs, and reports its own verdict.
      sync = async_call(pid, {:sync_gitlab, []})
      assert_receive {:gates_started, sync_gate_pid}, 2_000
      send(sync_gate_pid, :release)

      assert {:ok, %{gate_verdict: :complete, issues_created: 0}} = Task.await(sync)
      assert %{kind: :sync_gitlab, outcome: :ok} = status(pid).last_gate_run
      assert status(pid).metrics.syncs_count == 1
    end

    test "a sync without a token runs no gates and is answered during a run", context do
      pid = start_qi(context, [])

      first = async_call(pid, {:heal, [], [dry_run: true]})
      assert_receive {:gates_started, gate_pid}, 2_000

      log =
        capture_log(fn ->
          assert {:ok, %{skipped: true, reason: :no_token}} =
                   GenServer.call(pid, {:sync_gitlab, []}, @status_timeout)
        end)

      assert log =~ "GitLab access is not configured"

      send(gate_pid, :release)
      assert {:ok, _result} = Task.await(first)
      assert status(pid).metrics.syncs_count == 0
    end
  end

  describe "a gate run that fails" do
    test "a crashing run is a failure, never clean, and the GenServer survives", context do
      pid =
        start_qi(context,
          quality_gates_runner: fn -> raise GateCrash end
        )

      log =
        capture_log(fn ->
          assert {:error, {:gate_run_crashed, {%GateCrash{}, _stacktrace}}} =
                   GenServer.call(pid, {:heal, [], [dry_run: true]}, 10_000)
        end)

      assert log =~ "gate run failed"
      assert Process.alive?(pid)

      status = status(pid)
      refute status.gate_run_in_progress

      assert %{outcome: :error, gate_verdict: {:no_verdict, {:gate_run_crashed, _reason}}} =
               status.last_gate_run

      # A failed run is not a healing cycle.
      assert status.metrics.healings_count == 0
      assert status.last_healing == nil
    end

    test "a run past its deadline is terminated and answered with a timeout", context do
      pid = start_qi(context, gate_run_timeout: 200)

      log =
        capture_log(fn ->
          caller = async_call(pid, {:heal, [], [dry_run: true]})
          assert_receive {:gates_started, gate_pid}, 2_000
          gate_ref = Process.monitor(gate_pid)

          assert {:error, :gate_run_timeout} = Task.await(caller)
          assert_receive {:DOWN, ^gate_ref, :process, ^gate_pid, _reason}, 2_000
        end)

      assert log =~ "exceeded 200 ms"

      assert %{outcome: :error, gate_verdict: {:no_verdict, :gate_run_timeout}} =
               status(pid).last_gate_run
    end

    test "stopping the GenServer terminates the run in flight", context do
      pid = start_qi(context, [])

      # Unlinked: the caller's call exits when the server stops, and must not take the test
      # process with it.
      {caller_pid, caller_ref} =
        spawn_monitor(fn -> GenServer.call(pid, {:heal, [], [dry_run: true]}, 10_000) end)

      assert_receive {:gates_started, gate_pid}, 2_000
      gate_ref = Process.monitor(gate_pid)

      # Why: the run's task is not linked to the GenServer. Left alive, it would let a
      # restarted GenServer start a second run beside it.
      :ok = GenServer.stop(pid)

      assert_receive {:DOWN, ^gate_ref, :process, ^gate_pid, _reason}, 2_000
      # The waiting caller exits with the server instead of hanging.
      assert_receive {:DOWN, ^caller_ref, :process, ^caller_pid, {:normal, _call}}, 2_000
    end
  end

  describe "orphaned runs" do
    # Why: terminate/2 is not called on a :kill or on a supervisor shutdown without
    # trap_exit, so a run can outlive the GenServer that started it.
    test "a new incarnation terminates runs left under its task supervisor", context do
      orphan =
        Task.Supervisor.async_nolink(context.task_supervisor, fn ->
          receive do
            :release -> :ok
          end
        end)

      orphan_ref = Process.monitor(orphan.pid)

      log =
        capture_log(fn ->
          pid = start_qi(context, [])
          assert status(pid).subsystems.healing_engine
          assert_receive {:DOWN, ^orphan_ref, :process, _pid, _reason}, 2_000
        end)

      assert log =~ "1 orphaned gate run"
      assert Task.Supervisor.children(context.task_supervisor) == []
    end

    # Regression (#2126, review of d47f773af7): the reap ran when :initialize_subsystems
    # arrived. The name is registered before init/1 runs, so a heal can be queued ahead of
    # that message; its run was then reaped as an "orphan", and the waiting caller got
    # {:error, {:gate_run_crashed, :shutdown}}. The callbacks run here in the order the
    # GenServer runs them for that mailbox: continue, the queued heal, then the message.
    test "a heal queued ahead of :initialize_subsystems keeps its run", context do
      orphan =
        Task.Supervisor.async_nolink(context.task_supervisor, fn ->
          receive do
            :release -> :ok
          end
        end)

      log =
        capture_log(fn ->
          assert {:ok, state, {:continue, continue}} =
                   QI.init(qi_opts(context, gate_run_timeout: 60_000))

          # The reap runs before any message, and it is synchronous.
          assert {:noreply, state} = QI.handle_continue(continue, state)
          refute Process.alive?(orphan.pid)

          from = {self(), make_ref()}

          assert {:noreply, state} = QI.handle_call({:heal, [], [dry_run: true]}, from, state)

          assert_receive {:gates_started, gate_pid}, 2_000

          assert_received :initialize_subsystems
          assert {:noreply, state} = QI.handle_info(:initialize_subsystems, state)

          assert Process.alive?(gate_pid)
          assert Task.Supervisor.children(context.task_supervisor) == [gate_pid]
          assert %{kind: :heal, origin: :explicit, pid: ^gate_pid} = state.gate_run
          assert is_map(state.healing_engine)
        end)

      assert log =~ "1 orphaned gate run"
    end
  end

  describe "timer-driven runs" do
    # Ticks are sent by hand (#2126 review): the interval is a minute, so no real timer
    # fires during the test, and nothing here waits for time to pass. A call from this
    # process is queued behind the ticks it sent before it, so once it answers, every one of
    # those ticks has been handled.
    test "a scheduled healing run does not block calls and is not run twice", context do
      pid = start_qi(context, scheduled_healing_enabled: true, healing_interval: 60_000)

      send(pid, :scheduled_healing)
      assert_receive {:gates_started, gate_pid}, 2_000

      status = status(pid)
      assert status.gate_run_in_progress
      assert %{kind: :heal, origin: :scheduled} = status.gate_run

      # Three ticks during the run each skip their cycle: still one run, the same task.
      for _tick <- 1..3, do: send(pid, :scheduled_healing)
      assert status(pid).gate_run_in_progress
      assert Task.Supervisor.children(context.task_supervisor) == [gate_pid]
      refute_received {:gates_started, _second}

      # A skipped tick re-arms the timer instead of dropping the loop.
      assert %{timers: %{scheduled_healing: timer}} = :sys.get_state(pid)
      assert is_integer(Process.read_timer(timer))

      # An explicit request during the scheduled run gets the documented answer.
      assert {:error, :already_running} =
               GenServer.call(pid, {:heal, [], []}, @status_timeout)

      send(gate_pid, :release)
      wait_until_idle(pid)

      assert %{origin: :scheduled, outcome: :ok, gate_verdict: :complete} =
               status(pid).last_gate_run

      # The next tick starts the next run.
      send(pid, :scheduled_healing)
      assert_receive {:gates_started, next_gate_pid}, 2_000
      refute next_gate_pid == gate_pid
      send(next_gate_pid, :release)
    end

    test "a scheduled GitLab sync runs off the process, once at a time", context do
      pid =
        start_qi(context,
          scheduled_gitlab_sync_enabled: true,
          gitlab_sync_interval: 60_000,
          gitlab_config: %{token: "t", project_id: "x", base_url: "x"}
        )

      send(pid, :scheduled_gitlab_sync)
      assert_receive {:gates_started, gate_pid}, 2_000
      assert %{kind: :sync_gitlab, origin: :scheduled} = status(pid).gate_run

      # A tick during the run skips its cycle instead of starting a second run.
      send(pid, :scheduled_gitlab_sync)
      refute_receive {:gates_started, _second}, 200

      send(gate_pid, :release)
      wait_until_idle(pid)

      status = status(pid)
      assert %{kind: :sync_gitlab, outcome: :ok, gate_verdict: :complete} = status.last_gate_run
      assert status.metrics.syncs_count == 1
    end

    test "a scheduled GitLab sync without a token starts no run", context do
      pid = start_qi(context, scheduled_gitlab_sync_enabled: true, gitlab_sync_interval: 60_000)

      send(pid, :scheduled_gitlab_sync)
      refute_receive {:gates_started, _pid}, 200
      refute status(pid).gate_run_in_progress
      assert status(pid).last_gate_run == nil
    end

    test "a crashing scheduled run records a failure verdict", context do
      test_pid = self()

      pid =
        start_qi(context,
          scheduled_healing_enabled: true,
          healing_interval: 60_000,
          quality_gates_runner: fn ->
            send(test_pid, :crashing_gates_started)
            raise GateCrash
          end
        )

      log =
        capture_log(fn ->
          send(pid, :scheduled_healing)
          assert_receive :crashing_gates_started, 2_000
          wait_until_idle(pid)
        end)

      assert log =~ "scheduled heal gate run failed"

      assert %{origin: :scheduled, outcome: :error, gate_verdict: {:no_verdict, _}} =
               status(pid).last_gate_run
    end
  end

  # 250 x 20 ms: generous, because the suite also runs on a loaded machine.
  defp wait_until_idle(pid, attempts \\ 250) do
    cond do
      not status(pid).gate_run_in_progress -> :ok
      attempts == 0 -> flunk("the gate run did not finish")
      true -> poll_again(pid, attempts)
    end
  end

  defp poll_again(pid, attempts) do
    Process.sleep(20)
    wait_until_idle(pid, attempts - 1)
  end
end
