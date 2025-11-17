defmodule Prismatic.MCP.CapabilityTest do
  use ExUnit.Case, async: false
  doctest Prismatic.MCP.Capability
  alias Prismatic.MCP.Capability

  setup do
    # Clear capabilities before each test
    :ets.delete_all_objects(:mcp_capabilities)
    :ok
  end

  describe "register/2" do
    test "registers a capability for an instance" do
      capability = %{
        name: "tools",
        version: "1.0.0",
        features: ["execute", "list"],
        requirements: %{}
      }

      assert :ok = Capability.register("instance-1", capability)
    end

    test "registers multiple capabilities for same instance" do
      cap1 = %{name: "tools", version: "1.0.0", features: ["execute"], requirements: %{}}
      cap2 = %{name: "resources", version: "2.0.0", features: ["read"], requirements: %{}}

      assert :ok = Capability.register("instance-1", cap1)
      assert :ok = Capability.register("instance-1", cap2)

      {:ok, caps} = Capability.get_instance_capabilities("instance-1")
      assert length(caps) == 2
    end

    test "updates existing capability with same name" do
      cap_v1 = %{name: "tools", version: "1.0.0", features: ["execute"], requirements: %{}}

      cap_v2 = %{
        name: "tools",
        version: "1.1.0",
        features: ["execute", "list"],
        requirements: %{}
      }

      Capability.register("instance-1", cap_v1)
      Capability.register("instance-1", cap_v2)

      {:ok, caps} = Capability.get_instance_capabilities("instance-1")
      assert length(caps) == 1
      assert hd(caps).version == "1.1.0"
    end

    test "validates capability structure" do
      invalid_no_name = %{version: "1.0.0", features: []}
      assert {:error, :missing_name} = Capability.register("instance-1", invalid_no_name)

      invalid_no_version = %{name: "tools", features: []}
      assert {:error, :missing_version} = Capability.register("instance-1", invalid_no_version)

      invalid_version_format = %{name: "tools", version: "1.0", features: []}

      assert {:error, :invalid_version} =
               Capability.register("instance-1", invalid_version_format)
    end
  end

  describe "get_instance_capabilities/1" do
    test "returns capabilities for existing instance" do
      cap = %{name: "tools", version: "1.0.0", features: ["execute"], requirements: %{}}
      Capability.register("instance-1", cap)

      assert {:ok, [retrieved]} = Capability.get_instance_capabilities("instance-1")
      assert retrieved.name == "tools"
      assert retrieved.version == "1.0.0"
    end

    test "returns error for non-existent instance" do
      assert {:error, :not_found} = Capability.get_instance_capabilities("nonexistent")
    end
  end

  describe "find_instances/2" do
    setup do
      # Register capabilities for multiple instances
      Capability.register("instance-1", %{
        name: "tools",
        version: "1.0.0",
        features: ["execute", "list"],
        requirements: %{}
      })

      Capability.register("instance-2", %{
        name: "tools",
        version: "1.2.5",
        features: ["execute", "list", "describe"],
        requirements: %{}
      })

      Capability.register("instance-3", %{
        name: "tools",
        version: "2.0.0",
        features: ["execute"],
        requirements: %{}
      })

      Capability.register("instance-4", %{
        name: "resources",
        version: "1.0.0",
        features: ["read", "write"],
        requirements: %{}
      })

      :ok
    end

    test "finds all instances with capability" do
      instances = Capability.find_instances("tools")
      assert length(instances) == 3
      assert "instance-1" in instances
      assert "instance-2" in instances
      assert "instance-3" in instances
    end

    test "finds instances with version constraint ~>" do
      # ~> 1.0 means >= 1.0.0 and < 2.0.0
      instances = Capability.find_instances("tools", version: "~> 1.0")
      assert length(instances) == 2
      assert "instance-1" in instances
      assert "instance-2" in instances
      # version 2.0.0
      refute "instance-3" in instances
    end

    test "finds instances with version constraint >=" do
      instances = Capability.find_instances("tools", version: ">= 1.2.0")
      assert length(instances) == 2
      assert "instance-2" in instances
      assert "instance-3" in instances
      # version 1.0.0
      refute "instance-1" in instances
    end

    test "finds instances with exact version" do
      instances = Capability.find_instances("tools", version: "1.0.0")
      assert instances == ["instance-1"]
    end

    test "finds instances with required features" do
      instances = Capability.find_instances("tools", features: ["execute", "list", "describe"])
      assert instances == ["instance-2"]

      instances_basic = Capability.find_instances("tools", features: ["execute"])
      assert length(instances_basic) == 3
    end

    test "finds instances with version and features" do
      instances =
        Capability.find_instances("tools",
          version: "~> 1.0",
          features: ["execute", "list"]
        )

      assert length(instances) == 2
      assert "instance-1" in instances
      assert "instance-2" in instances
    end

    test "returns empty list if no instances match" do
      instances = Capability.find_instances("nonexistent")
      assert instances == []

      instances_wrong_version = Capability.find_instances("tools", version: "~> 3.0")
      assert instances_wrong_version == []
    end
  end

  describe "check_compatibility/2" do
    test "returns compatible capabilities" do
      Capability.register("instance-1", %{
        name: "tools",
        version: "1.0.0",
        features: ["execute"],
        requirements: %{}
      })

      Capability.register("instance-1", %{
        name: "resources",
        version: "2.0.0",
        features: ["read"],
        requirements: %{}
      })

      Capability.register("instance-2", %{
        name: "tools",
        version: "1.2.0",
        features: ["execute", "list"],
        requirements: %{}
      })

      Capability.register("instance-2", %{
        name: "resources",
        version: "2.1.0",
        features: ["read", "write"],
        requirements: %{}
      })

      assert {:ok, compatible} = Capability.check_compatibility("instance-1", "instance-2")
      assert "tools" in compatible
      assert "resources" in compatible
    end

    test "returns incompatible capabilities for version mismatch" do
      Capability.register("instance-1", %{
        name: "tools",
        version: "1.0.0",
        features: ["execute"],
        requirements: %{}
      })

      Capability.register("instance-2", %{
        name: "tools",
        version: "2.0.0",
        features: ["execute"],
        requirements: %{}
      })

      assert {:error, incompatible} = Capability.check_compatibility("instance-1", "instance-2")
      assert length(incompatible) == 1
      assert hd(incompatible) =~ "tools:version_mismatch"
    end

    test "returns error for non-existent instance" do
      Capability.register("instance-1", %{
        name: "tools",
        version: "1.0.0",
        features: [],
        requirements: %{}
      })

      assert {:error, reason} = Capability.check_compatibility("instance-1", "nonexistent")
      assert reason =~ "not found"
    end

    test "compatible if same major version" do
      Capability.register("instance-1", %{
        name: "tools",
        version: "1.5.2",
        features: [],
        requirements: %{}
      })

      Capability.register("instance-2", %{
        name: "tools",
        version: "1.8.9",
        features: [],
        requirements: %{}
      })

      assert {:ok, ["tools"]} = Capability.check_compatibility("instance-1", "instance-2")
    end
  end

  describe "list_all/0" do
    test "lists all registered capabilities" do
      Capability.register("instance-1", %{
        name: "tools",
        version: "1.0.0",
        features: [],
        requirements: %{}
      })

      Capability.register("instance-2", %{
        name: "resources",
        version: "2.0.0",
        features: [],
        requirements: %{}
      })

      all_caps = Capability.list_all()
      assert Map.has_key?(all_caps, "instance-1")
      assert Map.has_key?(all_caps, "instance-2")
    end

    test "returns empty map when no capabilities registered" do
      all_caps = Capability.list_all()
      assert all_caps == %{}
    end
  end

  describe "unregister/1" do
    test "removes all capabilities for instance" do
      Capability.register("instance-1", %{
        name: "tools",
        version: "1.0.0",
        features: [],
        requirements: %{}
      })

      assert {:ok, _} = Capability.get_instance_capabilities("instance-1")

      Capability.unregister("instance-1")

      assert {:error, :not_found} = Capability.get_instance_capabilities("instance-1")
    end

    test "unregistering non-existent instance succeeds" do
      assert :ok = Capability.unregister("nonexistent")
    end
  end

  describe "version comparison" do
    test "handles ~> constraint correctly" do
      Capability.register("instance-1", %{
        name: "tools",
        version: "1.2.3",
        features: [],
        requirements: %{}
      })

      # Should match ~> 1.2 (same major.minor)
      assert ["instance-1"] = Capability.find_instances("tools", version: "~> 1.2")

      # Should not match ~> 1.3
      assert [] = Capability.find_instances("tools", version: "~> 1.3")

      # Should not match ~> 2.0
      assert [] = Capability.find_instances("tools", version: "~> 2.0")
    end

    test "handles >= constraint correctly" do
      Capability.register("instance-1", %{
        name: "tools",
        version: "1.5.0",
        features: [],
        requirements: %{}
      })

      Capability.register("instance-2", %{
        name: "tools",
        version: "2.0.0",
        features: [],
        requirements: %{}
      })

      Capability.register("instance-3", %{
        name: "tools",
        version: "0.9.0",
        features: [],
        requirements: %{}
      })

      instances = Capability.find_instances("tools", version: ">= 1.0.0")
      assert length(instances) == 2
      assert "instance-1" in instances
      assert "instance-2" in instances
      refute "instance-3" in instances
    end

    test "handles > constraint correctly" do
      Capability.register("instance-1", %{
        name: "tools",
        version: "1.0.0",
        features: [],
        requirements: %{}
      })

      Capability.register("instance-2", %{
        name: "tools",
        version: "1.0.1",
        features: [],
        requirements: %{}
      })

      instances = Capability.find_instances("tools", version: "> 1.0.0")
      assert instances == ["instance-2"]
    end
  end

  describe "telemetry integration" do
    test "emits telemetry on capability registration" do
      test_pid = self()
      handler_id = "test-capability-register-#{:rand.uniform(10000)}"

      :telemetry.attach(
        handler_id,
        [:mcp, :capability, :registered],
        fn _name, _measurements, metadata, _config ->
          send(test_pid, {:telemetry_register, metadata})
        end,
        nil
      )

      Capability.register("instance-1", %{
        name: "tools",
        version: "1.0.0",
        features: [],
        requirements: %{}
      })

      assert_receive {:telemetry_register, metadata}, 1000
      assert metadata.instance_id == "instance-1"
      assert metadata.capability_name == "tools"
      assert metadata.version == "1.0.0"

      :telemetry.detach(handler_id)
    end

    test "emits telemetry on capability unregistration" do
      test_pid = self()
      handler_id = "test-capability-unregister-#{:rand.uniform(10000)}"

      :telemetry.attach(
        handler_id,
        [:mcp, :capability, :unregistered],
        fn _name, _measurements, metadata, _config ->
          send(test_pid, {:telemetry_unregister, metadata})
        end,
        nil
      )

      Capability.register("instance-1", %{
        name: "tools",
        version: "1.0.0",
        features: [],
        requirements: %{}
      })

      Capability.unregister("instance-1")

      assert_receive {:telemetry_unregister, metadata}, 1000
      assert metadata.instance_id == "instance-1"

      :telemetry.detach(handler_id)
    end
  end
end
