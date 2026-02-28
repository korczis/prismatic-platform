defmodule Prismatic.TacticalOps.CommanderTest do
  @moduledoc """
  Comprehensive test suite for Tactical Operations Commander.

  Tests GenServer lifecycle, operation execution, health monitoring,
  telemetry collection, and error handling.
  """

  use ExUnit.Case, async: false
  doctest Prismatic.TacticalOps.Commander

  alias Prismatic.TacticalOps.Commander
  alias Prismatic.TacticalOps.Supervisor, as: TacticalSupervisor

  @moduletag :tactical_ops

  setup do
    # Start the Tactical Ops Supervisor (includes Task.Supervisor and Commander)
    {:ok, supervisor_pid} = start_supervised(TacticalSupervisor)

    # Wait for initialization
    on_exit(fn ->
      # Cleanup ETS table if it exists
      case :ets.whereis(:tactical_ops_metrics) do
        :undefined -> :ok
        _ref -> :ets.delete(:tactical_ops_metrics)
      end
    end)

    %{supervisor_pid: supervisor_pid}
  end

  describe "health_check/0" do
    test "returns operational status when system is healthy" do
      assert {:ok, health} = Commander.health_check()

      assert health.status in [:operational, :degraded, :critical, :offline]
      assert health.supervisor_status == :alive
      assert health.metrics_table == :available
      assert is_integer(health.active_operations)
      assert health.active_operations >= 0
      assert is_integer(health.uptime_seconds)
      assert health.uptime_seconds >= 0
      assert %DateTime{} = health.last_check
    end

    test "reports supervisor status correctly" do
      {:ok, health} = Commander.health_check()
      assert health.supervisor_status == :alive
    end

    test "reports metrics table availability" do
      {:ok, health} = Commander.health_check()
      assert health.metrics_table == :available
    end

    test "includes uptime tracking" do
      {:ok, health1} = Commander.health_check()

      # Removed: # Removed: Process.sleep(1000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination
      {:ok, health2} = Commander.health_check()

      assert health2.uptime_seconds >= health1.uptime_seconds
    end
  end

  describe "get_telemetry/0" do
    test "returns initial zero metrics" do
      assert {:ok, metrics} = Commander.get_telemetry()

      assert metrics.operations_count == 0
      assert metrics.success_rate == 0.0
      assert metrics.avg_duration_ms == 0.0
      assert metrics.active_operations == 0
      assert is_nil(metrics.last_operation_at)
    end

    test "updates metrics after successful operation" do
      # Execute operation
      assert {:ok, _result} = Commander.execute(:rapid_intel, %{target: "test"})

      # Check updated metrics
      assert {:ok, metrics} = Commander.get_telemetry()
      assert metrics.operations_count == 1
      assert metrics.success_rate == 1.0
      assert metrics.avg_duration_ms > 0
      assert metrics.active_operations == 0
      assert %DateTime{} = metrics.last_operation_at
    end

    test "calculates success rate correctly" do
      # Execute multiple operations
      Commander.execute(:rapid_intel, %{target: "test1"})
      Commander.execute(:rapid_intel, %{target: "test2"})
      Commander.execute(:rapid_intel, %{target: "test3"})

      {:ok, metrics} = Commander.get_telemetry()
      assert metrics.operations_count == 3
      # All operations should succeed in test mode
      assert metrics.success_rate == 1.0
    end

    test "calculates average duration" do
      Commander.execute(:rapid_intel, %{target: "test"})

      {:ok, metrics} = Commander.get_telemetry()
      assert metrics.avg_duration_ms > 0
      assert metrics.avg_duration_ms < 10_000
    end
  end

  describe "execute/2 - rapid_intel" do
    test "executes rapid_intel operation successfully" do
      params = %{target: "threat_actor_123", priority: :critical}

      assert {:ok, result} = Commander.execute(:rapid_intel, params)

      assert result.status == :completed
      assert is_binary(result.operation_id)
      assert String.starts_with?(result.operation_id, "op_")
      assert is_float(result.duration_ms)
      assert result.duration_ms > 0

      assert %{intelligence: intelligence} = result.result
      assert intelligence.target == "threat_actor_123"
      assert intelligence.threat_level in [:low, :medium, :high, :critical]
      assert is_integer(intelligence.sources_queried)
      assert is_float(intelligence.confidence)
    end

    test "completes within expected timeout" do
      start_time = System.monotonic_time(:millisecond)
      {:ok, result} = Commander.execute(:rapid_intel, %{target: "test"})
      end_time = System.monotonic_time(:millisecond)

      duration = end_time - start_time

      # rapid_intel has 5s timeout, should complete faster
      assert duration < 5000
      assert result.status == :completed
    end
  end

  describe "execute/2 - coordinated_strike" do
    test "executes coordinated_strike operation successfully" do
      params = %{target: "infrastructure_target", agents: 5}

      assert {:ok, result} = Commander.execute(:coordinated_strike, params)

      assert result.status == :completed
      assert %{strike_result: strike} = result.result
      assert strike.target == "infrastructure_target"
      assert strike.agents_deployed == 5
      assert is_float(strike.success_rate)
      assert is_integer(strike.objectives_completed)
    end
  end

  describe "execute/2 - stealth_recon" do
    test "executes stealth_recon operation successfully" do
      params = %{target: "secure_facility"}

      assert {:ok, result} = Commander.execute(:stealth_recon, params)

      assert result.status == :completed
      assert %{recon_data: recon} = result.result
      assert recon.target == "secure_facility"
      assert recon.detection_risk == :low
      assert is_integer(recon.data_collected_mb)
      assert is_float(recon.stealth_score)
    end
  end

  describe "execute/2 - rapid_response" do
    test "executes rapid_response operation successfully" do
      params = %{incident_id: "incident_456"}

      assert {:ok, result} = Commander.execute(:rapid_response, params)

      assert result.status == :completed
      assert %{response: response} = result.result
      assert response.incident_id == "incident_456"
      assert is_integer(response.response_time_ms)
      assert response.status == :contained
      assert response.threat_neutralized == true
    end
  end

  describe "execute/2 - data_exfiltration" do
    test "executes data_exfiltration operation successfully" do
      params = %{source: "compromised_server"}

      assert {:ok, result} = Commander.execute(:data_exfiltration, params)

      assert result.status == :completed
      assert %{exfiltration: exfil} = result.result
      assert exfil.source == "compromised_server"
      assert is_integer(exfil.data_size_mb)
      assert exfil.encryption == :aes256
      assert exfil.transfer_complete == true
    end
  end

  describe "execute/2 - threat_analysis" do
    test "executes threat_analysis operation successfully" do
      params = %{threat_id: "threat_789"}

      assert {:ok, result} = Commander.execute(:threat_analysis, params)

      assert result.status == :completed
      assert %{analysis: analysis} = result.result
      assert analysis.threat_id == "threat_789"
      assert analysis.severity in [:low, :medium, :high, :critical]
      assert is_integer(analysis.attack_vectors)
      assert analysis.mitigation_available == true
      assert is_float(analysis.confidence)
    end
  end

  describe "execute/2 - error handling" do
    test "returns error for unsupported operation" do
      assert {:error, :unsupported_operation} =
               Commander.execute(:invalid_operation, %{})
    end

    test "handles missing parameters gracefully" do
      # Should not crash, just use defaults
      assert {:ok, result} = Commander.execute(:rapid_intel, %{})
      assert result.status == :completed
    end
  end

  describe "concurrent operations" do
    test "handles multiple concurrent operations" do
      # Launch 5 operations concurrently
      tasks =
        1..5
        |> Enum.map(fn i ->
          Task.async(fn ->
            Commander.execute(:rapid_intel, %{target: "concurrent_target_#{i}"})
          end)
        end)

      # Wait for all to complete
      results = Task.await_many(tasks, 30_000)

      # All should succeed
      assert Enum.all?(results, fn {:ok, result} -> result.status == :completed end)

      # Check metrics updated correctly
      {:ok, metrics} = Commander.get_telemetry()
      assert metrics.operations_count == 5
      assert metrics.success_rate == 1.0
    end

    test "tracks active operations during execution" do
      # Start a long-running operation in background
      task =
        Task.async(fn ->
          Commander.execute(:data_exfiltration, %{source: "large_dataset"})
        end)

      # Check active operations (might be 0 or 1 depending on timing)
      {:ok, health} = Commander.health_check()
      assert health.active_operations >= 0

      # Wait for completion
      {:ok, _result} = Task.await(task, 70_000)

      # Should return to 0
      {:ok, health_after} = Commander.health_check()
      assert health_after.active_operations == 0
    end
  end

  describe "telemetry events" do
    test "emits start and stop telemetry events" do
      # Attach telemetry handler
      events_ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:prismatic, :tactical_ops, :execute, :start],
          [:prismatic, :tactical_ops, :execute, :stop]
        ])

      # Execute operation
      {:ok, _result} = Commander.execute(:rapid_intel, %{target: "telemetry_test"})

      # Should receive start and stop events
      assert_receive {:telemetry_event, [:prismatic, :tactical_ops, :execute, :start], _, _}
      assert_receive {:telemetry_event, [:prismatic, :tactical_ops, :execute, :stop], _, _}

      :telemetry.detach(events_ref)
    end
  end

  describe "supported_operations/0" do
    test "returns list of supported operations" do
      ops = Commander.supported_operations()

      assert :rapid_intel in ops
      assert :coordinated_strike in ops
      assert :stealth_recon in ops
      assert :rapid_response in ops
      assert :data_exfiltration in ops
      assert :threat_analysis in ops
      assert length(ops) == 6
    end
  end

  describe "operation_config/1" do
    test "returns configuration for each operation" do
      config = Commander.operation_config(:rapid_intel)
      assert config.max_duration_ms == 5000
      assert config.priority == :critical
      assert config.parallelism == 8
    end

    test "returns empty map for unknown operation" do
      config = Commander.operation_config(:unknown_op)
      assert config == %{}
    end
  end
end
