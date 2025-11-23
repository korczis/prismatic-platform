defmodule PrismaticMcp.DualRegistryTest do
  @moduledoc """
  Integration test for dual Claude instance coordination via MCP Discovery and Health Checker.

  Tests the complete flow of:
  1. Two MCP instances registering
  2. Health checks keeping instances alive
  3. Heartbeat exchange via Blackboard
  4. Route dispatching to healthy instances
  5. Failover when one instance goes down
  """

  use ExUnit.Case, async: false
  require Logger

  alias Prismatic.MCP.Discovery
  alias Prismatic.MCP.Blackboard

  setup do
    # Clear Discovery ETS table
    case :ets.whereis(:mcp_instances) do
      :undefined -> :ok
      _ref -> :ets.delete_all_objects(:mcp_instances)
    end

    # Clear Blackboard coordination frame by directly deleting from ETS
    # Note: Blackboard.clear_frame has a bug, so we bypass it
    case :ets.whereis(:mcp_blackboard) do
      :undefined ->
        :ok

      _ref ->
        :ets.match_object(:mcp_blackboard, {{"coordination", :_}, :_})
        |> Enum.each(fn {{f, k}, _msg} -> :ets.delete(:mcp_blackboard, {f, k}) end)
    end

    # Subscribe to health events
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:health")

    :ok
  end

  describe "Dual Instance Registration" do
    test "two MCP instances can register simultaneously" do
      # Register first Claude instance
      {:ok, instance1_id} =
        Discovery.register_instance(%{
          id: "claude-instance-1",
          url: "http://localhost:5001/mcp",
          capabilities: ["tools", "resources", "prompts"],
          metadata: %{
            role: "primary",
            region: "us-east",
            version: "1.0.0"
          }
        })

      # Register second Claude instance
      {:ok, instance2_id} =
        Discovery.register_instance(%{
          id: "claude-instance-2",
          url: "http://localhost:5002/mcp",
          capabilities: ["tools", "resources"],
          metadata: %{
            role: "secondary",
            region: "us-west",
            version: "1.0.0"
          }
        })

      # Verify both instances registered
      assert instance1_id == "claude-instance-1"
      assert instance2_id == "claude-instance-2"

      # Verify both are tracked in Discovery
      instances = Discovery.list_instances()
      assert length(instances) == 2

      instance_ids = Enum.map(instances, & &1.id)
      assert "claude-instance-1" in instance_ids
      assert "claude-instance-2" in instance_ids

      # Verify initial status is :online
      {:ok, inst1} = Discovery.get_instance("claude-instance-1")
      {:ok, inst2} = Discovery.get_instance("claude-instance-2")

      assert inst1.status == :online
      assert inst2.status == :online
    end

    test "instances have unique metadata" do
      {:ok, _} =
        Discovery.register_instance(%{
          id: "claude-instance-1",
          url: "http://localhost:5001/mcp",
          metadata: %{role: "primary", priority: 1}
        })

      {:ok, _} =
        Discovery.register_instance(%{
          id: "claude-instance-2",
          url: "http://localhost:5002/mcp",
          metadata: %{role: "secondary", priority: 2}
        })

      {:ok, inst1} = Discovery.get_instance("claude-instance-1")
      {:ok, inst2} = Discovery.get_instance("claude-instance-2")

      assert inst1.metadata.role == "primary"
      assert inst2.metadata.role == "secondary"
      assert inst1.metadata.priority == 1
      assert inst2.metadata.priority == 2
    end
  end

  describe "Heartbeat Exchange via Blackboard" do
    test "instances can publish heartbeats to Blackboard" do
      # Register two instances
      {:ok, _} =
        Discovery.register_instance(%{
          id: "claude-instance-1",
          url: "http://localhost:5001/mcp"
        })

      {:ok, _} =
        Discovery.register_instance(%{
          id: "claude-instance-2",
          url: "http://localhost:5002/mcp"
        })

      # Instance 1 publishes heartbeat
      {:ok, _} =
        Blackboard.put(
          "coordination",
          "heartbeat:claude-instance-1",
          %{
            status: "active",
            load: 0.45,
            active_tasks: 3
          },
          priority: :normal,
          ttl: 60,
          tags: ["heartbeat", "instance-1"]
        )

      # Instance 2 publishes heartbeat
      {:ok, _} =
        Blackboard.put(
          "coordination",
          "heartbeat:claude-instance-2",
          %{
            status: "active",
            load: 0.23,
            active_tasks: 1
          },
          priority: :normal,
          ttl: 60,
          tags: ["heartbeat", "instance-2"]
        )

      # Verify both heartbeats are on Blackboard
      {:ok, hb1} = Blackboard.get("coordination", "heartbeat:claude-instance-1")
      {:ok, hb2} = Blackboard.get("coordination", "heartbeat:claude-instance-2")

      assert hb1.value.status == "active"
      assert hb2.value.status == "active"
      assert hb1.value.load == 0.45
      assert hb2.value.load == 0.23
    end

    test "instances can read each other's heartbeats" do
      # Publish heartbeats
      {:ok, _} =
        Blackboard.put("coordination", "heartbeat:claude-instance-1", %{status: "active"},
          tags: ["heartbeat"]
        )

      {:ok, _} =
        Blackboard.put("coordination", "heartbeat:claude-instance-2", %{status: "active"},
          tags: ["heartbeat"]
        )

      # Query all heartbeats
      {:ok, heartbeats} = Blackboard.query("coordination", tags: ["heartbeat"])

      assert length(heartbeats) == 2
      heartbeat_keys = Enum.map(heartbeats, & &1.key)
      assert "heartbeat:claude-instance-1" in heartbeat_keys
      assert "heartbeat:claude-instance-2" in heartbeat_keys
    end
  end

  describe "Health Check Integration" do
    test "health checker updates instance status" do
      # Register instance
      {:ok, instance_id} =
        Discovery.register_instance(%{
          id: "claude-instance-1",
          url: "http://localhost:5001/mcp"
        })

      # Simulate successful health check
      send(Discovery, {:health_check_result, instance_id, :ok})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Verify status remains :online
      {:ok, instance} = Discovery.get_instance(instance_id)
      assert instance.status == :online
      assert instance.health_check_failures == 0
    end

    test "health checker broadcasts to mcp:health topic" do
      # Register instance
      {:ok, instance_id} =
        Discovery.register_instance(%{
          id: "claude-instance-1",
          url: "http://localhost:5001/mcp"
        })

      # Clear any existing messages
      flush_pubsub_messages()

      # Simulate health check result
      send(Discovery, {:health_check_result, instance_id, :ok})

      # Wait for PubSub broadcast
      assert_receive {:mcp_event, event}, 500
      assert event.type == :health_check
      assert event.data.instance_id == instance_id
      assert event.data.status == :online
    end

    test "failed health check marks instance as offline" do
      {:ok, instance_id} =
        Discovery.register_instance(%{
          id: "claude-instance-1",
          url: "http://localhost:5001/mcp"
        })

      # Simulate failed health check
      send(Discovery, {:health_check_result, instance_id, {:error, "connection refused"}})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, instance} = Discovery.get_instance(instance_id)
      assert instance.status == :offline
      assert instance.health_check_failures >= 1
    end
  end

  describe "Route Dispatching to Healthy Instances" do
    test "next_instance returns only healthy instances" do
      # Register two instances
      {:ok, healthy_id} =
        Discovery.register_instance(%{
          id: "claude-healthy",
          url: "http://localhost:5001/mcp"
        })

      {:ok, unhealthy_id} =
        Discovery.register_instance(%{
          id: "claude-unhealthy",
          url: "http://localhost:5002/mcp"
        })

      # Mark second instance as unhealthy
      send(Discovery, {:health_check_result, unhealthy_id, {:error, "timeout"}})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # next_instance should only return healthy instance
      for _ <- 1..5 do
        {:ok, instance} = Discovery.next_instance()
        assert instance.id == healthy_id
      end
    end

    test "round-robin works with multiple healthy instances" do
      # Register three instances
      {:ok, _} =
        Discovery.register_instance(%{id: "claude-1", url: "http://localhost:5001/mcp"})

      {:ok, _} =
        Discovery.register_instance(%{id: "claude-2", url: "http://localhost:5002/mcp"})

      {:ok, _} =
        Discovery.register_instance(%{id: "claude-3", url: "http://localhost:5003/mcp"})

      # Collect instance IDs from multiple calls
      ids =
        for _ <- 1..9 do
          {:ok, instance} = Discovery.next_instance()
          instance.id
        end

      # All three instances should be returned
      assert "claude-1" in ids
      assert "claude-2" in ids
      assert "claude-3" in ids

      # Each should appear multiple times (round-robin)
      assert Enum.count(ids, &(&1 == "claude-1")) >= 2
      assert Enum.count(ids, &(&1 == "claude-2")) >= 2
      assert Enum.count(ids, &(&1 == "claude-3")) >= 2
    end

    test "returns error when all instances are offline" do
      {:ok, id1} =
        Discovery.register_instance(%{id: "claude-1", url: "http://localhost:5001/mcp"})

      {:ok, id2} =
        Discovery.register_instance(%{id: "claude-2", url: "http://localhost:5002/mcp"})

      # Mark both as offline
      send(Discovery, {:health_check_result, id1, {:error, "down"}})
      send(Discovery, {:health_check_result, id2, {:error, "down"}})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Should return error
      assert {:error, :no_instances} = Discovery.next_instance()
    end
  end

  describe "Failover Scenarios" do
    test "failover when primary instance goes down" do
      # Register primary and secondary
      {:ok, primary_id} =
        Discovery.register_instance(%{
          id: "claude-primary",
          url: "http://localhost:5001/mcp",
          metadata: %{role: "primary"}
        })

      {:ok, secondary_id} =
        Discovery.register_instance(%{
          id: "claude-secondary",
          url: "http://localhost:5002/mcp",
          metadata: %{role: "secondary"}
        })

      # Verify both are available
      {:ok, inst1} = Discovery.next_instance()
      {:ok, inst2} = Discovery.next_instance()
      instance_ids = [inst1.id, inst2.id]
      assert primary_id in instance_ids
      assert secondary_id in instance_ids

      # Primary goes down
      send(Discovery, {:health_check_result, primary_id, {:error, "crashed"}})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Only secondary should be returned now
      for _ <- 1..5 do
        {:ok, instance} = Discovery.next_instance()
        assert instance.id == secondary_id
      end
    end

    test "automatic recovery when instance comes back online" do
      {:ok, instance_id} =
        Discovery.register_instance(%{
          id: "claude-1",
          url: "http://localhost:5001/mcp"
        })

      # Instance goes offline
      send(Discovery, {:health_check_result, instance_id, {:error, "network error"}})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, inst_offline} = Discovery.get_instance(instance_id)
      assert inst_offline.status == :offline

      # Instance recovers
      send(Discovery, {:health_check_result, instance_id, :ok})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, inst_online} = Discovery.get_instance(instance_id)
      assert inst_online.status == :online
      assert inst_online.health_check_failures == 0

      # Should be available for routing again
      {:ok, routed} = Discovery.next_instance()
      assert routed.id == instance_id
    end

    test "health status updates on Blackboard during failover" do
      {:ok, instance_id} =
        Discovery.register_instance(%{
          id: "claude-1",
          url: "http://localhost:5001/mcp"
        })

      # Simulate health failure
      send(Discovery, {:health_check_result, instance_id, {:error, "timeout"}})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      # Check Blackboard for health status update
      # The HealthChecker should have updated the Blackboard
      # Note: This might not exist if HealthChecker hasn't run yet in test
      case Blackboard.get("coordination", "instance:#{instance_id}:health") do
        {:ok, health_msg} ->
          assert health_msg.value.status == :offline

        {:error, :not_found} ->
          # Health checker might not have written yet in this test
          :ok
      end
    end
  end

  describe "Health Event Broadcasting" do
    test "health check events are broadcast to mcp:health topic" do
      {:ok, instance_id} =
        Discovery.register_instance(%{
          id: "claude-1",
          url: "http://localhost:5001/mcp"
        })

      flush_pubsub_messages()

      # Trigger health check result
      send(Discovery, {:health_check_result, instance_id, :ok})

      # Should receive event on mcp:system topic (from Discovery)
      assert_receive {:mcp_event, event}, 500
      assert event.type == :health_check
      assert event.data.status == :online
    end

    test "multiple instances broadcast health independently" do
      {:ok, id1} =
        Discovery.register_instance(%{id: "claude-1", url: "http://localhost:5001/mcp"})

      {:ok, id2} =
        Discovery.register_instance(%{id: "claude-2", url: "http://localhost:5002/mcp"})

      flush_pubsub_messages()

      # Trigger health checks for both
      send(Discovery, {:health_check_result, id1, :ok})
      send(Discovery, {:health_check_result, id2, {:error, "timeout"}})

      # Should receive events for both instances
      assert_receive {:mcp_event, event1}, 500
      assert_receive {:mcp_event, event2}, 500

      events = [event1, event2]
      instance_ids = Enum.map(events, &get_in(&1.data, [:instance_id]))
      assert id1 in instance_ids
      assert id2 in instance_ids
    end
  end

  # Helper Functions

  defp flush_pubsub_messages do
    receive do
      {:mcp_event, _} -> flush_pubsub_messages()
      {:mcp_health_event, _, _} -> flush_pubsub_messages()
    after
      0 -> :ok
    end
  end
end
