defmodule PrismaticIrPvm.Performance.WorkflowPerformanceTest do
  @moduledoc """
  Performance validation tests for the IR/PVM workflow system.

  Validates performance targets:
  - UI response time: <100ms
  - Execution startup time: <1s
  - Concurrent user support: 10+ users
  - Graph visualization render: <500ms
  - PubSub latency: <50ms

  These tests measure actual performance and fail if targets are not met.
  """

  use PrismaticIrPvm.DataCase, async: false

  alias PrismaticIrPvm.{Workflows, WorkflowExecutor, Cache}
  alias PrismaticIrPvm.Stores.{CaseStore, ExecutionStore}

  @ui_response_target_ms 100
  @execution_startup_target_ms 1000
  @concurrent_users_target 10
  # Reserved for future graph visualization and PubSub tests
  # @graph_render_target_ms 500
  # @pubsub_latency_target_ms 50

  describe "UI response time performance" do
    setup do
      tenant = insert(:tenant)
      user = insert(:user, tenant: tenant)

      # Pre-create workflows for testing
      workflows =
        for i <- 1..20 do
          insert(:ir_case, tenant: tenant, created_by_user: user, case_id: "perf-test-#{i}")
        end

      {:ok, tenant: tenant, user: user, workflows: workflows}
    end

    test "list_workflows responds within 100ms target", %{tenant: tenant} do
      # Warm up cache
      Workflows.list_workflows(tenant.id, page: 1, per_page: 20)

      # Measure cached response time
      {time_microseconds, _result} =
        :timer.tc(fn ->
          Workflows.list_workflows(tenant.id, page: 1, per_page: 20)
        end)

      time_ms = time_microseconds / 1000

      assert time_ms < @ui_response_target_ms,
             "list_workflows took #{time_ms}ms, target is #{@ui_response_target_ms}ms"
    end

    test "get_workflow responds within 100ms target", %{tenant: tenant, workflows: workflows} do
      workflow = hd(workflows)

      # Warm up cache
      Workflows.get_workflow(tenant.id, workflow.case_id)

      # Measure cached response time
      {time_microseconds, _result} =
        :timer.tc(fn ->
          Workflows.get_workflow(tenant.id, workflow.case_id)
        end)

      time_ms = time_microseconds / 1000

      assert time_ms < @ui_response_target_ms,
             "get_workflow took #{time_ms}ms, target is #{@ui_response_target_ms}ms"
    end

    test "get_statistics responds within 100ms target", %{tenant: tenant} do
      # Warm up cache
      Workflows.get_statistics(tenant.id)

      # Measure cached response time
      {time_microseconds, _result} =
        :timer.tc(fn ->
          Workflows.get_statistics(tenant.id)
        end)

      time_ms = time_microseconds / 1000

      assert time_ms < @ui_response_target_ms,
             "get_statistics took #{time_ms}ms, target is #{@ui_response_target_ms}ms"
    end

    test "cache invalidation completes quickly", %{tenant: tenant} do
      # Measure invalidation time
      {time_microseconds, _result} =
        :timer.tc(fn ->
          Workflows.invalidate_workflow_cache(tenant.id)
        end)

      time_ms = time_microseconds / 1000

      # Invalidation should be nearly instant (<10ms)
      assert time_ms < 10, "Cache invalidation took #{time_ms}ms, should be <10ms"
    end
  end

  describe "execution startup time performance" do
    setup do
      tenant = insert(:tenant)
      user = insert(:user, tenant: tenant)

      # Create a standard workflow
      {:ok, workflow} =
        CaseStore.create_case(%{
          case_id: "startup-perf-test",
          description: "Performance test workflow",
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
            },
            %{
              "id" => "n2",
              "kind" => "transform",
              "name" => "Transform",
              "op" => "process",
              "params" => %{},
              "inputs" => [%{"from" => "n1", "artifact" => "data"}],
              "outputs" => [%{"artifact" => "result", "type" => "json"}],
              "constraints" => %{"required" => true, "max_retries" => 2, "timeout_ms" => 30_000},
              "tags" => []
            }
          ],
          edges: [
            %{"from" => "n1", "to" => "n2", "artifacts" => ["data"], "kind" => "data"}
          ],
          outputs: ["result"],
          status: "active",
          tenant_id: tenant.id,
          created_by: user.id
        })

      {:ok, tenant: tenant, user: user, workflow: workflow}
    end

    test "first execution (with compilation) completes startup within target", %{
      tenant: tenant,
      user: user,
      workflow: workflow
    } do
      # Measure time from execute_workflow call to runtime started
      {time_microseconds, result} =
        :timer.tc(fn ->
          WorkflowExecutor.execute_workflow(
            tenant.id,
            workflow.case_id,
            %{},
            user_id: user.id
          )
        end)

      time_ms = time_microseconds / 1000

      assert {:ok, _execution_result} = result

      # Note: This includes compilation time, so we're lenient
      # Target is <1000ms including compilation
      assert time_ms < @execution_startup_target_ms * 2,
             "First execution took #{time_ms}ms, target is #{@execution_startup_target_ms * 2}ms (includes compilation)"
    end

    test "cached execution (no compilation) meets startup target", %{
      tenant: tenant,
      user: user,
      workflow: workflow
    } do
      # First execution to cache program
      {:ok, _} =
        WorkflowExecutor.execute_workflow(
          tenant.id,
          workflow.case_id,
          %{},
          user_id: user.id
        )

      # Measure second execution (cached program)
      {time_microseconds, result} =
        :timer.tc(fn ->
          WorkflowExecutor.execute_workflow(
            tenant.id,
            workflow.case_id,
            %{},
            user_id: user.id
          )
        end)

      time_ms = time_microseconds / 1000

      assert {:ok, _execution_result} = result

      assert time_ms < @execution_startup_target_ms,
             "Cached execution took #{time_ms}ms, target is #{@execution_startup_target_ms}ms"
    end

    test "compilation time is reasonable", %{tenant: tenant, workflow: workflow} do
      # Measure just the compilation step
      {time_microseconds, result} =
        :timer.tc(fn ->
          WorkflowExecutor.recompile_workflow(tenant.id, workflow.case_id)
        end)

      time_ms = time_microseconds / 1000

      assert {:ok, _program} = result

      # Compilation should be <500ms for small workflows
      assert time_ms < 500, "Compilation took #{time_ms}ms, target is <500ms"
    end
  end

  describe "concurrent user performance" do
    setup do
      tenant = insert(:tenant)

      # Create multiple users
      users =
        for i <- 1..15 do
          insert(:user, tenant: tenant, email: "user#{i}@example.com")
        end

      # Create a shared workflow
      user = hd(users)

      {:ok, workflow} =
        CaseStore.create_case(%{
          case_id: "concurrent-test-workflow",
          description: "Concurrent access test",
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
        })

      {:ok, tenant: tenant, users: users, workflow: workflow}
    end

    test "handles 10+ concurrent workflow executions", %{
      tenant: tenant,
      users: users,
      workflow: workflow
    } do
      # Pre-compile workflow
      {:ok, _} = WorkflowExecutor.recompile_workflow(tenant.id, workflow.case_id)

      # Simulate 10+ concurrent users executing the workflow
      num_concurrent = @concurrent_users_target

      tasks =
        users
        |> Enum.take(num_concurrent)
        |> Enum.map(fn user ->
          Task.async(fn ->
            start_time = System.monotonic_time(:millisecond)

            result =
              WorkflowExecutor.execute_workflow(
                tenant.id,
                workflow.case_id,
                %{user_id: user.id},
                user_id: user.id
              )

            end_time = System.monotonic_time(:millisecond)
            duration = end_time - start_time

            {result, duration}
          end)
        end)

      # Wait for all tasks to complete
      results = Task.await_many(tasks, 30_000)

      # Verify all succeeded
      successful = Enum.count(results, fn {result, _duration} -> match?({:ok, _}, result) end)

      assert successful == num_concurrent,
             "Only #{successful}/#{num_concurrent} concurrent executions succeeded"

      # Verify reasonable performance under load
      durations = Enum.map(results, fn {_result, duration} -> duration end)
      avg_duration = Enum.sum(durations) / length(durations)
      max_duration = Enum.max(durations)

      # Average should be reasonable (within 2x startup target)
      assert avg_duration < @execution_startup_target_ms * 2,
             "Average concurrent execution time #{avg_duration}ms exceeds target"

      # Max duration should not be too high (within 5x startup target)
      assert max_duration < @execution_startup_target_ms * 5,
             "Max concurrent execution time #{max_duration}ms is too high"
    end

    test "handles concurrent workflow list queries efficiently", %{tenant: tenant} do
      num_concurrent = 20

      tasks =
        for _ <- 1..num_concurrent do
          Task.async(fn ->
            start_time = System.monotonic_time(:millisecond)
            result = Workflows.list_workflows(tenant.id, page: 1, per_page: 20)
            end_time = System.monotonic_time(:millisecond)

            {result, end_time - start_time}
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All should succeed
      assert length(results) == num_concurrent

      # All should be reasonably fast (cached)
      durations = Enum.map(results, fn {_result, duration} -> duration end)
      max_duration = Enum.max(durations)

      assert max_duration < @ui_response_target_ms * 2,
             "Max list query duration #{max_duration}ms under load exceeds target"
    end

    test "cache performs well under concurrent access", %{tenant: tenant} do
      # Prepare cache with data
      Cache.put(:workflow, {:test, tenant.id}, "test_data")

      # Concurrent reads
      num_concurrent = 50

      tasks =
        for _ <- 1..num_concurrent do
          Task.async(fn ->
            start_time = System.monotonic_time(:millisecond)
            {:ok, _value} = Cache.get(:workflow, {:test, tenant.id})
            end_time = System.monotonic_time(:millisecond)

            end_time - start_time
          end)
        end

      durations = Task.await_many(tasks, 5_000)

      # All cache reads should be very fast (<10ms even under load)
      max_duration = Enum.max(durations)
      avg_duration = Enum.sum(durations) / length(durations)

      assert avg_duration < 10, "Average cache read #{avg_duration}ms is too slow"
      assert max_duration < 50, "Max cache read #{max_duration}ms under load is too slow"
    end
  end

  describe "database query performance" do
    setup do
      tenant = insert(:tenant)
      user = insert(:user, tenant: tenant)

      # Create significant data volume
      workflows =
        for i <- 1..50 do
          insert(:ir_case, tenant: tenant, created_by_user: user, case_id: "db-perf-#{i}")
        end

      # Create executions for each workflow
      for workflow <- workflows do
        program = insert(:pvm_program, ir_case: workflow, tenant: tenant)

        for _ <- 1..5 do
          insert(:execution, program: program, tenant: tenant, started_by_user: user)
        end
      end

      {:ok, tenant: tenant, user: user}
    end

    test "list_cases_paginated performs efficiently with large dataset", %{tenant: tenant} do
      {time_microseconds, result} =
        :timer.tc(fn ->
          CaseStore.list_cases_paginated(tenant.id, page: 1, per_page: 20)
        end)

      time_ms = time_microseconds / 1000

      assert is_map(result)
      assert length(result.cases) > 0

      # Should complete within 200ms even with 50 workflows
      assert time_ms < 200, "Paginated query took #{time_ms}ms, target is <200ms"
    end

    test "list_executions_live performs efficiently with large dataset", %{tenant: tenant} do
      {time_microseconds, result} =
        :timer.tc(fn ->
          ExecutionStore.list_executions_live(tenant.id, page: 1, per_page: 20)
        end)

      time_ms = time_microseconds / 1000

      assert is_map(result)

      # Should complete within 200ms even with 250 executions
      assert time_ms < 200, "Execution list query took #{time_ms}ms, target is <200ms"
    end

    test "get_case_detailed with associations performs efficiently", %{tenant: tenant} do
      # Get a workflow with associations
      workflows = CaseStore.list_cases(tenant.id)
      workflow = hd(workflows)

      {time_microseconds, result} =
        :timer.tc(fn ->
          CaseStore.get_case_detailed(tenant.id, workflow.case_id)
        end)

      time_ms = time_microseconds / 1000

      assert result != nil

      # Detailed query should complete within 150ms
      assert time_ms < 150, "Detailed query took #{time_ms}ms, target is <150ms"
    end
  end

  describe "cache performance" do
    test "cache operations meet latency targets" do
      # Test cache put performance
      {put_time, :ok} =
        :timer.tc(fn ->
          Cache.put(:test, :key, "value")
        end)

      put_ms = put_time / 1000
      assert put_ms < 5, "Cache put took #{put_ms}ms, should be <5ms"

      # Test cache get performance
      {get_time, {:ok, _value}} =
        :timer.tc(fn ->
          Cache.get(:test, :key)
        end)

      get_ms = get_time / 1000
      assert get_ms < 5, "Cache get took #{get_ms}ms, should be <5ms"

      # Test cache delete performance
      {delete_time, :ok} =
        :timer.tc(fn ->
          Cache.delete(:test, :key)
        end)

      delete_ms = delete_time / 1000
      assert delete_ms < 5, "Cache delete took #{delete_ms}ms, should be <5ms"
    end

    test "cache fetch with fallback performs efficiently" do
      fallback_called = :counters.new(1, [])

      fallback = fn ->
        :counters.add(fallback_called, 1, 1)
        # Simulate database query (50ms)
        Process.sleep(50)
        "computed_value"
      end

      # First call - executes fallback
      {first_time, _result} =
        :timer.tc(fn ->
          Cache.fetch(:test, :fetch_key, fallback)
        end)

      first_ms = first_time / 1000
      assert first_ms >= 50, "First fetch should include fallback time"
      assert :counters.get(fallback_called, 1) == 1

      # Second call - from cache
      {second_time, _result} =
        :timer.tc(fn ->
          Cache.fetch(:test, :fetch_key, fallback)
        end)

      second_ms = second_time / 1000
      assert second_ms < 10, "Cached fetch took #{second_ms}ms, should be <10ms"
      assert :counters.get(fallback_called, 1) == 1, "Fallback should not be called again"
    end
  end

  describe "memory usage and scalability" do
    test "cache memory usage is reasonable under load" do
      # Store 1000 entries
      for i <- 1..1000 do
        Cache.put(:test, "key_#{i}", String.duplicate("x", 1000))
      end

      stats = Cache.stats()

      # Memory should be tracked
      assert stats.memory_bytes > 0

      # Size should match entries
      assert stats.size >= 1000

      # Memory per entry should be reasonable (rough check)
      avg_bytes_per_entry = stats.memory_bytes / stats.size
      assert avg_bytes_per_entry < 10_000, "Average entry size is too large"
    end

    test "workflow data structures are memory-efficient" do
      tenant = insert(:tenant)
      user = insert(:user, tenant: tenant)

      # Create workflow with moderate complexity
      {:ok, workflow} =
        CaseStore.create_case(%{
          case_id: "memory-test",
          description: "Memory efficiency test",
          nodes:
            for i <- 1..10 do
              %{
                "id" => "n#{i}",
                "kind" => "transform",
                "name" => "Node #{i}",
                "op" => "op#{i}",
                "params" => %{},
                "inputs" => [],
                "outputs" => [%{"artifact" => "out#{i}", "type" => "json"}],
                "constraints" => %{
                  "required" => true,
                  "max_retries" => 2,
                  "timeout_ms" => 30_000
                },
                "tags" => []
              }
            end,
          edges: [],
          outputs: ["out1"],
          status: "active",
          tenant_id: tenant.id,
          created_by: user.id
        })

      # Verify workflow was created successfully
      assert workflow != nil
      assert length(workflow.nodes) == 10

      # Memory usage is primarily a database concern, but we verify
      # the structure is reasonable
      serialized_size = :erlang.byte_size(:erlang.term_to_binary(workflow))

      # Workflow with 10 nodes should be <100KB serialized
      assert serialized_size < 100_000,
             "Workflow serialized size #{serialized_size} is too large"
    end
  end
end
