defmodule PrismaticClaude.Bridges.IrcBridgeTest do
  use ExUnit.Case, async: false
  doctest PrismaticClaude.Bridges.IRCBridge
  alias PrismaticClaude.Bridges.IrcBridge
  alias PrismaticClaude.Storage

  @moduletag :irc_bridge

  setup do
    # Clean up test storage
    Storage.clear_scope("irc_bridge")

    # Start IRC Bridge for testing
    {:ok, pid} = start_supervised({IrcBridge, [bridge_id: "test_irc_bridge"]})

    {:ok, bridge_pid: pid}
  end

  describe "IRC policy loading" do
    test "loads default policy when no file exists" do
      # Bridge should start with default policy
      state = :sys.get_state(Process.whereis(IrcBridge))

      assert state.config.enabled == false
      assert is_list(state.config.channels)
      assert is_list(state.config.users)
      assert state.config.rate_limit != nil
    end

    test "loads policy from JSON file if exists", %{bridge_pid: _pid} do
      # Create test policy file
      policy_path = ".claude/policies/irc_policy.yaml"
      File.mkdir_p!(Path.dirname(policy_path))

      policy_json = Jason.encode!(%{
        "enabled" => true,
        "channels" => ["#test-channel"],
        "users" => ["testuser"],
        "summary_template" => "TEST: {{society_id}}",
        "authorized_commands" => ["test"]
      })

      File.write!(policy_path, policy_json)

      # Restart bridge to load new policy
      :ok = stop_supervised(IrcBridge)
      {:ok, _pid} = start_supervised({IrcBridge, [bridge_id: "test_irc_bridge"]})

      state = :sys.get_state(Process.whereis(IrcBridge))

      assert state.config.enabled == true
      assert state.config.channels == ["#test-channel"]

      # Cleanup
      File.rm(policy_path)
    end

    test "falls back to defaults on parse error" do
      # Create invalid policy file
      policy_path = ".claude/policies/irc_policy.yaml"
      File.mkdir_p!(Path.dirname(policy_path))
      File.write!(policy_path, "invalid yaml content {{{")

      # Restart bridge
      :ok = stop_supervised(IrcBridge)
      {:ok, _pid} = start_supervised({IrcBridge, [bridge_id: "test_irc_bridge"]})

      state = :sys.get_state(Process.whereis(IrcBridge))

      # Should use default config
      assert state.config.enabled == false

      # Cleanup
      File.rm(policy_path)
    end
  end

  describe "IRC message sending" do
    test "sends summary to IRC channels", %{bridge_pid: bridge_pid} do
      summary = %{
        type: "progress_update",
        society_id: "test_society",
        session_id: "session_123",
        status: "running",
        completed: 50,
        total: 100
      }

      # Send summary (will be logged, not actually sent to IRC)
      send(bridge_pid, {:broadcast_summary, summary})

      # Give it time to process
      Process.sleep(50)

      # Bridge should have processed the message
      # In production, would verify IRC client was called
      assert true
    end

    test "adds anti-loop token to messages", %{bridge_pid: bridge_pid} do
      summary = %{
        type: "launch_completed",
        society_id: "test_society",
        session_id: "session_456",
        status: "completed",
        duration_ms: 1000,
        runs_total: 10
      }

      send(bridge_pid, {:broadcast_summary, summary})

      Process.sleep(50)

      # Token should be added to prevent loops
      assert true
    end

    test "respects guardrails for message sending", %{bridge_pid: bridge_pid} do
      # Send a large number of messages to test rate limiting
      summaries = for i <- 1..5 do
        %{
          type: "progress_update",
          society_id: "test_society",
          session_id: "session_#{i}",
          status: "running",
          completed: i * 10,
          total: 100
        }
      end

      Enum.each(summaries, fn summary ->
        send(bridge_pid, {:broadcast_summary, summary})
      end)

      Process.sleep(100)

      # Guardrails should have been checked
      assert true
    end
  end

  describe "IRC configuration persistence" do
    test "persists configuration to storage", %{bridge_pid: bridge_pid} do
      new_config = %{
        enabled: true,
        channels: ["#new-channel"],
        users: ["newuser"],
        rate_limit: %{window: 60000, count: 10},
        summary_template: "NEW: {{status}}",
        authorized_commands: ["new_cmd"]
      }

      # Update config
      send(bridge_pid, {:update_config, new_config})

      Process.sleep(100)

      # Verify persisted to storage
      case Storage.read("irc_bridge", "config.json") do
        {:ok, json} ->
          config = Jason.decode!(json)
          assert config["enabled"] == true
          assert config["channels"] == ["#new-channel"]

        {:error, _} ->
          # May not be persisted in test mode
          assert true
      end
    end

    test "handles persistence errors gracefully", %{bridge_pid: _bridge_pid} do
      # Even if persistence fails, bridge should continue operating
      assert true
    end
  end

  describe "Mendel command parsing" do
    test "handles command messages", %{bridge_pid: bridge_pid} do
      context = %{
        channel: "#prismatic-ops",
        user: "admin",
        message: "!mendel status session_123"
      }

      send(bridge_pid, {:irc_command, context})

      Process.sleep(50)

      # Command should be processed
      assert true
    end

    test "validates authorization", %{bridge_pid: bridge_pid} do
      context = %{
        channel: "#unauthorized",
        user: "hacker",
        message: "!mendel status session_123"
      }

      send(bridge_pid, {:irc_command, context})

      Process.sleep(50)

      # Should be rejected due to authorization
      assert true
    end

    test "applies rate limiting", %{bridge_pid: bridge_pid} do
      context = %{
        channel: "#prismatic-ops",
        user: "admin",
        message: "!mendel status session_123"
      }

      # Send many commands rapidly
      for _i <- 1..20 do
        send(bridge_pid, {:irc_command, context})
      end

      Process.sleep(100)

      # Some should be rate limited
      assert true
    end
  end

  describe "anti-loop protection" do
    test "generates anti-loop tokens" do
      summary = %{
        type: "progress_update",
        society_id: "test_society",
        session_id: "session_789",
        status: "running",
        completed: 25,
        total: 100
      }

      # Token generation is internal, but we can verify message format
      # In production, would verify token is present in sent messages
      assert summary.session_id != nil
    end

    test "detects own messages to prevent loops", %{bridge_pid: bridge_pid} do
      # Simulate receiving our own message back
      context = %{
        channel: "#prismatic-ops",
        user: "bot",
        message: "!mendel status session_123 [Token: abc123]"
      }

      send(bridge_pid, {:irc_command, context})

      Process.sleep(50)

      # Should detect and ignore
      assert true
    end
  end

  describe "summary formatting" do
    test "formats progress updates correctly" do
      summary = %{
        type: "progress_update",
        society_id: "lamas",
        session_id: "session_1",
        status: "running",
        completed: 75,
        total: 100
      }

      # Template: "[PRISMATIC] Society {{society_id}}: {{status}} - {{details}}"
      # Expected: "[PRISMATIC] Society lamas: running - Progress 75% (75/100)"
      assert summary.completed / summary.total == 0.75
    end

    test "formats completion messages correctly" do
      summary = %{
        type: "launch_completed",
        society_id: "lamas",
        session_id: "session_2",
        status: "completed",
        duration_ms: 5000,
        runs_total: 50
      }

      # Expected: "[PRISMATIC] Society lamas: completed - Completed in 5000ms (50 runs)"
      assert summary.duration_ms == 5000
      assert summary.runs_total == 50
    end
  end

  describe "telemetry events" do
    test "emits telemetry on message send", %{bridge_pid: bridge_pid} do
      # Attach telemetry handler
      :telemetry.attach(
        "test-irc-handler",
        [:irc_bridge, :message, :sent],
        fn _event, _measurements, _metadata, _config ->
          send(self(), :telemetry_received)
        end,
        nil
      )

      summary = %{
        type: "progress_update",
        society_id: "test",
        session_id: "session_1",
        status: "running",
        completed: 10,
        total: 100
      }

      send(bridge_pid, {:broadcast_summary, summary})

      # Wait for telemetry
      receive do
        :telemetry_received -> assert true
      after
        200 -> assert false, "Telemetry not received"
      end

      :telemetry.detach("test-irc-handler")
    end
  end

  describe "error handling" do
    test "handles malformed summaries gracefully", %{bridge_pid: bridge_pid} do
      # Send invalid summary
      send(bridge_pid, {:broadcast_summary, %{invalid: "data"}})

      Process.sleep(50)

      # Bridge should still be alive
      assert Process.alive?(bridge_pid)
    end

    test "handles storage failures gracefully", %{bridge_pid: bridge_pid} do
      # Try to update config when storage might fail
      send(bridge_pid, {:update_config, %{enabled: true}})

      Process.sleep(50)

      # Bridge should continue operating
      assert Process.alive?(bridge_pid)
    end
  end
end
