defmodule Prismatic.Mycelium.StartupValidatorTest do
  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias Prismatic.Mycelium.Commander
  alias Prismatic.Mycelium.StartupValidator

  @moduledoc """
  🇨🇿 **Proč**: validátor volal `GenServer.call(pid, :get_health)`, jenže
  `Commander.handle_call/3` žádnou takovou klauzuli nemá. Volání tedy vyhodilo
  FunctionClauseError *uvnitř* serveru, čímž Commandera zabilo, a k volajícímu
  to dorazilo jako `exit` — což `rescue` nezachytí. Health check tak místo
  hlášení `:unresponsive` shodil komponentu, kterou měl jen zkontrolovat.

  These tests pin the contract from the outside: the message the validator sends
  must be one the Commander actually answers, and asking must not kill it.
  """

  setup do
    if is_nil(Process.whereis(Commander)) do
      {:ok, pid} = Commander.start_link([])
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5_000) end)
    end

    :ok
  end

  # StartupValidator is a permanent child of ConsciousnessSupervisor, so it is
  # already running whenever the application is started. Starting it
  # unconditionally works under `--no-start` and fails with
  # {:error, {:already_started, pid}} everywhere else — the same guard the
  # Commander setup above uses.
  defp ensure_validator do
    case Process.whereis(StartupValidator) do
      nil ->
        {:ok, pid} = StartupValidator.start_link([])
        on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5_000) end)
        pid

      pid ->
        pid
    end
  end

  # An unnamed instance, so the test can drive it even when the application has
  # the registered one under supervision.
  defp start_isolated_validator do
    {:ok, pid} = GenServer.start_link(StartupValidator, [], [])
    on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5_000) end)
    pid
  end

  # Frees the Commander name so a deliberately unresponsive stub can hold it.
  defp stop_commander do
    case Process.whereis(Commander) do
      nil -> :ok
      pid -> GenServer.stop(pid, :normal, 5_000)
    end
  end

  test "the Commander answers the health message the validator sends" do
    pid = Process.whereis(Commander)
    assert is_pid(pid)

    assert {:ok, health} = GenServer.call(pid, :get_network_health, 5_000)
    assert is_map(health)

    # Asking must not have killed it — that was the whole failure mode.
    assert Process.alive?(pid)
  end

  test "the health probe survives repeated calls" do
    pid = Process.whereis(Commander)

    for _ <- 1..3 do
      assert {:ok, _} = GenServer.call(pid, :get_network_health, 5_000)
    end

    assert Process.alive?(pid)
  end

  test "a validation round does not block the validator's own mailbox" do
    # The probes reach other processes, so running them inline made this
    # validator hostage to the health of everything it monitors: a wedged
    # Commander stalled the monitor whose job is to notice a wedged Commander.
    # The probe has to be SLOW for this to mean anything. Against a healthy,
    # fast Commander the round completes immediately and the assertion would
    # hold under the old synchronous implementation too — it would prove
    # nothing. So the Commander name is held by a process that never answers,
    # which makes validate_mycelium_commander/0 sit on its 5s call timeout.
    stop_commander()
    stub = spawn(fn -> Process.sleep(:infinity) end)
    Process.register(stub, Prismatic.Mycelium.Commander)
    on_exit(fn -> if Process.alive?(stub), do: Process.exit(stub, :kill) end)

    pid = start_isolated_validator()

    send(pid, :validate_startup)

    # A round is now wedged for ~5s inside the probe. The validator must still
    # answer; under the inline version this call waited for the probe to finish.
    started = System.monotonic_time(:millisecond)
    assert {:ok, _status} = GenServer.call(pid, :get_status, 1_000)
    elapsed = System.monotonic_time(:millisecond) - started

    assert elapsed < 1_000,
           "get_status waited #{elapsed}ms behind an in-flight probe round"

    assert Process.alive?(pid)
  end

  test "results from a probe round are folded into the reported status" do
    pid = ensure_validator()

    send(pid, :validate_startup)

    # The round is asynchronous now, so poll rather than assume a fixed delay.
    status =
      Enum.reduce_while(1..50, nil, fn _, _acc ->
        {:ok, s} = GenServer.call(pid, :get_status, 1_000)
        if s.last_validation, do: {:halt, s}, else: Process.sleep(20) && {:cont, nil}
      end)

    assert status, "no validation round completed"
    assert status.validation_results != %{}
    assert Map.has_key?(status.validation_results, :mycelium_commander)
  end

  test "a crashed probe round is reported, not swallowed" do
    # Moving the round off the handler must not turn a loud failure into a
    # silent one. An unmonitored task that dies takes the round with it, and the
    # validator would go on reporting its last good result every five minutes
    # while the probe crashed each time — a health monitor failing invisibly.
    stop_commander()
    stub = spawn(fn -> Process.sleep(:infinity) end)
    Process.register(stub, Prismatic.Mycelium.Commander)
    on_exit(fn -> if Process.alive?(stub), do: Process.exit(stub, :kill) end)

    pid = start_isolated_validator()

    # The round started at init is wedged on the stub, so its monitor is live.
    {:ok, state} = GenServer.call(pid, :get_status, 1_000)
    assert {probe_pid, probe_ref, _round} = state.probe

    log =
      capture_log(fn ->
        send(pid, {:DOWN, probe_ref, :process, probe_pid, {:badarg, []}})
        {:ok, _} = GenServer.call(pid, :get_status, 1_000)
      end)

    assert log =~ "validation round crashed"

    {:ok, after_crash} = GenServer.call(pid, :get_status, 1_000)
    assert after_crash.status == :unknown
    assert after_crash.probe == nil
    assert Process.alive?(pid), "a crashed round must not take the validator with it"
  end

  test "a stale monitor from a superseded round is ignored" do
    # Rounds are scheduled on a fixed cadence, so a DOWN can arrive for a round
    # that has already been replaced. Treating it as the live one would report a
    # crash that did not happen.
    pid = start_isolated_validator()

    log =
      capture_log(fn ->
        send(pid, {:DOWN, make_ref(), :process, self(), {:badarg, []}})
        {:ok, _} = GenServer.call(pid, :get_status, 1_000)
      end)

    refute log =~ "validation round crashed"
    assert Process.alive?(pid)
  end

  test "a stale round cannot overwrite a newer round's results" do
    # The cadence fires every five minutes whether or not the previous round
    # finished, so a probe hung past it would deliver its results after a newer
    # round had already completed. Without correlation the validator would then
    # report a health snapshot older than the one it already had.
    pid = start_isolated_validator()

    fresh =
      Enum.reduce_while(1..50, nil, fn _, _acc ->
        {:ok, s} = GenServer.call(pid, :get_status, 1_000)
        if s.last_validation, do: {:halt, s}, else: Process.sleep(20) && {:cont, nil}
      end)

    assert fresh, "no validation round completed"

    stale_results = %{
      mcp_health: :stale_sentinel,
      mycelium_commander: :stale_sentinel,
      bootstrap: :stale_sentinel,
      ets_tables: :stale_sentinel,
      pubsub: :stale_sentinel
    }

    send(pid, {:validation_results, make_ref(), stale_results})

    {:ok, after_stale} = GenServer.call(pid, :get_status, 1_000)

    refute after_stale.mcp_health == :stale_sentinel,
           "results from a superseded round overwrote the current ones"

    assert after_stale.validation_results == fresh.validation_results
  end

  test "a new round supersedes one still running rather than being skipped" do
    # A permanently wedged probe must not stop the validator from ever checking
    # again, so the cadence wins and the old round is released.
    stop_commander()
    stub = spawn(fn -> Process.sleep(:infinity) end)
    Process.register(stub, Prismatic.Mycelium.Commander)
    on_exit(fn -> if Process.alive?(stub), do: Process.exit(stub, :kill) end)

    pid = start_isolated_validator()

    {:ok, first} = GenServer.call(pid, :get_status, 1_000)
    assert {_, _, first_round} = first.probe

    # The call inside the capture is the synchronisation point: send/2 returns
    # immediately, so without it the capture can close before the handler has
    # run and logged anything.
    log =
      capture_log(fn ->
        send(pid, :validate_startup)
        {:ok, _} = GenServer.call(pid, :get_status, 1_000)
      end)

    {:ok, second} = GenServer.call(pid, :get_status, 1_000)
    assert {_, _, second_round} = second.probe

    refute second_round == first_round, "the wedged round was not superseded"
    assert log =~ "superseding it"
  end

  test "the validator's probe message is not an unhandled call" do
    # A call the Commander has no clause for kills it. This asserts the negative
    # case explicitly so a future rename of :get_network_health cannot silently
    # reintroduce the bug: if the message were wrong, the Commander would die
    # and the exit would surface here.
    pid = Process.whereis(Commander)
    ref = Process.monitor(pid)

    assert {:ok, _} = GenServer.call(pid, :get_network_health, 5_000)

    refute_receive {:DOWN, ^ref, :process, ^pid, _}, 200
    Process.demonitor(ref, [:flush])
  end
end
