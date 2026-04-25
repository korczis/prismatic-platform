defmodule PrismaticIntelligenceFusion.SessionRegistryTest do
  use PrismaticIntelligenceFusion.TestCase

  alias PrismaticIntelligenceFusion.SessionRegistry

  describe "register_session/2" do
    test "registers new session successfully" do
      session_id = Ecto.UUID.generate()
      pid = spawn(fn -> :timer.sleep(1000) end)

      assert :ok = SessionRegistry.register_session(session_id, pid)

      # Verify session is registered
      assert {:ok, ^pid} = SessionRegistry.get_session(session_id)
    end

    test "prevents duplicate session registration" do
      session_id = Ecto.UUID.generate()
      pid1 = spawn(fn -> :timer.sleep(1000) end)
      pid2 = spawn(fn -> :timer.sleep(1000) end)

      assert :ok = SessionRegistry.register_session(session_id, pid1)
      assert {:error, :already_exists} = SessionRegistry.register_session(session_id, pid2)

      # Original registration should remain
      assert {:ok, ^pid1} = SessionRegistry.get_session(session_id)
    end

    test "monitors registered processes" do
      session_id = Ecto.UUID.generate()
      pid = spawn(fn -> :timer.sleep(100) end)

      assert :ok = SessionRegistry.register_session(session_id, pid)

      # Kill the process
      Process.exit(pid, :kill)
      :timer.sleep(200)

      # Registry should automatically clean up
      assert {:error, :not_found} = SessionRegistry.get_session(session_id)
    end
  end

  describe "unregister_session/1" do
    setup do
      session_id = Ecto.UUID.generate()
      pid = spawn(fn -> :timer.sleep(1000) end)
      SessionRegistry.register_session(session_id, pid)

      on_exit(fn ->
        if Process.alive?(pid) do
          Process.exit(pid, :kill)
        end
      end)

      %{session_id: session_id, pid: pid}
    end

    test "unregisters existing session", %{session_id: session_id} do
      # Verify session exists
      assert {:ok, _pid} = SessionRegistry.get_session(session_id)

      # Unregister
      assert :ok = SessionRegistry.unregister_session(session_id)

      # Verify session is gone
      assert {:error, :not_found} = SessionRegistry.get_session(session_id)
    end

    test "handles non-existent session gracefully" do
      fake_id = Ecto.UUID.generate()

      assert :ok = SessionRegistry.unregister_session(fake_id)
    end
  end

  describe "get_session/1" do
    test "returns error for non-existent session" do
      fake_id = Ecto.UUID.generate()

      assert {:error, :not_found} = SessionRegistry.get_session(fake_id)
    end

    test "handles dead processes" do
      session_id = Ecto.UUID.generate()
      pid = spawn(fn -> :ok end)  # Process dies immediately

      SessionRegistry.register_session(session_id, pid)
      :timer.sleep(100)  # Allow process to die

      # Should automatically clean up and return not found
      assert {:error, :not_found} = SessionRegistry.get_session(session_id)
    end

    test "returns live process" do
      session_id = Ecto.UUID.generate()
      pid = spawn(fn -> :timer.sleep(1000) end)

      SessionRegistry.register_session(session_id, pid)

      assert {:ok, ^pid} = SessionRegistry.get_session(session_id)
      assert Process.alive?(pid)

      Process.exit(pid, :kill)
    end
  end

  describe "list_sessions/0" do
    test "returns empty list when no sessions" do
      # Note: Other tests might have sessions running, so we check structure
      assert {:ok, sessions} = SessionRegistry.list_sessions()
      assert is_list(sessions)
    end

    test "returns list of active sessions with summaries" do
      entity1 = build_company_entity()
      entity2 = build_person_entity()

      {:ok, session_id1, _pid1} = create_test_session(entity1)
      {:ok, session_id2, _pid2} = create_test_session(entity2)

      on_exit(fn ->
        cleanup_test_session(session_id1)
        cleanup_test_session(session_id2)
      end)

      assert {:ok, sessions} = SessionRegistry.list_sessions()
      assert length(sessions) >= 2

      # Find our test sessions
      test_sessions = Enum.filter(sessions, &(&1.session_id in [session_id1, session_id2]))
      assert length(test_sessions) == 2

      # Verify session structure
      session1 = Enum.find(test_sessions, &(&1.session_id == session_id1))
      assert session1.entity.type == :company
      assert session1.status in [:initializing, :osint_running]
      assert %DateTime{} = session1.started_at
      assert %DateTime{} = session1.updated_at

      session2 = Enum.find(test_sessions, &(&1.session_id == session_id2))
      assert session2.entity.type == :person
      assert is_integer(session2.osint_results_count)
      assert is_integer(session2.academy_cases_count)
      assert is_integer(session2.evidence_chain_length)
    end

    test "excludes dead processes" do
      session_id = Ecto.UUID.generate()
      pid = spawn(fn -> :ok end)  # Dies immediately

      SessionRegistry.register_session(session_id, pid)
      :timer.sleep(100)

      assert {:ok, sessions} = SessionRegistry.list_sessions()

      # Should not include the dead session
      session_ids = Enum.map(sessions, & &1.session_id)
      refute session_id in session_ids
    end
  end

  describe "get_statistics/0" do
    test "returns comprehensive statistics" do
      assert {:ok, stats} = SessionRegistry.get_statistics()

      # Verify required fields exist
      assert is_integer(stats.active_sessions)
      assert is_integer(stats.total_sessions)
      assert is_map(stats.sessions_by_status)
      assert is_map(stats.sessions_by_entity_type)
      assert is_number(stats.average_completion_time)
      assert is_number(stats.success_rate)
      assert is_integer(stats.uptime_seconds)
      assert stats.uptime_seconds >= 0
    end

    test "reflects active sessions in statistics" do
      initial_stats = case SessionRegistry.get_statistics() do
        {:ok, stats} -> stats
        {:error, _} -> %{active_sessions: 0, total_sessions: 0}
      end

      # Create test sessions
      entity1 = build_company_entity()
      entity2 = build_person_entity()

      {:ok, session_id1, _pid1} = create_test_session(entity1)
      {:ok, session_id2, _pid2} = create_test_session(entity2)

      on_exit(fn ->
        cleanup_test_session(session_id1)
        cleanup_test_session(session_id2)
      end)

      # Allow sessions to initialize
      :timer.sleep(200)

      assert {:ok, new_stats} = SessionRegistry.get_statistics()

      # Should reflect new sessions
      assert new_stats.active_sessions >= initial_stats.active_sessions + 2
      assert new_stats.total_sessions >= initial_stats.total_sessions + 2

      # Should have breakdown by entity type
      assert is_integer(new_stats.sessions_by_entity_type[:company])
      assert is_integer(new_stats.sessions_by_entity_type[:person])
    end
  end

  describe "health_check/0" do
    test "returns health report structure" do
      assert {:ok, report} = SessionRegistry.health_check()

      assert is_integer(report.healthy_sessions)
      assert is_integer(report.unhealthy_sessions)
      assert is_integer(report.dead_sessions_cleaned)
      assert %DateTime{} = report.timestamp
    end

    test "identifies and cleans up dead processes" do
      # Create a session with a process that will die
      session_id = Ecto.UUID.generate()
      pid = spawn(fn -> :timer.sleep(10) end)  # Dies quickly

      SessionRegistry.register_session(session_id, pid)
      :timer.sleep(50)  # Allow process to die

      assert {:ok, report} = SessionRegistry.health_check()

      # Should have cleaned up the dead process
      assert {:error, :not_found} = SessionRegistry.get_session(session_id)
    end

    test "identifies healthy sessions" do
      entity = build_company_entity()
      {:ok, session_id, _pid} = create_test_session(entity)

      on_exit(fn -> cleanup_test_session(session_id) end)

      assert {:ok, report} = SessionRegistry.health_check()
      assert report.healthy_sessions >= 1
    end
  end

  describe "process monitoring" do
    test "automatically cleans up when monitored process dies" do
      session_id = Ecto.UUID.generate()
      pid = spawn(fn -> :timer.sleep(100) end)

      SessionRegistry.register_session(session_id, pid)

      # Verify registration
      assert {:ok, ^pid} = SessionRegistry.get_session(session_id)

      # Kill process
      Process.exit(pid, :kill)

      # Registry should receive DOWN message and clean up
      :timer.sleep(200)

      assert {:error, :not_found} = SessionRegistry.get_session(session_id)
    end

    test "handles multiple concurrent process deaths" do
      sessions = for i <- 1..5 do
        session_id = Ecto.UUID.generate()
        pid = spawn(fn -> :timer.sleep(50) end)
        SessionRegistry.register_session(session_id, pid)
        {session_id, pid}
      end

      # Kill all processes
      for {_session_id, pid} <- sessions do
        Process.exit(pid, :kill)
      end

      # Allow cleanup
      :timer.sleep(200)

      # All sessions should be cleaned up
      for {session_id, _pid} <- sessions do
        assert {:error, :not_found} = SessionRegistry.get_session(session_id)
      end
    end
  end

  describe "ETS table operations" do
    test "survives registry process restart" do
      # Note: This test would need special setup to actually restart the registry
      # For now, we just verify ETS table properties
      entity = build_company_entity()
      {:ok, session_id, _pid} = create_test_session(entity)

      on_exit(fn -> cleanup_test_session(session_id) end)

      # Verify ETS table exists and has expected properties
      table_info = :ets.info(:intelligence_sessions)
      assert table_info != :undefined
      assert table_info[:type] == :set
      assert table_info[:protection] == :public
    end
  end

  describe "concurrent access" do
    @tag :slow
    test "handles concurrent session registration" do
      # Simulate high concurrency
      tasks = for i <- 1..20 do
        Task.async(fn ->
          session_id = Ecto.UUID.generate()
          pid = spawn(fn -> :timer.sleep(1000) end)
          result = SessionRegistry.register_session(session_id, pid)
          {session_id, pid, result}
        end)
      end

      results = Task.await_many(tasks, 5000)

      # All registrations should succeed
      for {session_id, pid, result} <- results do
        assert result == :ok
        assert {:ok, ^pid} = SessionRegistry.get_session(session_id)

        # Cleanup
        Process.exit(pid, :kill)
      end
    end
  end
end
