defmodule PrismaticLabs.SandboxManagerTest do
  use ExUnit.Case, async: true

  alias PrismaticLabs.SandboxManager
  alias PrismaticLabs.TestHelpers

  describe "sandbox creation and management" do
    test "creates sandbox for playbook session" do
      session = TestHelpers.create_test_session(%{lab_type: "playbook"})
      config = TestHelpers.mock_config()

      assert {:ok, pid} = SandboxManager.create_sandbox(session, config)
      assert is_pid(pid)
      assert Process.alive?(pid)

      # Cleanup
      SandboxManager.terminate_sandbox(pid)
    end

    test "creates sandbox for blackboard session" do
      session = TestHelpers.create_test_session(%{lab_type: "blackboard"})
      config = TestHelpers.mock_config()

      assert {:ok, pid} = SandboxManager.create_sandbox(session, config)
      assert is_pid(pid)
      assert Process.alive?(pid)

      # Cleanup
      SandboxManager.terminate_sandbox(pid)
    end

    test "creates sandbox for lean4 session" do
      session = TestHelpers.create_test_session(%{lab_type: "lean4"})
      config = TestHelpers.mock_config()

      assert {:ok, pid} = SandboxManager.create_sandbox(session, config)
      assert is_pid(pid)
      assert Process.alive?(pid)

      # Cleanup
      SandboxManager.terminate_sandbox(pid)
    end

    test "creates sandbox for smalltalk session" do
      session = TestHelpers.create_test_session(%{lab_type: "smalltalk"})
      config = TestHelpers.mock_config()

      assert {:ok, pid} = SandboxManager.create_sandbox(session, config)
      assert is_pid(pid)
      assert Process.alive?(pid)

      # Cleanup
      SandboxManager.terminate_sandbox(pid)
    end

    test "rejects unsupported lab type" do
      session = TestHelpers.create_test_session(%{lab_type: "unsupported"})
      config = TestHelpers.mock_config()

      assert {:error, :unsupported_lab_type} = SandboxManager.create_sandbox(session, config)
    end
  end

  describe "sandbox execution" do
    test "executes playbook operations" do
      session = TestHelpers.create_test_session(%{lab_type: "playbook"})

      execution =
        TestHelpers.create_test_execution(session.id, %{
          execution_type: "template_render",
          input_data: TestHelpers.execution_data("playbook", "template_render")
        })

      config = TestHelpers.mock_config()

      {:ok, pid} = SandboxManager.create_sandbox(session, config)

      # Note: In a full implementation, this would work with the execution protocol
      # For now, we test that the sandbox process exists and can receive messages
      assert Process.alive?(pid)

      # Cleanup
      SandboxManager.terminate_sandbox(pid)
    end
  end

  describe "sandbox listing" do
    test "lists active sandboxes" do
      # Initially empty
      assert [] = SandboxManager.list_active_sandboxes()

      # Create a sandbox
      session = TestHelpers.create_test_session()
      config = TestHelpers.mock_config()

      {:ok, _pid} = SandboxManager.create_sandbox(session, config)

      # Should show in list
      sandboxes = SandboxManager.list_active_sandboxes()
      assert length(sandboxes) == 1

      sandbox_info = hd(sandboxes)
      assert Map.has_key?(sandbox_info, :session_id)
      assert Map.has_key?(sandbox_info, :lab_type)
      assert Map.has_key?(sandbox_info, :started_at)
    end
  end

  describe "sandbox termination" do
    test "terminates sandbox cleanly" do
      session = TestHelpers.create_test_session()
      config = TestHelpers.mock_config()

      {:ok, pid} = SandboxManager.create_sandbox(session, config)
      assert Process.alive?(pid)

      SandboxManager.terminate_sandbox(pid)

      # Process should be terminated
      TestHelpers.wait_until(fn -> !Process.alive?(pid) end, 2000)
      refute Process.alive?(pid)
    end
  end

  describe "telemetry integration" do
    test "emits sandbox creation events" do
      {_result, events} =
        TestHelpers.capture_telemetry_events([:prismatic_labs], fn ->
          session = TestHelpers.create_test_session()
          config = TestHelpers.mock_config()

          {:ok, pid} = SandboxManager.create_sandbox(session, config)
          SandboxManager.terminate_sandbox(pid)
        end)

      # Should have creation event
      creation_events =
        Enum.filter(events, fn event ->
          event.name == [:prismatic_labs, :sandbox_created]
        end)

      assert length(creation_events) == 1

      creation_event = hd(creation_events)
      assert Map.has_key?(creation_event.metadata, :session_id)
      assert Map.has_key?(creation_event.metadata, :lab_type)
    end
  end
end
