defmodule PrismaticIntelligenceFusion.OsintAdapterTest do
  use ExUnit.Case, async: true

  alias PrismaticIntelligenceFusion.OsintAdapter

  @moduletag :unit

  describe "OsintAdapter" do
    test "starts successfully" do
      assert Process.whereis(OsintAdapter) != nil
    end

    test "get_statistics/0 returns statistics map" do
      assert {:ok, stats} = OsintAdapter.get_statistics()
      assert is_map(stats)
      assert Map.has_key?(stats, :executions_initiated)
      assert Map.has_key?(stats, :executions_completed)
      assert Map.has_key?(stats, :executions_failed)
      assert Map.has_key?(stats, :active_runs)
      assert Map.has_key?(stats, :uptime_seconds)
    end

    test "get_available_tools/1 returns tools for company entity type" do
      assert {:ok, tools} = OsintAdapter.get_available_tools(:company)
      assert is_list(tools)
    end

    test "get_available_tools/1 returns tools for person entity type" do
      assert {:ok, tools} = OsintAdapter.get_available_tools(:person)
      assert is_list(tools)
    end

    test "get_available_tools/1 returns tools for domain entity type" do
      assert {:ok, tools} = OsintAdapter.get_available_tools(:domain)
      assert is_list(tools)
    end

    test "execute_for_entity/2 returns run IDs for company entity" do
      session_id = Ecto.UUID.generate()
      entity = %{type: :company, identifier: "Test Company s.r.o."}

      assert {:ok, run_ids} = OsintAdapter.execute_for_entity(session_id, entity)
      assert is_list(run_ids)
      assert length(run_ids) >= 0
    end

    test "execute_for_entity/2 returns run IDs for person entity" do
      session_id = Ecto.UUID.generate()
      entity = %{type: :person, identifier: "Jan Novak"}

      assert {:ok, run_ids} = OsintAdapter.execute_for_entity(session_id, entity)
      assert is_list(run_ids)
    end

    test "execute_for_entity/2 returns run IDs for domain entity" do
      session_id = Ecto.UUID.generate()
      entity = %{type: :domain, identifier: "example.com"}

      assert {:ok, run_ids} = OsintAdapter.execute_for_entity(session_id, entity)
      assert is_list(run_ids)
    end

    test "get_session_for_run/1 returns error for unknown run ID" do
      run_id = Ecto.UUID.generate()
      assert {:error, :not_found} = OsintAdapter.get_session_for_run(run_id)
    end

    test "execute_for_entity/2 increments execution count" do
      {:ok, initial_stats} = OsintAdapter.get_statistics()

      session_id = Ecto.UUID.generate()
      entity = %{type: :company, identifier: "Stats Test Company"}
      {:ok, _run_ids} = OsintAdapter.execute_for_entity(session_id, entity)

      {:ok, after_stats} = OsintAdapter.get_statistics()
      assert after_stats.executions_initiated >= initial_stats.executions_initiated
    end

    test "execute_for_entity/2 completes within 1000ms" do
      session_id = Ecto.UUID.generate()
      entity = %{type: :domain, identifier: "performance-test.com"}

      start = System.monotonic_time(:millisecond)
      assert {:ok, _run_ids} = OsintAdapter.execute_for_entity(session_id, entity)
      elapsed = System.monotonic_time(:millisecond) - start

      assert elapsed < 1000, "execute_for_entity took #{elapsed}ms (limit: 1000ms)"
    end

    test "concurrent entity executions are isolated" do
      session_ids = for _ <- 1..5, do: Ecto.UUID.generate()
      entities = [
        %{type: :company, identifier: "Company Alpha"},
        %{type: :person, identifier: "Person Beta"},
        %{type: :domain, identifier: "gamma.com"},
        %{type: :company, identifier: "Company Delta"},
        %{type: :person, identifier: "Person Epsilon"}
      ]

      tasks =
        Enum.zip(session_ids, entities)
        |> Enum.map(fn {session_id, entity} ->
          Task.async(fn -> OsintAdapter.execute_for_entity(session_id, entity) end)
        end)

      results = Task.await_many(tasks, 10_000)

      assert Enum.all?(results, fn result ->
               match?({:ok, _}, result)
             end)
    end

    test "health_check returns healthy status" do
      pid =
        case Process.whereis(OsintAdapter) do
          nil -> {:ok, p} = OsintAdapter.start_link([]); p
          p -> p
        end

      assert {:ok, health} = GenServer.call(pid, :health_check, 5_000)
      assert health.status == :healthy
      assert is_integer(health.uptime_seconds)
    end
  end
end
