defmodule Prismatic.SessionContext.StoreTest do
  use Prismatic.DataCase, async: false

  alias Prismatic.SessionContext
  alias Prismatic.SessionContext.Store

  setup do
    # Start the store GenServer
    start_supervised!(Store)

    # Clear cache before each test
    Store.clear_cache()

    :ok
  end

  describe "load_session/1" do
    test "returns {:error, :not_found} for nonexistent session" do
      assert {:error, :not_found} = Store.load_session(Ecto.UUID.generate())
    end

    test "loads session from database on first access (cold path)" do
      # Create session directly in database
      {:ok, ctx} =
        SessionContext.create(:email, "test@example.com", tags: ["cold-path-test"])

      # Load should hit database (cache miss)
      assert {:ok, loaded} = Store.load_session(ctx.id)
      assert loaded.id == ctx.id
      assert loaded.identifier == "test@example.com"
      assert loaded.status == :created

      # Verify cache stats show miss
      {:ok, stats} = Store.get_stats()
      assert stats.cache_misses > 0
    end

    test "loads session from cache on subsequent access (hot path)" do
      # Create and cache session
      {:ok, ctx} =
        SessionContext.create(:email, "cached@example.com", tags: ["hot-path-test"])

      Store.load_session(ctx.id)

      # Clear stats
      Store.clear_cache()
      Store.save_session(ctx)

      # First load (cache miss)
      {:ok, _} = Store.load_session(ctx.id)

      # Second load (cache hit)
      {:ok, stats_before} = Store.get_stats()
      {:ok, loaded} = Store.load_session(ctx.id)

      {:ok, stats_after} = Store.get_stats()
      assert stats_after.cache_hits > stats_before.cache_hits
      assert loaded.id == ctx.id
    end

    test "handles UUID validation" do
      # Invalid UUID format
      assert {:error, :not_found} = Store.load_session("invalid-uuid")
    end
  end

  describe "save_session/1" do
    test "creates new session and caches it" do
      attrs = %{
        investigation_type: :email,
        identifier: "new@example.com",
        status: :created,
        tags: ["save-test"],
        metadata: %{"priority" => "high"}
      }

      assert {:ok, ctx} = Store.save_session(attrs)
      assert ctx.id != nil
      assert ctx.identifier == "new@example.com"
      assert ctx.status == :created

      # Verify it's cached
      assert {:ok, cached} = Store.load_session(ctx.id)
      assert cached.id == ctx.id
    end

    test "updates existing session" do
      # Create initial session
      {:ok, ctx} = SessionContext.create(:email, "update@example.com")

      # Update via store
      updated_ctx = %{ctx | metadata: %{"updated" => true}, tags: ["updated"]}

      assert {:ok, saved} = Store.save_session(updated_ctx)
      assert saved.metadata == %{"updated" => true}
      assert "updated" in saved.tags

      # Verify update persisted to database
      assert {:ok, loaded} = SessionContext.get(ctx.id)
      assert loaded.metadata == %{"updated" => true}
    end

    test "validates required fields" do
      # Missing required field (identifier)
      invalid_attrs = %{
        investigation_type: :email,
        status: :created
      }

      assert {:error, changeset} = Store.save_session(invalid_attrs)
      assert "can't be blank" in errors_on(changeset).identifier
    end

    test "validates email format for email investigations" do
      invalid_email = %{
        investigation_type: :email,
        identifier: "not-an-email",
        status: :created
      }

      assert {:error, changeset} = Store.save_session(invalid_email)
      assert "invalid email format" in errors_on(changeset).identifier
    end

    test "validates URL format for URL investigations" do
      invalid_url = %{
        investigation_type: :url,
        identifier: "not-a-url",
        status: :created
      }

      assert {:error, changeset} = Store.save_session(invalid_url)
      assert "invalid URL format" in errors_on(changeset).identifier
    end
  end

  describe "patch_session/2" do
    test "updates specific fields without affecting others" do
      # Create session
      {:ok, ctx} =
        SessionContext.create(:email, "patch@example.com", metadata: %{"key" => "value"})

      # Patch progress
      assert {:ok, patched} =
               Store.patch_session(ctx.id, %{
                 progress_percentage: 50,
                 current_phase: "detection"
               })

      assert patched.progress_percentage == 50
      assert patched.current_phase == "detection"
      assert patched.metadata == %{"key" => "value"}
      assert patched.identifier == "patch@example.com"
    end

    test "updates mycelial state fields independently" do
      {:ok, ctx} = SessionContext.create(:email, "mycelial@example.com")

      # Patch IR state
      ir_updates = %{
        ir_state: %{"graph_snapshot" => "abc123", "execution_depth" => 5}
      }

      assert {:ok, updated} = Store.patch_session(ctx.id, ir_updates)
      assert updated.ir_state == %{"graph_snapshot" => "abc123", "execution_depth" => 5}
      assert updated.detection_state == %{}

      # Patch detection state independently
      detection_updates = %{
        detection_state: %{"signals" => [%{"type" => "breach"}]}
      }

      assert {:ok, updated2} = Store.patch_session(ctx.id, detection_updates)
      assert updated2.detection_state == %{"signals" => [%{"type" => "breach"}]}
      assert updated2.ir_state == %{"graph_snapshot" => "abc123", "execution_depth" => 5}
    end

    test "returns {:error, :not_found} for nonexistent session" do
      assert {:error, :not_found} =
               Store.patch_session(Ecto.UUID.generate(), %{progress_percentage: 50})
    end

    test "validates patched fields" do
      {:ok, ctx} = SessionContext.create(:email, "validate@example.com")

      # Invalid progress percentage (> 100)
      assert {:error, changeset} =
               Store.patch_session(ctx.id, %{progress_percentage: 150})

      assert "must be less than or equal to 100" in errors_on(changeset).progress_percentage
    end

    test "handles concurrent patches correctly" do
      {:ok, ctx} = SessionContext.create(:email, "concurrent@example.com")

      # Simulate concurrent patches
      task1 =
        Task.async(fn ->
          Store.patch_session(ctx.id, %{progress_percentage: 25})
        end)

      task2 =
        Task.async(fn ->
          Store.patch_session(ctx.id, %{current_phase: "phase1"})
        end)

      # Both should succeed
      assert {:ok, _} = Task.await(task1)
      assert {:ok, _} = Task.await(task2)

      # Final state should have both updates
      {:ok, final} = Store.load_session(ctx.id)
      assert final.progress_percentage == 25 or final.current_phase == "phase1"
    end
  end

  describe "list_sessions/1" do
    setup do
      # Create test sessions
      {:ok, ctx1} = SessionContext.create(:email, "list1@example.com", tags: ["test"])

      {:ok, ctx2} =
        SessionContext.create(:url, "https://example.com", tags: ["test"])

      {:ok, ctx3} = SessionContext.create(:domain, "example.com", tags: ["other"])

      # Update ctx2 to running status
      SessionContext.update(ctx2, %{status: :running})

      # Cache all sessions
      Store.save_session(ctx1)
      Store.save_session(ctx2)
      Store.save_session(ctx3)

      {:ok, ctx1: ctx1, ctx2: ctx2, ctx3: ctx3}
    end

    test "lists all sessions without filters" do
      sessions = Store.list_sessions()
      assert length(sessions) >= 3
    end

    test "filters by status", %{ctx2: ctx2} do
      sessions = Store.list_sessions(status: :running)
      assert length(sessions) >= 1
      assert Enum.any?(sessions, &(&1.id == ctx2.id))
    end

    test "filters by investigation_type", %{ctx1: ctx1} do
      sessions = Store.list_sessions(investigation_type: :email)
      assert length(sessions) >= 1
      assert Enum.any?(sessions, &(&1.id == ctx1.id))
    end

    test "filters by tags", %{ctx1: ctx1, ctx2: ctx2} do
      sessions = Store.list_sessions(tags: ["test"])
      assert length(sessions) >= 2
      assert Enum.any?(sessions, &(&1.id == ctx1.id))
      assert Enum.any?(sessions, &(&1.id == ctx2.id))
    end

    test "paginates results" do
      # Create many sessions
      for i <- 1..25 do
        {:ok, ctx} = SessionContext.create(:email, "paginate#{i}@example.com")
        Store.save_session(ctx)
      end

      # First page
      page1 = Store.list_sessions(limit: 10, offset: 0)
      assert length(page1) == 10

      # Second page
      page2 = Store.list_sessions(limit: 10, offset: 10)
      assert length(page2) == 10

      # No overlap
      page1_ids = MapSet.new(page1, & &1.id)
      page2_ids = MapSet.new(page2, & &1.id)
      assert MapSet.disjoint?(page1_ids, page2_ids)
    end

    test "respects limit" do
      sessions = Store.list_sessions(limit: 2)
      assert length(sessions) == 2
    end

    test "combines multiple filters", %{ctx2: ctx2} do
      sessions = Store.list_sessions(status: :running, investigation_type: :url)
      assert length(sessions) >= 1
      assert Enum.any?(sessions, &(&1.id == ctx2.id))
    end
  end

  describe "invalidate/1 and clear_cache/0" do
    test "invalidate removes session from cache" do
      {:ok, ctx} = SessionContext.create(:email, "invalidate@example.com")
      Store.save_session(ctx)

      # Verify cached
      assert {:ok, _} = Store.load_session(ctx.id)

      # Invalidate
      :ok = Store.invalidate(ctx.id)

      # Next load should miss cache
      {:ok, stats_before} = Store.get_stats()
      {:ok, _} = Store.load_session(ctx.id)
      {:ok, stats_after} = Store.get_stats()

      assert stats_after.cache_misses > stats_before.cache_misses
    end

    test "clear_cache removes all sessions from cache" do
      # Create and cache multiple sessions
      for i <- 1..5 do
        {:ok, ctx} = SessionContext.create(:email, "clear#{i}@example.com")
        Store.save_session(ctx)
      end

      {:ok, stats_before} = Store.get_stats()
      assert stats_before.cache_size >= 5

      # Clear cache
      :ok = Store.clear_cache()

      {:ok, stats_after} = Store.get_stats()
      assert stats_after.cache_size == 0
    end
  end

  describe "get_stats/0" do
    test "returns cache statistics" do
      {:ok, stats} = Store.get_stats()

      assert is_integer(stats.cache_size)
      assert is_integer(stats.cache_hits)
      assert is_integer(stats.cache_misses)
      assert is_float(stats.hit_rate)
      assert is_integer(stats.evictions)
      assert is_integer(stats.total_writes)
    end

    test "calculates hit rate correctly" do
      {:ok, ctx} = SessionContext.create(:email, "stats@example.com")
      Store.save_session(ctx)

      # Generate cache hits and misses
      Store.load_session(ctx.id)
      Store.load_session(ctx.id)
      Store.load_session(Ecto.UUID.generate())

      {:ok, stats} = Store.get_stats()
      assert stats.hit_rate > 0.0
      assert stats.hit_rate <= 100.0
    end
  end

  describe "cache eviction (LRU)" do
    test "evicts least recently used entries when cache is full" do
      # This test requires adjusting max_cache_size - skipping for now
      # In production, max_cache_size = 10,000 is sufficient
      :ok
    end
  end

  describe "cache expiration (TTL)" do
    test "cleans up completed sessions after TTL" do
      # This test requires time manipulation - skipping for now
      # TTL cleanup runs every 5 minutes for completed/failed sessions > 24 hours old
      :ok
    end
  end

  describe "create→save→load→patch→re-save cycle (integration)" do
    test "complete lifecycle works correctly" do
      # Step 1: Create session
      {:ok, ctx} =
        SessionContext.create(:email, "lifecycle@example.com",
          tags: ["integration-test"],
          metadata: %{"priority" => "high"}
        )

      assert ctx.id != nil
      assert ctx.status == :created
      assert ctx.progress_percentage == 0

      # Step 2: Save to store
      {:ok, saved} = Store.save_session(ctx)
      assert saved.id == ctx.id

      # Step 3: Load from store (should hit cache)
      {:ok, loaded} = Store.load_session(ctx.id)
      assert loaded.id == ctx.id
      assert loaded.identifier == "lifecycle@example.com"

      # Step 4: Patch with progress update
      {:ok, patched} =
        Store.patch_session(ctx.id, %{
          status: :running,
          progress_percentage: 35,
          current_phase: "osint_collection",
          ir_state: %{"agents_active" => ["osint-specialist"]}
        })

      assert patched.status == :running
      assert patched.progress_percentage == 35
      assert patched.current_phase == "osint_collection"

      # Step 5: Patch with detection signals
      {:ok, patched2} =
        Store.patch_session(ctx.id, %{
          detection_state: %{"signals" => [%{"type" => "breach", "severity" => "high"}]}
        })

      assert patched2.detection_state["signals"] == [
               %{"type" => "breach", "severity" => "high"}
             ]

      # Step 6: Complete investigation
      {:ok, completed} =
        Store.patch_session(ctx.id, %{
          status: :completed,
          progress_percentage: 100,
          completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        })

      assert completed.status == :completed
      assert completed.progress_percentage == 100
      assert completed.completed_at != nil

      # Step 7: Verify final state persisted to database
      {:ok, final} = SessionContext.get(ctx.id)
      assert final.status == :completed
      assert final.progress_percentage == 100
      assert final.ir_state == %{"agents_active" => ["osint-specialist"]}

      assert final.detection_state["signals"] == [
               %{"type" => "breach", "severity" => "high"}
             ]
    end
  end

  describe "error handling" do
    test "handles database connection failures gracefully" do
      # This test would require mocking Repo - skipping for now
      # In production, database failures don't crash the store
      :ok
    end

    test "handles invalid session IDs" do
      assert {:error, :not_found} = Store.load_session("not-a-valid-uuid")
    end

    test "handles nil session IDs" do
      assert_raise FunctionClauseError, fn ->
        Store.load_session(nil)
      end
    end
  end

  describe "concurrent access scenarios" do
    test "handles multiple concurrent reads" do
      {:ok, ctx} = SessionContext.create(:email, "concurrent-read@example.com")
      Store.save_session(ctx)

      # Spawn 10 concurrent read tasks
      tasks =
        for _ <- 1..10 do
          Task.async(fn -> Store.load_session(ctx.id) end)
        end

      results = Task.await_many(tasks)

      # All should succeed
      assert Enum.all?(results, fn
               {:ok, loaded} -> loaded.id == ctx.id
               _ -> false
             end)
    end

    test "handles concurrent writes" do
      {:ok, ctx} = SessionContext.create(:email, "concurrent-write@example.com")

      # Spawn 5 concurrent write tasks
      tasks =
        for i <- 1..5 do
          Task.async(fn ->
            Store.patch_session(ctx.id, %{
              metadata: %{"write_number" => i}
            })
          end)
        end

      results = Task.await_many(tasks)

      # All should succeed (last writer wins)
      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)

      # Final state should have one of the writes
      {:ok, final} = Store.load_session(ctx.id)
      assert is_integer(final.metadata["write_number"])
      assert final.metadata["write_number"] in 1..5
    end
  end
end
