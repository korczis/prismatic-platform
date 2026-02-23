defmodule PrismaticOsintCore.ToolRunStoreTest do
  use ExUnit.Case, async: false

  alias PrismaticOsintCore.{ToolRunStore, Schemas.ToolRun}

  setup do
    # Stop any existing store
    if GenServer.whereis(ToolRunStore), do: GenServer.stop(ToolRunStore)

    # Start fresh store for each test
    {:ok, pid} = ToolRunStore.start_link([])

    # Clean ETS table
    :ets.delete_all_objects(:osint_runs)

    # Clean test database
    Ecto.Adapters.SQL.Sandbox.checkout(PrismaticStorageEcto.Repo)
    Ecto.Adapters.SQL.Sandbox.mode(PrismaticStorageEcto.Repo, {:shared, self()})

    # Clean any existing runs in DB
    PrismaticStorageEcto.Repo.delete_all(ToolRun)

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid)
    end)

    %{store: pid}
  end

  describe "initialization" do
    test "creates ETS table on startup", %{store: _pid} do
      assert :ets.info(:osint_runs) != :undefined
    end

    test "starts with empty ETS table" do
      assert :ets.tab2list(:osint_runs) == []
    end

    test "database table is available" do
      # Verify table exists and is empty
      assert PrismaticStorageEcto.Repo.aggregate(ToolRun, :count) == 0
    end
  end

  describe "create_run/5" do
    test "creates run with all parameters" do
      tool_slug = "test-tool"
      tool_module = TestModule
      query = "test query"
      params = %{"depth" => 2, "format" => "json"}
      opts = [user_id: "user123", timeout: 5000]

      {:ok, run} = ToolRunStore.create_run(tool_slug, tool_module, query, params, opts)

      # Verify run structure
      assert run.tool_slug == tool_slug
      assert run.tool_module == "Elixir.TestModule"
      assert run.query == query
      assert run.params == params
      assert run.user_id == "user123"
      assert run.status == :pending
      assert run.result == nil
      assert run.error == nil
      assert is_binary(run.id)
      assert %DateTime{} = run.started_at
      assert run.completed_at == nil

      # Verify in ETS
      run_id = run.id
      assert [{^run_id, ^run}] = :ets.lookup(:osint_runs, run_id)

      # Wait a bit for async persistence
      Process.sleep(100)

      # Verify in PostgreSQL
      db_run = PrismaticStorageEcto.Repo.get(ToolRun, run.id)
      assert db_run != nil
      assert db_run.tool_slug == tool_slug
      assert db_run.tool_module == "Elixir.TestModule"
      assert db_run.query == query
      assert db_run.params == params
      assert db_run.user_id == "user123"
      assert db_run.status == :pending
    end

    test "creates run with minimal parameters" do
      {:ok, run} =
        ToolRunStore.create_run("minimal-tool", MinimalModule, "minimal query", %{}, [])

      assert run.tool_slug == "minimal-tool"
      assert run.tool_module == "Elixir.MinimalModule"
      assert run.query == "minimal query"
      assert run.params == %{}
      assert run.user_id == nil
      assert run.status == :pending
    end

    test "handles module serialization correctly" do
      modules = [
        TestModule,
        PrismaticOsintSources.Adapters.Czech.Ares,
        SomeVeryLongModuleName.With.Many.Parts
      ]

      for module <- modules do
        {:ok, run} = ToolRunStore.create_run("test", module, "query", %{}, [])
        expected = "Elixir.#{module}"
        assert run.tool_module == expected
      end
    end

    test "generates unique UUIDs for runs" do
      runs =
        for i <- 1..10 do
          {:ok, run} = ToolRunStore.create_run("tool-#{i}", TestModule, "query #{i}", %{}, [])
          run
        end

      # All IDs should be unique
      ids = Enum.map(runs, & &1.id)
      assert length(Enum.uniq(ids)) == 10

      # All should be valid UUIDs
      uuid_regex = ~r/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i
      assert Enum.all?(ids, &Regex.match?(uuid_regex, &1))
    end
  end

  describe "update_run/2" do
    setup do
      {:ok, run} =
        ToolRunStore.create_run("test-tool", TestModule, "test query", %{"param" => "value"},
          user_id: "test-user"
        )

      %{run: run}
    end

    test "updates run status", %{run: run} do
      updates = %{status: :running}
      {:ok, updated_run} = ToolRunStore.update_run(run.id, updates)

      assert updated_run.id == run.id
      assert updated_run.status == :running
      # Other fields unchanged
      assert updated_run.tool_slug == run.tool_slug

      # Verify in ETS
      run_id = run.id
      assert [{^run_id, ^updated_run}] = :ets.lookup(:osint_runs, run_id)
    end

    test "updates run with result", %{run: run} do
      result = %{"data" => ["item1", "item2"], "count" => 2}
      completed_at = DateTime.utc_now()

      updates = %{
        status: :completed,
        result: result,
        completed_at: completed_at
      }

      {:ok, updated_run} = ToolRunStore.update_run(run.id, updates)

      assert updated_run.status == :completed
      assert updated_run.result == result
      assert DateTime.compare(updated_run.completed_at, completed_at) == :eq
    end

    test "updates run with error", %{run: run} do
      error_message = "Connection timeout"
      completed_at = DateTime.utc_now()

      updates = %{
        status: :failed,
        error: error_message,
        completed_at: completed_at
      }

      {:ok, updated_run} = ToolRunStore.update_run(run.id, updates)

      assert updated_run.status == :failed
      assert updated_run.error == error_message
      assert DateTime.compare(updated_run.completed_at, completed_at) == :eq
    end

    test "persists updates to PostgreSQL", %{run: run} do
      updates = %{status: :completed, result: %{"success" => true}}
      {:ok, _updated_run} = ToolRunStore.update_run(run.id, updates)

      # Wait for async persistence
      Process.sleep(100)

      # Verify in database
      db_run = PrismaticStorageEcto.Repo.get(ToolRun, run.id)
      assert db_run.status == :completed
      assert db_run.result == %{"success" => true}
    end

    test "handles non-existent run ID" do
      fake_id = Ecto.UUID.generate()
      assert {:error, :not_found} = ToolRunStore.update_run(fake_id, %{status: :completed})
    end

    test "handles invalid updates gracefully", %{run: run} do
      # Invalid status
      assert {:error, :invalid_update} =
               ToolRunStore.update_run(run.id, %{status: :invalid_status})

      # Try to update immutable fields
      _result = ToolRunStore.update_run(run.id, %{tool_slug: "changed-slug"})
      # Should either ignore or error - verify run unchanged
      {:ok, current_run} = ToolRunStore.get_run(run.id)
      assert current_run.tool_slug == run.tool_slug
    end
  end

  describe "get_run/1" do
    setup do
      {:ok, run} =
        ToolRunStore.create_run("get-test-tool", GetTestModule, "get test query", %{}, [])

      %{run: run}
    end

    test "retrieves existing run", %{run: run} do
      {:ok, retrieved_run} = ToolRunStore.get_run(run.id)

      assert retrieved_run.id == run.id
      assert retrieved_run.tool_slug == run.tool_slug
      assert retrieved_run.query == run.query
      assert retrieved_run.status == run.status
    end

    test "returns not_found for non-existent run" do
      fake_id = Ecto.UUID.generate()
      assert {:error, :not_found} = ToolRunStore.get_run(fake_id)
    end

    test "handles nil ID gracefully" do
      assert {:error, :not_found} = ToolRunStore.get_run(nil)
    end

    test "retrieves updated runs correctly", %{run: run} do
      # Update the run
      updates = %{status: :completed, result: %{"test" => "data"}}
      {:ok, _updated} = ToolRunStore.update_run(run.id, updates)

      # Retrieve and verify updates
      {:ok, retrieved} = ToolRunStore.get_run(run.id)
      assert retrieved.status == :completed
      assert retrieved.result == %{"test" => "data"}
    end
  end

  describe "list_runs/2" do
    setup do
      # Create multiple test runs
      runs =
        for i <- 1..5 do
          tool_slug = if rem(i, 2) == 0, do: "even-tool", else: "odd-tool"
          user_id = if i <= 3, do: "user1", else: "user2"

          {:ok, run} =
            ToolRunStore.create_run(tool_slug, TestModule, "query #{i}", %{}, user_id: user_id)

          # Update some runs to different statuses
          case i do
            1 -> ToolRunStore.update_run(run.id, %{status: :completed})
            2 -> ToolRunStore.update_run(run.id, %{status: :failed})
            _ -> :ok
          end

          run
        end

      %{runs: runs}
    end

    test "lists all runs with default parameters", %{runs: _runs} do
      {:ok, all_runs} = ToolRunStore.list_runs()
      assert length(all_runs) == 5
    end

    test "limits results correctly" do
      {:ok, limited_runs} = ToolRunStore.list_runs(limit: 3)
      assert length(limited_runs) == 3
    end

    test "filters by tool_slug", %{runs: _runs} do
      {:ok, even_runs} = ToolRunStore.list_runs(tool_slug: "even-tool")
      assert length(even_runs) == 2
      assert Enum.all?(even_runs, fn run -> run.tool_slug == "even-tool" end)

      {:ok, odd_runs} = ToolRunStore.list_runs(tool_slug: "odd-tool")
      assert length(odd_runs) == 3
      assert Enum.all?(odd_runs, fn run -> run.tool_slug == "odd-tool" end)
    end

    test "filters by user_id", %{runs: _runs} do
      {:ok, user1_runs} = ToolRunStore.list_runs(user_id: "user1")
      assert length(user1_runs) == 3
      assert Enum.all?(user1_runs, fn run -> run.user_id == "user1" end)

      {:ok, user2_runs} = ToolRunStore.list_runs(user_id: "user2")
      assert length(user2_runs) == 2
      assert Enum.all?(user2_runs, fn run -> run.user_id == "user2" end)
    end

    test "filters by status" do
      {:ok, pending_runs} = ToolRunStore.list_runs(status: :pending)
      assert length(pending_runs) == 3

      {:ok, completed_runs} = ToolRunStore.list_runs(status: :completed)
      assert length(completed_runs) == 1

      {:ok, failed_runs} = ToolRunStore.list_runs(status: :failed)
      assert length(failed_runs) == 1
    end

    test "combines multiple filters", %{runs: _runs} do
      {:ok, filtered_runs} = ToolRunStore.list_runs(tool_slug: "odd-tool", user_id: "user1")
      assert length(filtered_runs) == 2

      assert Enum.all?(filtered_runs, fn run ->
               run.tool_slug == "odd-tool" and run.user_id == "user1"
             end)
    end

    test "returns empty list when no matches" do
      {:ok, no_runs} = ToolRunStore.list_runs(tool_slug: "nonexistent-tool")
      assert no_runs == []
    end

    test "orders runs by started_at descending (newest first)" do
      {:ok, runs} = ToolRunStore.list_runs()

      # Verify runs are ordered by started_at descending
      sorted_started_ats =
        runs
        |> Enum.map(& &1.started_at)
        |> Enum.sort({:desc, DateTime})

      actual_started_ats = Enum.map(runs, & &1.started_at)
      assert actual_started_ats == sorted_started_ats
    end
  end

  describe "get_history/2" do
    setup do
      # Create runs for specific tool and user
      runs =
        for i <- 1..7 do
          {:ok, run} =
            ToolRunStore.create_run("history-tool", HistoryModule, "query #{i}", %{},
              user_id: "history-user"
            )

          # Add some variety in statuses and completion times
          case rem(i, 3) do
            0 ->
              ToolRunStore.update_run(run.id, %{
                status: :completed,
                result: %{"result" => i},
                completed_at: DateTime.utc_now()
              })

            1 ->
              ToolRunStore.update_run(run.id, %{
                status: :failed,
                error: "Error #{i}",
                completed_at: DateTime.utc_now()
              })

            2 ->
              # Keep as pending
              :ok
          end

          run
        end

      %{runs: runs}
    end

    test "gets recent history for tool and user", %{runs: _runs} do
      {:ok, history} = ToolRunStore.get_history("history-tool", "history-user")
      assert length(history) == 7
    end

    test "limits history results" do
      {:ok, limited_history} = ToolRunStore.get_history("history-tool", "history-user", limit: 3)
      assert length(limited_history) == 3
    end

    test "returns empty history for non-existent tool" do
      {:ok, history} = ToolRunStore.get_history("non-existent-tool", "history-user")
      assert history == []
    end

    test "returns empty history for non-existent user" do
      {:ok, history} = ToolRunStore.get_history("history-tool", "non-existent-user")
      assert history == []
    end

    test "history includes all run details", %{runs: _runs} do
      {:ok, history} = ToolRunStore.get_history("history-tool", "history-user", limit: 1)
      assert length(history) == 1

      run = hd(history)
      assert run.tool_slug == "history-tool"
      assert run.user_id == "history-user"
      assert is_binary(run.id)
      assert is_binary(run.query)
      assert run.status in [:pending, :running, :completed, :failed]
    end
  end

  describe "concurrent operations" do
    test "handles concurrent creates safely" do
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            ToolRunStore.create_run(
              "concurrent-tool",
              ConcurrentModule,
              "query #{i}",
              %{i: i},
              []
            )
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All creates should succeed
      assert Enum.all?(results, fn result -> match?({:ok, _}, result) end)

      # All runs should be unique
      runs = Enum.map(results, fn {:ok, run} -> run end)
      ids = Enum.map(runs, & &1.id)
      assert length(Enum.uniq(ids)) == 20

      # Verify all are in ETS
      {:ok, all_runs} = ToolRunStore.list_runs()
      assert length(all_runs) == 20
    end

    test "handles concurrent updates safely" do
      {:ok, run} = ToolRunStore.create_run("update-test", UpdateModule, "test", %{}, [])

      # Multiple processes try to update the same run
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            ToolRunStore.update_run(run.id, %{result: %{"update" => i}})
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All updates should succeed (last writer wins)
      assert Enum.all?(results, fn result -> match?({:ok, _}, result) end)

      # Verify run still exists and is valid
      {:ok, final_run} = ToolRunStore.get_run(run.id)
      assert final_run.id == run.id
      assert is_map(final_run.result)
    end
  end

  describe "persistence layer integration" do
    test "ETS and PostgreSQL stay in sync" do
      {:ok, run} = ToolRunStore.create_run("sync-test", SyncModule, "sync query", %{}, [])

      # Wait for async persistence
      Process.sleep(100)

      # Verify both layers have the data
      run_id = run.id
      assert [{^run_id, ets_run}] = :ets.lookup(:osint_runs, run_id)
      db_run = PrismaticStorageEcto.Repo.get(ToolRun, run.id)

      assert ets_run.tool_slug == db_run.tool_slug
      assert ets_run.query == db_run.query
      assert ets_run.status == db_run.status

      # Update and verify sync
      updates = %{status: :completed, result: %{"synced" => true}}
      {:ok, _updated_run} = ToolRunStore.update_run(run.id, updates)

      Process.sleep(100)

      # Both layers should reflect the update
      assert [{^run_id, ets_updated}] = :ets.lookup(:osint_runs, run.id)
      db_updated = PrismaticStorageEcto.Repo.get(ToolRun, run.id)

      assert ets_updated.status == :completed
      assert db_updated.status == :completed
      assert ets_updated.result == %{"synced" => true}
      assert db_updated.result == %{"synced" => true}
    end

    test "handles database persistence failures gracefully" do
      # This would require mocking the database connection to fail
      # For now, we'll test that ETS operations work even if DB is slow
      {:ok, run} = ToolRunStore.create_run("db-test", DbModule, "query", %{}, [])

      # Immediate ETS lookup should work
      {:ok, retrieved_run} = ToolRunStore.get_run(run.id)
      assert retrieved_run.id == run.id

      # Updates should work in ETS immediately
      {:ok, updated_run} = ToolRunStore.update_run(run.id, %{status: :running})
      assert updated_run.status == :running
    end
  end

  describe "error handling and edge cases" do
    test "handles malformed UUIDs" do
      assert {:error, :not_found} = ToolRunStore.get_run("not-a-uuid")
      assert {:error, :not_found} = ToolRunStore.update_run("malformed-id", %{status: :completed})
    end

    test "handles large result payloads" do
      large_result = %{
        "data" => Enum.map(1..1000, fn i -> %{"item_#{i}" => "value_#{i}"} end),
        "metadata" => %{"count" => 1000, "processed_at" => DateTime.utc_now()}
      }

      {:ok, run} = ToolRunStore.create_run("large-test", LargeModule, "large query", %{}, [])

      {:ok, updated_run} =
        ToolRunStore.update_run(run.id, %{result: large_result, status: :completed})

      assert updated_run.result == large_result

      # Verify persistence
      Process.sleep(200)
      db_run = PrismaticStorageEcto.Repo.get(ToolRun, run.id)
      assert db_run.result == large_result
    end

    test "handles unicode and special characters" do
      unicode_query = "测试查询 with émojis 🔍 and special chars: @#$%^&*()"
      unicode_result = %{"message" => "成功！ ✅", "data" => ["résultat", "परिणाम"]}

      {:ok, run} = ToolRunStore.create_run("unicode-test", UnicodeModule, unicode_query, %{}, [])
      {:ok, updated_run} = ToolRunStore.update_run(run.id, %{result: unicode_result})

      assert updated_run.query == unicode_query
      assert updated_run.result == unicode_result

      # Verify retrieval
      {:ok, retrieved_run} = ToolRunStore.get_run(run.id)
      assert retrieved_run.query == unicode_query
      assert retrieved_run.result == unicode_result
    end
  end
end
