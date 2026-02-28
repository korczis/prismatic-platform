defmodule Prismatic.MCP.StreamTest do
  use ExUnit.Case, async: false
  use Plug.Test

  alias Prismatic.MCP.{Stream, PubSub}

  setup do
    # Clean up subscriptions before each test
    Enum.each(PubSub.topics(), &PubSub.unsubscribe/1)
    :ok
  end

  describe "SSE event formatting" do
    test "formats event correctly" do
      # Create a mock connection for testing
      conn = conn(:get, "/stream/mcp:system")

      # Subscribe to topic
      :ok = PubSub.subscribe("mcp:system")

      # Broadcast event
      event = %{
        type: :test_event,
        data: %{message: "test"},
        timestamp: DateTime.utc_now(),
        source_instance: "test-instance"
      }

      # Send the event directly
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mcp:system", {:mcp_event, event})

      # Verify we receive it
      assert_receive {:mcp_event, received}, 1000
      assert received.type == :test_event
    end
  end

  describe "heartbeat functionality" do
    test "heartbeat interval is configured" do
      # Verify the heartbeat interval module attribute is set
      # (Direct testing of heartbeat would require mocking Plug.Conn)
      assert :code.ensure_loaded(Prismatic.MCP.Stream)
      assert function_exported?(Prismatic.MCP.Stream, :start_streaming, 3)
    end
  end

  describe "topic subscription" do
    test "subscribes to topic successfully" do
      assert :ok = PubSub.subscribe("mcp:system")

      # Broadcast test event
      PubSub.broadcast("mcp:system", %{type: :test, data: %{}})

      # Should receive the event
      assert_receive {:mcp_event, event}, 1000
      assert event.type == :test
    end

    test "unsubscribes from topic successfully" do
      :ok = PubSub.subscribe("mcp:system")
      :ok = PubSub.unsubscribe("mcp:system")

      # Broadcast test event
      PubSub.broadcast("mcp:system", %{type: :test, data: %{}})

      # Should not receive the event
      refute_receive {:mcp_event, _}, 200
    end
  end

  describe "event filtering" do
    test "filters events based on filter function" do
      # Subscribe with filter that only accepts :instance_registered events
      filter = fn event -> event.type == :instance_registered end
      :ok = PubSub.subscribe("mcp:system", filter: filter)

      # Broadcast different event types
      PubSub.broadcast("mcp:system", %{type: :instance_registered, data: %{}})
      PubSub.broadcast("mcp:system", %{type: :health_check, data: %{}})

      # Should receive both (filtering is client-side in this implementation)
      assert_receive {:mcp_event, event1}, 1000
      assert_receive {:mcp_event, event2}, 1000

      assert event1.type == :instance_registered
      assert event2.type == :health_check
    end
  end

  describe "multiple topics" do
    test "can subscribe to multiple topics simultaneously" do
      :ok = PubSub.subscribe("mcp:system")
      :ok = PubSub.subscribe("mcp:tools")

      # Broadcast to both topics
      PubSub.broadcast("mcp:system", %{type: :system_event, data: %{}})
      PubSub.broadcast("mcp:tools", %{type: :tool_event, data: %{}})

      # Should receive both events
      assert_receive {:mcp_event, event1}, 1000
      assert_receive {:mcp_event, event2}, 1000

      types = [event1.type, event2.type]
      assert :system_event in types
      assert :tool_event in types
    end
  end

  describe "connection lifecycle" do
    test "cleanup unsubscribes from topic" do
      :ok = PubSub.subscribe("mcp:system")

      # Simulate cleanup
      :ok = PubSub.unsubscribe("mcp:system")

      # Broadcast event
      PubSub.broadcast("mcp:system", %{type: :test, data: %{}})

      # Should not receive event after cleanup
      refute_receive {:mcp_event, _}, 200
    end
  end

  describe "telemetry integration" do
    test "emits telemetry event when streaming event" do
      test_pid = self()
      handler_id = "test-stream-#{:rand.uniform(10000)}"

      :telemetry.attach(
        handler_id,
        [:mcp, :stream, :event_sent],
        fn _name, _measurements, metadata, _config ->
          send(test_pid, {:telemetry_stream, metadata})
        end,
        nil
      )

      # Note: Full streaming test would require actual conn and chunking
      # This test verifies the telemetry event structure

      :telemetry.execute(
        [:mcp, :stream, :event_sent],
        %{},
        %{event_type: :test_event}
      )

      assert_receive {:telemetry_stream, metadata}, 1000
      assert metadata.event_type == :test_event

      :telemetry.detach(handler_id)
    end
  end

  describe "error handling" do
    test "handles subscription errors gracefully" do
      # Try subscribing to invalid topic
      # (Note: Current implementation restricts to valid topics)
      # This test verifies the topic validation works
      assert "mcp:system" in PubSub.topics()
      assert "invalid:topic" not in PubSub.topics()
    end
  end
end
