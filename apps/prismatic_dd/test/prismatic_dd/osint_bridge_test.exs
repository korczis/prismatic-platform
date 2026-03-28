defmodule PrismaticDd.OsintBridgeTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.OsintBridge

  describe "enrich_entity_from_run/1" do
    test "returns error when no entity linked" do
      run = %{entity_id: nil, status: :completed, result: %{}}
      assert {:error, :no_entity_linked} = OsintBridge.enrich_entity_from_run(run)
    end

    test "returns error when run not completed" do
      run = %{entity_id: Ecto.UUID.generate(), status: :running, result: nil}
      assert {:error, :run_not_completed} = OsintBridge.enrich_entity_from_run(run)
    end

    test "returns error when run is pending" do
      run = %{entity_id: Ecto.UUID.generate(), status: :pending, result: nil}
      assert {:error, :run_not_completed} = OsintBridge.enrich_entity_from_run(run)
    end

    test "returns error when run is failed" do
      run = %{entity_id: Ecto.UUID.generate(), status: :failed, result: nil}
      assert {:error, :run_not_completed} = OsintBridge.enrich_entity_from_run(run)
    end

    test "returns error for invalid run map" do
      assert {:error, :invalid_run} = OsintBridge.enrich_entity_from_run(%{})
      assert {:error, :invalid_run} = OsintBridge.enrich_entity_from_run("not a map")
    end
  end

  describe "list_runs_for_entity/2" do
    test "returns empty list when repo not configured" do
      # In test environment without app started, repo is nil
      result = OsintBridge.list_runs_for_entity(Ecto.UUID.generate())
      assert result == {:ok, []} or match?({:error, :repo_not_configured}, result)
    end
  end

  describe "list_runs_for_case/2" do
    test "returns empty list when repo not configured" do
      result = OsintBridge.list_runs_for_case("test-case-id")
      assert result == {:ok, []} or match?({:error, :repo_not_configured}, result)
    end
  end
end
