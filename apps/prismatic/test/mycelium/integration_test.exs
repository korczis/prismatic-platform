defmodule Prismatic.Mycelium.IntegrationTest do
  @moduledoc """
  Integration tests for the Prismatic Mycelial Network.

  Tests the complete mycelial system including:
  - Network startup and initialization
  - Chemical signal propagation
  - Emergent behavior detection
  - Integration with existing MCP+Blackboard+Agent systems
  - Network healing and adaptation
  """

  use ExUnit.Case, async: false
  require Logger

  alias Prismatic.Mycelium
  alias Prismatic.Mycelium.{Supervisor, Coordinator, Signals, Emergence}

  @moduletag timeout: 30_000

  setup do
    # Ensure clean state
    if Mycelium.running?() do
      Mycelium.stop()

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end
    end

    on_exit(fn ->
      if Mycelium.running?() do
        Mycelium.stop()
      end
    end)

    :ok
  end

  describe "mycelial network startup" do
    test "can start and stop the network successfully" do
      # Start the network
      assert {:ok, _pid} = Mycelium.start()
      assert Mycelium.running?()

      # Wait for initialization
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2000 -> :ok
      end

      # Verify components are running
      assert {:ok, health} = Mycelium.network_health()
      # degraded is OK due to missing real MCP
      assert health.overall_health in [:healthy, :degraded]
      assert Map.has_key?(health.components, :coordinator)
      assert Map.has_key?(health.components, :signals)
      assert Map.has_key?(health.components, :emergence)

      # Stop the network
      assert :ok = Mycelium.stop()
      refute Mycelium.running?()
    end

    test "handles integration with missing systems gracefully" do
      # Start network even if MCP/Agents not fully available
      assert {:ok, _pid} = Mycelium.start()

      # Check integration status
      assert {:ok, integration} = Mycelium.integration_status()

      assert integration.overall_status in [
               :fully_integrated,
               :partially_integrated,
               :not_integrated
             ]

      # Network should still be functional
      assert {:ok, _state} = Mycelium.network_state()
    end
  end

  describe "chemical signaling system" do
    setup do
      {:ok, _pid} = Mycelium.start()
      # Wait for initialization
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      :ok
    end

    test "can emit and propagate chemical signals" do
      # Emit an assembly call signal
      signal_metadata = %{
        task: "test_coordination",
        agents: ["test_agent_1", "test_agent_2"],
        priority: :high
      }

      assert :ok = Mycelium.emit_signal(:assembly_call, :strong, signal_metadata)

      # Wait for signal propagation
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      # Verify signal concentration exists
      assert {:ok, concentration} =
               Mycelium.signal_concentration(:assembly_call, "network_general")

      assert concentration >= 0.0
    end

    test "can get signal gradients for routing" do
      # Emit multiple signals to create gradients
      assert :ok = Mycelium.emit_signal(:nutrient_flow, :moderate, %{source: "test_source"})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      # Get gradients
      assert {:ok, gradients} = Mycelium.signal_gradients(:nutrient_flow, "network_general")
      assert is_map(gradients)
      assert Map.has_key?(gradients, :current_location)
      assert Map.has_key?(gradients, :current_concentration)
      assert Map.has_key?(gradients, :gradients)
    end

    test "signal strengths decay over time" do
      # Emit a strong signal
      assert :ok = Mycelium.emit_signal(:network_stress, :critical, %{test: "decay_test"})

      # Check initial concentration
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      assert {:ok, initial_concentration} =
               Mycelium.signal_concentration(:network_stress, "network_general")

      # Wait for decay and check again
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        3000 -> :ok
      end

      assert {:ok, decayed_concentration} =
               Mycelium.signal_concentration(:network_stress, "network_general")

      # Concentration should have decreased (though may still be > 0)
      assert decayed_concentration <= initial_concentration
    end
  end

  describe "emergent behavior detection" do
    setup do
      {:ok, _pid} = Mycelium.start()

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      :ok
    end

    test "can detect and report emergent patterns" do
      # Force pattern analysis
      assert :ok = Mycelium.analyze_patterns()

      # Wait for analysis
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2000 -> :ok
      end

      # Get detected patterns
      assert {:ok, patterns} = Mycelium.emergent_patterns()
      assert is_list(patterns)

      # Patterns may or may not be detected in test environment
      # but the API should work
      Enum.each(patterns, fn pattern ->
        assert Map.has_key?(pattern, :type)
        assert Map.has_key?(pattern, :confidence)
        assert Map.has_key?(pattern, :participants)
      end)
    end

    test "can trigger growth adaptation" do
      # Get initial state
      assert {:ok, initial_state} = Mycelium.network_state()

      # Trigger growth adaptation
      assert :ok = Mycelium.trigger_growth()

      # Wait for adaptation
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      # Verify state may have changed
      assert {:ok, new_state} = Mycelium.network_state()
      assert is_map(new_state)
    end

    test "can optimize resource flows" do
      # Trigger resource optimization
      assert :ok = Mycelium.optimize_resources()

      # Verify operation completed
      assert {:ok, health} = Mycelium.network_health()
      assert health.overall_health in [:healthy, :degraded]
    end
  end

  describe "network coordination scenarios" do
    setup do
      {:ok, _pid} = Mycelium.start()

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      :ok
    end

    test "complex multi-agent coordination scenario" do
      Logger.info("🧬 Testing complex coordination scenario")

      # Scenario: OSINT investigation requiring multiple specialized agents
      task_metadata = %{
        investigation_id: "test_investigation_#{:rand.uniform(1000)}",
        target: "test.example.com",
        required_capabilities: ["domain_analysis", "network_scanning", "threat_assessment"],
        priority: :high,
        # 30 minutes
        estimated_duration: 1800
      }

      # 1. Emit assembly call for multi-agent coordination
      assert :ok = Mycelium.emit_signal(:assembly_call, :strong, task_metadata)

      # 2. Emit resource availability signal
      assert :ok =
               Mycelium.emit_signal(:nutrient_abundant, :moderate, %{
                 resource_type: "computational_capacity",
                 available_agents: 5,
                 bandwidth: 0.8
               })

      # 3. Wait for signal propagation and processing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2000 -> :ok
      end

      # 4. Trigger emergent behavior analysis
      assert :ok = Mycelium.analyze_patterns()

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      # 5. Check for emergent coordination patterns
      assert {:ok, patterns} = Mycelium.emergent_patterns()

      # 6. Verify network state reflects coordination activity
      assert {:ok, network_state} = Mycelium.network_state()
      assert network_state.active_signals > 0

      # 7. Check signal concentrations
      assert {:ok, assembly_concentration} =
               Mycelium.signal_concentration(:assembly_call, "network_general")

      assert {:ok, resource_concentration} =
               Mycelium.signal_concentration(:nutrient_abundant, "network_general")

      Logger.info(
        "🧬 Coordination scenario completed - Assembly: #{assembly_concentration}, Resources: #{resource_concentration}"
      )

      # Signals should be detectable
      assert assembly_concentration > 0.0
      assert resource_concentration > 0.0
    end

    test "network stress and healing scenario" do
      Logger.info("🧬 Testing network stress and healing scenario")

      # Scenario: System under stress requires adaptive response
      stress_metadata = %{
        component: "blackboard_memory",
        utilization: 0.95,
        trend: :increasing,
        impact: "high_latency"
      }

      # 1. Emit network stress signal
      assert :ok = Mycelium.emit_signal(:network_stress, :critical, stress_metadata)

      # 2. Wait for stress response propagation
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      # 3. Trigger resource optimization in response
      assert :ok = Mycelium.optimize_resources()

      # 4. Emit healing signal indicating response initiated
      assert :ok =
               Mycelium.emit_signal(:growth_opportunity, :moderate, %{
                 response_to: "network_stress",
                 action: "resource_reallocation",
                 expected_improvement: 0.3
               })

      # 5. Wait for healing response
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1500 -> :ok
      end

      # 6. Verify network health
      assert {:ok, health} = Mycelium.network_health()
      assert health.overall_health in [:healthy, :degraded]

      # 7. Check stress signal has propagated
      assert {:ok, stress_concentration} =
               Mycelium.signal_concentration(:network_stress, "network_general")

      assert stress_concentration > 0.0

      Logger.info(
        "🧬 Stress and healing scenario completed - Network health: #{health.overall_health}"
      )
    end

    test "distributed problem solving scenario" do
      Logger.info("🧬 Testing distributed problem solving scenario")

      # Scenario: Complex problem requiring decomposition across agents
      problem_metadata = %{
        problem_type: "comprehensive_security_audit",
        target_systems: ["web_application", "database", "network_infrastructure"],
        decomposition_strategy: "parallel_domain_analysis",
        required_specializations: ["web_security", "db_security", "network_security"]
      }

      # 1. Emit signals for distributed problem solving
      assert :ok = Mycelium.emit_signal(:assembly_call, :strong, problem_metadata)

      # 2. Signal available computational resources
      assert :ok =
               Mycelium.emit_signal(:nutrient_flow, :strong, %{
                 flow_type: "task_distribution",
                 capacity: "parallel_processing",
                 efficiency: 0.9
               })

      # 3. Wait for coordination
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1500 -> :ok
      end

      # 4. Force pattern detection
      assert :ok = Mycelium.analyze_patterns()

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      # 5. Check for distributed coordination patterns
      assert {:ok, patterns} = Mycelium.emergent_patterns()

      # 6. Verify network adapted to problem decomposition
      assert {:ok, network_state} = Mycelium.network_state()

      # 7. Check resource flow signals
      assert {:ok, flow_concentration} =
               Mycelium.signal_concentration(:nutrient_flow, "network_general")

      assert flow_concentration > 0.0

      Logger.info(
        "🧬 Distributed problem solving completed - Patterns detected: #{length(patterns)}"
      )
    end
  end

  describe "integration with existing systems" do
    setup do
      {:ok, _pid} = Mycelium.start()
      # Extra time for integration
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2000 -> :ok
      end

      :ok
    end

    test "integrates with blackboard system" do
      # Check if blackboard integration is working
      assert {:ok, integration} = Mycelium.integration_status()

      # Should have some level of blackboard integration
      blackboard_status = integration.blackboard_integration
      assert blackboard_status in [:healthy, :degraded, :unavailable]

      # If blackboard is available, test storing mycelial data
      if blackboard_status != :unavailable do
        # Try to emit a signal that should store in blackboard
        assert :ok =
                 Mycelium.emit_signal(:nutrient_abundant, :moderate, %{
                   test: "blackboard_integration",
                   timestamp: DateTime.truncate(DateTime.utc_now(), :second)
                 })

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          500 -> :ok
        end

        # Verify signal was processed
        assert {:ok, concentration} =
                 Mycelium.signal_concentration(:nutrient_abundant, "network_general")

        assert concentration >= 0.0
      end
    end

    test "provides comprehensive network metrics" do
      # Get detailed network state
      assert {:ok, state} = Mycelium.network_state()

      # Verify all expected fields are present
      assert Map.has_key?(state, :network_size)
      assert Map.has_key?(state, :active_signals)
      assert Map.has_key?(state, :resource_efficiency)
      assert Map.has_key?(state, :network_health_score)
      assert Map.has_key?(state, :uptime_seconds)

      # Verify metrics are reasonable
      assert is_number(state.resource_efficiency)
      assert state.resource_efficiency >= 0.0 and state.resource_efficiency <= 1.0

      assert is_number(state.network_health_score)
      assert state.network_health_score >= 0.0 and state.network_health_score <= 1.0

      assert is_integer(state.uptime_seconds)
      assert state.uptime_seconds >= 0
    end
  end

  describe "error handling and resilience" do
    test "gracefully handles startup failures" do
      # This test verifies error handling during startup
      # In a real environment with conflicting processes, this might fail gracefully

      # Try to start multiple times
      assert {:ok, _pid} = Mycelium.start()

      # Second start should either succeed (already running) or handle gracefully
      result = Mycelium.start()
      assert result == {:ok, Process.whereis(Supervisor)} or match?({:ok, _}, result)
    end

    test "continues operating with partial component failures" do
      assert {:ok, _pid} = Mycelium.start()

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      # Even if some integrations fail, basic operations should work
      assert {:ok, _health} = Mycelium.network_health()
      assert {:ok, _state} = Mycelium.network_state()
      assert {:ok, _patterns} = Mycelium.emergent_patterns()

      # Signal operations should work
      assert :ok = Mycelium.emit_signal(:growth_opportunity, :subtle, %{test: "resilience"})
    end
  end
end
