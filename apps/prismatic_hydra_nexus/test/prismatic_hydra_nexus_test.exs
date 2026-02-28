defmodule PrismaticHydraNexusTest do
  use ExUnit.Case, async: true

  describe "version/0" do
    test "returns a version string" do
      version = PrismaticHydraNexus.version()
      assert is_binary(version)
      assert String.length(version) > 0
    end
  end

  describe "status/0" do
    test "returns status map with expected keys" do
      status = PrismaticHydraNexus.status()
      assert is_map(status)
      assert Map.has_key?(status, :version)
      assert Map.has_key?(status, :hydra_status)
      assert Map.has_key?(status, :nexus_status)
      assert Map.has_key?(status, :conductor_metrics)
      assert Map.has_key?(status, :coordination_state)
    end

    test "coordination state is active" do
      %{coordination_state: state} = PrismaticHydraNexus.status()
      assert state == :active
    end

    test "hydra_status contains adapter_registry" do
      %{hydra_status: hydra} = PrismaticHydraNexus.status()
      assert Map.has_key?(hydra, :adapter_registry)
    end

    test "nexus_status contains entity_types" do
      %{nexus_status: nexus} = PrismaticHydraNexus.status()
      assert Map.has_key?(nexus, :entity_types)
    end
  end
end
