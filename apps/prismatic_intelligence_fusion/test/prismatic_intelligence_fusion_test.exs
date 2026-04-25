defmodule PrismaticIntelligenceFusionTest do
  use PrismaticIntelligenceFusion.TestCase

  describe "start_session/1" do
    test "starts session for valid company entity" do
      entity = build_company_entity(identifier: "Test Company Ltd.")

      assert {:ok, session_id} = PrismaticIntelligenceFusion.start_session(entity)
      assert is_binary(session_id)
      assert String.contains?(session_id, "-")

      # Verify session is registered and accessible
      assert {:ok, state} = PrismaticIntelligenceFusion.get_session_state(session_id)
      assert state.entity == entity
      assert state.status == :initializing

      cleanup_test_session(session_id)
    end

    test "starts session for valid person entity" do
      entity = build_person_entity(identifier: "John Smith")

      assert {:ok, session_id} = PrismaticIntelligenceFusion.start_session(entity)

      assert {:ok, state} = PrismaticIntelligenceFusion.get_session_state(session_id)
      assert state.entity.type == :person
      assert state.entity.identifier == "John Smith"

      cleanup_test_session(session_id)
    end

    test "starts session for valid domain entity" do
      entity = build_domain_entity(identifier: "example.com")

      assert {:ok, session_id} = PrismaticIntelligenceFusion.start_session(entity)

      assert {:ok, state} = PrismaticIntelligenceFusion.get_session_state(session_id)
      assert state.entity.type == :domain
      assert state.entity.identifier == "example.com"

      cleanup_test_session(session_id)
    end

    test "rejects invalid entity type" do
      entity = %{type: :invalid_type, identifier: "test"}

      assert {:error, error} = PrismaticIntelligenceFusion.start_session(entity)
      assert error =~ "Invalid entity type"
    end

    test "rejects empty identifier" do
      entity = %{type: :company, identifier: ""}

      assert {:error, error} = PrismaticIntelligenceFusion.start_session(entity)
      assert error =~ "non-empty string"
    end

    test "rejects missing required fields" do
      assert {:error, error} = PrismaticIntelligenceFusion.start_session(%{type: :company})
      assert error =~ "must contain :type and :identifier"

      assert {:error, error} = PrismaticIntelligenceFusion.start_session(%{identifier: "test"})
      assert error =~ "must contain :type and :identifier"
    end
  end

  describe "get_session_state/1" do
    setup do
      entity = build_company_entity()
      {:ok, session_id, _pid} = create_test_session(entity)

      on_exit(fn -> cleanup_test_session(session_id) end)

      %{session_id: session_id, entity: entity}
    end

    test "returns session state for valid session", %{session_id: session_id, entity: entity} do
      assert {:ok, state} = PrismaticIntelligenceFusion.get_session_state(session_id)

      assert state.session_id == session_id
      assert state.entity == entity
      assert state.status in [:initializing, :osint_running]  # May auto-advance
      assert %DateTime{} = state.started_at
      assert %DateTime{} = state.updated_at
      assert is_map(state.osint_results)
      assert is_list(state.evidence_chain)
    end

    test "returns error for non-existent session" do
      fake_id = Ecto.UUID.generate()

      assert {:error, :not_found} = PrismaticIntelligenceFusion.get_session_state(fake_id)
    end
  end

  describe "trigger_next_phase/1" do
    setup do
      entity = build_company_entity()
      {:ok, session_id, _pid} = create_test_session(entity)

      on_exit(fn -> cleanup_test_session(session_id) end)

      %{session_id: session_id, entity: entity}
    end

    test "advances session from initializing to osint_running", %{session_id: session_id} do
      # Wait for session to be in initializing state
      assert {:ok, initial_state} = wait_for_session_status(session_id, :initializing, 2000)
      assert initial_state.status == :initializing

      # Trigger next phase
      assert {:ok, new_state} = PrismaticIntelligenceFusion.trigger_next_phase(session_id)
      assert new_state.status == :osint_running
      assert new_state.updated_at != initial_state.updated_at
    end

    test "returns error for non-existent session" do
      fake_id = Ecto.UUID.generate()

      assert {:error, :not_found} = PrismaticIntelligenceFusion.trigger_next_phase(fake_id)
    end
  end

  describe "list_sessions/0" do
    test "returns empty list when no sessions exist" do
      assert {:ok, sessions} = PrismaticIntelligenceFusion.list_sessions()
      assert is_list(sessions)
    end

    test "returns list of active sessions" do
      entity1 = build_company_entity(identifier: "Company 1")
      entity2 = build_person_entity(identifier: "Person 1")

      {:ok, session_id1, _pid1} = create_test_session(entity1)
      {:ok, session_id2, _pid2} = create_test_session(entity2)

      on_exit(fn ->
        cleanup_test_session(session_id1)
        cleanup_test_session(session_id2)
      end)

      assert {:ok, sessions} = PrismaticIntelligenceFusion.list_sessions()
      assert length(sessions) >= 2

      session_ids = Enum.map(sessions, & &1.session_id)
      assert session_id1 in session_ids
      assert session_id2 in session_ids

      # Verify session structure
      session1 = Enum.find(sessions, &(&1.session_id == session_id1))
      assert session1.entity.identifier == "Company 1"
      assert session1.entity.type == :company
      assert session1.status in [:initializing, :osint_running]
    end
  end

  describe "stop_session/1" do
    test "stops active session successfully" do
      entity = build_company_entity()
      {:ok, session_id, _pid} = create_test_session(entity)

      # Verify session exists
      assert {:ok, _state} = PrismaticIntelligenceFusion.get_session_state(session_id)

      # Stop session
      assert :ok = PrismaticIntelligenceFusion.stop_session(session_id)

      # Verify session no longer exists
      assert {:error, :not_found} = PrismaticIntelligenceFusion.get_session_state(session_id)
    end

    test "returns error for non-existent session" do
      fake_id = Ecto.UUID.generate()

      assert {:error, :not_found} = PrismaticIntelligenceFusion.stop_session(fake_id)
    end
  end

  describe "get_statistics/0" do
    test "returns statistics with expected structure" do
      assert {:ok, stats} = PrismaticIntelligenceFusion.get_statistics()

      assert is_integer(stats.active_sessions)
      assert is_integer(stats.total_sessions)
      assert is_map(stats.sessions_by_status)
      assert is_map(stats.sessions_by_entity_type)
      assert is_number(stats.average_completion_time)
      assert is_number(stats.success_rate)
      assert is_integer(stats.uptime_seconds)
    end

    test "includes active sessions in statistics" do
      entity1 = build_company_entity()
      entity2 = build_person_entity()

      {:ok, session_id1, _pid1} = create_test_session(entity1)
      {:ok, session_id2, _pid2} = create_test_session(entity2)

      on_exit(fn ->
        cleanup_test_session(session_id1)
        cleanup_test_session(session_id2)
      end)

      assert {:ok, stats} = PrismaticIntelligenceFusion.get_statistics()
      assert stats.active_sessions >= 2
      assert stats.sessions_by_entity_type[:company] >= 1
      assert stats.sessions_by_entity_type[:person] >= 1
    end
  end

  describe "session workflow integration" do
    @tag :integration
    test "complete session workflow from start to finish" do
      entity = build_company_entity(identifier: "Integration Test Corp")

      # Start session
      assert {:ok, session_id} = PrismaticIntelligenceFusion.start_session(entity)

      # Subscribe to session events
      subscribe_to_fusion_events(session_id)

      # Wait for initialization
      assert {:ok, state} = wait_for_session_status(session_id, :initializing, 3000)
      assert state.status == :initializing

      # Should auto-advance to OSINT
      assert {:ok, osint_state} = wait_for_session_status(session_id, :osint_running, 3000)
      assert osint_state.status == :osint_running
      assert length(osint_state.evidence_chain) > length(state.evidence_chain)

      # Simulate OSINT completion
      simulate_osint_completion("run-1", %{findings: ["test finding"]}, session_id: session_id)
      simulate_osint_completion("run-2", %{findings: ["test finding 2"]}, session_id: session_id)

      # Should advance to DD processing
      assert {:ok, dd_state} = wait_for_session_status(session_id, :dd_processing, 3000)
      assert dd_state.status == :dd_processing

      # Should advance to Academy generation
      assert {:ok, academy_state} = wait_for_session_status(session_id, :academy_generating, 3000)
      assert academy_state.status == :academy_generating

      # Should complete
      assert {:ok, final_state} = wait_for_session_status(session_id, :complete, 3000)
      assert final_state.status == :complete
      assert is_binary(final_state.dd_entity_id)
      assert length(final_state.academy_cases) >= 2

      # Verify events were published
      assert_receive {:session_completed, ^session_id, _final_state}, 1000

      cleanup_test_session(session_id)
    end
  end
end
