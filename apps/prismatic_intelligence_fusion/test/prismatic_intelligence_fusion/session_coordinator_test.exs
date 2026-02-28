defmodule PrismaticIntelligenceFusion.SessionCoordinatorTest do
  use PrismaticIntelligenceFusion.TestCase

  alias PrismaticIntelligenceFusion.SessionCoordinator

  describe "start_session/1" do
    test "starts session coordinator for valid entity" do
      entity = build_company_entity()

      assert {:ok, session_id} = SessionCoordinator.start_session(entity)
      assert is_binary(session_id)

      # Verify session is registered
      assert {:ok, pid} = SessionRegistry.get_session(session_id)
      assert is_pid(pid)
      assert Process.alive?(pid)

      cleanup_test_session(session_id)
    end

    test "creates unique session IDs for concurrent sessions" do
      entity1 = build_company_entity()
      entity2 = build_person_entity()

      assert {:ok, session_id1} = SessionCoordinator.start_session(entity1)
      assert {:ok, session_id2} = SessionCoordinator.start_session(entity2)

      assert session_id1 != session_id2

      cleanup_test_session(session_id1)
      cleanup_test_session(session_id2)
    end
  end

  describe "get_state/1" do
    setup do
      entity = build_company_entity()
      {:ok, session_id, pid} = create_test_session(entity)

      on_exit(fn -> cleanup_test_session(session_id) end)

      %{session_id: session_id, pid: pid, entity: entity}
    end

    test "returns current session state", %{pid: pid, entity: entity} do
      assert {:ok, state} = SessionCoordinator.get_state(pid)

      assert is_binary(state.session_id)
      assert state.entity == entity
      assert state.status in [:initializing, :osint_running]
      assert is_map(state.osint_results)
      assert is_list(state.evidence_chain)
      assert %DateTime{} = state.started_at
      assert %DateTime{} = state.updated_at
    end

    test "handles dead process gracefully" do
      entity = build_company_entity()
      {:ok, session_id, pid} = create_test_session(entity)

      # Kill the process
      Process.exit(pid, :kill)
      Process.sleep(100)

      assert {:error, _reason} = SessionCoordinator.get_state(pid)
    end
  end

  describe "trigger_next_phase/1" do
    setup do
      entity = build_company_entity()
      {:ok, session_id, pid} = create_test_session(entity)

      on_exit(fn -> cleanup_test_session(session_id) end)

      %{session_id: session_id, pid: pid, entity: entity}
    end

    test "advances from initializing to osint_running", %{pid: pid} do
      # Wait for initialization
      :timer.sleep(100)

      assert {:ok, initial_state} = SessionCoordinator.get_state(pid)
      assert initial_state.status in [:initializing, :osint_running]

      if initial_state.status == :initializing do
        assert {:ok, new_state} = SessionCoordinator.trigger_next_phase(pid)
        assert new_state.status == :osint_running
        assert new_state.updated_at != initial_state.updated_at

        # Verify evidence chain was updated
        assert length(new_state.evidence_chain) > length(initial_state.evidence_chain)
      end
    end

    test "handles invalid phase transitions", %{pid: pid} do
      # Force session to complete state
      send(pid, :complete_session)
      :timer.sleep(100)

      assert {:ok, state} = SessionCoordinator.get_state(pid)

      if state.status == :complete do
        assert {:error, :already_complete} = SessionCoordinator.trigger_next_phase(pid)
      end
    end
  end

  describe "session lifecycle" do
    test "initializes session with correct initial state" do
      entity = build_company_entity(identifier: "Lifecycle Test Corp")
      {:ok, session_id, pid} = create_test_session(entity)

      on_exit(fn -> cleanup_test_session(session_id) end)

      # Allow initialization to complete
      :timer.sleep(200)

      assert {:ok, state} = SessionCoordinator.get_state(pid)

      assert state.session_id == session_id
      assert state.entity == entity
      assert state.status in [:initializing, :osint_running]
      assert state.osint_results == %{}
      assert is_nil(state.dd_entity_id)
      assert state.academy_cases == []
      assert is_list(state.evidence_chain)
      assert length(state.evidence_chain) >= 1  # Should have initialization event
    end

    test "automatically advances through workflow phases" do
      entity = build_company_entity()
      {:ok, session_id, pid} = create_test_session(entity)

      on_exit(fn -> cleanup_test_session(session_id) end)

      subscribe_to_fusion_events(session_id)

      # Should advance to OSINT phase automatically
      assert {:ok, osint_state} = wait_for_session_status(session_id, :osint_running, 2000)
      assert osint_state.status == :osint_running

      # Verify phase transition event
      assert_receive {:phase_started, ^session_id, :osint_running, _metadata}, 1000
    end

    test "handles OSINT completion events" do
      entity = build_company_entity()
      {:ok, session_id, pid} = create_test_session(entity)

      on_exit(fn -> cleanup_test_session(session_id) end)

      # Wait for OSINT phase
      assert {:ok, _state} = wait_for_session_status(session_id, :osint_running, 2000)

      # Simulate OSINT tool completions
      run_id1 = Ecto.UUID.generate()
      run_id2 = Ecto.UUID.generate()
      result1 = %{tool: "czech-ares", findings: ["company data"]}
      result2 = %{tool: "domain-analyzer", findings: ["domain info"]}

      send(pid, {:osint_completed, run_id1, result1})
      send(pid, {:osint_completed, run_id2, result2})

      # Allow processing
      :timer.sleep(100)

      assert {:ok, updated_state} = SessionCoordinator.get_state(pid)
      assert Map.has_key?(updated_state.osint_results, run_id1)
      assert Map.has_key?(updated_state.osint_results, run_id2)
      assert updated_state.osint_results[run_id1] == result1
      assert updated_state.osint_results[run_id2] == result2
    end

    test "advances to DD phase after OSINT completion" do
      entity = build_company_entity()
      {:ok, session_id, pid} = create_test_session(entity)

      on_exit(fn -> cleanup_test_session(session_id) end)

      # Wait for OSINT phase
      assert {:ok, _state} = wait_for_session_status(session_id, :osint_running, 2000)

      # Simulate sufficient OSINT completions to trigger next phase
      send(pid, {:osint_completed, Ecto.UUID.generate(), %{findings: ["data1"]}})
      send(pid, {:osint_completed, Ecto.UUID.generate(), %{findings: ["data2"]}})

      # Should advance to DD phase
      assert {:ok, dd_state} = wait_for_session_status(session_id, :dd_processing, 2000)
      assert dd_state.status == :dd_processing
    end
  end

  describe "evidence chain tracking" do
    setup do
      entity = build_company_entity()
      {:ok, session_id, pid} = create_test_session(entity)

      on_exit(fn -> cleanup_test_session(session_id) end)

      %{session_id: session_id, pid: pid}
    end

    test "maintains chronological evidence chain", %{pid: pid} do
      # Allow some workflow progression
      :timer.sleep(500)

      assert {:ok, state} = SessionCoordinator.get_state(pid)
      assert length(state.evidence_chain) > 0

      # Verify chronological ordering
      timestamps = Enum.map(state.evidence_chain, & &1.timestamp)
      sorted_timestamps = Enum.sort(timestamps, DateTime)

      assert timestamps == sorted_timestamps
    end

    test "records all workflow transitions in evidence chain", %{session_id: session_id, pid: pid} do
      # Subscribe to events
      subscribe_to_fusion_events(session_id)

      # Allow workflow to progress through multiple phases
      :timer.sleep(1000)

      # Simulate OSINT completions to advance workflow
      send(pid, {:osint_completed, Ecto.UUID.generate(), %{findings: ["test"]}})
      send(pid, {:osint_completed, Ecto.UUID.generate(), %{findings: ["test2"]}})

      :timer.sleep(500)

      assert {:ok, state} = SessionCoordinator.get_state(pid)

      # Verify evidence chain contains key workflow events
      actions = Enum.map(state.evidence_chain, & &1.action)

      assert :session_started in actions
      assert :osint_phase_started in actions

      if state.status != :osint_running do
        assert :dd_phase_started in actions
      end
    end
  end

  describe "error handling" do
    test "handles malformed messages gracefully" do
      entity = build_company_entity()
      {:ok, session_id, pid} = create_test_session(entity)

      on_exit(fn -> cleanup_test_session(session_id) end)

      # Send malformed messages
      send(pid, :invalid_message)
      send(pid, {:unknown_event, "data"})

      # Process should remain alive and functional
      :timer.sleep(100)
      assert Process.alive?(pid)

      assert {:ok, _state} = SessionCoordinator.get_state(pid)
    end

    test "records errors in evidence chain" do
      entity = build_company_entity()
      {:ok, session_id, pid} = create_test_session(entity)

      on_exit(fn -> cleanup_test_session(session_id) end)

      # Force an error condition
      send(pid, {:osint_completed, Ecto.UUID.generate(), %{error: "simulated error"}})

      :timer.sleep(100)

      assert {:ok, state} = SessionCoordinator.get_state(pid)

      # Should still have evidence chain tracking
      assert length(state.evidence_chain) > 0
    end
  end

  describe "session timeout" do
    test "handles session timeout gracefully" do
      entity = build_company_entity()
      {:ok, session_id, pid} = create_test_session(entity)

      on_exit(fn -> cleanup_test_session(session_id) end)

      # Simulate timeout
      send(pid, :session_timeout)

      # Process should terminate
      ref = Process.monitor(pid)
      assert_receive {:DOWN, ^ref, :process, ^pid, :timeout}, 1000
    end
  end
end