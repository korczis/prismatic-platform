defmodule Prismatic.MCP.DiscoveryTest do
  use ExUnit.Case, async: false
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
      {:ok, instance_id} = Discovery.register_instance(%{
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
      {:ok, _id1} = Discovery.register_instance(%{id: "instance-1", url: "http://localhost:5000/mcp"})
      {:ok, _id2} = Discovery.register_instance(%{id: "instance-2", url: "http://localhost:5001/mcp"})

      # Get first two instances
      assert {:ok, first} = Discovery.next_instance()
      assert {:ok, second} = Discovery.next_instance()

      # They should be different
      assert first.id != second.id

      # Third call should return one of the two instances (round-robin behavior)
      assert {:ok, third} = Discovery.next_instance()
      assert third.id in [first.id, second.id]

      # Verify both instances are returned over multiple calls
      ids = for _ <- 1..6 do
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

      {:ok, instance_id} = Discovery.register_instance(%{
        url: "http://localhost:5000/mcp",
        metadata: metadata
      })

      {:ok, instance} = Discovery.get_instance(instance_id)
      assert instance.metadata == metadata
    end

    test "stores last_seen timestamp" do
      {:ok, instance_id} = Discovery.register_instance(%{
        url: "http://localhost:5000/mcp"
      })

      {:ok, instance} = Discovery.get_instance(instance_id)
      assert %DateTime{} = instance.last_seen
    end
  end
end
