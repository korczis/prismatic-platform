defmodule Prismatic.MCP.DiscoveryTest do
  use ExUnit.Case, async: false
  doctest Prismatic.MCP.Discovery
  alias Prismatic.MCP.Discovery

  setup do
    # Clear ETS table before each test (Discovery is already running from app supervisor)
    # We'll use :ets.delete_all_objects to clear without recreating the table
    case :ets.whereis(:mcp_instances) do
      :undefined ->
        # If table doesn't exist, Discovery hasn't started yet - start it
        {:ok, pid} = start_supervised(Discovery)
        {:ok, discovery: pid}

      _ref ->
        # Table exists, just clear it
        :ets.delete_all_objects(:mcp_instances)
        :ok
    end
  end

  describe "register_instance/1" do
    test "registers new instance successfully" do
      instance = %{
        url: "http://localhost:5000/mcp",
        capabilities: ["tools", "resources"]
      }

      assert {:ok, instance_id} = Discovery.register_instance(instance)
      assert is_binary(instance_id)
    end

    test "registers instance with custom ID" do
      instance = %{
        id: "custom-instance-1",
        url: "http://localhost:5000/mcp",
        capabilities: ["tools"]
      }

      assert {:ok, "custom-instance-1"} = Discovery.register_instance(instance)
    end

    test "sets default capabilities if not provided" do
      instance = %{
        url: "http://localhost:5000/mcp"
      }

      assert {:ok, instance_id} = Discovery.register_instance(instance)
      {:ok, registered} = Discovery.get_instance(instance_id)
      assert registered.capabilities == []
    end

    test "sets status to :online by default" do
      instance = %{url: "http://localhost:5000/mcp"}

      assert {:ok, instance_id} = Discovery.register_instance(instance)
      {:ok, registered} = Discovery.get_instance(instance_id)
      assert registered.status == :online
    end
  end

  describe "list_instances/0" do
    test "returns empty list when no instances registered" do
      assert [] = Discovery.list_instances()
    end

    test "returns all registered instances" do
      {:ok, _id1} = Discovery.register_instance(%{url: "http://localhost:5000/mcp"})
      {:ok, _id2} = Discovery.register_instance(%{url: "http://localhost:5001/mcp"})

      instances = Discovery.list_instances()
      assert length(instances) == 2
    end
  end

  describe "get_instance/1" do
    test "returns instance by ID" do
      {:ok, instance_id} =
        Discovery.register_instance(%{
          url: "http://localhost:5000/mcp",
          capabilities: ["tools"]
        })

      assert {:ok, instance} = Discovery.get_instance(instance_id)
      assert instance.id == instance_id
      assert instance.url == "http://localhost:5000/mcp"
      assert instance.capabilities == ["tools"]
    end

    test "returns error for unknown instance" do
      assert {:error, :not_found} = Discovery.get_instance("unknown-id")
    end
  end

  describe "next_instance/0" do
    test "returns error when no instances available" do
      assert {:error, :no_instances} = Discovery.next_instance()
    end

    test "returns instance when available" do
      {:ok, _id} = Discovery.register_instance(%{url: "http://localhost:5000/mcp"})

      assert {:ok, instance} = Discovery.next_instance()
      assert instance.url == "http://localhost:5000/mcp"
    end

    test "implements round-robin selection" do
      {:ok, _id1} =
        Discovery.register_instance(%{id: "instance-1", url: "http://localhost:5000/mcp"})

      {:ok, _id2} =
        Discovery.register_instance(%{id: "instance-2", url: "http://localhost:5001/mcp"})

      # Get first two instances
      assert {:ok, first} = Discovery.next_instance()
      assert {:ok, second} = Discovery.next_instance()

      # They should be different
      assert first.id != second.id

      # Third call should return one of the two instances (round-robin behavior)
      assert {:ok, third} = Discovery.next_instance()
      assert third.id in [first.id, second.id]

      # Verify both instances are returned over multiple calls
      ids =
        for _ <- 1..6 do
          {:ok, instance} = Discovery.next_instance()
          instance.id
        end

      assert "instance-1" in ids
      assert "instance-2" in ids
    end
  end

  describe "ETS table management" do
    test "creates ETS table on startup" do
      # Table should exist from setup
      assert :ets.whereis(:mcp_instances) != :undefined
    end

    test "stores instance metadata correctly" do
      metadata = %{region: "us-west", environment: "production"}

      {:ok, instance_id} =
        Discovery.register_instance(%{
          url: "http://localhost:5000/mcp",
          metadata: metadata
        })

      {:ok, instance} = Discovery.get_instance(instance_id)
      assert instance.metadata == metadata
    end

    test "stores last_seen timestamp" do
      {:ok, instance_id} =
        Discovery.register_instance(%{
          url: "http://localhost:5000/mcp"
        })

      {:ok, instance} = Discovery.get_instance(instance_id)
      assert %DateTime{} = instance.last_seen
    end
  end

  describe "health checks" do
    test "updates instance status based on health check result" do
      {:ok, instance_id} =
        Discovery.register_instance(%{
          url: "http://localhost:5000/mcp"
        })

      # Simulate successful health check
      send(Discovery, {:health_check_result, instance_id, :ok})
      # Give time for message processing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, instance} = Discovery.get_instance(instance_id)
      assert instance.status == :online
    end

    test "marks instance as offline after failed health check" do
      {:ok, instance_id} =
        Discovery.register_instance(%{
          url: "http://localhost:5000/mcp"
        })

      # Simulate failed health check
      send(Discovery, {:health_check_result, instance_id, {:error, "timeout"}})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, instance} = Discovery.get_instance(instance_id)
      assert instance.status == :offline
    end

    test "updates last_health_check timestamp" do
      {:ok, instance_id} =
        Discovery.register_instance(%{
          url: "http://localhost:5000/mcp"
        })

      # Get initial timestamp
      {:ok, before} = Discovery.get_instance(instance_id)
      initial_timestamp = before.last_health_check

      # Wait a moment and trigger health check
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      send(Discovery, {:health_check_result, instance_id, :ok})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Check updated timestamp
      {:ok, after_check} = Discovery.get_instance(instance_id)
      assert after_check.last_health_check != initial_timestamp
      assert DateTime.compare(after_check.last_health_check, initial_timestamp) == :gt
    end

    test "increments health_check_failures counter on failure" do
      {:ok, instance_id} =
        Discovery.register_instance(%{
          url: "http://localhost:5000/mcp"
        })

      # Simulate multiple failed health checks
      send(Discovery, {:health_check_result, instance_id, {:error, "connection refused"}})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, instance} = Discovery.get_instance(instance_id)
      assert instance.health_check_failures >= 1
    end

    test "resets health_check_failures counter on successful check" do
      {:ok, instance_id} =
        Discovery.register_instance(%{
          url: "http://localhost:5000/mcp"
        })

      # Simulate failure followed by success
      send(Discovery, {:health_check_result, instance_id, {:error, "timeout"}})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, after_failure} = Discovery.get_instance(instance_id)
      assert after_failure.health_check_failures >= 1

      send(Discovery, {:health_check_result, instance_id, :ok})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, after_success} = Discovery.get_instance(instance_id)
      assert after_success.health_check_failures == 0
    end

    test "excludes offline instances from next_instance/0" do
      {:ok, id1} = Discovery.register_instance(%{id: "healthy", url: "http://localhost:5000/mcp"})

      {:ok, id2} =
        Discovery.register_instance(%{id: "unhealthy", url: "http://localhost:5001/mcp"})

      # Mark second instance as offline
      send(Discovery, {:health_check_result, id2, {:error, "down"}})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # next_instance should only return the healthy one
      for _ <- 1..5 do
        {:ok, instance} = Discovery.next_instance()
        assert instance.id == id1
      end
    end

    test "returns error when all instances are offline" do
      {:ok, id1} = Discovery.register_instance(%{url: "http://localhost:5000/mcp"})
      {:ok, id2} = Discovery.register_instance(%{url: "http://localhost:5001/mcp"})

      # Mark both as offline
      send(Discovery, {:health_check_result, id1, {:error, "down"}})
      send(Discovery, {:health_check_result, id2, {:error, "down"}})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      assert {:error, :no_instances} = Discovery.next_instance()
    end

    test "telemetry event is emitted on health check" do
      {:ok, instance_id} =
        Discovery.register_instance(%{
          url: "http://localhost:5000/mcp"
        })

      # Attach telemetry handler
      test_pid = self()
      handler_id = "test-handler-#{:rand.uniform(10000)}"

      :telemetry.attach(
        handler_id,
        [:mcp, :discovery, :health_check, :success],
        fn _name, _measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, metadata})
        end,
        nil
      )

      # Trigger health check
      send(Discovery, {:health_check_result, instance_id, :ok})

      # Wait for telemetry event
      assert_receive {:telemetry_event, metadata}, 500
      assert metadata[:instance_id] == instance_id

      # Cleanup
      :telemetry.detach(handler_id)
    end
  end
end
