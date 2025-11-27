defmodule Prismatic.Orchestrator.NodeHealthMonitorTest do
  use ExUnit.Case, async: false
  # async: false because we use PubSub and need to control timing

  alias Prismatic.Orchestrator.NodeHealthMonitor

  setup do
    # Start NodeHealthMonitor
    {:ok, monitor_pid} = start_supervised(NodeHealthMonitor)

    # Wait for initial heartbeat
    Process.sleep(100)

    on_exit(fn ->
      # Cleanup ETS table
      :ets.delete_all_objects(:node_health_state)
    end)

    %{monitor_pid: monitor_pid}
  end

  describe "start_link/1" do
    test "starts monitor successfully" do
      assert Process.whereis(NodeHealthMonitor) != nil
    end

    test "broadcasts initial heartbeat" do
      # Monitor should have registered itself
      {:ok, nodes} = NodeHealthMonitor.list_healthy_nodes()
      assert length(nodes) == 1
      assert List.first(nodes).node == node()
    end
  end

  describe "list_healthy_nodes/0" do
    test "returns list of healthy nodes" do
      {:ok, nodes} = NodeHealthMonitor.list_healthy_nodes()

      assert is_list(nodes)
      assert length(nodes) >= 1

      # Current node should be in the list
      current_node_info = Enum.find(nodes, fn n -> n.node == node() end)
      assert current_node_info != nil
      assert current_node_info.state == :healthy
    end

    test "healthy nodes have required fields" do
      {:ok, [node_info | _]} = NodeHealthMonitor.list_healthy_nodes()

      assert Map.has_key?(node_info, :node)
      assert Map.has_key?(node_info, :state)
      assert Map.has_key?(node_info, :capabilities)
      assert Map.has_key?(node_info, :last_heartbeat)
      assert Map.has_key?(node_info, :uptime_seconds)
      assert Map.has_key?(node_info, :metadata)
    end

    test "node capabilities include resource information" do
      {:ok, [node_info | _]} = NodeHealthMonitor.list_healthy_nodes()
      capabilities = node_info.capabilities

      assert Map.has_key?(capabilities, :cpu_cores)
      assert Map.has_key?(capabilities, :cpu_available)
      assert Map.has_key?(capabilities, :memory_mb)
      assert Map.has_key?(capabilities, :memory_available_mb)
      assert Map.has_key?(capabilities, :network_bandwidth_mbps)
      assert Map.has_key?(capabilities, :gpu_units)

      # Verify types
      assert is_float(capabilities.cpu_cores)
      assert is_float(capabilities.cpu_available)
      assert is_integer(capabilities.memory_mb)
      assert is_integer(capabilities.memory_available_mb)
    end
  end

  describe "list_all_nodes/0" do
    test "returns all nodes including unhealthy" do
      {:ok, nodes} = NodeHealthMonitor.list_all_nodes()

      assert is_list(nodes)
      assert length(nodes) >= 1
    end

    test "includes nodes in all states" do
      {:ok, all_nodes} = NodeHealthMonitor.list_all_nodes()
      {:ok, healthy_nodes} = NodeHealthMonitor.list_healthy_nodes()

      # All nodes should include healthy nodes
      assert length(all_nodes) >= length(healthy_nodes)
    end
  end

  describe "get_node_info/1" do
    test "returns info for current node" do
      {:ok, node_info} = NodeHealthMonitor.get_node_info(node())

      assert node_info.node == node()
      assert node_info.state == :healthy
      assert is_map(node_info.capabilities)
      assert %DateTime{} = node_info.last_heartbeat
    end

    test "returns error for unknown node" do
      assert {:error, :not_found} = NodeHealthMonitor.get_node_info(:nonexistent_node@localhost)
    end
  end

  describe "metrics/0" do
    test "returns health monitoring metrics" do
      {:ok, metrics} = NodeHealthMonitor.metrics()

      assert Map.has_key?(metrics, :heartbeats_sent)
      assert Map.has_key?(metrics, :heartbeats_received)
      assert Map.has_key?(metrics, :nodes_marked_unhealthy)
      assert Map.has_key?(metrics, :nodes_recovered)
      assert Map.has_key?(metrics, :total_nodes)
      assert Map.has_key?(metrics, :healthy_nodes)
      assert Map.has_key?(metrics, :monitor_node)

      # Verify types
      assert is_integer(metrics.heartbeats_sent)
      assert is_integer(metrics.total_nodes)
      assert is_atom(metrics.monitor_node)
    end

    test "metrics update after heartbeat" do
      {:ok, metrics_before} = NodeHealthMonitor.metrics()
      initial_heartbeats = metrics_before.heartbeats_sent

      # Wait for next heartbeat interval (~5 seconds, but we can't wait that long)
      # Instead, trigger heartbeat manually by sending message
      send(Process.whereis(NodeHealthMonitor), :broadcast_heartbeat)
      Process.sleep(100)

      {:ok, metrics_after} = NodeHealthMonitor.metrics()
      assert metrics_after.heartbeats_sent > initial_heartbeats
    end
  end

  describe "heartbeat broadcasting" do
    test "broadcasts heartbeat on schedule" do
      # Subscribe to PubSub to verify heartbeats
      :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, "orchestrator:nodes")

      # Trigger immediate heartbeat
      send(Process.whereis(NodeHealthMonitor), :broadcast_heartbeat)

      # Should receive heartbeat message
      assert_receive {:node_heartbeat, node_name, capabilities, timestamp}, 1000

      assert node_name == node()
      assert is_map(capabilities)
      assert %DateTime{} = timestamp
    end

    test "heartbeat includes node capabilities" do
      :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, "orchestrator:nodes")

      send(Process.whereis(NodeHealthMonitor), :broadcast_heartbeat)

      assert_receive {:node_heartbeat, _node, capabilities, _timestamp}, 1000

      assert capabilities.cpu_cores > 0
      assert capabilities.memory_mb > 0
    end
  end

  describe "node failure detection" do
    test "marks stale nodes as unhealthy" do
      # Create a fake stale node entry in ETS
      stale_timestamp = DateTime.add(DateTime.utc_now(), -20, :second)

      fake_node_info = %{
        node: :stale_node@localhost,
        state: :healthy,
        capabilities: %{
          cpu_cores: 4.0,
          cpu_available: 2.0,
          memory_mb: 8192,
          memory_available_mb: 4096,
          network_bandwidth_mbps: 1000,
          gpu_units: 0
        },
        last_heartbeat: stale_timestamp,
        uptime_seconds: 1000,
        metadata: %{}
      }

      :ets.insert(:node_health_state, {:stale_node@localhost, fake_node_info})

      # Trigger cleanup
      send(Process.whereis(NodeHealthMonitor), :cleanup_stale_nodes)
      Process.sleep(100)

      # Verify node was marked unhealthy
      case :ets.lookup(:node_health_state, :stale_node@localhost) do
        [{:stale_node@localhost, updated_info}] ->
          assert updated_info.state == :unhealthy

        [] ->
          flunk("Node entry should still exist")
      end
    end

    test "broadcasts node_failed when marking unhealthy" do
      :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, "orchestrator:nodes")

      # Create stale node
      stale_timestamp = DateTime.add(DateTime.utc_now(), -20, :second)

      fake_node_info = %{
        node: :failing_node@localhost,
        state: :healthy,
        capabilities: %{},
        last_heartbeat: stale_timestamp,
        uptime_seconds: 1000,
        metadata: %{}
      }

      :ets.insert(:node_health_state, {:failing_node@localhost, fake_node_info})

      # Trigger cleanup
      send(Process.whereis(NodeHealthMonitor), :cleanup_stale_nodes)

      # Should receive node_failed broadcast
      assert_receive {:node_failed, :failing_node@localhost}, 1000
    end
  end

  describe "node recovery" do
    test "marks recovered nodes as healthy" do
      # Create an unhealthy node
      unhealthy_node_info = %{
        node: :recovered_node@localhost,
        state: :unhealthy,
        capabilities: %{},
        last_heartbeat: DateTime.add(DateTime.utc_now(), -30, :second),
        uptime_seconds: 1000,
        metadata: %{}
      }

      :ets.insert(:node_health_state, {:recovered_node@localhost, unhealthy_node_info})

      # Simulate heartbeat from recovered node
      capabilities = %{
        cpu_cores: 4.0,
        cpu_available: 3.0,
        memory_mb: 8192,
        memory_available_mb: 6000,
        network_bandwidth_mbps: 1000,
        gpu_units: 0
      }

      send(
        Process.whereis(NodeHealthMonitor),
        {:node_heartbeat, :recovered_node@localhost, capabilities, DateTime.utc_now()}
      )

      Process.sleep(100)

      # Verify node is now healthy
      case :ets.lookup(:node_health_state, :recovered_node@localhost) do
        [{:recovered_node@localhost, updated_info}] ->
          assert updated_info.state == :healthy

        [] ->
          flunk("Node entry should exist")
      end

      # Check metrics
      {:ok, metrics} = NodeHealthMonitor.metrics()
      assert metrics.nodes_recovered >= 1
    end
  end

  describe "new node discovery" do
    test "discovers and registers new nodes" do
      # Simulate heartbeat from new node
      new_node = :new_node@localhost

      capabilities = %{
        cpu_cores: 8.0,
        cpu_available: 7.0,
        memory_mb: 16384,
        memory_available_mb: 12000,
        network_bandwidth_mbps: 10000,
        gpu_units: 2
      }

      send(
        Process.whereis(NodeHealthMonitor),
        {:node_heartbeat, new_node, capabilities, DateTime.utc_now()}
      )

      Process.sleep(100)

      # Verify new node was registered
      {:ok, node_info} = NodeHealthMonitor.get_node_info(new_node)
      assert node_info.node == new_node
      assert node_info.state == :healthy
      assert node_info.capabilities == capabilities
    end
  end

  describe "ETS state management" do
    test "stores node info in ETS" do
      {:ok, [node_info | _]} = NodeHealthMonitor.list_healthy_nodes()

      # Verify node is in ETS
      case :ets.lookup(:node_health_state, node_info.node) do
        [{_node, ets_info}] ->
          assert ets_info.node == node_info.node
          assert ets_info.state == :healthy

        [] ->
          flunk("Node not found in ETS")
      end
    end

    test "updates node info on subsequent heartbeats" do
      # Get initial info
      {:ok, initial_info} = NodeHealthMonitor.get_node_info(node())
      initial_heartbeat = initial_info.last_heartbeat

      # Wait and trigger another heartbeat
      Process.sleep(100)
      send(Process.whereis(NodeHealthMonitor), :broadcast_heartbeat)
      Process.sleep(100)

      # Get updated info
      {:ok, updated_info} = NodeHealthMonitor.get_node_info(node())

      # Heartbeat timestamp should be newer
      assert DateTime.compare(updated_info.last_heartbeat, initial_heartbeat) == :gt
    end
  end

  describe "concurrent heartbeat handling" do
    test "handles concurrent heartbeats from multiple nodes" do
      # Simulate heartbeats from 5 different nodes concurrently
      tasks =
        1..5
        |> Enum.map(fn i ->
          Task.async(fn ->
            node_name = :"concurrent_node_#{i}@localhost"

            capabilities = %{
              cpu_cores: i * 2.0,
              cpu_available: i * 1.5,
              memory_mb: i * 4096,
              memory_available_mb: i * 2048,
              network_bandwidth_mbps: 1000,
              gpu_units: 0
            }

            send(
              Process.whereis(NodeHealthMonitor),
              {:node_heartbeat, node_name, capabilities, DateTime.utc_now()}
            )

            :ok
          end)
        end)

      Task.await_many(tasks, 5000)
      Process.sleep(100)

      # Verify all nodes were registered
      {:ok, all_nodes} = NodeHealthMonitor.list_all_nodes()

      concurrent_nodes =
        Enum.filter(all_nodes, fn n -> to_string(n.node) =~ "concurrent_node" end)

      assert length(concurrent_nodes) == 5
      assert Enum.all?(concurrent_nodes, fn n -> n.state == :healthy end)
    end
  end
end
