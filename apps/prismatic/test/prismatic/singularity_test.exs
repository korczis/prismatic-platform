defmodule Prismatic.SingularityTest do
  @moduledoc """
  Tests for `Prismatic.Singularity`, the meta-level coherence-monitoring
  GenServer. This module is NOT part of the supervised application tree
  (only its `Prismatic.Singularity.*` submodules are), so each test starts
  and stops its own instance under the fixed `Prismatic.Singularity` name.
  """

  use Prismatic.DataCase, async: false

  alias Prismatic.Singularity

  setup do
    # Ensure no stray instance from a previous (crashed) test is still
    # registered under the fixed GenServer name before we start a fresh one.
    if pid = Process.whereis(Singularity) do
      if Process.alive?(pid), do: Process.exit(pid, :kill)
    end

    :ok
  end

  describe "start_link/1" do
    test "starts and registers the GenServer under its module name" do
      {:ok, pid} = Singularity.start_link([])
      assert Process.whereis(Singularity) == pid
      assert Process.alive?(pid)

      GenServer.stop(pid)
    end
  end

  describe "get_coherence_index/0" do
    test "returns 0.0 immediately after start (no check has run yet)" do
      {:ok, pid} = Singularity.start_link([])

      assert Singularity.get_coherence_index() == 0.0

      GenServer.stop(pid)
    end
  end

  describe "get_status/0" do
    test "returns a status map with the documented shape" do
      {:ok, pid} = Singularity.start_link([])

      status = Singularity.get_status()

      assert %{
               singularity_active: false,
               stability_duration: 0,
               subsystem_health: %{},
               last_check: %DateTime{}
             } = status

      assert status.coherence_index == 0.0

      GenServer.stop(pid)
    end
  end

  describe "introspect/0" do
    test "REAL BUG: crashes because get_system_processes/0 calls Map.get/3 on a Process.info/2 keyword list" do
      # perform_system_introspection/0 -> get_system_processes/0 calls
      # `Process.info(pid, [:registered_name, :message_queue_len, :memory])`,
      # which returns a *keyword list* (e.g.
      # `[registered_name: :init, message_queue_len: 0, memory: 16736]`), not
      # a map. The code then does `Map.get(info, :registered_name, nil)`,
      # which raises `BadMapError` for every single process on the node.
      # introspect/0 therefore always crashes today - it has never returned
      # successfully in the current codebase.
      Process.flag(:trap_exit, true)
      {:ok, pid} = Singularity.start_link([])

      reason = catch_exit(Singularity.introspect())

      assert {%BadMapError{}, {GenServer, :call, [Prismatic.Singularity, :introspect, _timeout]}} =
               reason

      # Drain the linked EXIT so it doesn't leak into the next test.
      assert_receive {:EXIT, ^pid, {%BadMapError{}, _stacktrace}}, 1_000
      refute Process.alive?(pid)
    end
  end

  describe "recalculate_coherence/0" do
    test "REAL BUG: crashes the GenServer via the mis-wired Prismatic.Application supervisor lookup" do
      # calculate_process_stability/0 calls
      # `Supervisor.which_children(Prismatic.Application)`, but the actual
      # registered top-level supervisor process is named
      # `Prismatic.Supervisor` (see Prismatic.Application.start/2), not
      # `Prismatic.Application` (the Application *callback module*, which is
      # never registered as a process). Supervisor.which_children/1 issues a
      # GenServer.call/2 under the hood, and calling an unregistered atom
      # name raises an `:exit` (`{:noproc, ...}`), which is NOT an
      # exception and therefore is NOT caught by the `rescue _e in
      # [ArithmeticError]` clause guarding this function. The result: the
      # Singularity GenServer itself crashes the first time coherence is
      # recalculated - it never actually reaches a working coherence value
      # in the current codebase.
      Process.flag(:trap_exit, true)
      {:ok, pid} = Singularity.start_link([])
      ref = Process.monitor(pid)

      assert Process.whereis(Prismatic.Application) == nil

      Singularity.recalculate_coherence()

      assert_receive {:DOWN, ^ref, :process, ^pid, reason}, 5_000
      assert {:noproc, {GenServer, :call, [Prismatic.Application, :which_children, _]}} = reason

      # Drain the linked EXIT so it doesn't leak into the next test.
      assert_receive {:EXIT, ^pid, _reason}, 1_000
    end
  end
end
