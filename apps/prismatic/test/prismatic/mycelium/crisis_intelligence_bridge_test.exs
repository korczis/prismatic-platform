defmodule Prismatic.Mycelium.CrisisIntelligenceBridgeTest do
  @moduledoc """
  Tests for Crisis Intelligence Mycelial Bridge - Phase 4 Pattern Propagation.

  Tests cross-domain integration between:
  - OSINT: Investigation signals → Crisis detection triggers
  - Power Graph: Network vulnerability → Propagation modeling
  - Academy: Crisis training → Knowledge reinforcement
  - Agents: Coordination protocols → Emergency response
  """

  use ExUnit.Case, async: true

  alias Prismatic.Mycelium.CrisisIntelligenceBridge

  describe "start_link/1" do
    test "starts the bridge process with default options" do
      # Start with unique name to avoid conflicts
      name = :"test_bridge_#{:rand.uniform(100_000)}"
      {:ok, pid} = GenServer.start_link(CrisisIntelligenceBridge, [], name: name)

      assert Process.alive?(pid)
      GenServer.stop(pid)
    end
  end

  describe "register_crisis_event/1" do
    setup do
      name = :"test_bridge_#{:rand.uniform(100_000)}"
      {:ok, pid} = GenServer.start_link(CrisisIntelligenceBridge, [], name: name)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{pid: pid, name: name}
    end

    test "registers a crisis event and returns crisis ID", %{name: name} do
      crisis_data = %{
        type: :cyber,
        severity: :high,
        source: :test
      }

      {:ok, crisis_id} = GenServer.call(name, {:register_crisis, crisis_data}, 5_000)

      assert is_binary(crisis_id)
      assert String.starts_with?(crisis_id, "crisis-")
    end

    test "increments crises_detected metric", %{name: name} do
      crisis_data = %{type: :operational, severity: :medium}

      # Get initial metrics
      {:ok, initial_status} = GenServer.call(name, :get_status, 5_000)
      initial_count = initial_status.metrics.crises_detected

      # Register a crisis
      {:ok, _} = GenServer.call(name, {:register_crisis, crisis_data}, 5_000)

      # Verify metric incremented
      {:ok, new_status} = GenServer.call(name, :get_status, 5_000)
      assert new_status.metrics.crises_detected == initial_count + 1
    end

    test "adds crisis to active_crises list", %{name: name} do
      crisis_data = %{type: :financial, severity: :critical}

      {:ok, crisis_id} = GenServer.call(name, {:register_crisis, crisis_data}, 5_000)
      {:ok, status} = GenServer.call(name, :get_status, 5_000)

      assert status.active_crises_count >= 1
    end
  end

  describe "get_cross_domain_status/0" do
    setup do
      name = :"test_bridge_#{:rand.uniform(100_000)}"
      {:ok, pid} = GenServer.start_link(CrisisIntelligenceBridge, [], name: name)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{pid: pid, name: name}
    end

    test "returns bridge status with all required fields", %{name: name} do
      {:ok, status} = GenServer.call(name, :get_status, 5_000)

      assert is_binary(status.bridge_id)
      assert %DateTime{} = status.started_at
      assert is_integer(status.uptime_seconds)
      assert is_map(status.integration_state)
      assert is_map(status.metrics)
      assert is_map(status.health)
    end

    test "returns integration state for all domains", %{name: name} do
      {:ok, status} = GenServer.call(name, :get_status, 5_000)

      assert Map.has_key?(status.integration_state, :osint)
      assert Map.has_key?(status.integration_state, :power_graph)
      assert Map.has_key?(status.integration_state, :academy)
      assert Map.has_key?(status.integration_state, :agents)
    end

    test "returns metrics with expected counters", %{name: name} do
      {:ok, status} = GenServer.call(name, :get_status, 5_000)

      assert Map.has_key?(status.metrics, :total_propagations)
      assert Map.has_key?(status.metrics, :crises_detected)
      assert Map.has_key?(status.metrics, :alerts_dispatched)
      assert Map.has_key?(status.metrics, :training_triggered)
      assert Map.has_key?(status.metrics, :avg_latency_ms)
    end
  end

  describe "propagate_to_domain/1" do
    setup do
      name = :"test_bridge_#{:rand.uniform(100_000)}"
      {:ok, pid} = GenServer.start_link(CrisisIntelligenceBridge, [], name: name)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{pid: pid, name: name}
    end

    test "propagates to OSINT domain", %{name: name} do
      result = GenServer.call(name, {:propagate_to, :osint}, 30_000)

      assert match?(%{domain: :osint, status: _, patterns_propagated: _, latency_ms: _}, result)
      assert result.status in [:success, :partial, :failed]
      assert is_integer(result.patterns_propagated)
      assert is_integer(result.latency_ms)
    end

    test "propagates to Power Graph domain", %{name: name} do
      result = GenServer.call(name, {:propagate_to, :power_graph}, 30_000)

      assert result.domain == :power_graph
      assert result.status in [:success, :partial, :failed]
    end

    test "propagates to Academy domain", %{name: name} do
      result = GenServer.call(name, {:propagate_to, :academy}, 30_000)

      assert result.domain == :academy
      assert result.status in [:success, :partial, :failed]
    end

    test "propagates to Agents domain", %{name: name} do
      result = GenServer.call(name, {:propagate_to, :agents}, 30_000)

      assert result.domain == :agents
      assert result.status in [:success, :partial, :failed]
    end

    test "updates integration state after propagation", %{name: name} do
      GenServer.call(name, {:propagate_to, :osint}, 30_000)
      {:ok, status} = GenServer.call(name, :get_status, 5_000)

      osint_state = status.integration_state.osint
      assert osint_state.status in [:success, :partial, :failed]
      assert %DateTime{} = osint_state.last_sync
    end
  end

  describe "propagate_crisis_intelligence/0" do
    setup do
      name = :"test_bridge_#{:rand.uniform(100_000)}"
      {:ok, pid} = GenServer.start_link(CrisisIntelligenceBridge, [], name: name)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{pid: pid, name: name}
    end

    test "returns comprehensive propagation report", %{name: name} do
      {:ok, report} = GenServer.call(name, :propagate_all, 120_000)

      assert is_binary(report.propagation_id)
      assert %DateTime{} = report.timestamp
      assert is_integer(report.duration_ms)
      assert is_map(report.results)
      assert is_map(report.totals)
    end

    test "includes results for all domains", %{name: name} do
      {:ok, report} = GenServer.call(name, :propagate_all, 120_000)

      assert Map.has_key?(report.results, :osint)
      assert Map.has_key?(report.results, :power_graph)
      assert Map.has_key?(report.results, :academy)
      assert Map.has_key?(report.results, :agents)
    end

    test "calculates total patterns and success rate", %{name: name} do
      {:ok, report} = GenServer.call(name, :propagate_all, 120_000)

      assert is_integer(report.totals.patterns_propagated)
      assert is_float(report.totals.success_rate)
      assert report.totals.success_rate >= 0.0
      assert report.totals.success_rate <= 100.0
    end

    test "increments total_propagations metric", %{name: name} do
      {:ok, initial_status} = GenServer.call(name, :get_status, 5_000)
      initial_count = initial_status.metrics.total_propagations

      GenServer.call(name, :propagate_all, 120_000)

      {:ok, new_status} = GenServer.call(name, :get_status, 5_000)
      assert new_status.metrics.total_propagations == initial_count + 1
    end

    test "updates last_propagation timestamp", %{name: name} do
      {:ok, initial_status} = GenServer.call(name, :get_status, 5_000)
      assert initial_status.last_propagation == nil

      GenServer.call(name, :propagate_all, 120_000)

      {:ok, new_status} = GenServer.call(name, :get_status, 5_000)
      assert %DateTime{} = new_status.last_propagation
    end
  end

  describe "handle_info/2 - external events" do
    setup do
      name = :"test_bridge_#{:rand.uniform(100_000)}"
      {:ok, pid} = GenServer.start_link(CrisisIntelligenceBridge, [], name: name)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{pid: pid, name: name}
    end

    test "handles osint_signal message", %{pid: pid} do
      signal_data = %{
        type: :threat_detected,
        severity: :low,
        risk_score: 0.3
      }

      send(pid, {:osint_signal, signal_data})

      # Give it time to process
      Process.sleep(50)

      # Process should still be alive
      assert Process.alive?(pid)
    end

    test "handles power_graph_event message", %{pid: pid} do
      event_data = %{
        entity_id: "test-entity",
        centrality: 0.5
      }

      send(pid, {:power_graph_event, event_data})

      Process.sleep(50)
      assert Process.alive?(pid)
    end

    test "handles unknown messages gracefully", %{pid: pid} do
      send(pid, {:unknown_message, %{data: "test"}})

      Process.sleep(50)
      assert Process.alive?(pid)
    end
  end

  describe "crisis severity handling" do
    setup do
      name = :"test_bridge_#{:rand.uniform(100_000)}"
      {:ok, pid} = GenServer.start_link(CrisisIntelligenceBridge, [], name: name)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{pid: pid, name: name}
    end

    test "handles critical severity crisis", %{name: name} do
      crisis_data = %{type: :cyber, severity: :critical}
      {:ok, crisis_id} = GenServer.call(name, {:register_crisis, crisis_data}, 5_000)

      assert is_binary(crisis_id)
    end

    test "handles high severity crisis", %{name: name} do
      crisis_data = %{type: :financial, severity: :high}
      {:ok, crisis_id} = GenServer.call(name, {:register_crisis, crisis_data}, 5_000)

      assert is_binary(crisis_id)
    end

    test "handles medium severity crisis", %{name: name} do
      crisis_data = %{type: :operational, severity: :medium}
      {:ok, crisis_id} = GenServer.call(name, {:register_crisis, crisis_data}, 5_000)

      assert is_binary(crisis_id)
    end

    test "handles low severity crisis", %{name: name} do
      crisis_data = %{type: :unknown, severity: :low}
      {:ok, crisis_id} = GenServer.call(name, {:register_crisis, crisis_data}, 5_000)

      assert is_binary(crisis_id)
    end
  end

  describe "integration state consistency" do
    setup do
      name = :"test_bridge_#{:rand.uniform(100_000)}"
      {:ok, pid} = GenServer.start_link(CrisisIntelligenceBridge, [], name: name)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{pid: pid, name: name}
    end

    test "maintains consistent state across multiple operations", %{name: name} do
      # Register multiple crises
      for i <- 1..5 do
        {:ok, _} =
          GenServer.call(
            name,
            {:register_crisis, %{type: :test, severity: :medium, index: i}},
            5_000
          )
      end

      # Propagate multiple times
      for _ <- 1..3 do
        {:ok, _} = GenServer.call(name, :propagate_all, 120_000)
      end

      # Verify state consistency
      {:ok, status} = GenServer.call(name, :get_status, 5_000)

      assert status.metrics.crises_detected == 5
      assert status.metrics.total_propagations == 3
      assert status.active_crises_count == 5
    end

    test "limits active_crises to 100", %{name: name} do
      # Register 110 crises
      for i <- 1..110 do
        {:ok, _} = GenServer.call(name, {:register_crisis, %{type: :test, index: i}}, 5_000)
      end

      {:ok, status} = GenServer.call(name, :get_status, 5_000)

      # Should be limited to 100
      assert status.active_crises_count <= 100
    end
  end
end
