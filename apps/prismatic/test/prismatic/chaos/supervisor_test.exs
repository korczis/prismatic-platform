defmodule Prismatic.Chaos.SupervisorTest do
  @moduledoc """
  Behavioural tests for the Epistemic Chaos Monkey supervision tree.

  Scope is deliberately limited to start-up gating, health reporting and the
  supervision strategy. `emergency_stop/0` and `clear_emergency_stop/1` are NOT
  exercised: both mutate the VM-global `:persistent_term` key
  `{:chaos, :emergency_stop}` that `Prismatic.Chaos.Safety` consults for every
  injection, so calling either from the suite would arm (or silently disarm) the
  real kill switch for every other process in the node.

  `async: false` is mandatory — the children register under fixed global names
  (`Prismatic.Chaos.Ledger`, `.EntropyBudget`, `.Metrics`, `.InjectorSupervisor`)
  and own named ETS tables, so only one tree can exist at a time.
  """
  use ExUnit.Case, async: false

  @moduletag :unit

  alias Prismatic.Chaos.Supervisor, as: ChaosSupervisor

  # The module carries no `iex>` examples, so this generates no cases; it is kept
  # so that any future doctest is picked up automatically.
  doctest Prismatic.Chaos.Supervisor

  describe "start_link/1 feature gating" do
    test "the :enabled override wins over an enabling feature flag" do
      # Guards the premise of this test: config/test.exs turns chaos ON.
      assert Application.get_env(:prismatic, :chaos)[:enabled?] == true

      assert ChaosSupervisor.start_link(enabled: false) == {:error, :chaos_disabled}
    end

    test "a refused start leaves no supervisor and no children behind" do
      name = :"chaos_supervisor_test_#{System.unique_integer([:positive])}"

      assert {:error, :chaos_disabled} = ChaosSupervisor.start_link(name: name, enabled: false)

      assert Process.whereis(name) == nil
      assert Process.whereis(Prismatic.Chaos.Ledger) == nil
      assert Process.whereis(Prismatic.Chaos.InjectorSupervisor) == nil
    end

    test "with no override the tree starts from the feature flag alone" do
      assert Process.whereis(ChaosSupervisor) == nil

      pid = start_supervised!({ChaosSupervisor, []})

      assert Process.whereis(ChaosSupervisor) == pid

      assert {:ok, %{ledger: :running, injector_supervisor: :running}} =
               ChaosSupervisor.health_check()
    end

    test "the :name option registers the tree elsewhere, and health_check/0 cannot see it" do
      name = :"chaos_supervisor_test_#{System.unique_integer([:positive])}"

      pid = start_supervised!({ChaosSupervisor, [enabled: true, name: name]})

      assert Process.whereis(name) == pid
      # Documented limitation, pinned deliberately: every function other than
      # start_link/1 resolves the tree through Process.whereis(__MODULE__), so a
      # tree started under a custom name is invisible to the rest of the API.
      assert ChaosSupervisor.health_check() == {:error, :not_running}
    end
  end

  describe "health_check/0" do
    test "reports :not_running when nothing is registered under the canonical name" do
      assert Process.whereis(ChaosSupervisor) == nil
      assert ChaosSupervisor.health_check() == {:error, :not_running}
    end

    test "reports every component of a running tree, with a second-precision timestamp" do
      start_supervised!({ChaosSupervisor, [enabled: true]})

      assert {:ok, health} = ChaosSupervisor.health_check()

      assert health.supervisor == :running
      assert health.ledger == :running
      assert health.entropy_budget == :running
      assert health.metrics == :running
      assert health.injector_supervisor == :running
      assert health.emergency_stop == :inactive
      assert %DateTime{microsecond: {0, 0}} = health.checked_at
    end

    test "reports :undefined for a child that has been terminated out of the tree" do
      sup = start_supervised!({ChaosSupervisor, [enabled: true]})

      assert :ok = Supervisor.terminate_child(sup, Prismatic.Chaos.Metrics)

      assert {:ok, health} = ChaosSupervisor.health_check()
      assert health.metrics == :undefined
      assert health.ledger == :running
      assert health.supervisor == :running
    end
  end

  describe "supervision strategy" do
    test ":one_for_one restarts only the child that stopped" do
      start_supervised!({ChaosSupervisor, [enabled: true]})

      ledger = Process.whereis(Prismatic.Chaos.Ledger)
      budget = Process.whereis(Prismatic.Chaos.EntropyBudget)
      metrics = Process.whereis(Prismatic.Chaos.Metrics)

      # :shutdown is a clean exit reason, so this produces no crash report, but a
      # :permanent child is still restarted — and under :one_for_all the siblings
      # would be torn down with it.
      :ok = GenServer.stop(Prismatic.Chaos.Metrics, :shutdown)

      restarted = await_new_pid(Prismatic.Chaos.Metrics, metrics)

      assert restarted != metrics
      assert Process.whereis(Prismatic.Chaos.Ledger) == ledger
      assert Process.whereis(Prismatic.Chaos.EntropyBudget) == budget
    end

    test "a terminated child is restartable and reported healthy again" do
      sup = start_supervised!({ChaosSupervisor, [enabled: true]})

      :ok = Supervisor.terminate_child(sup, Prismatic.Chaos.InjectorSupervisor)
      assert {:ok, %{injector_supervisor: :undefined}} = ChaosSupervisor.health_check()

      assert {:ok, pid} = Supervisor.restart_child(sup, Prismatic.Chaos.InjectorSupervisor)
      assert is_pid(pid)

      assert {:ok, %{injector_supervisor: :running}} = ChaosSupervisor.health_check()
      assert Process.whereis(Prismatic.Chaos.InjectorSupervisor) == pid
    end
  end

  # Polls for a restarted registered process, bounded so a missing restart fails
  # the test instead of hanging it.
  @spec await_new_pid(atom(), pid(), non_neg_integer()) :: pid()
  defp await_new_pid(name, old_pid, attempts \\ 200) do
    case Process.whereis(name) do
      pid when is_pid(pid) and pid != old_pid ->
        pid

      _other when attempts > 0 ->
        Process.sleep(10)
        await_new_pid(name, old_pid, attempts - 1)

      _other ->
        flunk("#{inspect(name)} was not restarted within 2000ms")
    end
  end
end
