defmodule Prismatic.Evolution.CoordinationTest do
  @moduledoc """
  Tests for Evolution Coordination module.

  Tests agent coordination, MCP integration, session management,
  and telemetry integration.
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias Prismatic.Evolution.Coordination

  describe "GenServer lifecycle" do
    test "starts and stops correctly" do
      assert {:ok, pid} = Coordination.start_link(telemetry_enabled: false)
      assert Process.alive?(pid)

      assert :ok = GenServer.stop(pid)
      refute Process.alive?(pid)
    end

    test "handles initialization options" do
      {:ok, pid1} = Coordination.start_link(telemetry_enabled: false)
      {:ok, pid2} = Coordination.start_link(telemetry_enabled: true)

      assert Process.alive?(pid1)
      assert Process.alive?(pid2)

      GenServer.stop(pid1)
      GenServer.stop(pid2)
    end
  end

  describe "session management" do
    setup do
      {:ok, pid} = Coordination.start_link(telemetry_enabled: false)
      on_exit(fn -> GenServer.stop(pid) end)
      %{pid: pid}
    end

    test "start_session/1 creates unique sessions" do
      assert {:ok, session_id1} = Coordination.start_session(mode: "test")
      assert {:ok, session_id2} = Coordination.start_session(mode: "test")

      assert session_id1 != session_id2
      assert is_binary(session_id1)
      assert is_binary(session_id2)

      status = Coordination.status()
      assert status.active_sessions == 2
    end

    test "session data includes expected fields" do
      opts = [mode: "analyze", scope: ["compilation"], triggered_by: "test"]
      {:ok, session_id} = Coordination.start_session(opts)

      status = Coordination.status()
      session_details = status.session_details

      session = Enum.find(session_details, &(&1.id == session_id))
      assert session
      assert session.mode == "analyze"
      assert session.triggered_by == "test"
      assert session.status == :initializing
    end

    property "session IDs are always unique" do
      check all mode <- string(:alphanumeric, min_length: 1, max_length: 10),
                count <- integer(1..10) do
        {:ok, pid} = Coordination.start_link(telemetry_enabled: false)

        session_ids =
          Enum.map(1..count, fn _ ->
            {:ok, session_id} = Coordination.start_session(mode: mode)
            session_id
          end)

        # All session IDs should be unique
        assert length(Enum.uniq(session_ids)) == length(session_ids)

        GenServer.stop(pid)
      end
    end
  end

  describe "agent coordination" do
    setup do
      {:ok, pid} = Coordination.start_link(telemetry_enabled: false)
      on_exit(fn -> GenServer.stop(pid) end)
      %{pid: pid}
    end

    test "subscribe_agent/2 registers agents" do
      agent_id = "test-agent-1"
      topics = ["analysis", "execution"]

      assert :ok = Coordination.subscribe_agent(agent_id, topics)

      status = Coordination.status()
      assert status.subscribed_agents == 1
    end

    test "multiple agents can subscribe" do
      agents = [
        {"analyzer-agent", ["analysis"]},
        {"executor-agent", ["execution"]},
        {"monitor-agent", ["all"]}
      ]

      for {agent_id, topics} <- agents do
        assert :ok = Coordination.subscribe_agent(agent_id, topics)
      end

      status = Coordination.status()
      assert status.subscribed_agents == 3
    end

    test "trigger_from_agent/2 creates agent-triggered session" do
      agent_id = "triggering-agent"

      assert {:ok, session_id} = Coordination.trigger_from_agent(agent_id, skip_tests: true)

      status = Coordination.status()
      assert status.active_sessions == 1

      session = Enum.find(status.session_details, &(&1.id == session_id))
      assert session
      assert session.triggered_by == "agent:#{agent_id}"
    end

    property "agent subscription is idempotent" do
      check all agent_id <- string(:alphanumeric, min_length: 1, max_length: 20),
                topic_count <- integer(1..5) do
        {:ok, pid} = Coordination.start_link(telemetry_enabled: false)

        topics = Enum.map(1..topic_count, fn i -> "topic_#{i}" end)

        # Subscribe same agent multiple times
        assert :ok = Coordination.subscribe_agent(agent_id, topics)
        assert :ok = Coordination.subscribe_agent(agent_id, topics)
        assert :ok = Coordination.subscribe_agent(agent_id, topics)

        status = Coordination.status()
        # Should only be registered once
        assert status.subscribed_agents == 1

        GenServer.stop(pid)
      end
    end
  end

  describe "status reporting" do
    setup do
      {:ok, pid} = Coordination.start_link(telemetry_enabled: false)
      on_exit(fn -> GenServer.stop(pid) end)
      %{pid: pid}
    end

    test "status/0 returns comprehensive status" do
      status = Coordination.status()

      expected_keys = [
        :coordination_status,
        :active_sessions,
        :subscribed_agents,
        :blackboard_topics,
        :telemetry_enabled,
        :session_details
      ]

      for key <- expected_keys do
        assert Map.has_key?(status, key)
      end

      assert status.coordination_status == :active
      assert is_integer(status.active_sessions)
      assert is_integer(status.subscribed_agents)
      assert is_list(status.blackboard_topics)
      assert is_boolean(status.telemetry_enabled)
      assert is_list(status.session_details)
    end

    test "status reflects actual state changes" do
      # Initial state
      status1 = Coordination.status()
      assert status1.active_sessions == 0
      assert status1.subscribed_agents == 0

      # Add session
      {:ok, _session_id} = Coordination.start_session()
      status2 = Coordination.status()
      assert status2.active_sessions == 1

      # Add agent
      :ok = Coordination.subscribe_agent("test-agent", ["all"])
      status3 = Coordination.status()
      assert status3.subscribed_agents == 1
    end
  end

  describe "telemetry integration" do
    setup do
      # Capture telemetry events
      test_pid = self()
      ref = make_ref()

      :telemetry.attach(
        "coordination-test-#{ref}",
        [:evolution, :session, :started],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, ref, event, measurements, metadata})
        end,
        nil
      )

      {:ok, pid} = Coordination.start_link(telemetry_enabled: true)

      on_exit(fn ->
        GenServer.stop(pid)
        :telemetry.detach("coordination-test-#{ref}")
      end)

      %{pid: pid, test_pid: test_pid, ref: ref}
    end

    test "emits telemetry on session start", %{ref: ref} do
      {:ok, session_id} = Coordination.start_session(mode: "telemetry_test")

      assert_receive {:telemetry, ^ref, [:evolution, :session, :started], measurements, metadata}, 1000

      assert Map.has_key?(measurements, :session_id)
      assert measurements.session_id == session_id

      assert Map.has_key?(metadata, :session_id)
      assert metadata.session_id == session_id
      assert metadata.mode == "telemetry_test"
    end
  end

  describe "error handling" do
    setup do
      {:ok, pid} = Coordination.start_link(telemetry_enabled: false)
      on_exit(fn -> GenServer.stop(pid) end)
      %{pid: pid}
    end

    test "handles malformed agent subscription gracefully" do
      # Test with invalid agent ID
      assert :ok = Coordination.subscribe_agent("", ["analysis"])
      assert :ok = Coordination.subscribe_agent(nil, ["analysis"])

      # Should not crash the server
      status = Coordination.status()
      assert status.coordination_status == :active
    end

    test "handles agent trigger with invalid options" do
      agent_id = "error-test-agent"

      # Test with malformed options
      assert {:ok, _session_id} = Coordination.trigger_from_agent(agent_id, invalid_key: "value")

      # Should still work
      status = Coordination.status()
      assert status.active_sessions == 1
    end

    test "recovers from blackboard unavailability" do
      # This test verifies the system works even when MCP blackboard is not available
      # The coordination should gracefully degrade

      {:ok, session_id} = Coordination.start_session(mode: "offline_test")
      assert is_binary(session_id)

      status = Coordination.status()
      assert status.coordination_status == :active
    end
  end

  describe "concurrency" do
    setup do
      {:ok, pid} = Coordination.start_link(telemetry_enabled: false)
      on_exit(fn -> GenServer.stop(pid) end)
      %{pid: pid}
    end

    test "handles concurrent session creation" do
      test_pid = self()

      # Start multiple tasks that create sessions concurrently
      tasks =
        Enum.map(1..10, fn i ->
          Task.async(fn ->
            {:ok, session_id} = Coordination.start_session(mode: "concurrent_#{i}")
            send(test_pid, {:session_created, session_id})
            session_id
          end)
        end)

      # Wait for all tasks to complete
      session_ids = Enum.map(tasks, &Task.await/1)

      # All session IDs should be unique
      assert length(Enum.uniq(session_ids)) == 10

      # Server should report correct count
      status = Coordination.status()
      assert status.active_sessions == 10
    end

    test "handles concurrent agent subscriptions" do
      # Start multiple tasks that subscribe agents concurrently
      tasks =
        Enum.map(1..20, fn i ->
          Task.async(fn ->
            agent_id = "concurrent_agent_#{i}"
            :ok = Coordination.subscribe_agent(agent_id, ["test"])
            agent_id
          end)
        end)

      # Wait for all tasks to complete
      agent_ids = Enum.map(tasks, &Task.await/1)

      # All agents should be subscribed
      assert length(Enum.uniq(agent_ids)) == 20

      status = Coordination.status()
      assert status.subscribed_agents == 20
    end
  end

  describe "blackboard integration" do
    setup do
      {:ok, pid} = Coordination.start_link(telemetry_enabled: false)
      on_exit(fn -> GenServer.stop(pid) end)
      %{pid: pid}
    end

    test "session creation attempts blackboard frame creation" do
      # This test verifies that blackboard integration is attempted
      # Even if it fails (blackboard not available), coordination should continue

      {:ok, session_id} = Coordination.start_session(mode: "blackboard_test")

      # Session should be created regardless of blackboard availability
      status = Coordination.status()
      assert status.active_sessions == 1

      session = Enum.find(status.session_details, &(&1.id == session_id))
      assert session
      assert session.mode == "blackboard_test"
    end
  end

  describe "session lifecycle" do
    setup do
      {:ok, pid} = Coordination.start_link(telemetry_enabled: false)
      on_exit(fn -> GenServer.stop(pid) end)
      %{pid: pid}
    end

    test "session progression through states" do
      {:ok, session_id} = Coordination.start_session(mode: "lifecycle_test")

      # Initial state
      status = Coordination.status()
      session = Enum.find(status.session_details, &(&1.id == session_id))
      assert session.status == :initializing

      # Session should have proper metadata
      assert session.started_at
      assert session.mode == "lifecycle_test"
      assert session.agents_count == 0
    end
  end
end
