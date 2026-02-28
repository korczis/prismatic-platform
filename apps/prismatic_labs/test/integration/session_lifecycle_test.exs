defmodule PrismaticLabs.SessionLifecycleTest do
  use ExUnit.Case, async: false

  alias PrismaticLabs
  alias PrismaticLabs.TestHelpers
  alias PrismaticWeb.Contexts.LabsContext

  # Mock the web context for testing
  defmodule MockLabsContext do
    def create_session(attrs) do
      session = TestHelpers.create_test_session(attrs)
      {:ok, session}
    end

    def create_execution(session_id, execution_data) do
      execution =
        TestHelpers.create_test_execution(session_id, %{
          input_data: execution_data["input_data"] || execution_data,
          execution_type: execution_data["execution_type"] || "template_render"
        })

      {:ok, execution}
    end

    def complete_execution(execution_id, result) do
      execution =
        TestHelpers.create_test_execution("test", %{
          id: execution_id,
          status: "completed",
          output_data: result,
          completed_at: DateTime.utc_now()
        })

      {:ok, execution}
    end

    def fail_execution(execution_id, error_data) do
      execution =
        TestHelpers.create_test_execution("test", %{
          id: execution_id,
          status: "failed",
          error_message: error_data[:error] || "Test error"
        })

      {:ok, execution}
    end

    def terminate_session(session_id, reason) do
      session =
        TestHelpers.create_test_session(%{
          id: session_id,
          status: "terminated"
        })

      {:ok, session}
    end

    def update_session_state(session_id, state_updates) do
      session = TestHelpers.create_test_session(Map.merge(%{id: session_id}, state_updates))
      {:ok, session}
    end

    def get_user_quota(user_id, lab_type) do
      quota =
        TestHelpers.create_test_quota(%{
          user_id: user_id,
          lab_type: lab_type
        })

      {:ok, quota}
    end
  end

  setup do
    # Replace the context module for testing
    Application.put_env(:prismatic_labs, :labs_context, MockLabsContext)

    # Ensure the application is running (it may already be started in umbrella)
    case Process.whereis(PrismaticLabs.Supervisor) do
      nil -> start_supervised!(PrismaticLabs.Application)
      _pid -> :already_running
    end

    on_exit(fn ->
      Application.delete_env(:prismatic_labs, :labs_context)
    end)

    :ok
  end

  describe "session creation" do
    test "creates session with default configuration" do
      user_id = Ecto.UUID.generate()

      attrs = %{
        user_id: user_id,
        lab_type: "playbook",
        classification_level: "public",
        config: %{},
        expires_at: DateTime.add(DateTime.utc_now(), 3600, :second)
      }

      assert {:ok, session} = PrismaticLabs.create_session(attrs)
      assert session.user_id == user_id
      assert session.lab_type == "playbook"
      assert session.status == "active"

      # Should appear in active sessions list
      active_sessions = PrismaticLabs.list_active_sessions()
      assert length(active_sessions) == 1

      session_info = hd(active_sessions)
      assert session_info.session_id == session.id
    end

    test "creates sessions for different lab types" do
      user_id = Ecto.UUID.generate()

      for lab_type <- ["playbook", "blackboard", "lean4", "smalltalk"] do
        attrs = %{
          user_id: user_id,
          lab_type: lab_type,
          classification_level: "public",
          config: %{}
        }

        assert {:ok, session} = PrismaticLabs.create_session(attrs)
        assert session.lab_type == lab_type

        # Clean up
        PrismaticLabs.terminate_session(session.id)
      end
    end
  end

  describe "code execution" do
    test "executes playbook template rendering" do
      # Create session
      attrs = %{
        user_id: Ecto.UUID.generate(),
        lab_type: "playbook",
        classification_level: "public",
        config: %{}
      }

      {:ok, session} = PrismaticLabs.create_session(attrs)

      # Execute template rendering
      execution_data = %{
        "execution_type" => "template_render",
        "input_data" => TestHelpers.execution_data("playbook", "template_render")
      }

      {:ok, execution} = PrismaticLabs.execute_in_session(session.id, execution_data)

      assert execution.status == "completed"
      assert execution.output_data != nil

      # Clean up
      PrismaticLabs.terminate_session(session.id)
    end

    test "executes blackboard operations" do
      # Create session
      attrs = %{
        user_id: Ecto.UUID.generate(),
        lab_type: "blackboard",
        classification_level: "public",
        config: %{}
      }

      {:ok, session} = PrismaticLabs.create_session(attrs)

      # Execute read operation
      execution_data = %{
        "execution_type" => "blackboard_read",
        "input_data" => TestHelpers.execution_data("blackboard", "read")
      }

      {:ok, execution} = PrismaticLabs.execute_in_session(session.id, execution_data)

      assert execution.status == "completed"

      # Clean up
      PrismaticLabs.terminate_session(session.id)
    end

    test "executes lean4 type checking" do
      # Create session
      attrs = %{
        user_id: Ecto.UUID.generate(),
        lab_type: "lean4",
        classification_level: "public",
        config: %{}
      }

      {:ok, session} = PrismaticLabs.create_session(attrs)

      # Execute type checking
      execution_data = %{
        "execution_type" => "lean4_check",
        "input_data" => TestHelpers.execution_data("lean4", "type_check")
      }

      {:ok, execution} = PrismaticLabs.execute_in_session(session.id, execution_data)

      assert execution.status == "completed"

      # Clean up
      PrismaticLabs.terminate_session(session.id)
    end

    test "executes smalltalk evaluation" do
      # Create session
      attrs = %{
        user_id: Ecto.UUID.generate(),
        lab_type: "smalltalk",
        classification_level: "public",
        config: %{}
      }

      {:ok, session} = PrismaticLabs.create_session(attrs)

      # Execute evaluation
      execution_data = %{
        "execution_type" => "smalltalk_eval",
        "input_data" => TestHelpers.execution_data("smalltalk", "evaluate")
      }

      {:ok, execution} = PrismaticLabs.execute_in_session(session.id, execution_data)

      assert execution.status == "completed"

      # Clean up
      PrismaticLabs.terminate_session(session.id)
    end
  end

  describe "session management" do
    test "updates session state" do
      # Create session
      attrs = %{
        user_id: Ecto.UUID.generate(),
        lab_type: "playbook",
        classification_level: "public",
        config: %{}
      }

      {:ok, session} = PrismaticLabs.create_session(attrs)

      # Update state
      state_updates = %{
        state: %{"step" => 1, "progress" => 25},
        last_activity_at: DateTime.utc_now()
      }

      {:ok, updated_session} = PrismaticLabs.update_session_state(session.id, state_updates)

      assert updated_session.state == state_updates.state

      # Clean up
      PrismaticLabs.terminate_session(session.id)
    end

    test "retrieves session information" do
      # Create session
      attrs = %{
        user_id: Ecto.UUID.generate(),
        lab_type: "playbook",
        classification_level: "public",
        config: %{}
      }

      {:ok, session} = PrismaticLabs.create_session(attrs)

      # Retrieve session
      {:ok, session_info} = PrismaticLabs.get_session(session.id)

      assert session_info.session.id == session.id
      assert Map.has_key?(session_info, :sandbox_pid)
      assert is_pid(session_info.sandbox_pid)

      # Clean up
      PrismaticLabs.terminate_session(session.id)
    end

    test "terminates session and cleans up resources" do
      # Create session
      attrs = %{
        user_id: Ecto.UUID.generate(),
        lab_type: "playbook",
        classification_level: "public",
        config: %{}
      }

      {:ok, session} = PrismaticLabs.create_session(attrs)
      {:ok, session_info} = PrismaticLabs.get_session(session.id)

      sandbox_pid = session_info.sandbox_pid
      assert Process.alive?(sandbox_pid)

      # Terminate session
      :ok = PrismaticLabs.terminate_session(session.id)

      # Sandbox process should be terminated
      TestHelpers.wait_until(fn -> !Process.alive?(sandbox_pid) end, 2000)
      refute Process.alive?(sandbox_pid)

      # Session should not be in active list
      active_sessions = PrismaticLabs.list_active_sessions()
      refute Enum.any?(active_sessions, &(&1.session_id == session.id))
    end
  end

  describe "resource monitoring integration" do
    test "tracks resource usage for sessions" do
      # Create session
      attrs = %{
        user_id: Ecto.UUID.generate(),
        lab_type: "playbook",
        classification_level: "public",
        config: %{}
      }

      {:ok, session} = PrismaticLabs.create_session(attrs)
      {:ok, session_info} = PrismaticLabs.get_session(session.id)

      # Get resource usage
      usage = PrismaticLabs.get_resource_usage(session_info.sandbox_pid)

      assert Map.has_key?(usage, :memory_bytes)
      assert Map.has_key?(usage, :alive)
      assert usage.alive == true

      # Clean up
      PrismaticLabs.terminate_session(session.id)
    end
  end

  describe "telemetry integration" do
    test "emits session lifecycle events" do
      {_result, events} =
        TestHelpers.capture_telemetry_events([:prismatic_labs], fn ->
          # Create and terminate session
          attrs = %{
            user_id: Ecto.UUID.generate(),
            lab_type: "playbook",
            classification_level: "public",
            config: %{}
          }

          {:ok, session} = PrismaticLabs.create_session(attrs)
          PrismaticLabs.terminate_session(session.id)
        end)

      # Should have session lifecycle events
      session_created =
        Enum.find(events, fn event ->
          event.name == [:prismatic_labs, :session_created]
        end)

      session_terminated =
        Enum.find(events, fn event ->
          event.name == [:prismatic_labs, :session_terminated]
        end)

      assert session_created != nil
      assert session_terminated != nil
    end
  end

  describe "error handling" do
    test "handles session not found" do
      fake_session_id = Ecto.UUID.generate()

      assert {:error, :not_found} = PrismaticLabs.get_session(fake_session_id)
      assert {:error, :session_not_found} = PrismaticLabs.execute_in_session(fake_session_id, %{})
    end
  end
end
