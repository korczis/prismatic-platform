defmodule PrismaticDd.SessionTest do
  use ExUnit.Case

  alias PrismaticDd.Session

  setup do
    ensure_repo_checkout()
    :ok
  end

  defp ensure_repo_checkout do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Prismatic.Repo)
  rescue
    RuntimeError -> :unavailable
  end

  @test_target %{
    type: :company,
    query: "12345678",
    identifiers: %{"ico" => "12345678"},
    display_name: "Company ICO 12345678"
  }

  describe "start_link/1" do
    test "starts a session with a target" do
      session_id = Ecto.UUID.generate()

      assert {:ok, pid} =
               Session.start_link(
                 target: @test_target,
                 id: session_id,
                 name: {:global, {:test_session, session_id}}
               )

      assert is_pid(pid)
      assert Process.alive?(pid)

      GenServer.stop(pid)
    end

    test "session starts in :created status" do
      session_id = Ecto.UUID.generate()

      {:ok, pid} =
        Session.start_link(
          target: @test_target,
          id: session_id,
          name: {:global, {:test_session_status, session_id}}
        )

      state = Session.get_state(pid)
      assert state.status == :created
      assert state.id == session_id
      assert state.target == @test_target
      assert state.findings == []

      GenServer.stop(pid)
    end

    test "auto-assigns sources based on target type" do
      session_id = Ecto.UUID.generate()

      {:ok, pid} =
        Session.start_link(
          target: @test_target,
          id: session_id,
          name: {:global, {:test_session_sources, session_id}}
        )

      state = Session.get_state(pid)
      assert length(state.sources) > 0
      assert Enum.all?(state.sources, &is_atom/1)

      GenServer.stop(pid)
    end

    test "custom sources override auto-detection" do
      session_id = Ecto.UUID.generate()

      custom_sources = [PrismaticOsintSources.Adapters.Czech.Ares]

      {:ok, pid} =
        Session.start_link(
          target: @test_target,
          id: session_id,
          sources: custom_sources,
          name: {:global, {:test_session_custom, session_id}}
        )

      state = Session.get_state(pid)
      assert state.sources == custom_sources

      GenServer.stop(pid)
    end

    test "initializes source_progress for all sources" do
      session_id = Ecto.UUID.generate()
      sources = [ModA, ModB, ModC]

      {:ok, pid} =
        Session.start_link(
          target: @test_target,
          id: session_id,
          sources: sources,
          name: {:global, {:test_session_progress, session_id}}
        )

      state = Session.get_state(pid)
      assert state.source_progress == %{ModA => :pending, ModB => :pending, ModC => :pending}

      GenServer.stop(pid)
    end

    test "sets entity_id from options" do
      session_id = Ecto.UUID.generate()

      {:ok, pid} =
        Session.start_link(
          target: @test_target,
          id: session_id,
          sources: [],
          entity_id: "entity-123",
          name: {:global, {:test_session_entity, session_id}}
        )

      state = Session.get_state(pid)
      assert state.entity_id == "entity-123"

      GenServer.stop(pid)
    end

    test "sets case_id from options" do
      session_id = Ecto.UUID.generate()

      {:ok, pid} =
        Session.start_link(
          target: @test_target,
          id: session_id,
          sources: [],
          case_id: "case-456",
          name: {:global, {:test_session_case, session_id}}
        )

      state = Session.get_state(pid)
      assert state.case_id == "case-456"

      GenServer.stop(pid)
    end

    test "sets create_case and case_name from options" do
      session_id = Ecto.UUID.generate()

      {:ok, pid} =
        Session.start_link(
          target: @test_target,
          id: session_id,
          sources: [],
          create_case: true,
          case_name: "My Investigation",
          name: {:global, {:test_session_create_case, session_id}}
        )

      state = Session.get_state(pid)
      assert state.create_case == true
      assert state.case_name == "My Investigation"

      GenServer.stop(pid)
    end

    test "initializes timestamps correctly" do
      session_id = Ecto.UUID.generate()

      {:ok, pid} =
        Session.start_link(
          target: @test_target,
          id: session_id,
          sources: [],
          name: {:global, {:test_session_timestamps, session_id}}
        )

      state = Session.get_state(pid)
      assert %DateTime{} = state.created_at
      assert state.started_at == nil
      assert state.completed_at == nil
      assert state.error == nil

      GenServer.stop(pid)
    end
  end

  describe "session_id/1" do
    test "returns the session ID" do
      session_id = Ecto.UUID.generate()

      {:ok, pid} =
        Session.start_link(
          target: @test_target,
          id: session_id,
          name: {:global, {:test_session_id, session_id}}
        )

      assert Session.session_id(pid) == session_id

      GenServer.stop(pid)
    end
  end

  describe "run/1" do
    test "returns error when already running" do
      session_id = Ecto.UUID.generate()

      {:ok, pid} =
        Session.start_link(
          target: @test_target,
          id: session_id,
          sources: [],
          name: {:global, {:test_session_run, session_id}}
        )

      # Force status to running
      :sys.replace_state(pid, fn state -> %{state | status: :running} end)

      assert {:error, :already_running} = Session.run(pid)

      GenServer.stop(pid)
    end

    test "returns error when already completed" do
      session_id = Ecto.UUID.generate()

      {:ok, pid} =
        Session.start_link(
          target: @test_target,
          id: session_id,
          sources: [],
          name: {:global, {:test_session_completed, session_id}}
        )

      :sys.replace_state(pid, fn state -> %{state | status: :completed} end)

      assert {:error, :already_completed} = Session.run(pid)

      GenServer.stop(pid)
    end

    test "transitions to running state when run is called" do
      session_id = Ecto.UUID.generate()

      {:ok, pid} =
        Session.start_link(
          target: @test_target,
          id: session_id,
          sources: [],
          name: {:global, {:test_session_run_state, session_id}}
        )

      assert :ok = Session.run(pid)

      # With no sources, session should complete immediately
      Process.sleep(100)
      state = Session.get_state(pid)

      # Either running or completed (no sources -> completes quickly)
      assert state.status in [:running, :completed]
      assert state.started_at != nil

      GenServer.stop(pid)
    end
  end

  describe "handle_info callbacks" do
    test "source_started updates source progress to :running" do
      session_id = Ecto.UUID.generate()

      {:ok, pid} =
        Session.start_link(
          target: @test_target,
          id: session_id,
          sources: [FakeModule],
          name: {:global, {:test_session_source_started, session_id}}
        )

      # Send source_started message directly
      send(pid, {:source_started, FakeModule})
      Process.sleep(50)

      state = Session.get_state(pid)
      assert state.source_progress[FakeModule] == :running
      GenServer.stop(pid)
    end

    test "source_result with ok updates progress and accumulates findings" do
      session_id = Ecto.UUID.generate()

      {:ok, pid} =
        Session.start_link(
          target: @test_target,
          id: session_id,
          sources: [FakeModule],
          name: {:global, {:test_session_source_ok, session_id}}
        )

      # Force to running state first
      :sys.replace_state(pid, fn state ->
        %{state | status: :running, started_at: DateTime.utc_now() |> DateTime.truncate(:second)}
      end)

      finding = %{title: "Test finding", risk_level: :low, category: :legal, confidence: 0.8}

      send(pid, {:source_result, FakeModule, {:ok, %{findings: [finding]}}})
      Process.sleep(100)

      state = Session.get_state(pid)
      assert state.source_progress[FakeModule] == :done
      assert length(state.findings) == 1
      # With one source completing, session should be completed
      assert state.status == :completed

      GenServer.stop(pid)
    end

    test "source_result with error marks source as failed" do
      session_id = Ecto.UUID.generate()

      {:ok, pid} =
        Session.start_link(
          target: @test_target,
          id: session_id,
          sources: [FakeModule],
          name: {:global, {:test_session_source_error, session_id}}
        )

      :sys.replace_state(pid, fn state ->
        %{state | status: :running, started_at: DateTime.utc_now() |> DateTime.truncate(:second)}
      end)

      send(pid, {:source_result, FakeModule, {:error, :timeout}})
      Process.sleep(100)

      state = Session.get_state(pid)
      assert state.source_progress[FakeModule] == {:error, :timeout}
      # With all sources failed, status should be :failed
      assert state.status == :failed

      GenServer.stop(pid)
    end

    test "multiple sources completing leads to completion" do
      session_id = Ecto.UUID.generate()

      {:ok, pid} =
        Session.start_link(
          target: @test_target,
          id: session_id,
          sources: [ModA, ModB],
          name: {:global, {:test_session_multi_source, session_id}}
        )

      :sys.replace_state(pid, fn state ->
        %{state | status: :running, started_at: DateTime.utc_now() |> DateTime.truncate(:second)}
      end)

      # ModA succeeds
      send(pid, {:source_result, ModA, {:ok, %{findings: [%{title: "A finding", risk_level: :low}]}}})
      Process.sleep(50)

      state = Session.get_state(pid)
      assert state.source_progress[ModA] == :done
      # ModB still pending, so session not yet complete
      assert state.status == :running

      # ModB fails
      send(pid, {:source_result, ModB, {:error, :connection_refused}})
      Process.sleep(100)

      state = Session.get_state(pid)
      assert state.source_progress[ModB] == {:error, :connection_refused}
      # All sources done (one ok, one error) -> completed (because at least one succeeded)
      assert state.status == :completed
      assert state.completed_at != nil
      assert length(state.findings) == 1

      GenServer.stop(pid)
    end

    test "all sources failing sets status to :failed" do
      session_id = Ecto.UUID.generate()

      {:ok, pid} =
        Session.start_link(
          target: @test_target,
          id: session_id,
          sources: [ModA, ModB],
          name: {:global, {:test_session_all_fail, session_id}}
        )

      :sys.replace_state(pid, fn state ->
        %{state | status: :running, started_at: DateTime.utc_now() |> DateTime.truncate(:second)}
      end)

      send(pid, {:source_result, ModA, {:error, :timeout}})
      Process.sleep(50)
      send(pid, {:source_result, ModB, {:error, :connection_refused}})
      Process.sleep(100)

      state = Session.get_state(pid)
      assert state.status == :failed
      assert state.findings == []

      GenServer.stop(pid)
    end

    test "handles unexpected messages without crashing" do
      session_id = Ecto.UUID.generate()

      {:ok, pid} =
        Session.start_link(
          target: @test_target,
          id: session_id,
          sources: [],
          name: {:global, {:test_session_unexpected, session_id}}
        )

      send(pid, :unexpected_message)
      send(pid, {:unknown, :data})
      Process.sleep(50)

      assert Process.alive?(pid)

      GenServer.stop(pid)
    end
  end

  describe "topic/1" do
    test "returns correct PubSub topic" do
      assert Session.topic("abc-123") == "dd:session:abc-123"
    end

    test "handles UUID format" do
      uuid = Ecto.UUID.generate()
      assert Session.topic(uuid) == "dd:session:#{uuid}"
    end
  end

  describe "via_tuple/1" do
    test "returns Registry via tuple" do
      assert {:via, Registry, {PrismaticDd.SessionRegistry, "test-id"}} =
               Session.via_tuple("test-id")
    end
  end

  describe "lookup/1" do
    test "returns not_found for non-existent session" do
      assert {:error, :not_found} = Session.lookup("non-existent-#{Ecto.UUID.generate()}")
    end

    test "finds session by ID via Registry" do
      session_id = Ecto.UUID.generate()

      {:ok, pid} =
        Session.start_link(
          target: @test_target,
          id: session_id,
          sources: []
        )

      assert {:ok, ^pid} = Session.lookup(session_id)

      GenServer.stop(pid)
    end
  end
end
