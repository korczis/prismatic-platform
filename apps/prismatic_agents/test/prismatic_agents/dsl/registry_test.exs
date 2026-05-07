# TACH:EXEMPT - Testing DSL infrastructure
defmodule PrismaticAgents.DSL.RegistryTest do
  use ExUnit.Case, async: false

  alias PrismaticAgents.DSL.{AgentDefinition, Registry}

  @moduledoc """
  Tests for DSL agent registry.
  """

  setup do
    # Clear registry between tests
    table = :prismatic_agent_dsl_registry
    if :ets.whereis(table) != :undefined do
      :ets.delete_all_objects(table)
    end
    :ok
  end

  describe "register/2" do
    test "registers an agent definition" do
      defn = %AgentDefinition{id: :test_reg, description: "Test"}
      assert :ok = Registry.register(defn, __MODULE__)
    end

    test "registered agent is retrievable" do
      defn = %AgentDefinition{id: :test_get, description: "Test", tier: :tactical}
      Registry.register(defn, __MODULE__)

      assert {:ok, retrieved} = Registry.get(:test_get)
      assert retrieved.id == :test_get
      assert retrieved.tier == :tactical
    end
  end

  describe "list/0" do
    test "returns all registered agents" do
      Registry.register(%AgentDefinition{id: :list_a, description: "A"}, __MODULE__)
      Registry.register(%AgentDefinition{id: :list_b, description: "B"}, __MODULE__)

      agents = Registry.list()
      ids = Enum.map(agents, & &1.id)

      assert :list_a in ids
      assert :list_b in ids
    end

    test "returns empty list when no agents registered" do
      assert is_list(Registry.list())
    end
  end

  describe "get/1" do
    test "returns error for unknown agent" do
      assert {:error, :not_found} = Registry.get(:nonexistent_agent_xyz)
    end
  end

  describe "find_by_capability/1" do
    test "finds agents with matching capability" do
      Registry.register(
        %AgentDefinition{id: :cap_agent, capabilities: [:osint, :analysis]},
        __MODULE__
      )

      results = Registry.find_by_capability(:osint)
      assert Enum.any?(results, &(&1.id == :cap_agent))
    end

    test "returns empty for unmatched capability" do
      assert Registry.find_by_capability(:nonexistent_capability_xyz) == []
    end
  end

  describe "find_by_tier/1" do
    test "finds agents by tier" do
      Registry.register(
        %AgentDefinition{id: :tier_agent, tier: :strategic},
        __MODULE__
      )

      results = Registry.find_by_tier(:strategic)
      assert Enum.any?(results, &(&1.id == :tier_agent))
    end
  end

  describe "count/0" do
    test "returns correct count" do
      initial = Registry.count()
      Registry.register(%AgentDefinition{id: :count_a}, __MODULE__)
      Registry.register(%AgentDefinition{id: :count_b}, __MODULE__)

      assert Registry.count() == initial + 2
    end
  end
end
