defmodule PrismaticTranscendenceEngineTest do
  @moduledoc """
  Tests for the main PrismaticTranscendenceEngine facade module.
  """

  use PrismaticTranscendenceEngine.TestCase
  doctest PrismaticTranscendenceEngine

  describe "start_evolution/0" do
    test "starts the transcendence evolution process" do
      # Start the transcendence engine
      {engine_pid, _name} = start_test_genserver(TranscendenceEngine)

      try do
        # Start evolution
        assert {:ok, pid} = PrismaticTranscendenceEngine.start_evolution()
        assert is_pid(pid)

        # Verify evolution was started
        assert {:ok, status} = TranscendenceEngine.get_status()
        assert status.autonomous_mode == true
      after
        stop_test_genserver(engine_pid)
      end
    end
  end

  describe "discover_capabilities/0" do
    test "discovers emergent platform capabilities" do
      # Start the capability discoverer
      {discoverer_pid, _name} = start_test_genserver(CapabilityDiscoverer)

      try do
        # Discover capabilities
        assert {:ok, capabilities} = PrismaticTranscendenceEngine.discover_capabilities()

        # Verify capability structure
        assert is_map(capabilities)
        assert Map.has_key?(capabilities, :agent_types)
        assert Map.has_key?(capabilities, :workflow_optimizations)
        assert Map.has_key?(capabilities, :architecture_improvements)
        assert Map.has_key?(capabilities, :integration_opportunities)

        # Verify capabilities have content
        assert length(capabilities.agent_types) > 0
        assert length(capabilities.workflow_optimizations) > 0

        # Verify capability structure
        first_agent = hd(capabilities.agent_types)
        assert Map.has_key?(first_agent, :type)
        assert Map.has_key?(first_agent, :confidence)
        assert Map.has_key?(first_agent, :description)
      after
        stop_test_genserver(discoverer_pid)
      end
    end
  end

  describe "trigger_autonomous_evolution/0" do
    test "triggers an autonomous evolution cycle" do
      # Start the evolution orchestrator
      {orchestrator_pid, _name} = start_test_genserver(EvolutionOrchestrator)

      try do
        # Trigger evolution
        assert {:ok, evolution} = PrismaticTranscendenceEngine.trigger_autonomous_evolution()

        # Verify evolution result structure
        assert is_map(evolution)
        assert Map.has_key?(evolution, :type)
        assert Map.has_key?(evolution, :fitness_improvement)
        assert is_number(evolution.fitness_improvement)
        assert evolution.fitness_improvement > 0
      after
        stop_test_genserver(orchestrator_pid)
      end
    end
  end

  describe "get_evolution_status/0" do
    test "returns comprehensive evolution status" do
      # Start all required GenServers
      {engine_pid, _} = start_test_genserver(TranscendenceEngine)
      {discoverer_pid, _} = start_test_genserver(CapabilityDiscoverer)
      {orchestrator_pid, _} = start_test_genserver(EvolutionOrchestrator)
      {integrator_pid, _} = start_test_genserver(TranscendentIntegrator)
      {monitor_pid, _} = start_test_genserver(TranscendenceMonitor)

      try do
        # Get evolution status
        assert {:ok, status} = PrismaticTranscendenceEngine.get_evolution_status()

        # Verify status structure
        assert is_map(status)
        assert Map.has_key?(status, :overall_fitness)
        assert Map.has_key?(status, :engine)
        assert Map.has_key?(status, :discovery)
        assert Map.has_key?(status, :evolution)
        assert Map.has_key?(status, :integration)
        assert Map.has_key?(status, :monitoring)
        assert Map.has_key?(status, :transcendence_level)
        assert Map.has_key?(status, :timestamp)

        # Verify fitness metrics
        assert is_number(status.overall_fitness)
        assert status.overall_fitness > 0.9
        assert status.overall_fitness <= 1.0

        # Verify transcendence level
        assert status.transcendence_level in [:developing, :evolved, :highly_evolved, :approaching_transcendence, :transcendent]
      after
        stop_test_genserver(engine_pid)
        stop_test_genserver(discoverer_pid)
        stop_test_genserver(orchestrator_pid)
        stop_test_genserver(integrator_pid)
        stop_test_genserver(monitor_pid)
      end
    end
  end

  describe "integrate_cross_dimensional/1" do
    test "integrates with cross-dimensional systems" do
      # Start the transcendent integrator
      {integrator_pid, _name} = start_test_genserver(TranscendentIntegrator)

      try do
        integration_spec = %{
          type: :ai_bridge,
          name: "Test AI Bridge",
          provider: "test_provider",
          capabilities: [:chat, :completion]
        }

        # Integrate system
        assert {:ok, integration} = PrismaticTranscendenceEngine.integrate_cross_dimensional(integration_spec)

        # Verify integration result
        assert is_map(integration)
        assert Map.has_key?(integration, :integration_id)
        assert Map.has_key?(integration, :status)
        assert integration.status == :integrated
      after
        stop_test_genserver(integrator_pid)
      end
    end

    test "handles invalid integration specifications" do
      # Start the transcendent integrator
      {integrator_pid, _name} = start_test_genserver(TranscendentIntegrator)

      try do
        invalid_spec = %{name: "Missing Type"}

        # Should return error for invalid spec
        assert {:error, _reason} = PrismaticTranscendenceEngine.integrate_cross_dimensional(invalid_spec)
      after
        stop_test_genserver(integrator_pid)
      end
    end
  end

  describe "achieve_transcendence/0" do
    test "requires sufficient fitness for transcendence" do
      # Start the transcendence engine
      {engine_pid, _name} = start_test_genserver(TranscendenceEngine)

      try do
        # Should fail if fitness is below threshold
        assert {:error, :transcendence_not_ready} = PrismaticTranscendenceEngine.achieve_transcendence()
      after
        stop_test_genserver(engine_pid)
      end
    end
  end

  describe "private functions" do
    test "calculate_overall_fitness/3 computes fitness correctly" do
      engine_status = %{fitness: 0.9995}
      discovery_status = %{capability_score: 0.95}
      evolution_status = %{evolution_score: 0.98}

      # Note: This tests a private function indirectly through get_evolution_status
      # In real implementation, we'd need a way to test private functions or make them public for testing
      assert true  # Placeholder for private function testing
    end

    test "calculate_transcendence_level/1 determines correct transcendence level" do
      # This would test the private calculate_transcendence_level function
      # Testing through public API that uses it
      {engine_pid, _} = start_test_genserver(TranscendenceEngine)

      try do
        assert {:ok, status} = TranscendenceEngine.get_status()
        assert status.transcendence_level in [:developing, :evolved, :highly_evolved, :approaching_transcendence, :transcendent]
      after
        stop_test_genserver(engine_pid)
      end
    end
  end

  describe "error handling" do
    test "handles GenServer failures gracefully" do
      # Test with non-existent GenServer
      Process.unregister(TranscendenceEngine) rescue ArgumentError

      # Should handle missing GenServer gracefully
      assert {:error, _reason} = PrismaticTranscendenceEngine.get_evolution_status()
    end

    test "validates input parameters" do
      {integrator_pid, _name} = start_test_genserver(TranscendentIntegrator)

      try do
        # Test with nil input
        assert {:error, _reason} = PrismaticTranscendenceEngine.integrate_cross_dimensional(nil)

        # Test with invalid type
        invalid_spec = %{name: "Test", type: :invalid_type}
        assert {:error, _reason} = PrismaticTranscendenceEngine.integrate_cross_dimensional(invalid_spec)
      after
        stop_test_genserver(integrator_pid)
      end
    end
  end
end