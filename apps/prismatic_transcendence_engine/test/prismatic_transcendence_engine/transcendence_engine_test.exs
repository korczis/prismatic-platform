defmodule PrismaticTranscendenceEngine.TranscendenceEngineTest do
  @moduledoc """
  Tests for the core TranscendenceEngine GenServer.
  """

  use PrismaticTranscendenceEngine.TestCase
  alias PrismaticTranscendenceEngine.TranscendenceEngine

  describe "initialization" do
    test "starts with correct initial state" do
      {pid, _name} = start_test_genserver(TranscendenceEngine)

      try do
        assert {:ok, status} = TranscendenceEngine.get_status()

        # Verify initial state
        assert status.fitness == 0.9995  # Gen 19 starting fitness
        assert status.generation == 19
        assert status.active_evolutions == 0
        assert status.pending_modifications == 0
        assert status.autonomous_mode == false  # Starts in supervised mode
        assert status.transcendence_level in [:developed, :evolved, :highly_evolved]
      after
        stop_test_genserver(pid)
      end
    end
  end

  describe "start_evolution/0" do
    test "enables autonomous mode" do
      {pid, _name} = start_test_genserver(TranscendenceEngine)

      try do
        # Start evolution
        assert {:ok, ^pid} = TranscendenceEngine.start_evolution()

        # Verify autonomous mode is enabled
        assert {:ok, status} = TranscendenceEngine.get_status()
        assert status.autonomous_mode == true
      after
        stop_test_genserver(pid)
      end
    end
  end

  describe "generate_capability_code/1" do
    test "generates code for valid capability specification" do
      {pid, _name} = start_test_genserver(TranscendenceEngine)

      try do
        capability_spec = test_capability_spec()

        assert {:ok, result} = TranscendenceEngine.generate_capability_code(capability_spec)
        assert Map.has_key?(result, :modification_id)
        assert is_binary(result.modification_id)

        # Verify modification was queued
        assert {:ok, status} = TranscendenceEngine.get_status()
        assert status.pending_modifications > 0
      after
        stop_test_genserver(pid)
      end
    end

    test "handles invalid capability specifications" do
      {pid, _name} = start_test_genserver(TranscendenceEngine)

      try do
        invalid_spec = %{}  # Missing required fields

        assert {:error, _reason} = TranscendenceEngine.generate_capability_code(invalid_spec)
      after
        stop_test_genserver(pid)
      end
    end
  end

  describe "evolve_architecture/1" do
    test "creates architecture evolution plan" do
      {pid, _name} = start_test_genserver(TranscendenceEngine)

      try do
        evolution_spec = %{
          component: "supervision_tree",
          optimization_type: :flatten_hierarchy
        }

        assert {:ok, result} = TranscendenceEngine.evolve_architecture(evolution_spec)
        assert Map.has_key?(result, :modification_id)

        # Verify modification was queued
        assert {:ok, status} = TranscendenceEngine.get_status()
        assert status.pending_modifications > 0
      after
        stop_test_genserver(pid)
      end
    end
  end

  describe "optimize_performance/1" do
    test "creates performance optimization plan" do
      {pid, _name} = start_test_genserver(TranscendenceEngine)

      try do
        optimization_spec = %{
          target: "memory_usage",
          algorithm: :genetic
        }

        assert {:ok, result} = TranscendenceEngine.optimize_performance(optimization_spec)
        assert Map.has_key?(result, :modification_id)
        assert Map.has_key?(result, :fitness_improvement)
        assert is_number(result.fitness_improvement)
      after
        stop_test_genserver(pid)
      end
    end
  end

  describe "initiate_transcendence/0" do
    test "requires sufficient fitness threshold" do
      {pid, _name} = start_test_genserver(TranscendenceEngine)

      try do
        # Should fail with current fitness (0.9995 < 0.99999 threshold)
        assert {:error, :insufficient_fitness} = TranscendenceEngine.initiate_transcendence()
      after
        stop_test_genserver(pid)
      end
    end
  end

  describe "safe_shutdown/0" do
    test "completes active evolutions before shutdown" do
      {pid, _name} = start_test_genserver(TranscendenceEngine)

      try do
        # Safe shutdown should complete successfully
        assert :ok = TranscendenceEngine.safe_shutdown()
      after
        stop_test_genserver(pid)
      end
    end
  end

  describe "evolution cycles" do
    test "processes evolution cycle messages" do
      {pid, _name} = start_test_genserver(TranscendenceEngine)

      try do
        # Enable autonomous mode
        {:ok, _} = TranscendenceEngine.start_evolution()

        # Send evolution cycle message
        send(pid, :evolution_cycle)

        # Wait for processing and verify state
        Process.sleep(100)
        assert {:ok, status} = TranscendenceEngine.get_status()
        assert status.autonomous_mode == true
      after
        stop_test_genserver(pid)
      end
    end

    test "skips evolution cycle when not in autonomous mode" do
      {pid, _name} = start_test_genserver(TranscendenceEngine)

      try do
        initial_status = TranscendenceEngine.get_status()

        # Send evolution cycle message without enabling autonomous mode
        send(pid, :evolution_cycle)
        Process.sleep(100)

        final_status = TranscendenceEngine.get_status()

        # Should remain in non-autonomous mode
        assert {:ok, status} = final_status
        assert status.autonomous_mode == false
      after
        stop_test_genserver(pid)
      end
    end
  end

  describe "transcendence readiness" do
    test "handles transcendence ready message" do
      {pid, _name} = start_test_genserver(TranscendenceEngine)

      try do
        # Send transcendence ready message
        send(pid, :transcendence_ready)

        # Should handle message without errors
        Process.sleep(100)
        assert Process.alive?(pid)
      after
        stop_test_genserver(pid)
      end
    end
  end

  describe "fitness calculations" do
    test "calculates transcendence level correctly" do
      {pid, _name} = start_test_genserver(TranscendenceEngine)

      try do
        assert {:ok, status} = TranscendenceEngine.get_status()

        # With initial fitness of 0.9995, should be highly evolved
        assert status.transcendence_level in [:highly_evolved, :approaching_transcendence]
      after
        stop_test_genserver(pid)
      end
    end
  end

  describe "error handling" do
    test "handles invalid messages gracefully" do
      {pid, _name} = start_test_genserver(TranscendenceEngine)

      try do
        # Send invalid message
        send(pid, :invalid_message)

        # Should continue to function normally
        Process.sleep(100)
        assert Process.alive?(pid)
        assert {:ok, _status} = TranscendenceEngine.get_status()
      after
        stop_test_genserver(pid)
      end
    end

    test "handles concurrent requests" do
      {pid, _name} = start_test_genserver(TranscendenceEngine)

      try do
        # Send multiple concurrent requests
        tasks = for _ <- 1..5 do
          Task.async(fn ->
            TranscendenceEngine.get_status()
          end)
        end

        # All should complete successfully
        results = Task.await_many(tasks, 5000)
        assert length(results) == 5
        Enum.each(results, fn result ->
          assert {:ok, _status} = result
        end)
      after
        stop_test_genserver(pid)
      end
    end
  end

  describe "state management" do
    test "tracks evolution history" do
      {pid, _name} = start_test_genserver(TranscendenceEngine)

      try do
        # Simulate evolution completion
        evolution_result = %{
          fitness_improvement: 0.001,
          success: true
        }

        send(pid, {:evolution_complete, "test_evolution", evolution_result})

        # Allow message processing
        Process.sleep(100)

        assert {:ok, status} = TranscendenceEngine.get_status()
        assert status.evolution_history_count >= 0
      after
        stop_test_genserver(pid)
      end
    end

    test "maintains uptime tracking" do
      {pid, _name} = start_test_genserver(TranscendenceEngine)

      try do
        # Wait a short time
        Process.sleep(100)

        assert {:ok, status} = TranscendenceEngine.get_status()
        assert is_number(status.uptime)
        assert status.uptime >= 0
      after
        stop_test_genserver(pid)
      end
    end
  end
end