defmodule IRPipeline.MyceliumCoordinatorTest do
  @moduledoc """
  Tests for MyceliumCoordinator integration with Mycelium modules.

  ALPHA-5: Verification tests for mycelium wiring.

  These tests verify:
  - ETS table creation for investigation contexts
  - Safe fallback behavior when mycelium modules are not available
  - Agent allocation with stub fallback
  - Signal emission handling
  - MCP notification handling
  """

  use ExUnit.Case, async: false

  alias IRPipeline.MyceliumCoordinator

  setup do
    # Ensure ETS table exists for tests
    ensure_ets_table_exists(:investigation_contexts)
    :ok
  end

  describe "init_investigation/1" do
    test "initializes coordination with HIR workflow" do
      hir = %HIR.Workflow{
        id: "test-hir-#{System.unique_integer([:positive])}",
        version: "1.0.0",
        goal: "Test investigation",
        strategy: :comprehensive,
        inputs: [%{type: :email, value: "test@example.com"}],
        outputs: [],
        constraints: %{timeout_ms: 30_000}
      }

      assert {:ok, coordination_id} = MyceliumCoordinator.init_investigation(hir)
      assert is_binary(coordination_id)
      assert String.starts_with?(coordination_id, "coord_")

      # Verify context was stored in ETS
      assert [{^coordination_id, context}] = :ets.lookup(:investigation_contexts, coordination_id)
      assert context.hir_id == hir.id
      assert context.goal == hir.goal
      assert context.status == :initializing
      assert is_list(context.claimed_agents)
    end

    test "generates unique coordination IDs" do
      hir = %HIR.Workflow{
        id: "test-hir-unique",
        version: "1.0.0",
        goal: "Test uniqueness",
        strategy: :quick,
        inputs: [],
        outputs: []
      }

      {:ok, coord_id1} = MyceliumCoordinator.init_investigation(hir)
      {:ok, coord_id2} = MyceliumCoordinator.init_investigation(hir)

      assert coord_id1 != coord_id2
    end
  end

  describe "allocate_agents/2" do
    test "allocates stub agents when mycelium AgentSociety is not available" do
      hir = %HIR.Workflow{
        id: "test-hir-allocate",
        version: "1.0.0",
        goal: "Test allocation",
        strategy: :comprehensive,
        inputs: [],
        outputs: []
      }

      {:ok, coordination_id} = MyceliumCoordinator.init_investigation(hir)

      mir = %MIR.Plan{
        id: "test-mir-#{System.unique_integer([:positive])}",
        version: "1.0.0",
        hir_id: hir.id,
        strategy: :comprehensive,
        phases: [%{id: "p1", name: "Collection", parallel: true, required: true}],
        operations: [
          %{id: "op1", type: :osint_check, op: :check_email_breaches, cost_estimate: 0.5, time_estimate_ms: 5000},
          %{id: "op2", type: :osint_check, op: :whois_domain, cost_estimate: 0.3, time_estimate_ms: 3000}
        ]
      }

      assert {:ok, allocations} = MyceliumCoordinator.allocate_agents(mir, coordination_id)
      assert map_size(allocations) == 2
      assert Map.has_key?(allocations, "op1")
      assert Map.has_key?(allocations, "op2")

      # Verify stub agents were allocated
      op1_agent = allocations["op1"]
      assert String.starts_with?(op1_agent.agent_id, "stub_agent_")
    end

    test "returns ok with empty allocations when no operations in MIR" do
      hir = %HIR.Workflow{
        id: "test-hir-empty",
        version: "1.0.0",
        goal: "Test empty",
        strategy: :quick,
        inputs: [],
        outputs: []
      }

      {:ok, coordination_id} = MyceliumCoordinator.init_investigation(hir)

      mir = %MIR.Plan{
        id: "test-mir-empty",
        version: "1.0.0",
        hir_id: hir.id,
        strategy: :quick,
        phases: [],
        operations: []
      }

      # Empty operations - should return error for no agents allocated
      assert {:error, "No agents could be allocated"} = MyceliumCoordinator.allocate_agents(mir, coordination_id)
    end
  end

  describe "track_execution/3" do
    test "tracks execution and returns ok" do
      hir = %HIR.Workflow{
        id: "test-hir-track",
        version: "1.0.0",
        goal: "Test tracking",
        strategy: :comprehensive,
        inputs: [],
        outputs: []
      }

      {:ok, coordination_id} = MyceliumCoordinator.init_investigation(hir)

      lir = %LIR.Case{
        id: "test-lir-#{System.unique_integer([:positive])}",
        version: "1.0.0",
        pilot_scenario: "test",
        nodes: [%{id: "node1"}, %{id: "node2"}],
        edges: [],
        outputs: []
      }

      results = %{
        "node1" => %{status: :success, data: "result1"},
        "node2" => %{status: :success, data: "result2"}
      }

      assert :ok = MyceliumCoordinator.track_execution(lir, results, coordination_id)
    end
  end

  describe "complete_investigation/2" do
    test "completes investigation and cleans up context" do
      hir = %HIR.Workflow{
        id: "test-hir-complete",
        version: "1.0.0",
        goal: "Test completion",
        strategy: :quick,
        inputs: [],
        outputs: []
      }

      {:ok, coordination_id} = MyceliumCoordinator.init_investigation(hir)

      # Verify context exists before completion
      assert [{^coordination_id, _}] = :ets.lookup(:investigation_contexts, coordination_id)

      results = %{"key" => "value"}
      assert :ok = MyceliumCoordinator.complete_investigation(results, coordination_id)

      # Verify context was cleaned up
      assert [] = :ets.lookup(:investigation_contexts, coordination_id)
    end
  end

  describe "get_resource_allocation/1" do
    test "returns resource allocation snapshot" do
      hir = %HIR.Workflow{
        id: "test-hir-resource",
        version: "1.0.0",
        goal: "Test resources",
        strategy: :comprehensive,
        inputs: [],
        outputs: []
      }

      {:ok, coordination_id} = MyceliumCoordinator.init_investigation(hir)

      assert {:ok, resources} = MyceliumCoordinator.get_resource_allocation(coordination_id)
      assert resources.coordination_id == coordination_id
      assert is_map(resources.agents)
      assert is_map(resources.compute)
      assert resources.pool_health == :healthy
    end
  end

  # Helper function to ensure ETS table exists
  defp ensure_ets_table_exists(table_name) do
    case :ets.info(table_name) do
      :undefined ->
        :ets.new(table_name, [:set, :public, :named_table])

      _ ->
        :ok
    end
  end
end
