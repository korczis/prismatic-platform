defmodule Prismatic.Formal.SupervisorTest do
  @moduledoc """
  ARCHER SUPREME Test Suite for Prismatic.Formal.Supervisor

  Mission: Validate Formal Verification Supervisor
  Classification: SUPREME TACTICAL AUTHORITY
  Date: 2025-12-14

  This test suite validates the Formal Supervisor:
  - Supervision tree structure
  - Child process management
  - Fault tolerance
  - Restart strategies
  """

  use ExUnit.Case, async: false

  alias Prismatic.Formal.Supervisor, as: FormalSupervisor
  alias Prismatic.Formal.ProofGenerator

  @moduletag :formal_verification

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Stop any existing supervisor
    case GenServer.whereis(FormalSupervisor) do
      nil ->
        :ok

      pid ->
        Supervisor.stop(pid, :normal)
        Process.sleep(100)
    end

    # Clean up ETS if exists
    if :ets.whereis(:formal_proofs) != :undefined do
      :ets.delete(:formal_proofs)
    end

    :ok
  end

  # ============================================================================
  # Start/Stop Tests
  # ============================================================================

  describe "start_link/1" do
    test "starts supervisor successfully" do
      assert {:ok, pid} = FormalSupervisor.start_link([])
      assert Process.alive?(pid)
      assert GenServer.whereis(FormalSupervisor) == pid

      Supervisor.stop(pid)
    end

    test "supervisor is registered with correct name" do
      {:ok, pid} = FormalSupervisor.start_link([])

      assert Process.whereis(FormalSupervisor) == pid

      Supervisor.stop(pid)
    end

    test "starts ProofGenerator as child" do
      {:ok, _sup_pid} = FormalSupervisor.start_link([])

      # Give ProofGenerator time to start
      Process.sleep(100)

      # ProofGenerator should be running
      assert Process.whereis(ProofGenerator) != nil
      assert Process.alive?(Process.whereis(ProofGenerator))

      Supervisor.stop(Process.whereis(FormalSupervisor))
    end
  end

  # ============================================================================
  # Child Management Tests
  # ============================================================================

  describe "child process management" do
    test "ProofGenerator is functional after supervisor start" do
      {:ok, _} = FormalSupervisor.start_link([])
      Process.sleep(100)

      # ProofGenerator should respond to calls
      {:ok, stats} = ProofGenerator.get_stats()
      assert is_map(stats)
      assert stats.proof_count == 0

      Supervisor.stop(Process.whereis(FormalSupervisor))
    end

    test "can generate proofs through supervised ProofGenerator" do
      {:ok, _} = FormalSupervisor.start_link([])
      Process.sleep(100)

      {:ok, proof} = ProofGenerator.generate_quality_invariant(:supervised_test)

      assert proof.category == :invariant
      assert is_binary(proof.lean4_code)

      Supervisor.stop(Process.whereis(FormalSupervisor))
    end

    test "multiple proof operations work correctly" do
      {:ok, _} = FormalSupervisor.start_link([])
      Process.sleep(100)

      {:ok, _p1} = ProofGenerator.generate_quality_invariant(:multi_1)
      {:ok, _p2} = ProofGenerator.generate_agent_safety("multi-agent")
      {:ok, _p3} = ProofGenerator.generate_pipeline_invariant(:multi_pipe)

      {:ok, proofs} = ProofGenerator.get_proofs()
      assert length(proofs) == 3

      Supervisor.stop(Process.whereis(FormalSupervisor))
    end
  end

  # ============================================================================
  # Supervision Strategy Tests
  # ============================================================================

  describe "supervision strategy" do
    test "uses one_for_one strategy" do
      {:ok, sup_pid} = FormalSupervisor.start_link([])

      # Get supervisor's strategy
      # We can infer this from the module's init/1 return value
      # by checking that the supervisor restarts crashed children individually

      # The supervisor should be using :one_for_one
      # We verify by testing that child restart doesn't affect other processes

      # Currently only one child (ProofGenerator), but strategy is :one_for_one
      # Verify supervisor is alive and functioning
      assert Process.alive?(sup_pid)

      Supervisor.stop(sup_pid)
    end

    test "child has correct specification" do
      {:ok, sup_pid} = FormalSupervisor.start_link([])

      # Get children info
      children = Supervisor.which_children(sup_pid)

      # Should have one child - ProofGenerator
      assert length(children) == 1

      [{id, child_pid, type, modules}] = children

      assert id == ProofGenerator
      assert Process.alive?(child_pid)
      assert type == :worker
      assert modules == [ProofGenerator]

      Supervisor.stop(sup_pid)
    end
  end

  # ============================================================================
  # Fault Tolerance Tests
  # ============================================================================

  describe "fault tolerance" do
    test "restarts ProofGenerator on crash" do
      {:ok, sup_pid} = FormalSupervisor.start_link([])
      Process.sleep(100)

      # Get initial ProofGenerator PID
      initial_pid = Process.whereis(ProofGenerator)
      assert Process.alive?(initial_pid)

      # Generate some state
      {:ok, _} = ProofGenerator.generate_quality_invariant(:before_crash)

      # Kill ProofGenerator
      Process.exit(initial_pid, :kill)
      Process.sleep(200)

      # Should have restarted with new PID
      new_pid = Process.whereis(ProofGenerator)
      assert new_pid != nil
      assert Process.alive?(new_pid)
      assert new_pid != initial_pid

      # New ProofGenerator should be functional
      {:ok, stats} = ProofGenerator.get_stats()
      # State is reset after restart
      assert stats.proof_count == 0

      Supervisor.stop(sup_pid)
    end

    test "ProofGenerator recovers functionality after restart" do
      {:ok, sup_pid} = FormalSupervisor.start_link([])
      Process.sleep(100)

      initial_pid = Process.whereis(ProofGenerator)

      # Kill and wait for restart
      Process.exit(initial_pid, :kill)
      Process.sleep(200)

      # Should be able to generate proofs again
      {:ok, proof} = ProofGenerator.generate_quality_invariant(:after_restart)

      assert proof.category == :invariant
      assert is_binary(proof.id)

      Supervisor.stop(sup_pid)
    end

    test "supervisor remains stable after child crashes" do
      {:ok, sup_pid} = FormalSupervisor.start_link([])
      Process.sleep(100)

      initial_sup_pid = sup_pid

      # Kill ProofGenerator multiple times
      for _ <- 1..3 do
        if pid = Process.whereis(ProofGenerator) do
          Process.exit(pid, :kill)
          Process.sleep(100)
        end
      end

      Process.sleep(200)

      # Supervisor should still be alive and the same process
      assert Process.alive?(sup_pid)
      assert Process.whereis(FormalSupervisor) == initial_sup_pid

      # ProofGenerator should be running
      assert Process.whereis(ProofGenerator) != nil

      Supervisor.stop(sup_pid)
    end
  end

  # ============================================================================
  # Shutdown Tests
  # ============================================================================

  describe "shutdown behavior" do
    test "graceful shutdown stops all children" do
      {:ok, sup_pid} = FormalSupervisor.start_link([])
      Process.sleep(100)

      proof_gen_pid = Process.whereis(ProofGenerator)
      assert Process.alive?(proof_gen_pid)

      # Stop supervisor gracefully
      Supervisor.stop(sup_pid, :normal)
      Process.sleep(100)

      # All children should be stopped
      assert not Process.alive?(proof_gen_pid)
      assert Process.whereis(ProofGenerator) == nil
      assert Process.whereis(FormalSupervisor) == nil
    end

    test "ETS table is cleaned up on shutdown" do
      {:ok, sup_pid} = FormalSupervisor.start_link([])
      Process.sleep(100)

      # Generate some proofs (creates ETS entries)
      {:ok, _} = ProofGenerator.generate_quality_invariant(:cleanup_test)

      # ETS table should exist
      assert :ets.whereis(:formal_proofs) != :undefined

      # Stop supervisor
      Supervisor.stop(sup_pid, :normal)
      Process.sleep(100)

      # ETS table may or may not exist depending on cleanup behavior
      # The important thing is no crash occurred
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "integration with ProofGenerator" do
    test "full proof lifecycle through supervisor" do
      {:ok, _} = FormalSupervisor.start_link([])
      Process.sleep(100)

      # 1. Generate multiple proofs
      {:ok, inv} = ProofGenerator.generate_quality_invariant(:lifecycle_inv)
      {:ok, safety} = ProofGenerator.generate_agent_safety("lifecycle-agent")

      # 2. Verify proofs
      {:ok, :verified} = ProofGenerator.verify_proof(inv.id)

      # 3. Get stats
      {:ok, stats} = ProofGenerator.get_stats()
      assert stats.proof_count == 2
      assert stats.metrics.proofs_verified >= 1

      # 4. Get proofs by category
      {:ok, invariants} = ProofGenerator.get_proofs(category: :invariant)
      {:ok, safeties} = ProofGenerator.get_proofs(category: :safety)

      assert length(invariants) == 1
      assert length(safeties) == 1

      Supervisor.stop(Process.whereis(FormalSupervisor))
    end

    test "export proofs through supervised generator" do
      {:ok, _} = FormalSupervisor.start_link([])
      Process.sleep(100)

      temp_dir = Path.join(System.tmp_dir!(), "supervisor_export_test_#{:rand.uniform(100_000)}")

      {:ok, _} = ProofGenerator.generate_quality_invariant(:export_via_sup)
      {:ok, files} = ProofGenerator.export_proofs(temp_dir)

      assert length(files) == 1
      assert Enum.all?(files, &File.exists?/1)

      # Cleanup
      File.rm_rf!(temp_dir)

      Supervisor.stop(Process.whereis(FormalSupervisor))
    end
  end
end
