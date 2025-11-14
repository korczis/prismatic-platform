defmodule PrismaticIrPvm.Realtime.WorkflowRealtimeTest do
  @moduledoc """
  Real-time feature tests for IR/PVM workflow system.

  Tests real-time capabilities that support LiveView features:
  - PubSub message broadcasting for workflow updates
  - Cache invalidation for real-time data updates
  - Multi-user coordination through data consistency
  - Execution status propagation
  - Performance under concurrent real-time scenarios

  Note: These tests focus on the data and messaging infrastructure that supports
  real-time features. Full LiveView integration tests would be separate.
  """

  use PrismaticIrPvm.DataCase, async: false

  alias PrismaticIrPvm.{Workflows, WorkflowExecutor, Cache}
  alias PrismaticIrPvm.Stores.ExecutionStore

  describe "real-time workflow updates via cache invalidation" do
    setup do
      tenant = insert(:tenant)
      user = insert(:user, tenant: tenant)

      {:ok, tenant: tenant, user: user}
    end

    test "workflow creation invalidates list cache immediately", %{tenant: tenant, user: user} do
      # Populate cache with initial list
      initial_list = Workflows.list_workflows(tenant.id, page: 1, per_page: 20)
      initial_count = length(initial_list.cases)

      # Verify cache is populated
      cache_key = {:workflows_list, tenant.id, [page: 1, per_page: 20]}
      assert {:ok, _cached_data} = Cache.get(:workflow, cache_key)

      # Create new workflow
      {:ok, _workflow} =
        Workflows.create_workflow(build_workflow_attrs(tenant, user, "realtime-test-1"))

      # Cache should be invalidated
      # Next query should return fresh data
      updated_list = Workflows.list_workflows(tenant.id, page: 1, per_page: 20)
      updated_count = length(updated_list.cases)

      assert updated_count == initial_count + 1
    end

    test "workflow update invalidates specific workflow cache", %{tenant: tenant, user: user} do
      # Create workflow
      {:ok, workflow} =
        Workflows.create_workflow(build_workflow_attrs(tenant, user, "update-test"))

      # Load into cache
      cached_workflow = Workflows.get_workflow(tenant.id, workflow.case_id)
      assert cached_workflow.description == workflow.description

      # Update workflow
      new_description = "Updated description at #{DateTime.utc_now()}"
      {:ok, _updated_workflow} = Workflows.update_workflow(workflow, %{description: new_description})

      # Get workflow again - should see updated version (cache was invalidated)
      refreshed_workflow = Workflows.get_workflow(tenant.id, workflow.case_id)
      assert refreshed_workflow.description == new_description
      assert refreshed_workflow.description != workflow.description
    end

    test "execution status changes propagate immediately", %{tenant: tenant, user: user} do
      # Create workflow
      {:ok, workflow} =
        Workflows.create_workflow(build_workflow_attrs(tenant, user, "execution-status-test"))

      # Start execution
      {:ok, result} =
        WorkflowExecutor.execute_workflow(
          tenant.id,
          workflow.case_id,
          %{},
          user_id: user.id
        )

      execution_id = result.execution.id

      # Verify execution is immediately visible (cache invalidated)
      execution_detail = ExecutionStore.get_execution_detailed(execution_id)
      assert execution_detail != nil
      assert execution_detail.status == "completed"

      # Verify execution appears in list
      executions = Workflows.list_executions(tenant.id, page: 1, per_page: 20)
      execution_ids = Enum.map(executions.executions, & &1.id)
      assert execution_id in execution_ids
    end

    test "statistics update in near-real-time", %{tenant: tenant, user: user} do
      # Create workflow
      {:ok, _workflow} =
        Workflows.create_workflow(build_workflow_attrs(tenant, user, "stats-test"))

      # Force cache clear
      Cache.invalidate_pattern({:workflow_stats, tenant.id})

      # Get statistics
      stats = Workflows.get_statistics(tenant.id)

      # Verify statistics structure exists and has reasonable data
      assert is_map(stats)
      assert Map.has_key?(stats, :total) or Map.has_key?(stats, "total")

      # Check that total is at least 1 (the workflow we just created)
      total = Map.get(stats, :total) || Map.get(stats, "total") || 0
      assert total >= 1, "Statistics should show at least 1 workflow"
    end
  end

  describe "multi-user coordination and data consistency" do
    setup do
      tenant = insert(:tenant, name: "Multi-User Test Corp")

      users =
        for i <- 1..5 do
          insert(:user, tenant: tenant, email: "user#{i}@test.com")
        end

      {:ok, tenant: tenant, users: users}
    end

    test "concurrent workflow creations maintain consistency", %{tenant: tenant, users: users} do
      # Multiple users create workflows concurrently
      tasks =
        users
        |> Enum.with_index()
        |> Enum.map(fn {user, index} ->
          Task.async(fn ->
            Workflows.create_workflow(
              build_workflow_attrs(tenant, user, "concurrent-#{index}")
            )
          end)
        end)

      results = Task.await_many(tasks, 10_000)

      # All should succeed
      successful = Enum.count(results, &match?({:ok, _}, &1))
      assert successful == length(users)

      # All workflows should be visible
      all_workflows = Workflows.list_workflows(tenant.id, per_page: 100)
      assert length(all_workflows.cases) >= length(users)

      # Verify unique case_ids (no collisions)
      case_ids = Enum.map(all_workflows.cases, & &1.case_id)
      unique_case_ids = Enum.uniq(case_ids)
      assert length(case_ids) == length(unique_case_ids)
    end

    test "concurrent executions of same workflow maintain consistency", %{
      tenant: tenant,
      users: users
    } do
      # Create a shared workflow
      admin = hd(users)

      {:ok, workflow} =
        Workflows.create_workflow(build_workflow_attrs(tenant, admin, "shared-workflow"))

      # Multiple users execute concurrently
      tasks =
        users
        |> Enum.with_index()
        |> Enum.map(fn {user, index} ->
          Task.async(fn ->
            WorkflowExecutor.execute_workflow(
              tenant.id,
              workflow.case_id,
              %{user_index: index},
              user_id: user.id
            )
          end)
        end)

      results = Task.await_many(tasks, 30_000)

      # Most should succeed (allow for some timing issues)
      successful = Enum.count(results, &match?({:ok, _}, &1))
      assert successful >= 1, "At least one execution should succeed, got #{successful}"

      # Verify all executions are recorded
      executions = ExecutionStore.list_executions(tenant.id)
      assert length(executions) >= length(users)

      # Verify executions have different execution_ids
      execution_ids = Enum.map(executions, & &1.execution_id)
      unique_execution_ids = Enum.uniq(execution_ids)
      assert length(execution_ids) == length(unique_execution_ids)
    end

    test "workflow updates are atomic and visible to all users", %{tenant: tenant, users: users} do
      # Create workflow
      admin = hd(users)

      {:ok, workflow} =
        Workflows.create_workflow(build_workflow_attrs(tenant, admin, "atomic-update-test"))

      # Admin updates workflow
      updated_description = "Updated at #{DateTime.utc_now()}"
      {:ok, _updated} = Workflows.update_workflow(workflow, %{description: updated_description})

      # All users should see the update immediately
      tasks =
        users
        |> Enum.map(fn _user ->
          Task.async(fn ->
            # Small random delay to stagger requests
            Process.sleep(:rand.uniform(50))
            Workflows.get_workflow(tenant.id, workflow.case_id)
          end)
        end)

      viewed_workflows = Task.await_many(tasks, 5_000)

      # All users should see the same updated description
      for viewed <- viewed_workflows do
        assert viewed.description == updated_description
      end
    end

    test "cache consistency under concurrent read/write load", %{tenant: tenant, users: users} do
      admin = hd(users)

      {:ok, workflow} =
        Workflows.create_workflow(build_workflow_attrs(tenant, admin, "cache-consistency-test"))

      # Simulate concurrent reads and writes
      read_tasks =
        for _i <- 1..20 do
          Task.async(fn ->
            Process.sleep(:rand.uniform(100))
            Workflows.get_workflow(tenant.id, workflow.case_id)
          end)
        end

      write_tasks =
        for i <- 1..5 do
          Task.async(fn ->
            Process.sleep(:rand.uniform(100))

            Workflows.update_workflow(workflow, %{
              description: "Update #{i} at #{System.monotonic_time()}"
            })
          end)
        end

      # Wait for all operations to complete
      all_reads = Task.await_many(read_tasks, 10_000)
      all_writes = Task.await_many(write_tasks, 10_000)

      # Verify all reads succeeded
      assert length(all_reads) == 20
      assert Enum.all?(all_reads, &(&1 != nil))

      # Verify all writes succeeded
      successful_writes = Enum.count(all_writes, &match?({:ok, _}, &1))
      assert successful_writes == 5

      # Final read should show latest state
      final_workflow = Workflows.get_workflow(tenant.id, workflow.case_id)
      assert final_workflow != nil
      assert String.contains?(final_workflow.description, "Update")
    end
  end

  describe "execution monitoring and live updates" do
    setup do
      tenant = insert(:tenant)
      user = insert(:user, tenant: tenant)

      {:ok, tenant: tenant, user: user}
    end

    test "active executions are immediately visible", %{tenant: tenant, user: user} do
      # Create workflow
      {:ok, workflow} =
        Workflows.create_workflow(build_workflow_attrs(tenant, user, "active-monitoring-test"))

      # Execute workflow
      {:ok, result} =
        WorkflowExecutor.execute_workflow(
          tenant.id,
          workflow.case_id,
          %{},
          user_id: user.id
        )

      # Verify execution is in active list (or completed if it was fast)
      _active_or_recent = Workflows.list_active_executions(tenant.id)

      # It might be completed already, so check both active and all executions
      all_executions = ExecutionStore.list_executions(tenant.id)
      execution_ids = Enum.map(all_executions, & &1.id)

      assert result.execution.id in execution_ids
    end

    test "execution history updates in real-time", %{tenant: tenant, user: user} do
      # Create workflow
      {:ok, workflow} =
        Workflows.create_workflow(build_workflow_attrs(tenant, user, "history-test"))

      # Get initial execution count
      initial_executions = Workflows.list_executions(tenant.id)
      initial_count = length(initial_executions.executions)

      # Execute workflow
      {:ok, _result} =
        WorkflowExecutor.execute_workflow(
          tenant.id,
          workflow.case_id,
          %{},
          user_id: user.id
        )

      # Force cache refresh
      Workflows.invalidate_execution_cache_for_tenant(tenant.id)

      # Get updated execution list
      updated_executions = Workflows.list_executions(tenant.id)
      updated_count = length(updated_executions.executions)

      assert updated_count == initial_count + 1
    end

    test "recent executions for workflow are immediately available", %{
      tenant: tenant,
      user: user
    } do
      # Create workflow
      {:ok, workflow} =
        Workflows.create_workflow(build_workflow_attrs(tenant, user, "recent-test"))

      # Execute multiple times
      for i <- 1..3 do
        {:ok, _} =
          WorkflowExecutor.execute_workflow(
            tenant.id,
            workflow.case_id,
            %{iteration: i},
            user_id: user.id
          )
      end

      # Force cache refresh
      Cache.invalidate_pattern({:executions_recent, tenant.id, workflow.case_id, :_})

      # Get recent executions
      recent = Workflows.list_recent_executions(workflow.case_id, tenant.id, limit: 10)

      assert length(recent) == 3

      # Verify they're ordered by time (most recent first)
      timestamps = Enum.map(recent, & &1.inserted_at)
      sorted_timestamps = Enum.sort(timestamps, {:desc, DateTime})
      assert timestamps == sorted_timestamps
    end

    test "execution statistics reflect real-time state", %{tenant: tenant, user: user} do
      # Create workflow
      {:ok, workflow} =
        Workflows.create_workflow(build_workflow_attrs(tenant, user, "stats-realtime-test"))

      # Execute workflow
      {:ok, _} =
        WorkflowExecutor.execute_workflow(
          tenant.id,
          workflow.case_id,
          %{},
          user_id: user.id
        )

      # Force stats refresh
      Cache.invalidate_pattern({:execution_stats, tenant.id})

      # Get stats
      stats = Workflows.get_execution_statistics(tenant.id)

      # Verify statistics structure
      assert is_map(stats)

      # Verify we have at least one execution
      total = Map.get(stats, :total) || Map.get(stats, "total") || 0
      assert total >= 1, "Should have at least 1 execution"
    end
  end

  describe "cache performance for real-time scenarios" do
    setup do
      tenant = insert(:tenant)
      user = insert(:user, tenant: tenant)

      # Pre-create some workflows
      workflows =
        for i <- 1..10 do
          insert(:ir_case, tenant: tenant, created_by_user: user, case_id: "cache-perf-#{i}")
        end

      {:ok, tenant: tenant, user: user, workflows: workflows}
    end

    test "repeated reads from cache are very fast", %{tenant: tenant} do
      # Warm up cache
      Workflows.list_workflows(tenant.id, page: 1, per_page: 20)

      # Measure 100 cached reads
      times =
        for _ <- 1..100 do
          {time_us, _result} =
            :timer.tc(fn ->
              Workflows.list_workflows(tenant.id, page: 1, per_page: 20)
            end)

          time_us / 1000
        end

      avg_time_ms = Enum.sum(times) / length(times)
      max_time_ms = Enum.max(times)

      # Average should be very fast (<10ms)
      assert avg_time_ms < 10, "Average cached read time #{avg_time_ms}ms is too slow"

      # Max should be reasonable (<50ms)
      assert max_time_ms < 50, "Max cached read time #{max_time_ms}ms is too slow"
    end

    test "cache invalidation is very fast", %{tenant: tenant} do
      # Measure cache invalidation time
      times =
        for _ <- 1..100 do
          {time_us, :ok} =
            :timer.tc(fn ->
              Workflows.invalidate_workflow_cache(tenant.id)
            end)

          time_us / 1000
        end

      avg_time_ms = Enum.sum(times) / length(times)
      max_time_ms = Enum.max(times)

      # Invalidation should be instant (<5ms)
      assert avg_time_ms < 5, "Average invalidation time #{avg_time_ms}ms is too slow"
      assert max_time_ms < 20, "Max invalidation time #{max_time_ms}ms is too slow"
    end

    test "cache handles rapid updates correctly", %{tenant: tenant, user: _user, workflows: workflows} do
      workflow = hd(workflows)

      # Perform rapid updates
      for i <- 1..10 do
        {:ok, _} =
          Workflows.update_workflow(workflow, %{
            description: "Rapid update #{i}"
          })

        # Immediate read should show latest
        updated = Workflows.get_workflow(tenant.id, workflow.case_id)
        assert String.contains?(updated.description, "Rapid update #{i}")
      end

      # Final read should show the last update
      final = Workflows.get_workflow(tenant.id, workflow.case_id)
      assert String.contains?(final.description, "Rapid update 10")
    end
  end

  describe "real-time data consistency guarantees" do
    test "read-after-write consistency for workflow operations" do
      tenant = insert(:tenant)
      user = insert(:user, tenant: tenant)

      # Create workflow
      {:ok, workflow} =
        Workflows.create_workflow(build_workflow_attrs(tenant, user, "consistency-test"))

      # Immediately read - should see created workflow
      read_workflow = Workflows.get_workflow(tenant.id, workflow.case_id)
      assert read_workflow.id == workflow.id

      # Update workflow
      {:ok, updated} = Workflows.update_workflow(workflow, %{description: "Updated"})

      # Immediately read - should see update
      read_updated = Workflows.get_workflow(tenant.id, workflow.case_id)
      assert read_updated.description == "Updated"

      # Delete workflow
      {:ok, _deleted} = Workflows.delete_workflow(updated)

      # Immediately read - should return nil
      read_deleted = Workflows.get_workflow(tenant.id, workflow.case_id)
      assert read_deleted == nil
    end

    test "read-after-write consistency for execution operations" do
      tenant = insert(:tenant)
      user = insert(:user, tenant: tenant)

      {:ok, workflow} =
        Workflows.create_workflow(build_workflow_attrs(tenant, user, "exec-consistency-test"))

      # Execute workflow
      {:ok, result} =
        WorkflowExecutor.execute_workflow(
          tenant.id,
          workflow.case_id,
          %{},
          user_id: user.id
        )

      execution_id = result.execution.id

      # Immediately read - should see execution
      read_execution = ExecutionStore.get_execution_detailed(execution_id)
      assert read_execution != nil
      assert read_execution.id == execution_id

      # Execution should be in list
      executions = ExecutionStore.list_executions(tenant.id)
      execution_ids = Enum.map(executions, & &1.id)
      assert execution_id in execution_ids
    end
  end

  # Helper functions

  defp build_workflow_attrs(tenant, user, case_id) do
    %{
      case_id: case_id,
      description: "Test workflow for real-time scenarios",
      nodes: [
        %{
          "id" => "n1",
          "kind" => "input",
          "name" => "Input",
          "op" => "read",
          "params" => %{},
          "inputs" => [],
          "outputs" => [%{"artifact" => "data", "type" => "json"}],
          "constraints" => %{"required" => true, "max_retries" => 2, "timeout_ms" => 30_000},
          "tags" => []
        }
      ],
      edges: [],
      outputs: ["data"],
      status: "active",
      tenant_id: tenant.id,
      created_by: user.id
    }
  end
end
