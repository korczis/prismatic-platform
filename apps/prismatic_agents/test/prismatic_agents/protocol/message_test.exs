defmodule PrismaticAgents.Protocol.MessageTest do
  use ExUnit.Case, async: true

  alias PrismaticAgents.Protocol.Message

  describe "new/3" do
    test "creates message with required fields" do
      msg = Message.new(:command, %{action: :test})

      assert msg.type == :command
      assert msg.payload == %{action: :test}
      assert String.starts_with?(msg.id, "msg-")
      assert %DateTime{} = msg.timestamp
      assert msg.correlation_id == nil
      assert msg.metadata == %{}
    end

    test "creates message with correlation_id" do
      msg = Message.new(:response, %{status: :ok}, correlation_id: "orig-123")

      assert msg.correlation_id == "orig-123"
    end

    test "creates message with metadata" do
      msg = Message.new(:event, %{}, metadata: %{trace_id: "abc"})

      assert msg.metadata == %{trace_id: "abc"}
    end

    test "rejects invalid message type" do
      assert_raise FunctionClauseError, fn ->
        Message.new(:invalid_type, %{})
      end
    end
  end

  describe "command/4" do
    test "creates command message with required fields" do
      cmd = Message.command("agent-123", :analyze, %{target: "example.com"})

      assert cmd.type == :command
      assert cmd.payload.agent_id == "agent-123"
      assert cmd.payload.action == :analyze
      assert cmd.payload.params == %{target: "example.com"}
      assert cmd.payload.priority == :normal
      assert cmd.payload.timeout == 300_000
    end

    test "creates command with custom priority" do
      cmd = Message.command("agent", :task, %{}, priority: :critical)

      assert cmd.payload.priority == :critical
    end

    test "creates command with custom timeout" do
      cmd = Message.command("agent", :task, %{}, timeout: 60_000)

      assert cmd.payload.timeout == 60_000
    end
  end

  describe "response/4" do
    test "creates response message with correlation" do
      resp = Message.response("cmd-123", :ok, %{result: "done"})

      assert resp.type == :response
      assert resp.correlation_id == "cmd-123"
      assert resp.payload.status == :ok
      assert resp.payload.result == %{result: "done"}
    end

    test "creates error response" do
      resp = Message.response("cmd-456", :error, {:timeout, "Agent timeout"})

      assert resp.payload.status == :error
      assert resp.payload.result == {:timeout, "Agent timeout"}
    end

    test "creates response with duration" do
      resp = Message.response("cmd-789", :ok, %{}, duration_ms: 1234)

      assert resp.payload.duration_ms == 1234
    end
  end

  describe "event/4" do
    test "creates event message" do
      evt = Message.event(:state_changed, "agent-123", %{from: :idle, to: :busy})

      assert evt.type == :event
      assert evt.payload.event_type == :state_changed
      assert evt.payload.source == "agent-123"
      assert evt.payload.data == %{from: :idle, to: :busy}
      assert evt.payload.severity == :info
    end

    test "creates event with severity" do
      evt = Message.event(:error, "agent-123", %{}, severity: :critical)

      assert evt.payload.severity == :critical
    end
  end

  describe "heartbeat/4" do
    test "creates heartbeat message" do
      hb = Message.heartbeat("agent-123", :healthy, %{cpu: 45, memory_mb: 128})

      assert hb.type == :heartbeat
      assert hb.payload.agent_id == "agent-123"
      assert hb.payload.status == :healthy
      assert hb.payload.metrics == %{cpu: 45, memory_mb: 128}
      assert hb.payload.uptime_ms == 0
      assert hb.payload.task_count == 0
    end

    test "creates heartbeat with uptime and task count" do
      hb = Message.heartbeat("agent-123", :degraded, %{}, uptime_ms: 3_600_000, task_count: 42)

      assert hb.payload.uptime_ms == 3_600_000
      assert hb.payload.task_count == 42
    end
  end

  describe "encode/1 and decode/1" do
    test "round-trips command message" do
      original = Message.command("agent-123", :analyze, %{target: "example.com"})

      {:ok, json} = Message.encode(original)
      {:ok, decoded} = Message.decode(json)

      assert decoded.id == original.id
      assert decoded.type == :command
      assert decoded.payload.agent_id == "agent-123"
      assert decoded.payload.action == :analyze
    end

    test "round-trips response message" do
      original = Message.response("cmd-123", :ok, %{findings: []})

      {:ok, json} = Message.encode(original)
      {:ok, decoded} = Message.decode(json)

      assert decoded.correlation_id == "cmd-123"
      assert decoded.payload.status == :ok
    end

    test "round-trips event message" do
      original = Message.event(:state_changed, "agent-123", %{from: :idle, to: :busy})

      {:ok, json} = Message.encode(original)
      {:ok, decoded} = Message.decode(json)

      assert decoded.payload.event_type == :state_changed
    end

    test "round-trips heartbeat message" do
      original = Message.heartbeat("agent-123", :healthy, %{cpu: 45})

      {:ok, json} = Message.encode(original)
      {:ok, decoded} = Message.decode(json)

      assert decoded.payload.status == :healthy
    end

    test "encode! raises on invalid message" do
      invalid = %{not: "a message"}

      assert_raise FunctionClauseError, fn ->
        Message.encode!(invalid)
      end
    end

    test "decode returns error on invalid JSON" do
      assert {:error, _} = Message.decode("not valid json")
    end

    test "decode returns error on missing fields" do
      assert {:error, _} = Message.decode(~s({"type": "command"}))
    end
  end

  describe "validate/1" do
    test "validates correct command message" do
      msg = Message.command("agent-123", :test, %{})

      assert :ok = Message.validate(msg)
    end

    test "validates correct response message" do
      msg = Message.response("cmd-123", :ok, %{})

      assert :ok = Message.validate(msg)
    end

    test "validates correct event message" do
      msg = Message.event(:test, "source", %{})

      assert :ok = Message.validate(msg)
    end

    test "validates correct heartbeat message" do
      msg = Message.heartbeat("agent-123", :healthy, %{})

      assert :ok = Message.validate(msg)
    end

    test "returns errors for invalid command payload" do
      msg = %Message{
        id: "test-123",
        type: :command,
        payload: %{},
        timestamp: DateTime.utc_now()
      }

      assert {:error, errors} = Message.validate(msg)
      assert "command payload requires agent_id" in errors
      assert "command payload requires action" in errors
    end

    test "returns errors for invalid response payload" do
      msg = %Message{
        id: "test-123",
        type: :response,
        payload: %{},
        timestamp: DateTime.utc_now()
      }

      assert {:error, errors} = Message.validate(msg)
      assert "response payload requires status" in errors
    end

    test "returns errors for invalid heartbeat payload" do
      msg = %Message{
        id: "test-123",
        type: :heartbeat,
        payload: %{},
        timestamp: DateTime.utc_now()
      }

      assert {:error, errors} = Message.validate(msg)
      assert "heartbeat payload requires agent_id" in errors
    end
  end

  describe "type predicates" do
    test "command?/1" do
      cmd = Message.command("agent", :test, %{})
      resp = Message.response("cmd", :ok, %{})

      assert Message.command?(cmd)
      refute Message.command?(resp)
    end

    test "response?/1" do
      cmd = Message.command("agent", :test, %{})
      resp = Message.response("cmd", :ok, %{})

      assert Message.response?(resp)
      refute Message.response?(cmd)
    end

    test "event?/1" do
      evt = Message.event(:test, "source", %{})
      cmd = Message.command("agent", :test, %{})

      assert Message.event?(evt)
      refute Message.event?(cmd)
    end

    test "heartbeat?/1" do
      hb = Message.heartbeat("agent", :healthy, %{})
      cmd = Message.command("agent", :test, %{})

      assert Message.heartbeat?(hb)
      refute Message.heartbeat?(cmd)
    end
  end

  describe "utility functions" do
    test "get_agent_id/1 extracts agent_id from command" do
      cmd = Message.command("agent-123", :test, %{})

      assert Message.get_agent_id(cmd) == "agent-123"
    end

    test "get_agent_id/1 extracts agent_id from heartbeat" do
      hb = Message.heartbeat("agent-456", :healthy, %{})

      assert Message.get_agent_id(hb) == "agent-456"
    end

    test "get_agent_id/1 returns nil for response" do
      resp = Message.response("cmd", :ok, %{})

      assert Message.get_agent_id(resp) == nil
    end

    test "success?/1 returns true for successful response" do
      resp = Message.response("cmd", :ok, %{result: "done"})

      assert Message.success?(resp)
    end

    test "success?/1 returns false for error response" do
      resp = Message.response("cmd", :error, {:timeout, "timed out"})

      refute Message.success?(resp)
    end

    test "success?/1 returns false for non-response" do
      cmd = Message.command("agent", :test, %{})

      refute Message.success?(cmd)
    end

    test "age_ms/1 returns message age" do
      # Create message with timestamp slightly in the past
      old_timestamp = DateTime.add(DateTime.utc_now(), -1000, :millisecond)

      msg = %Message{
        id: "test-123",
        type: :command,
        payload: %{agent_id: "a", action: :test},
        timestamp: old_timestamp
      }

      age = Message.age_ms(msg)
      assert age >= 1000
      assert age < 2000
    end
  end

  describe "metadata handling" do
    test "preserves metadata through encoding/decoding" do
      original =
        Message.command("agent", :test, %{},
          metadata: %{trace_id: "abc123", request_id: "req-456"}
        )

      {:ok, json} = Message.encode(original)
      {:ok, decoded} = Message.decode(json)

      # Note: keys become strings after decode due to JSON
      assert decoded.metadata["trace_id"] == "abc123" or decoded.metadata[:trace_id] == "abc123"
    end
  end
end
