defmodule PrismaticMcp.CooperationTest do
  use ExUnit.Case, async: false

  alias PrismaticMcp.Cooperation
  alias PrismaticMcp.Cooperation.{Envelope, Session}

  setup do
    # Cooperation GenServer is already started by the application
    # Just ensure it's running
    :ok
  end

  describe "init_session/1" do
    test "creates a valid cooperation session" do
      config = %{
        orchestrator: "claude-1",
        specialists: ["claude-2", "claude-3"],
        auditor: "claude-4",
        task: "Implement feature X"
      }

      assert {:ok, session} = Cooperation.init_session(config)
      assert session.orchestrator == "claude-1"
      assert session.specialists == ["claude-2", "claude-3"]
      assert session.auditor == "claude-4"
      assert session.task == "Implement feature X"
      assert session.status == :active
    end

    test "requires orchestrator" do
      config = %{
        specialists: ["claude-2"],
        task: "Test task"
      }

      assert {:error, {:missing_required_keys, missing}} = Cooperation.init_session(config)
      assert :orchestrator in missing
    end

    test "requires specialists" do
      config = %{
        orchestrator: "claude-1",
        task: "Test task"
      }

      assert {:error, {:missing_required_keys, missing}} = Cooperation.init_session(config)
      assert :specialists in missing
    end

    test "requires task" do
      config = %{
        orchestrator: "claude-1",
        specialists: ["claude-2"]
      }

      assert {:error, {:missing_required_keys, missing}} = Cooperation.init_session(config)
      assert :task in missing
    end

    test "validates specialists is a list" do
      config = %{
        orchestrator: "claude-1",
        specialists: "claude-2",
        task: "Test task"
      }

      assert {:error, :specialists_must_be_list} = Cooperation.init_session(config)
    end

    test "validates specialists is not empty" do
      config = %{
        orchestrator: "claude-1",
        specialists: [],
        task: "Test task"
      }

      assert {:error, :specialists_cannot_be_empty} = Cooperation.init_session(config)
    end

    test "orchestrator cannot be a specialist" do
      config = %{
        orchestrator: "claude-1",
        specialists: ["claude-1", "claude-2"],
        task: "Test task"
      }

      assert {:error, :orchestrator_cannot_be_specialist} = Cooperation.init_session(config)
    end

    test "auditor cannot be orchestrator" do
      config = %{
        orchestrator: "claude-1",
        specialists: ["claude-2"],
        auditor: "claude-1",
        task: "Test task"
      }

      assert {:error, :auditor_cannot_be_orchestrator} = Cooperation.init_session(config)
    end

    test "auditor cannot be a specialist" do
      config = %{
        orchestrator: "claude-1",
        specialists: ["claude-2"],
        auditor: "claude-2",
        task: "Test task"
      }

      assert {:error, :auditor_cannot_be_specialist} = Cooperation.init_session(config)
    end
  end

  describe "send_envelope/3 and receive_envelope/3" do
    setup do
      config = %{
        orchestrator: "claude-1",
        specialists: ["claude-2", "claude-3"],
        task: "Test cooperation"
      }

      {:ok, session} = Cooperation.init_session(config)
      {:ok, session: session}
    end

    test "orchestrator can send goal envelope to specialist", %{session: session} do
      envelope_data = %{
        from: "claude-1",
        to: "claude-2",
        payload: %{
          objective: "Implement user registration",
          constraints: ["zero warnings", "full test coverage"]
        }
      }

      assert {:ok, _envelope_id} = Cooperation.send_envelope(session.id, :goal, envelope_data)
    end

    test "turn passes automatically after sending envelope", %{session: session} do
      envelope_data = %{
        from: "claude-1",
        to: "claude-2",
        payload: %{objective: "Test objective"}
      }

      assert {:ok, _} = Cooperation.send_envelope(session.id, :goal, envelope_data)

      # Turn should now belong to claude-2
      assert {:ok, "claude-2"} = Cooperation.whose_turn(session.id)
    end

    test "cannot send envelope without having the turn", %{session: session} do
      envelope_data = %{
        from: "claude-2",
        to: "claude-1",
        payload: %{objective: "Test"}
      }

      # claude-1 has initial turn, not claude-2
      assert {:error, :not_your_turn} =
               Cooperation.send_envelope(session.id, :goal, envelope_data)
    end

    test "specialist can receive goal envelope", %{session: session} do
      envelope_data = %{
        from: "claude-1",
        to: "claude-2",
        payload: %{objective: "Test objective"}
      }

      assert {:ok, _} = Cooperation.send_envelope(session.id, :goal, envelope_data)
      assert {:ok, envelope} = Cooperation.receive_envelope(session.id, "claude-2", :goal)
      assert envelope.type == :goal
      assert envelope.to == "claude-2"
      assert envelope.status == :received
    end

    test "cannot receive envelope for wrong agent", %{session: session} do
      envelope_data = %{
        from: "claude-1",
        to: "claude-2",
        payload: %{objective: "Test objective"}
      }

      assert {:ok, _} = Cooperation.send_envelope(session.id, :goal, envelope_data)
      assert {:error, :no_messages} = Cooperation.receive_envelope(session.id, "claude-3", :goal)
    end
  end

  describe "complete_session/2" do
    setup do
      config = %{
        orchestrator: "claude-1",
        specialists: ["claude-2"],
        task: "Test task"
      }

      {:ok, session} = Cooperation.init_session(config)
      {:ok, session: session}
    end

    test "marks session as completed", %{session: session} do
      result = %{
        status: :success,
        artifacts: ["lib/feature.ex"],
        metrics: %{warnings: 0, tests_passed: 15}
      }

      assert :ok = Cooperation.complete_session(session.id, result)
      assert {:ok, completed_session} = Cooperation.get_session(session.id)
      assert completed_session.status == :completed
      assert completed_session.result == result
    end
  end

  describe "list_sessions/0" do
    test "returns active sessions only" do
      # Create first session
      config1 = %{
        orchestrator: "claude-1",
        specialists: ["claude-2"],
        task: "Task 1"
      }

      {:ok, session1} = Cooperation.init_session(config1)

      # Create second session
      config2 = %{
        orchestrator: "claude-3",
        specialists: ["claude-4"],
        task: "Task 2"
      }

      {:ok, session2} = Cooperation.init_session(config2)

      # Complete first session
      Cooperation.complete_session(session1.id, %{status: :success})

      # List sessions should only return session2
      sessions = Cooperation.list_sessions()
      assert length(sessions) == 1
      assert hd(sessions).id == session2.id
    end
  end

  describe "turn management" do
    setup do
      config = %{
        orchestrator: "claude-1",
        specialists: ["claude-2", "claude-3"],
        task: "Test turn management"
      }

      {:ok, session} = Cooperation.init_session(config)
      {:ok, session: session}
    end

    test "orchestrator has initial turn", %{session: session} do
      assert {:ok, "claude-1"} = Cooperation.whose_turn(session.id)
    end

    test "turn can be manually passed", %{session: session} do
      assert :ok = Cooperation.pass_turn(session.id, "claude-1", "claude-2")
      assert {:ok, "claude-2"} = Cooperation.whose_turn(session.id)
    end

    test "cannot pass turn without having it", %{session: session} do
      assert {:error, :not_your_turn} = Cooperation.pass_turn(session.id, "claude-2", "claude-3")
    end
  end
end
