# TACH:EXEMPT - Testing DSL infrastructure
defmodule PrismaticAgents.DSL.AgentDefinitionTest do
  use ExUnit.Case, async: true

  alias PrismaticAgents.DSL.AgentDefinition

  @moduledoc """
  Tests for AgentDefinition struct.
  """

  describe "struct creation" do
    test "creates with required id" do
      defn = %AgentDefinition{id: :test}
      assert defn.id == :test
    end

    test "enforces id key" do
      assert_raise ArgumentError, ~r/the following keys must also be given/, fn ->
        struct!(AgentDefinition, [])
      end
    end

    test "has sensible defaults" do
      defn = %AgentDefinition{id: :test}
      assert defn.tier == :operational
      assert defn.version == "1.0.0"
      assert defn.capabilities == []
      assert defn.tools == []
      assert defn.doctrines == [:nmnd]
      assert defn.category == :general
      assert defn.priority == :p2
      assert defn.status == :active
      assert defn.collaborates_with == []
      assert defn.reports_to == nil
    end

    test "accepts all fields" do
      defn = %AgentDefinition{
        id: :full_agent,
        tier: :strategic,
        version: "3.0.0",
        description: "Full agent",
        capabilities: [:cap1, :cap2],
        tools: [:bash, :read],
        doctrines: [:nmnd, :zero, :seal],
        category: :security,
        priority: :p0,
        model: :"claude-opus-4",
        collaborates_with: [:other_agent],
        reports_to: :commander,
        status: :development
      }

      assert defn.tier == :strategic
      assert defn.priority == :p0
      assert length(defn.doctrines) == 3
    end
  end
end
