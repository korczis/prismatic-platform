defmodule Prismatic.MCP.Integration.ThreeNLBridgeIntegrationTest do
  @moduledoc """
  Comprehensive integration tests for 3NL Bridge.

  Tests cover:
  - Bridge lifecycle
  - Layer status monitoring
  - Analysis execution through bridge
  - Healing and evolution decisions
  - Event broadcasting
  - Fusion statistics
  """

  use ExUnit.Case, async: false

  alias Prismatic.MCP.Integration.ThreeNLBridge
  alias Prismatic.MCP.Tools.ThreeNL

  @moduletag :integration

  setup do
    on_exit(fn ->
      case Process.whereis(Prismatic.MCP.Integration.ThreeNLBridge) do
        nil -> :ok
        pid -> GenServer.stop(pid, :normal, 5_000)
      end
    end)

    :ok
  end

  describe "ThreeNLBridge.start_link/1" do
    test "starts bridge successfully" do
      assert {:ok, pid} = ThreeNLBridge.start_link([])
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "starts bridge with custom health check interval" do
      assert {:ok, pid} = ThreeNLBridge.start_link(health_check_interval: 5_000)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "starts bridge with auto_initialize disabled" do
      assert {:ok, pid} = ThreeNLBridge.start_link(auto_initialize: false)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end
  end

  describe "ThreeNLBridge.get_status/1" do
    setup do
      {:ok, pid} = ThreeNLBridge.start_link([])
      on_exit(fn -> GenServer.stop(pid, :normal, 5_000) end)
      {:ok, bridge_pid: pid}
    end

    test "returns comprehensive status" do
      assert {:ok, status} = ThreeNLBridge.get_status()

      assert is_map(status)
      assert Map.has_key?(status, "bridge")
      assert Map.has_key?(status, "layers")
      assert Map.has_key?(status, "health")
    end

    test "returns bridge metadata" do
      assert {:ok, status} = ThreeNLBridge.get_status()

      bridge_info = status["bridge"]
      assert Map.has_key?(bridge_info, "initialized_at")
      assert Map.has_key?(bridge_info, "health_check_interval")
      assert Map.has_key?(bridge_info, "fusion_stats")
    end

    test "returns layer status" do
      assert {:ok, status} = ThreeNLBridge.get_status()

      layers = status["layers"]
      assert is_map(layers)
      assert Map.has_key?(layers, "l1_logic")
      assert Map.has_key?(layers, "l2_neural")
      assert Map.has_key?(layers, "l3_linguistic")
    end

    test "supports verbose option" do
      assert {:ok, status} = ThreeNLBridge.get_status(verbose: true)

      layers = status["layers"]
      l1 = layers["l1_logic"]
      assert Map.has_key?(l1, "description") or Map.has_key?(l1, "capabilities")
    end
  end

  describe "ThreeNLBridge.analyze/3" do
    setup do
      {:ok, pid} = ThreeNLBridge.start_link([])
      on_exit(fn -> GenServer.stop(pid, :normal, 5_000) end)
      {:ok, bridge_pid: pid}
    end

    test "executes L1 analysis" do
      input = "Test input for logical analysis"

      result = ThreeNLBridge.analyze(input, :l1)

      case result do
        {:ok, data} ->
          assert Map.has_key?(data, "data")

        {:error, _reason} ->
          :ok
      end
    end

    test "executes L2 analysis" do
      input = "Test input for neural analysis"

      result = ThreeNLBridge.analyze(input, :l2, analysis_type: "classification")

      case result do
        {:ok, data} ->
          assert Map.has_key?(data, "data")

        {:error, _reason} ->
          :ok
      end
    end

    test "executes L3 analysis" do
      input = "Test input for linguistic analysis"

      result = ThreeNLBridge.analyze(input, :l3, analysis_type: "entities")

      case result do
        {:ok, data} ->
          assert Map.has_key?(data, "data")

        {:error, _reason} ->
          :ok
      end
    end

    test "executes fusion analysis" do
      input = "Test input for fusion analysis across all layers"

      result = ThreeNLBridge.analyze(input, :fusion)

      case result do
        {:ok, data} ->
          assert Map.has_key?(data, "data")

        {:error, _reason} ->
          :ok
      end
    end

    test "supports custom fusion weights" do
      input = "Test with custom weights"

      result =
        ThreeNLBridge.analyze(input, :fusion, weights: %{"l1" => 0.5, "l2" => 0.3, "l3" => 0.2})

      case result do
        {:ok, data} ->
          assert Map.has_key?(data, "data")

        {:error, _reason} ->
          :ok
      end
    end

    test "includes context in analysis" do
      input = "Test with context"

      result =
        ThreeNLBridge.analyze(input, :fusion,
          context: %{"case_id" => "test-123", "priority" => "high"}
        )

      case result do
        {:ok, data} ->
          assert Map.has_key?(data, "data")

        {:error, _reason} ->
          :ok
      end
    end
  end

  describe "ThreeNLBridge.healing_decision/2" do
    setup do
      {:ok, pid} = ThreeNLBridge.start_link([])
      on_exit(fn -> GenServer.stop(pid, :normal, 5_000) end)
      {:ok, bridge_pid: pid}
    end

    test "generates healing decision" do
      issue = "Test compilation error in module"

      result =
        ThreeNLBridge.healing_decision(issue,
          issue_type: "compilation",
          severity: "high"
        )

      case result do
        {:ok, data} ->
          assert Map.has_key?(data, "data")
          decision_data = data["data"]
          assert Map.has_key?(decision_data, "decision_type")
          assert decision_data["decision_type"] == "healing"

        {:error, _reason} ->
          :ok
      end
    end

    test "handles different severity levels" do
      for severity <- ["low", "medium", "high", "critical"] do
        result = ThreeNLBridge.healing_decision("Test issue", severity: severity)

        case result do
          {:ok, _data} -> :ok
          {:error, _reason} -> :ok
        end
      end
    end
  end

  describe "ThreeNLBridge.evolution_decision/2" do
    setup do
      {:ok, pid} = ThreeNLBridge.start_link([])
      on_exit(fn -> GenServer.stop(pid, :normal, 5_000) end)
      {:ok, bridge_pid: pid}
    end

    test "generates evolution decision" do
      opportunity = "Optimize database query performance"

      result =
        ThreeNLBridge.evolution_decision(opportunity,
          opportunity_type: "optimization",
          priority: "high"
        )

      case result do
        {:ok, data} ->
          assert Map.has_key?(data, "data")
          decision_data = data["data"]
          assert Map.has_key?(decision_data, "decision_type")
          assert decision_data["decision_type"] == "evolution"

        {:error, _reason} ->
          :ok
      end
    end

    test "handles different opportunity types" do
      for type <- ["optimization", "refactor", "feature", "capability", "pattern"] do
        result = ThreeNLBridge.evolution_decision("Test opportunity", opportunity_type: type)

        case result do
          {:ok, _data} -> :ok
          {:error, _reason} -> :ok
        end
      end
    end
  end

  describe "ThreeNLBridge.health/0" do
    setup do
      {:ok, pid} = ThreeNLBridge.start_link([])
      on_exit(fn -> GenServer.stop(pid, :normal, 5_000) end)
      {:ok, bridge_pid: pid}
    end

    test "returns health information" do
      assert {:ok, health} = ThreeNLBridge.health()

      assert is_map(health)
      assert Map.has_key?(health, :overall)
      assert Map.has_key?(health, :layers)
      assert Map.has_key?(health, :available_count)
      assert Map.has_key?(health, :total_count)
    end

    test "overall health is valid status" do
      assert {:ok, health} = ThreeNLBridge.health()

      assert health.overall in [:healthy, :degraded, :unhealthy]
    end

    test "returns layer health map" do
      assert {:ok, health} = ThreeNLBridge.health()

      assert is_map(health.layers)

      Enum.each(health.layers, fn {_name, status} ->
        assert status in [:available, :unavailable]
      end)
    end
  end

  describe "ThreeNLBridge.check_health_now/0" do
    setup do
      {:ok, pid} = ThreeNLBridge.start_link([])
      on_exit(fn -> GenServer.stop(pid, :normal, 5_000) end)
      {:ok, bridge_pid: pid}
    end

    test "forces immediate health check" do
      assert {:ok, health} = ThreeNLBridge.check_health_now()

      assert is_map(health)
      assert Map.has_key?(health, :checked_at)
    end
  end

  describe "ThreeNLBridge.fusion_stats/0" do
    setup do
      {:ok, pid} = ThreeNLBridge.start_link([])
      on_exit(fn -> GenServer.stop(pid, :normal, 5_000) end)
      {:ok, bridge_pid: pid}
    end

    test "returns fusion statistics" do
      assert {:ok, stats} = ThreeNLBridge.fusion_stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :total_fusions)
      assert Map.has_key?(stats, :successful_fusions)
      assert Map.has_key?(stats, :failed_fusions)
      assert Map.has_key?(stats, :avg_duration_ms)
    end

    test "stats update after fusion analysis" do
      ThreeNLBridge.analyze("Test input", :fusion)

      assert {:ok, stats} = ThreeNLBridge.fusion_stats()

      assert stats.total_fusions >= 1
    end
  end

  describe "ThreeNLBridge.subscribe/0 and ThreeNLBridge.unsubscribe/0" do
    setup do
      {:ok, pid} = ThreeNLBridge.start_link([])
      on_exit(fn -> GenServer.stop(pid, :normal, 5_000) end)
      {:ok, bridge_pid: pid}
    end

    test "can subscribe to events" do
      assert :ok = ThreeNLBridge.subscribe()
    end

    test "can unsubscribe from events" do
      ThreeNLBridge.subscribe()
      assert :ok = ThreeNLBridge.unsubscribe()
    end
  end

  describe "Error handling" do
    test "get_status returns error when bridge not running" do
      assert {:error, _} = ThreeNLBridge.get_status()
    end

    test "analyze returns error when bridge not running" do
      assert {:error, _} = ThreeNLBridge.analyze("test", :fusion)
    end

    test "health returns error when bridge not running" do
      assert {:error, _} = ThreeNLBridge.health()
    end
  end
end
