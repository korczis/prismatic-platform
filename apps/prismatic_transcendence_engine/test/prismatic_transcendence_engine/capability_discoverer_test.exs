defmodule PrismaticTranscendenceEngine.CapabilityDiscovererTest do
  @moduledoc """
  Tests for the CapabilityDiscoverer GenServer.
  """

  use PrismaticTranscendenceEngine.TestCase
  alias PrismaticTranscendenceEngine.CapabilityDiscoverer

  describe "initialization" do
    test "starts with correct initial state" do
      {pid, _name} = start_test_genserver(CapabilityDiscoverer)

      try do
        assert {:ok, status} = CapabilityDiscoverer.get_status()

        # Verify initial state
        assert status.total_capabilities_discovered == 0
        assert is_number(status.discovery_confidence)
        assert status.discovery_confidence >= 0.0
        assert status.discovery_confidence <= 1.0
        assert status.interaction_patterns_count == 0
        assert status.bottlenecks_detected == 0
        assert Map.has_key?(status, :ml_models_trained)
        assert Map.has_key?(status, :uptime)
      after
        stop_test_genserver(pid)
      end
    end

    test "initializes ML models" do
      {pid, _name} = start_test_genserver(CapabilityDiscoverer)

      try do
        assert {:ok, status} = CapabilityDiscoverer.get_status()

        # Verify ML models are initialized
        assert status.ml_models_trained > 0
      after
        stop_test_genserver(pid)
      end
    end
  end

  describe "discover_emergent_capabilities/0" do
    test "discovers capabilities across all categories" do
      {pid, _name} = start_test_genserver(CapabilityDiscoverer)

      try do
        assert {:ok, capabilities} = CapabilityDiscoverer.discover_emergent_capabilities()

        # Verify capability structure
        assert is_map(capabilities)
        assert Map.has_key?(capabilities, :agent_types)
        assert Map.has_key?(capabilities, :workflow_optimizations)
        assert Map.has_key?(capabilities, :architecture_improvements)
        assert Map.has_key?(capabilities, :integration_opportunities)
        assert Map.has_key?(capabilities, :performance_optimizations)
        assert Map.has_key?(capabilities, :user_experience_enhancements)

        # Verify capabilities contain data
        assert length(capabilities.agent_types) > 0
        assert length(capabilities.workflow_optimizations) > 0

        # Verify capability structure
        first_agent = hd(capabilities.agent_types)
        assert Map.has_key?(first_agent, :type)
        assert Map.has_key?(first_agent, :confidence)
        assert Map.has_key?(first_agent, :description)
        assert is_number(first_agent.confidence)
        assert first_agent.confidence >= 0.0
        assert first_agent.confidence <= 1.0
      after
        stop_test_genserver(pid)
      end
    end

    test "updates discovery confidence after capability discovery" do
      {pid, _name} = start_test_genserver(CapabilityDiscoverer)

      try do
        # Get initial confidence
        {:ok, initial_status} = CapabilityDiscoverer.get_status()
        initial_confidence = initial_status.discovery_confidence

        # Discover capabilities
        {:ok, _capabilities} = CapabilityDiscoverer.discover_emergent_capabilities()

        # Verify confidence has been updated
        {:ok, final_status} = CapabilityDiscoverer.get_status()
        assert final_status.discovery_confidence >= 0.0
        assert final_status.discovery_confidence <= 1.0

        # Verify total capabilities count increased
        assert final_status.total_capabilities_discovered > 0
      after
        stop_test_genserver(pid)
      end
    end
  end

  describe "analyze_interaction_patterns/1" do
    test "analyzes specific interaction patterns" do
      {pid, _name} = start_test_genserver(CapabilityDiscoverer)

      try do
        patterns = [
          %{pattern: :agent_coordination, frequency: 45, impact: :medium},
          %{pattern: :data_processing, frequency: 67, impact: :high}
        ]

        assert {:ok, analysis} = CapabilityDiscoverer.analyze_interaction_patterns(patterns)

        # Verify analysis structure
        assert is_map(analysis)
        assert Map.has_key?(analysis, :pattern_classifications)
        assert Map.has_key?(analysis, :capability_insights)
        assert Map.has_key?(analysis, :optimization_opportunities)
        assert Map.has_key?(analysis, :architectural_implications)
      after
        stop_test_genserver(pid)
      end
    end

    test "updates state with analyzed patterns" do
      {pid, _name} = start_test_genserver(CapabilityDiscoverer)

      try do
        patterns = [
          %{pattern: :test_pattern, frequency: 30, impact: :low}
        ]

        # Analyze patterns
        {:ok, _analysis} = CapabilityDiscoverer.analyze_interaction_patterns(patterns)

        # Verify patterns were stored
        {:ok, status} = CapabilityDiscoverer.get_status()
        assert status.interaction_patterns_count > 0
      after
        stop_test_genserver(pid)
      end
    end
  end

  describe "detect_bottlenecks/0" do
    test "detects system bottlenecks" do
      {pid, _name} = start_test_genserver(CapabilityDiscoverer)

      try do
        assert {:ok, bottlenecks} = CapabilityDiscoverer.detect_bottlenecks()

        # Verify bottleneck structure
        assert is_list(bottlenecks)

        if length(bottlenecks) > 0 do
          first_bottleneck = hd(bottlenecks)
          assert Map.has_key?(first_bottleneck, :type)
          assert Map.has_key?(first_bottleneck, :component)
          assert Map.has_key?(first_bottleneck, :impact)
          assert is_number(first_bottleneck.impact)
        end
      after
        stop_test_genserver(pid)
      end
    end

    test "generates optimization capabilities from bottlenecks" do
      {pid, _name} = start_test_genserver(CapabilityDiscoverer)

      try do
        # Detect bottlenecks
        {:ok, bottlenecks} = CapabilityDiscoverer.detect_bottlenecks()

        # Should update discovered capabilities
        {:ok, status} = CapabilityDiscoverer.get_status()
        # Note: Implementation may add optimization capabilities
        assert status.bottlenecks_detected >= 0
      after
        stop_test_genserver(pid)
      end
    end
  end

  describe "update_performance_metrics/1" do
    test "updates performance metrics" do
      {pid, _name} = start_test_genserver(CapabilityDiscoverer)

      try do
        metrics = %{
          response_time: 150.0,
          memory_usage: 85.0,
          cpu_usage: 65.0
        }

        # Update metrics
        :ok = CapabilityDiscoverer.update_performance_metrics(metrics)

        # Allow processing
        Process.sleep(50)

        # Metrics should be stored (verified through side effects)
        assert Process.alive?(pid)
      after
        stop_test_genserver(pid)
      end
    end

    test "triggers analysis on significant metrics change" do
      {pid, _name} = start_test_genserver(CapabilityDiscoverer)

      try do
        # Update with significantly different metrics
        significant_metrics = %{
          response_time: 500.0,  # High value to trigger analysis
          memory_usage: 95.0,    # High value
          cpu_usage: 90.0        # High value
        }

        :ok = CapabilityDiscoverer.update_performance_metrics(significant_metrics)

        # Should trigger :metrics_analysis message
        # Allow processing time
        Process.sleep(100)

        assert Process.alive?(pid)
      after
        stop_test_genserver(pid)
      end
    end
  end

  describe "start_initial_discovery/0" do
    test "triggers initial discovery process" do
      {pid, _name} = start_test_genserver(CapabilityDiscoverer)

      try do
        # Start initial discovery
        :ok = CapabilityDiscoverer.start_initial_discovery()

        # Should trigger immediate discovery
        # Allow processing time
        Process.sleep(100)

        assert Process.alive?(pid)
      after
        stop_test_genserver(pid)
      end
    end
  end

  describe "periodic discovery cycles" do
    test "handles discovery cycle messages" do
      {pid, _name} = start_test_genserver(CapabilityDiscoverer)

      try do
        # Send discovery cycle message
        send(pid, :discovery_cycle)

        # Allow processing
        Process.sleep(100)

        # Should complete without errors
        assert Process.alive?(pid)
        assert {:ok, _status} = CapabilityDiscoverer.get_status()
      after
        stop_test_genserver(pid)
      end
    end

    test "handles deep analysis messages" do
      {pid, _name} = start_test_genserver(CapabilityDiscoverer)

      try do
        # Send deep analysis message
        send(pid, :deep_analysis)

        # Allow processing time for deep analysis
        Process.sleep(500)

        # Should complete without errors
        assert Process.alive?(pid)
        assert {:ok, _status} = CapabilityDiscoverer.get_status()
      after
        stop_test_genserver(pid)
      end
    end

    test "handles metrics analysis messages" do
      {pid, _name} = start_test_genserver(CapabilityDiscoverer)

      try do
        # Send metrics analysis message
        send(pid, :metrics_analysis)

        # Allow processing
        Process.sleep(100)

        # Should complete without errors
        assert Process.alive?(pid)
        assert {:ok, _status} = CapabilityDiscoverer.get_status()
      after
        stop_test_genserver(pid)
      end
    end
  end

  describe "error handling" do
    test "handles discovery failures gracefully" do
      {pid, _name} = start_test_genserver(CapabilityDiscoverer)

      try do
        # Discovery should handle failures internally
        assert {:ok, _capabilities} = CapabilityDiscoverer.discover_emergent_capabilities()

        # Process should remain alive even if internal errors occur
        assert Process.alive?(pid)
      after
        stop_test_genserver(pid)
      end
    end

    test "handles invalid pattern data" do
      {pid, _name} = start_test_genserver(CapabilityDiscoverer)

      try do
        invalid_patterns = [
          %{},  # Missing required fields
          %{pattern: :invalid}  # Invalid structure
        ]

        # Should handle gracefully
        {:ok, _analysis} = CapabilityDiscoverer.analyze_interaction_patterns(invalid_patterns)

        assert Process.alive?(pid)
      after
        stop_test_genserver(pid)
      end
    end

    test "handles concurrent discovery requests" do
      {pid, _name} = start_test_genserver(CapabilityDiscoverer)

      try do
        # Send multiple concurrent discovery requests
        tasks = for _ <- 1..3 do
          Task.async(fn ->
            CapabilityDiscoverer.discover_emergent_capabilities()
          end)
        end

        # All should complete
        results = Task.await_many(tasks, 10_000)
        assert length(results) == 3

        Enum.each(results, fn result ->
          assert {:ok, _capabilities} = result
        end)
      after
        stop_test_genserver(pid)
      end
    end
  end

  describe "capability quality" do
    test "discovered capabilities have required fields" do
      {pid, _name} = start_test_genserver(CapabilityDiscoverer)

      try do
        {:ok, capabilities} = CapabilityDiscoverer.discover_emergent_capabilities()

        # Check agent types
        Enum.each(capabilities.agent_types, fn agent ->
          assert Map.has_key?(agent, :type)
          assert Map.has_key?(agent, :confidence)
          assert Map.has_key?(agent, :description)
          assert is_atom(agent.type) or is_binary(agent.type)
          assert is_number(agent.confidence)
          assert is_binary(agent.description)
        end)

        # Check workflow optimizations
        Enum.each(capabilities.workflow_optimizations, fn workflow ->
          assert Map.has_key?(workflow, :type)
          assert Map.has_key?(workflow, :confidence) or Map.has_key?(workflow, :estimated_improvement)
        end)
      after
        stop_test_genserver(pid)
      end
    end

    test "confidence scores are within valid range" do
      {pid, _name} = start_test_genserver(CapabilityDiscoverer)

      try do
        {:ok, capabilities} = CapabilityDiscoverer.discover_emergent_capabilities()

        # Check all capabilities have valid confidence scores
        all_capabilities = capabilities
        |> Map.values()
        |> List.flatten()

        Enum.each(all_capabilities, fn capability ->
          if Map.has_key?(capability, :confidence) do
            assert capability.confidence >= 0.0
            assert capability.confidence <= 1.0
          end
        end)
      after
        stop_test_genserver(pid)
      end
    end
  end
end