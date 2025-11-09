defmodule Prismatic.Storage.Telemetry.HeartbeatEmitterTest do
  use ExUnit.Case, async: true

  alias Prismatic.Storage.Telemetry.HeartbeatEmitter

  setup do
    # Start a heartbeat emitter with a unique name and short interval for testing
    name = :"HeartbeatEmitter#{System.unique_integer([:positive])}"
    # Use 100ms interval for faster testing
    {:ok, pid} = HeartbeatEmitter.start_link(name: name, interval: 100)

    on_exit(fn ->
      if Process.alive?(pid) do
        Process.exit(pid, :normal)
      end
    end)

    {:ok, emitter: pid, name: name}
  end

  describe "start_link/1" do
    test "starts successfully with default interval" do
      name = :"HeartbeatEmitter#{System.unique_integer([:positive])}"
      assert {:ok, pid} = HeartbeatEmitter.start_link(name: name)
      assert Process.alive?(pid)
      Process.exit(pid, :normal)
    end

    test "starts with custom interval", %{emitter: pid} do
      assert Process.alive?(pid)
    end
  end

  describe "heartbeat broadcasting" do
    test "broadcasts heartbeat events to PubSub" do
      # Subscribe to the heartbeat topic
      :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, "telemetry:heartbeat")

      # Start emitter with short interval
      name = :"HeartbeatEmitter#{System.unique_integer([:positive])}"
      {:ok, _pid} = HeartbeatEmitter.start_link(name: name, interval: 100)

      # Wait for at least one heartbeat
      assert_receive {:heartbeat, metadata}, 500

      # Verify metadata structure
      assert is_map(metadata)
      assert %DateTime{} = metadata.timestamp
      assert metadata.system_health in [:healthy, :warning, :degraded, :unknown]
      assert is_integer(metadata.active_processes)
      assert is_float(metadata.memory_mb)
      assert is_map(metadata.operation_metrics)
      assert is_integer(metadata.heartbeat_count)
      assert is_integer(metadata.uptime_seconds)
      assert metadata.node == node()
      assert metadata.emitter == HeartbeatEmitter

      # Clean up subscription
      Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "telemetry:heartbeat")
    end

    test "broadcasts multiple heartbeats" do
      :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, "telemetry:heartbeat")

      name = :"HeartbeatEmitter#{System.unique_integer([:positive])}"
      {:ok, _pid} = HeartbeatEmitter.start_link(name: name, interval: 100)

      # Receive first heartbeat
      assert_receive {:heartbeat, metadata1}, 500
      first_count = metadata1.heartbeat_count

      # Receive second heartbeat
      assert_receive {:heartbeat, metadata2}, 500
      second_count = metadata2.heartbeat_count

      # Verify heartbeat count increments
      assert second_count > first_count

      Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "telemetry:heartbeat")
    end

    test "includes operation metrics in heartbeat" do
      :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, "telemetry:heartbeat")

      name = :"HeartbeatEmitter#{System.unique_integer([:positive])}"
      {:ok, _pid} = HeartbeatEmitter.start_link(name: name, interval: 100)

      assert_receive {:heartbeat, metadata}, 500

      # Verify operation_metrics is present
      assert is_map(metadata.operation_metrics)

      # If OperationCollector is available, it should have metrics structure
      # If not available, it should have error key
      assert Map.has_key?(metadata.operation_metrics, :total_operations) or
               Map.has_key?(metadata.operation_metrics, :error)

      Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "telemetry:heartbeat")
    end
  end

  describe "system health detection" do
    test "returns health status in heartbeat" do
      :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, "telemetry:heartbeat")

      name = :"HeartbeatEmitter#{System.unique_integer([:positive])}"
      {:ok, _pid} = HeartbeatEmitter.start_link(name: name, interval: 100)

      assert_receive {:heartbeat, metadata}, 500

      # System health should be one of the valid statuses
      assert metadata.system_health in [:healthy, :warning, :degraded, :unknown]

      Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "telemetry:heartbeat")
    end

    test "includes process count and memory usage" do
      :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, "telemetry:heartbeat")

      name = :"HeartbeatEmitter#{System.unique_integer([:positive])}"
      {:ok, _pid} = HeartbeatEmitter.start_link(name: name, interval: 100)

      assert_receive {:heartbeat, metadata}, 500

      # Process count should be positive
      assert metadata.active_processes > 0

      # Memory should be positive (in MB)
      assert metadata.memory_mb > 0.0

      Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "telemetry:heartbeat")
    end
  end

  describe "uptime tracking" do
    test "tracks uptime in seconds" do
      :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, "telemetry:heartbeat")

      name = :"HeartbeatEmitter#{System.unique_integer([:positive])}"
      {:ok, _pid} = HeartbeatEmitter.start_link(name: name, interval: 100)

      # First heartbeat
      assert_receive {:heartbeat, metadata1}, 500
      uptime1 = metadata1.uptime_seconds

      # Wait a bit
      Process.sleep(200)

      # Second heartbeat
      assert_receive {:heartbeat, metadata2}, 500
      uptime2 = metadata2.uptime_seconds

      # Uptime should increase
      assert uptime2 >= uptime1

      Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "telemetry:heartbeat")
    end
  end

  describe "interval configuration" do
    test "respects custom interval" do
      :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, "telemetry:heartbeat")

      # Start with 200ms interval
      name = :"HeartbeatEmitter#{System.unique_integer([:positive])}"
      {:ok, _pid} = HeartbeatEmitter.start_link(name: name, interval: 200)

      # Should receive first heartbeat within 300ms
      assert_receive {:heartbeat, _metadata1}, 300

      # Should receive second heartbeat within another 300ms
      assert_receive {:heartbeat, _metadata2}, 300

      Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "telemetry:heartbeat")
    end
  end
end
