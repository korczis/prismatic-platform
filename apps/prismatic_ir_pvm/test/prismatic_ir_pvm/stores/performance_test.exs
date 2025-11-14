defmodule PrismaticIrPvm.Stores.PerformanceTest do
  use PrismaticIrPvm.DataCase, async: false

  alias PrismaticIrPvm.Stores.{CaseStore, ExecutionStore}
  alias PrismaticIrPvm.Schemas.{PVMProgram, Tenant, User}

  @moduletag :performance

  describe "CaseStore performance" do
    setup do
      # Create tenant and user
      tenant = create_tenant()
      user = create_user(tenant.id)

      # Create 100 test cases
      cases =
        for i <- 1..100 do
          {:ok, ir_case} = create_test_case(tenant.id, user.id, i)
          ir_case
        end

      {:ok, tenant: tenant, user: user, cases: cases}
    end

    @tag :performance
    test "list_cases_paginated executes in <100ms", %{tenant: tenant} do
      # Warm up query cache
      CaseStore.list_cases_paginated(tenant.id, page: 1, per_page: 20)

      # Measure query time
      {time_us, result} =
        :timer.tc(fn ->
          CaseStore.list_cases_paginated(tenant.id, page: 1, per_page: 20)
        end)

      time_ms = time_us / 1000

      assert time_ms < 100,
             "Query took #{Float.round(time_ms, 2)}ms, expected <100ms"

      assert result.total == 100
      assert length(result.cases) == 20
      assert result.page == 1
      assert result.total_pages == 5
    end

    @tag :performance
    test "list_cases_paginated with filters executes in <100ms", %{tenant: tenant} do
      # Create some cases with specific status
      for i <- 1..20 do
        {:ok, _} =
          CaseStore.create_case(%{
            tenant_id: tenant.id,
            created_by: Ecto.UUID.generate(),
            case_id: "active-case-#{i}",
            description: "Active case #{i}",
            nodes: [%{"id" => "node1", "type" => "start"}],
            edges: [],
            outputs: [],
            status: "active"
          })
      end

      # Measure filtered query
      {time_us, result} =
        :timer.tc(fn ->
          CaseStore.list_cases_paginated(tenant.id, page: 1, per_page: 20, status: "active")
        end)

      time_ms = time_us / 1000

      assert time_ms < 100,
             "Filtered query took #{Float.round(time_ms, 2)}ms, expected <100ms"

      assert result.total >= 20
      assert length(result.cases) == 20
    end

    @tag :performance
    test "get_case_detailed executes in <50ms", %{tenant: tenant, cases: cases} do
      case_id = hd(cases).case_id

      # Measure query time
      {time_us, result} =
        :timer.tc(fn ->
          CaseStore.get_case_detailed(tenant.id, case_id)
        end)

      time_ms = time_us / 1000

      assert time_ms < 50,
             "Detail query took #{Float.round(time_ms, 2)}ms, expected <50ms"

      assert result != nil
      assert result.case_id == case_id
    end

    @tag :performance
    test "search_cases executes in <100ms", %{tenant: tenant} do
      # Measure search query
      {time_us, results} =
        :timer.tc(fn ->
          CaseStore.search_cases(tenant.id, "case")
        end)

      time_ms = time_us / 1000

      assert time_ms < 100,
             "Search query took #{Float.round(time_ms, 2)}ms, expected <100ms"

      assert length(results) > 0
    end

    @tag :performance
    test "get_statistics executes in <50ms", %{tenant: tenant} do
      # Measure statistics query
      {time_us, stats} =
        :timer.tc(fn ->
          CaseStore.get_statistics(tenant.id)
        end)

      time_ms = time_us / 1000

      assert time_ms < 50,
             "Statistics query took #{Float.round(time_ms, 2)}ms, expected <50ms"

      assert stats.total == 100
      assert is_map(stats.by_status)
    end
  end

  describe "ExecutionStore performance" do
    setup do
      # Create tenant, user, and case
      tenant = create_tenant()
      user = create_user(tenant.id)
      {:ok, ir_case} = create_test_case(tenant.id, user.id, 1)

      # Create program
      {:ok, program} =
        Repo.insert(%PVMProgram{
          program_id: "program-1",
          tenant_id: tenant.id,
          ir_case_id: ir_case.id,
          instructions: [%{"op" => "read_data", "id" => "i1"}],
          compiler_version: "1.0.0",
          compiled_at: DateTime.utc_now()
        })

      # Create 100 executions
      executions =
        for i <- 1..100 do
          status = Enum.random(["pending", "running", "completed", "failed"])
          started_at = DateTime.utc_now()

          # Build execution attrs based on status
          execution_attrs =
            case status do
              status when status in ["completed", "failed"] ->
                # Completed/failed executions need completed_at and duration_ms
                completed_at = DateTime.add(started_at, Enum.random(100..5000), :millisecond)
                duration_ms = DateTime.diff(completed_at, started_at, :millisecond)

                %{
                  tenant_id: tenant.id,
                  program_id: program.id,
                  started_by: user.id,
                  execution_id: "execution-#{i}",
                  status: status,
                  started_at: started_at,
                  completed_at: completed_at,
                  duration_ms: duration_ms
                }

              _ ->
                # Pending/running executions
                %{
                  tenant_id: tenant.id,
                  program_id: program.id,
                  started_by: user.id,
                  execution_id: "execution-#{i}",
                  status: status,
                  started_at: started_at
                }
            end

          {:ok, execution} = ExecutionStore.create_execution(execution_attrs)
          execution
        end

      {:ok, tenant: tenant, user: user, program: program, executions: executions}
    end

    @tag :performance
    test "list_executions_live executes in <100ms", %{tenant: tenant} do
      # Warm up query cache
      ExecutionStore.list_executions_live(tenant.id, page: 1, per_page: 20)

      # Measure query time
      {time_us, result} =
        :timer.tc(fn ->
          ExecutionStore.list_executions_live(tenant.id, page: 1, per_page: 20)
        end)

      time_ms = time_us / 1000

      assert time_ms < 100,
             "Query took #{Float.round(time_ms, 2)}ms, expected <100ms"

      assert result.total == 100
      assert length(result.executions) == 20
    end

    @tag :performance
    test "list_active_executions executes in <50ms", %{tenant: tenant} do
      # Measure query time
      {time_us, results} =
        :timer.tc(fn ->
          ExecutionStore.list_active_executions(tenant.id)
        end)

      time_ms = time_us / 1000

      assert time_ms < 50,
             "Active executions query took #{Float.round(time_ms, 2)}ms, expected <50ms"

      assert is_list(results)
    end

    @tag :performance
    test "get_execution_stats executes in <50ms", %{tenant: tenant} do
      # Measure statistics query
      {time_us, stats} =
        :timer.tc(fn ->
          ExecutionStore.get_execution_stats(tenant.id)
        end)

      time_ms = time_us / 1000

      assert time_ms < 50,
             "Statistics query took #{Float.round(time_ms, 2)}ms, expected <50ms"

      assert stats.total == 100
      assert is_integer(stats.completed)
      assert is_integer(stats.running)
    end
  end

  describe "Cache performance" do
    alias PrismaticIrPvm.Cache

    setup do
      # Ensure cache is started
      Cache.clear()
      :ok
    end

    @tag :performance
    test "cache operations execute in <1ms" do
      # Measure put operation
      {put_time_us, :ok} =
        :timer.tc(fn ->
          Cache.put(:test, "key", "value")
        end)

      put_time_ms = put_time_us / 1000

      assert put_time_ms < 1,
             "Cache put took #{Float.round(put_time_ms, 3)}ms, expected <1ms"

      # Measure get operation
      {get_time_us, {:ok, _value}} =
        :timer.tc(fn ->
          Cache.get(:test, "key")
        end)

      get_time_ms = get_time_us / 1000

      assert get_time_ms < 1,
             "Cache get took #{Float.round(get_time_ms, 3)}ms, expected <1ms"

      # Measure delete operation
      {delete_time_us, :ok} =
        :timer.tc(fn ->
          Cache.delete(:test, "key")
        end)

      delete_time_ms = delete_time_us / 1000

      assert delete_time_ms < 1,
             "Cache delete took #{Float.round(delete_time_ms, 3)}ms, expected <1ms"
    end

    @tag :performance
    test "cache handles 1000 concurrent operations" do
      # Create 1000 cache entries
      tasks =
        for i <- 1..1000 do
          Task.async(fn ->
            Cache.put(:test, "key-#{i}", "value-#{i}")
            {:ok, value} = Cache.get(:test, "key-#{i}")
            value
          end)
        end

      {time_us, results} =
        :timer.tc(fn ->
          Task.await_many(tasks, 5000)
        end)

      time_ms = time_us / 1000

      assert time_ms < 1000,
             "1000 concurrent operations took #{Float.round(time_ms, 2)}ms, expected <1000ms"

      assert length(results) == 1000
    end
  end

  # Helper functions

  defp create_tenant do
    Repo.insert!(%Tenant{
      name: "Test Tenant #{:rand.uniform(10000)}",
      settings: %{}
    })
  end

  defp create_user(tenant_id) do
    Repo.insert!(%User{
      tenant_id: tenant_id,
      email: "user-#{:rand.uniform(10000)}@example.com",
      role: "admin"
    })
  end

  defp create_test_case(tenant_id, user_id, index) do
    CaseStore.create_case(%{
      tenant_id: tenant_id,
      created_by: user_id,
      case_id: "test-case-#{index}",
      description: "Test case #{index}",
      nodes: [
        %{"id" => "node1", "type" => "start"},
        %{"id" => "node2", "type" => "llm"},
        %{"id" => "node3", "type" => "end"}
      ],
      edges: [
        %{"from" => "node1", "to" => "node2"},
        %{"from" => "node2", "to" => "node3"}
      ],
      outputs: ["output1"],
      status: Enum.random(["draft", "active", "deprecated", "archived"])
    })
  end
end
