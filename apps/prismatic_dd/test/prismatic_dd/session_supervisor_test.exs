defmodule PrismaticDd.SessionSupervisorTest do
  use ExUnit.Case

  alias PrismaticDd.{Session, SessionSupervisor}

  @test_target %{
    type: :company,
    query: "99887766",
    identifiers: %{"ico" => "99887766"},
    display_name: "Company ICO 99887766"
  }

  describe "start_session/1" do
    test "starts a session and returns pid and session_id" do
      assert {:ok, pid, session_id} =
               SessionSupervisor.start_session(
                 target: @test_target,
                 sources: []
               )

      assert is_pid(pid)
      assert is_binary(session_id)
      assert Process.alive?(pid)

      # Clean up
      SessionSupervisor.stop_session(session_id)
    end

    test "session is discoverable via Registry" do
      {:ok, _pid, session_id} =
        SessionSupervisor.start_session(
          target: @test_target,
          sources: []
        )

      assert {:ok, pid} = Session.lookup(session_id)
      assert is_pid(pid)

      SessionSupervisor.stop_session(session_id)
    end

    test "custom session ID is used" do
      custom_id = "custom-#{Ecto.UUID.generate()}"

      {:ok, _pid, returned_id} =
        SessionSupervisor.start_session(
          target: @test_target,
          sources: [],
          id: custom_id
        )

      assert returned_id == custom_id

      SessionSupervisor.stop_session(custom_id)
    end
  end

  describe "stop_session/1" do
    test "stops a running session" do
      {:ok, pid, session_id} =
        SessionSupervisor.start_session(
          target: @test_target,
          sources: []
        )

      assert Process.alive?(pid)
      assert :ok = SessionSupervisor.stop_session(session_id)

      # Give a moment for cleanup
      :timer.sleep(10)
      refute Process.alive?(pid)
    end

    test "returns error for unknown session" do
      assert {:error, :not_found} = SessionSupervisor.stop_session("nonexistent")
    end
  end

  describe "active_sessions/0" do
    test "lists active sessions" do
      {:ok, _pid1, id1} =
        SessionSupervisor.start_session(target: @test_target, sources: [])

      {:ok, _pid2, id2} =
        SessionSupervisor.start_session(target: @test_target, sources: [])

      active = SessionSupervisor.active_sessions()
      assert id1 in active
      assert id2 in active

      SessionSupervisor.stop_session(id1)
      SessionSupervisor.stop_session(id2)
    end
  end

  describe "active_count/0" do
    test "returns count of active sessions" do
      initial_count = SessionSupervisor.active_count()

      {:ok, _pid, session_id} =
        SessionSupervisor.start_session(target: @test_target, sources: [])

      assert SessionSupervisor.active_count() == initial_count + 1

      SessionSupervisor.stop_session(session_id)
      :timer.sleep(10)

      assert SessionSupervisor.active_count() == initial_count
    end
  end
end
