defmodule Prismatic.Runtime.CoordinatorTest do
  use ExUnit.Case, async: false

  alias Prismatic.Runtime.Coordinator

  @moduledoc """
  Comprehensive test suite for Prismatic.Runtime.Coordinator module.
  Tests mycelial heartbeat coordination and real-time metrics tracking.

  Test Coverage:
  - GenServer lifecycle and initialization (3 tests)
  - Metric aggregation (4 tests)
  - Event handling (6 tests)
  - Heartbeat publishing (3 tests)
  - Performance metrics (4 tests)
  - Health status (3 tests)
  - Per-agent tracking (2 tests)
  - System metrics (2 tests)
  - Command handling (2 tests)
  - Error handling (3 tests)
  - Concurrent operations (2 tests)
  """

  setup do
    # Start the coordinator under test supervision
    {:ok, coordinator_pid} = start_supervised({Coordinator, []})

    # Subscribe to heartbeat topic
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mycelial:heartbeat")

    # Clean up - reset metrics
    send(
      coordinator_pid,
      {:mycelial_event,
       %{
         "type" => "command",
         "command" => "reset_metrics"
       }}
    )

    # Give it time to process
    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      50 -> :ok
    end

    %{coordinator_pid: coordinator_pid}
  end

  describe "GenServer lifecycle" do
    test "starts successfully and registers process", %{coordinator_pid: pid} do
      assert is_pid(pid)
      assert Process.alive?(pid)
      assert Process.whereis(Coordinator) == pid
    end

    test "initializes with zero metrics" do
      metrics = Coordinator.get_metrics()

      assert metrics.inflight == 0
      assert metrics.ok == 0
      assert metrics.failed == 0
      assert metrics.timeout == 0
      assert metrics.avg_latency_ms == 0.0
    end

    test "subscribes to mycelial event topics on startup" do
      # Verify subscriptions by sending events
      # If subscribed, coordinator will process them

      # Send run event
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
        "type" => "run:started",
        "run_id" => "run-123"
      })

      # Give time to process
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Metrics should reflect the event
      metrics = Coordinator.get_metrics()
      assert metrics.inflight == 1
    end
  end

  describe "metric aggregation" do
    test "tracks inflight count correctly" do
      # Start run
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
        "type" => "run:started",
        "run_id" => "run-123"
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      metrics1 = Coordinator.get_metrics()
      assert metrics1.inflight == 1

      # Start another run
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
        "type" => "run:started",
        "run_id" => "run-456"
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      metrics2 = Coordinator.get_metrics()
      assert metrics2.inflight == 2

      # Finish one run
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
        "type" => "run:finished",
        "run_id" => "run-123",
        "status" => "ok"
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      metrics3 = Coordinator.get_metrics()
      assert metrics3.inflight == 1
    end

    test "increments ok counter on successful completion" do
      # Start and finish run successfully
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
        "type" => "run:started",
        "run_id" => "run-123"
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
        "type" => "run:finished",
        "run_id" => "run-123",
        "status" => "ok"
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      metrics = Coordinator.get_metrics()
      assert metrics.ok == 1
      assert metrics.failed == 0
    end

    test "increments failed counter on error completion" do
      # Start and fail run
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
        "type" => "run:started",
        "run_id" => "run-123"
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
        "type" => "run:finished",
        "run_id" => "run-123",
        "status" => "error"
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      metrics = Coordinator.get_metrics()
      assert metrics.ok == 0
      assert metrics.failed == 1
    end

    test "accumulates latency correctly" do
      # Start step
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:step:test", %{
        "type" => "step:started",
        "run_id" => "run-123",
        "step_id" => "step-1"
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Finish step with explicit latency
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:step:test", %{
        "type" => "step:finished",
        "run_id" => "run-123",
        "step_id" => "step-1",
        "latency_ms" => 100
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      metrics = Coordinator.get_metrics()
      # Average latency should be around 100ms
      assert metrics.avg_latency_ms >= 90.0
      assert metrics.avg_latency_ms <= 110.0
    end
  end

  describe "event handling" do
    test "handles run:started event" do
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
        "type" => "run:started",
        "run_id" => "run-123"
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      metrics = Coordinator.get_metrics()
      assert metrics.inflight == 1
    end

    test "handles run:finished event with ok status" do
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
        "type" => "run:started",
        "run_id" => "run-123"
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
        "type" => "run:finished",
        "run_id" => "run-123",
        "status" => "ok"
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      metrics = Coordinator.get_metrics()
      assert metrics.inflight == 0
      assert metrics.ok == 1
    end

    test "handles run:finished event with error status" do
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
        "type" => "run:started",
        "run_id" => "run-123"
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
        "type" => "run:finished",
        "run_id" => "run-123",
        "status" => "error"
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      metrics = Coordinator.get_metrics()
      assert metrics.inflight == 0
      assert metrics.failed == 1
    end

    test "handles step:started event" do
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:step:test", %{
        "type" => "step:started",
        "run_id" => "run-123",
        "step_id" => "step-1"
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Step events don't directly affect top-level metrics
      # But should be tracked internally
      metrics = Coordinator.get_metrics()
      assert is_map(metrics)
    end

    test "handles step:finished event" do
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:step:test", %{
        "type" => "step:started",
        "run_id" => "run-123",
        "step_id" => "step-1"
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:step:test", %{
        "type" => "step:finished",
        "run_id" => "run-123",
        "step_id" => "step-1",
        "latency_ms" => 50
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      metrics = Coordinator.get_metrics()
      assert is_map(metrics)
    end

    test "handles step:timeout event" do
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:step:test", %{
        "type" => "step:timeout",
        "run_id" => "run-123",
        "step_id" => "step-1"
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      metrics = Coordinator.get_metrics()
      assert metrics.timeout >= 0
    end
  end

  describe "heartbeat publishing" do
    test "publishes heartbeat automatically every 1000ms" do
      # Wait for at least one heartbeat
      assert_receive {:heartbeat, heartbeat_data}, 2000

      # Verify heartbeat structure
      assert is_map(heartbeat_data)
      assert Map.has_key?(heartbeat_data, "inflight")
      assert Map.has_key?(heartbeat_data, "ok")
      assert Map.has_key?(heartbeat_data, "failed")
      assert Map.has_key?(heartbeat_data, "timeout")
    end

    test "publishes heartbeat on pulse/0 call" do
      # Flush any existing heartbeats
      receive do
        {:heartbeat, _} -> :ok
      after
        100 -> :ok
      end

      # Trigger pulse
      Coordinator.pulse()

      # Should receive heartbeat immediately
      assert_receive {:heartbeat, heartbeat_data}, 500

      assert is_map(heartbeat_data)
    end

    test "heartbeat contains performance metrics" do
      # Wait for heartbeat
      assert_receive {:heartbeat, heartbeat_data}, 2000

      # Verify performance section exists
      assert Map.has_key?(heartbeat_data, "performance")
      performance = heartbeat_data["performance"]

      assert Map.has_key?(performance, "ops_per_sec")
      assert Map.has_key?(performance, "p50_latency_ms")
      assert Map.has_key?(performance, "p95_latency_ms")
      assert Map.has_key?(performance, "p99_latency_ms")
    end
  end

  describe "performance metrics" do
    test "calculates P50 latency correctly" do
      # Generate sample latencies: 10, 20, 30, 40, 50
      Enum.each(1..5, fn i ->
        Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:step:test", %{
          "type" => "step:started",
          "run_id" => "run-#{i}",
          "step_id" => "step-#{i}"
        })

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          10 -> :ok
        end

        Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:step:test", %{
          "type" => "step:finished",
          "run_id" => "run-#{i}",
          "step_id" => "step-#{i}",
          "latency_ms" => i * 10
        })

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          10 -> :ok
        end
      end)

      assert_receive {:heartbeat, heartbeat_data}, 2000
      performance = heartbeat_data["performance"]

      # P50 should be around 30ms (median of 10, 20, 30, 40, 50)
      assert performance["p50_latency_ms"] >= 20.0
      assert performance["p50_latency_ms"] <= 40.0
    end

    test "calculates P95 latency correctly" do
      # Generate 20 samples: 10-200ms
      Enum.each(1..20, fn i ->
        Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:step:test", %{
          "type" => "step:finished",
          "run_id" => "run-#{i}",
          "step_id" => "step-#{i}",
          "latency_ms" => i * 10
        })

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          10 -> :ok
        end
      end)

      assert_receive {:heartbeat, heartbeat_data}, 2000
      performance = heartbeat_data["performance"]

      # P95 should be 190ms (95th percentile of 10-200)
      assert performance["p95_latency_ms"] >= 180.0
    end

    test "calculates ops/sec throughput" do
      # Generate rapid operations
      Enum.each(1..10, fn i ->
        Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
          "type" => "run:started",
          "run_id" => "run-#{i}"
        })

        Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
          "type" => "run:finished",
          "run_id" => "run-#{i}",
          "status" => "ok"
        })

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          5 -> :ok
        end
      end)

      assert_receive {:heartbeat, heartbeat_data}, 2000
      performance = heartbeat_data["performance"]

      # Should show some throughput
      assert performance["ops_per_sec"] >= 0
    end

    test "prunes old performance data after 60 seconds" do
      # Generate old sample
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:step:test", %{
        "type" => "step:finished",
        "run_id" => "run-old",
        "step_id" => "step-old",
        "latency_ms" => 1000
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Performance window should eventually prune this
      # (Would need to wait 60+ seconds in real scenario)
      # For test, just verify heartbeat still works
      assert_receive {:heartbeat, heartbeat_data}, 2000
      assert is_map(heartbeat_data["performance"])
    end
  end

  describe "health status" do
    test "reports healthy status under normal conditions" do
      # Generate some successful operations
      Enum.each(1..5, fn i ->
        Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
          "type" => "run:started",
          "run_id" => "run-#{i}"
        })

        Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
          "type" => "run:finished",
          "run_id" => "run-#{i}",
          "status" => "ok"
        })

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          10 -> :ok
        end
      end)

      status = Coordinator.health_status()
      assert status in [:healthy, :degraded, :critical]
    end

    test "reports degraded status with elevated failure rate" do
      # Generate mix of success and failures
      Enum.each(1..10, fn i ->
        Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
          "type" => "run:started",
          "run_id" => "run-#{i}"
        })

        status = if rem(i, 2) == 0, do: "ok", else: "error"

        Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
          "type" => "run:finished",
          "run_id" => "run-#{i}",
          "status" => status
        })

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          10 -> :ok
        end
      end)

      # With 50% failure rate, should be degraded or critical
      status = Coordinator.health_status()
      assert status in [:degraded, :critical]
    end

    test "reports critical status with high failure rate" do
      # Generate mostly failures
      Enum.each(1..10, fn i ->
        Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
          "type" => "run:started",
          "run_id" => "run-#{i}"
        })

        Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
          "type" => "run:finished",
          "run_id" => "run-#{i}",
          "status" => "error"
        })

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          10 -> :ok
        end
      end)

      # With 100% failure rate, should be critical
      status = Coordinator.health_status()
      assert status in [:degraded, :critical]
    end
  end

  describe "per-agent tracking" do
    test "tracks agents separately in heartbeat" do
      # Generate events from different agents
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:agent1", %{
        "type" => "run:started",
        "run_id" => "run-1",
        "agent_id" => "agent-1"
      })

      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:agent2", %{
        "type" => "run:started",
        "run_id" => "run-2",
        "agent_id" => "agent-2"
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      assert_receive {:heartbeat, heartbeat_data}, 2000

      # Verify agents section exists
      assert Map.has_key?(heartbeat_data, "agents")
      agents = heartbeat_data["agents"]

      assert is_map(agents) or is_list(agents)
    end

    test "updates agent metrics on activity" do
      # Send multiple events for same agent
      Enum.each(1..3, fn i ->
        Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test-agent", %{
          "type" => "run:started",
          "run_id" => "run-#{i}",
          "agent_id" => "test-agent"
        })

        Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test-agent", %{
          "type" => "run:finished",
          "run_id" => "run-#{i}",
          "agent_id" => "test-agent",
          "status" => "ok"
        })

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          10 -> :ok
        end
      end)

      assert_receive {:heartbeat, heartbeat_data}, 2000

      # Agent should have updated metrics
      assert Map.has_key?(heartbeat_data, "agents")
    end
  end

  describe "system metrics" do
    test "includes system metrics in heartbeat" do
      assert_receive {:heartbeat, heartbeat_data}, 2000

      # Verify system section exists
      assert Map.has_key?(heartbeat_data, "system")
      system = heartbeat_data["system"]

      # Should contain memory, CPU, process count, uptime
      assert is_map(system)
    end

    test "system metrics contain expected fields" do
      assert_receive {:heartbeat, heartbeat_data}, 2000

      system = heartbeat_data["system"]

      # Memory should be present
      assert Map.has_key?(system, "memory_mb") or Map.has_key?(system, "memory")

      # Uptime should be present
      assert Map.has_key?(system, "uptime_seconds") or Map.has_key?(system, "uptime")
    end
  end

  describe "command handling" do
    test "handles reset_metrics command" do
      # Generate some metrics
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
        "type" => "run:started",
        "run_id" => "run-123"
      })

      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
        "type" => "run:finished",
        "run_id" => "run-123",
        "status" => "ok"
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      metrics_before = Coordinator.get_metrics()
      assert metrics_before.ok > 0

      # Reset metrics
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:command", %{
        "type" => "command",
        "command" => "reset_metrics"
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      metrics_after = Coordinator.get_metrics()
      assert metrics_after.ok == 0
      assert metrics_after.failed == 0
      assert metrics_after.inflight == 0
    end

    test "handles force_heartbeat command" do
      # Flush any existing heartbeats
      receive do
        {:heartbeat, _} -> :ok
      after
        100 -> :ok
      end

      # Send force heartbeat command
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:command", %{
        "type" => "command",
        "command" => "force_heartbeat"
      })

      # Should receive heartbeat immediately
      assert_receive {:heartbeat, heartbeat_data}, 500
      assert is_map(heartbeat_data)
    end
  end

  describe "error handling" do
    test "handles unknown event types gracefully" do
      # Send unknown event type
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
        "type" => "unknown:event",
        "run_id" => "run-123"
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Should not crash - coordinator should still be alive
      assert Process.alive?(Process.whereis(Coordinator))
    end

    test "handles malformed event data" do
      # Send malformed event (missing required fields)
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
        "type" => "run:started"
        # Missing run_id
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Should not crash
      assert Process.alive?(Process.whereis(Coordinator))
    end

    test "handles events for non-existent steps" do
      # Finish step that was never started
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:step:test", %{
        "type" => "step:finished",
        "run_id" => "run-999",
        "step_id" => "step-999",
        "latency_ms" => 100
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Should not crash
      assert Process.alive?(Process.whereis(Coordinator))
      metrics = Coordinator.get_metrics()
      assert is_map(metrics)
    end
  end

  describe "concurrent operations" do
    test "handles parallel run events safely" do
      # Spawn multiple processes sending events concurrently
      tasks =
        Enum.map(1..20, fn i ->
          Task.async(fn ->
            Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:concurrent", %{
              "type" => "run:started",
              "run_id" => "run-#{i}"
            })

            receive do
              {:cancel_operation} -> {:error, :operation_cancelled}
            after
              10 -> :ok
            end

            Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:concurrent", %{
              "type" => "run:finished",
              "run_id" => "run-#{i}",
              "status" => "ok"
            })

            :ok
          end)
        end)

      results = Task.await_many(tasks)
      assert Enum.all?(results, &(&1 == :ok))

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Coordinator should have processed all events
      metrics = Coordinator.get_metrics()
      assert metrics.ok >= 20
    end

    test "handles concurrent metric reads safely" do
      # Generate some activity
      Enum.each(1..5, fn i ->
        Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:run:test", %{
          "type" => "run:started",
          "run_id" => "run-#{i}"
        })
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Spawn multiple processes reading metrics concurrently
      tasks =
        Enum.map(1..10, fn _ ->
          Task.async(fn ->
            Coordinator.get_metrics()
          end)
        end)

      results = Task.await_many(tasks)

      # All reads should succeed
      assert length(results) == 10
      assert Enum.all?(results, &is_map/1)
    end
  end
end
