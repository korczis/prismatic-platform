defmodule PrismaticDd.SessionTest do
  use ExUnit.Case

  alias PrismaticDd.Session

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

      # Clean up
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
      # Company should have ARES, etc.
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
  end

  describe "topic/1" do
    test "returns correct PubSub topic" do
      assert Session.topic("abc-123") == "dd:session:abc-123"
    end
  end

  describe "via_tuple/1" do
    test "returns Registry via tuple" do
      assert {:via, Registry, {PrismaticDd.SessionRegistry, "test-id"}} =
               Session.via_tuple("test-id")
    end
  end
end
