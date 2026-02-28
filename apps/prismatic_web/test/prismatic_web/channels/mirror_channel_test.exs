defmodule PrismaticWeb.MirrorChannelTest do
  use PrismaticWeb.ChannelCase, async: true

  alias Phoenix.PubSub
  alias PrismaticWeb.MirrorChannel

  setup do
    {:ok, _, socket} =
      PrismaticWeb.UserSocket
      |> socket("user_id", %{some: :assign})
      |> subscribe_and_join(MirrorChannel, "mirror:test-session")

    %{socket: socket}
  end

  describe "join/3" do
    test "joins successfully with default chaos config" do
      assert {:ok, reply, socket} =
               PrismaticWeb.UserSocket
               |> socket("user_id", %{})
               |> subscribe_and_join(MirrorChannel, "mirror:test-123", %{})

      assert reply.session_id == "test-123"
      assert reply.chaos_config.delay_ms == 0
      assert reply.chaos_config.jitter_ms == 0
      assert reply.chaos_config.drop_rate == 0.0
      assert reply.heartbeat_interval_ms == 30_000
      assert %DateTime{} = reply.joined_at

      assert socket.assigns.session_id == "test-123"
      assert socket.assigns.message_count == 0
    end

    test "joins with custom chaos parameters" do
      assert {:ok, reply, socket} =
               PrismaticWeb.UserSocket
               |> socket("user_id", %{})
               |> subscribe_and_join(MirrorChannel, "mirror:chaos-test", %{
                 "chaos_delay_ms" => "500",
                 "chaos_jitter_ms" => "100",
                 "chaos_drop_rate" => "0.5"
               })

      assert reply.chaos_config.delay_ms == 500
      assert reply.chaos_config.jitter_ms == 100
      assert reply.chaos_config.drop_rate == 0.5
    end

    test "clamps chaos parameters to valid ranges" do
      assert {:ok, reply, _socket} =
               PrismaticWeb.UserSocket
               |> socket("user_id", %{})
               |> subscribe_and_join(MirrorChannel, "mirror:clamp-test", %{
                 "chaos_delay_ms" => "99999",
                 "chaos_jitter_ms" => "99999",
                 "chaos_drop_rate" => "5.0"
               })

      assert reply.chaos_config.delay_ms <= 5000
      assert reply.chaos_config.jitter_ms <= 2000
      assert reply.chaos_config.drop_rate <= 1.0
    end

    test "broadcasts session_joined event to PubSub", %{socket: socket} do
      # Subscribe to sessions topic
      PubSub.subscribe(Prismatic.PubSub, "mirror:sessions")

      # Join new channel
      assert {:ok, _reply, _new_socket} = subscribe_and_join(socket, MirrorChannel, "mirror:pubsub-test", %{})

      # Assert broadcast received
      assert_receive {:session_joined, session_info}, 1000
      assert session_info.id == "pubsub-test"
      assert session_info.protocol == "websocket"
      assert %DateTime{} = session_info.joined_at
    end
  end

  describe "handle_in/3 - echo" do
    test "mirrors message with metadata", %{socket: socket} do
      ref = push(socket, "echo", %{"test" => "data", "nested" => %{"key" => "value"}})
      assert_reply ref, :ok

      # Should receive mirror response
      assert_push "mirror", payload
      assert payload.payload["test"] == "data"
      assert payload.payload["nested"]["key"] == "value"
      assert payload.session_id == "test-session"
      assert payload.message_number == 0
      assert is_integer(payload.payload_size_bytes)
      assert is_integer(payload.processing_time_ms)
      assert payload.processing_time_ms >= 0
      assert %DateTime{} = payload.timestamp
    end

    test "increments message counter", %{socket: socket} do
      # Send 3 messages
      push(socket, "echo", %{"msg" => 1})
      push(socket, "echo", %{"msg" => 2})
      push(socket, "echo", %{"msg" => 3})

      assert_push "mirror", %{message_number: 0}
      assert_push "mirror", %{message_number: 1}
      assert_push "mirror", %{message_number: 2}
    end

    test "redacts PII in payload", %{socket: socket} do
      ref =
        push(socket, "echo", %{
          "email" => "test@example.com",
          "token" => "Bearer secret-token",
          "password" => "my-password"
        })

      assert_reply ref, :ok
      assert_push "mirror", payload

      assert payload.payload["email"] == "[EMAIL_REDACTED]"
      assert payload.payload["token"] == "[TOKEN_REDACTED]"
      assert payload.payload["password"] == "[PASSWORD_REDACTED]"
    end

    test "applies chaos delay when configured" do
      {:ok, _, socket} =
        PrismaticWeb.UserSocket
        |> socket("user_id", %{})
        |> subscribe_and_join(MirrorChannel, "mirror:delay-test", %{
          "chaos_delay_ms" => "100"
        })

      start_time = System.monotonic_time(:millisecond)
      push(socket, "echo", %{"test" => "delay"})
      assert_push "mirror", _payload
      end_time = System.monotonic_time(:millisecond)

      elapsed = end_time - start_time
      assert elapsed >= 100, "Expected delay >= 100ms, got #{elapsed}ms"
    end

    test "drops messages based on chaos drop rate" do
      {:ok, _, socket} =
        PrismaticWeb.UserSocket
        |> socket("user_id", %{})
        |> subscribe_and_join(MirrorChannel, "mirror:drop-test", %{
          "chaos_drop_rate" => "1.0"
        })

      push(socket, "echo", %{"test" => "should-drop"})

      # Should receive drop notification instead of mirror
      assert_push "dropped", payload
      assert payload.reason == "chaos_drop"
      assert payload.drop_rate == 1.0
    end

    test "broadcasts mirror event to PubSub", %{socket: socket} do
      PubSub.subscribe(Prismatic.PubSub, "mirror:events")

      push(socket, "echo", %{"test" => "broadcast"})

      assert_receive {:mirror_event, event}, 1000
      assert event.protocol == "websocket"
      assert event.type == "echo"
      assert event.data.payload["test"] == "broadcast"
    end
  end

  describe "handle_in/3 - stats" do
    test "returns session statistics", %{socket: socket} do
      # Send some messages first
      push(socket, "echo", %{"msg" => 1})
      push(socket, "echo", %{"msg" => 2})
      assert_push "mirror", _
      assert_push "mirror", _

      # Request stats
      ref = push(socket, "stats", %{})
      assert_reply ref, :ok, stats

      assert stats.session_id == "test-session"
      assert stats.message_count == 2
      assert is_integer(stats.uptime_ms)
      assert is_integer(stats.bytes_received)
      assert is_integer(stats.bytes_sent)
      assert stats.chaos_config.delay_ms == 0
    end
  end

  describe "handle_info/2 - heartbeat" do
    test "sends periodic heartbeat messages", %{socket: socket} do
      # Trigger heartbeat manually
      send(socket.channel_pid, :heartbeat)

      assert_push "heartbeat", payload
      assert %DateTime{} = payload.timestamp
      assert is_integer(payload.uptime_ms)
      assert payload.message_count >= 0
      assert payload.session_id == "test-session"
    end
  end
end
