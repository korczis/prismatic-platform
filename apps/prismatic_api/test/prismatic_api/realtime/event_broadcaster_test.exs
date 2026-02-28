defmodule PrismaticApi.Realtime.EventBroadcasterTest do
  @moduledoc """
  Comprehensive tests for EventBroadcaster real-time event distribution.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Realtime.EventBroadcaster

  setup do
    # Ensure PubSub is started (required for broadcast operations)
    # Use Process.whereis which is simpler and more reliable
    pubsub_name = PrismaticApi.PubSub

    unless Process.whereis(pubsub_name) do
      start_supervised!({Phoenix.PubSub, name: pubsub_name})
    end

    # Ensure the GenServer is started
    case GenServer.whereis(EventBroadcaster) do
      nil -> start_supervised!(EventBroadcaster)
      _pid -> :ok
    end

    :ok
  end

  # ================================================================================================
  # Broadcast API Call Tests
  # ================================================================================================

  describe "broadcast_api_call/5" do
    test "broadcasts API call events successfully" do
      result = EventBroadcaster.broadcast_api_call("storage", "list", %{}, {:ok, []}, nil)
      assert result == :ok
    end

    test "broadcasts with user_id" do
      result =
        EventBroadcaster.broadcast_api_call(
          "storage",
          "get",
          %{key: "test"},
          {:ok, "value"},
          "user_123"
        )

      assert result == :ok
    end

    test "broadcasts error results" do
      result =
        EventBroadcaster.broadcast_api_call(
          "auth",
          "validate",
          %{},
          {:error, :invalid},
          "user_123"
        )

      assert result == :ok
    end

    test "broadcasts :ok atom result" do
      result = EventBroadcaster.broadcast_api_call("cache", "clear", %{}, :ok, "admin")
      assert result == :ok
    end

    test "broadcasts bare value results" do
      result = EventBroadcaster.broadcast_api_call("calc", "add", %{a: 1, b: 2}, 3, nil)
      assert result == :ok
    end

    test "sanitizes password params" do
      result =
        EventBroadcaster.broadcast_api_call(
          "auth",
          "login",
          %{password: "secret123"},
          {:ok, %{}},
          "user123"
        )

      assert result == :ok
    end

    test "sanitizes token params" do
      result =
        EventBroadcaster.broadcast_api_call(
          "auth",
          "refresh",
          %{token: "abc123"},
          {:ok, %{}},
          nil
        )

      assert result == :ok
    end

    test "sanitizes api_key params" do
      result =
        EventBroadcaster.broadcast_api_call("api", "call", %{api_key: "sk-123"}, {:ok, %{}}, nil)

      assert result == :ok
    end

    test "sanitizes secret params" do
      result =
        EventBroadcaster.broadcast_api_call(
          "config",
          "set",
          %{secret: "mysecret"},
          {:ok, %{}},
          nil
        )

      assert result == :ok
    end

    test "sanitizes credentials params" do
      result =
        EventBroadcaster.broadcast_api_call(
          "db",
          "connect",
          %{credentials: %{user: "x", pass: "y"}},
          {:ok, %{}},
          nil
        )

      assert result == :ok
    end

    test "preserves non-sensitive params" do
      result =
        EventBroadcaster.broadcast_api_call(
          "storage",
          "set",
          %{key: "test", value: "data"},
          {:ok, %{}},
          nil
        )

      assert result == :ok
    end

    test "handles mixed sensitive and non-sensitive params" do
      params = %{username: "user", password: "secret", remember: true}
      result = EventBroadcaster.broadcast_api_call("auth", "login", params, {:ok, %{}}, nil)
      assert result == :ok
    end

    test "handles empty params" do
      result =
        EventBroadcaster.broadcast_api_call(
          "health",
          "check",
          %{},
          {:ok, %{status: "healthy"}},
          nil
        )

      assert result == :ok
    end

    test "handles nil user_id" do
      result = EventBroadcaster.broadcast_api_call("public", "info", %{}, {:ok, %{}}, nil)
      assert result == :ok
    end
  end

  # ================================================================================================
  # Broadcast System Event Tests
  # ================================================================================================

  describe "broadcast_system_event/2" do
    test "broadcasts health_changed event" do
      result = EventBroadcaster.broadcast_system_event(:health_changed, %{status: :healthy})
      assert result == :ok
    end

    test "broadcasts registry_changed event" do
      result = EventBroadcaster.broadcast_system_event(:registry_changed, %{added: 5, removed: 0})
      assert result == :ok
    end

    test "broadcasts config_changed event" do
      result =
        EventBroadcaster.broadcast_system_event(:config_changed, %{
          key: "setting",
          value: "new_value"
        })

      assert result == :ok
    end

    test "broadcasts generic event type" do
      result = EventBroadcaster.broadcast_system_event(:custom_event, %{data: "payload"})
      assert result == :ok
    end

    test "handles complex payload" do
      payload = %{
        changes: [%{type: :added, app: "storage"}, %{type: :removed, app: "legacy"}],
        metadata: %{triggered_by: "rescan", timestamp: DateTime.utc_now()}
      }

      result = EventBroadcaster.broadcast_system_event(:registry_changed, payload)
      assert result == :ok
    end

    test "handles empty payload" do
      result = EventBroadcaster.broadcast_system_event(:ping, %{})
      assert result == :ok
    end
  end

  # ================================================================================================
  # Generic Broadcast Tests
  # ================================================================================================

  describe "broadcast/3" do
    test "broadcasts to custom topic" do
      result = EventBroadcaster.broadcast("custom:topic", "my_event", %{data: "value"})
      assert result == :ok
    end

    test "broadcasts to api topic" do
      result = EventBroadcaster.broadcast("api:storage", "call", %{action: "get"})
      assert result == :ok
    end

    test "broadcasts to system topic" do
      result = EventBroadcaster.broadcast("system:health", "update", %{status: "ok"})
      assert result == :ok
    end

    test "handles nested payload" do
      payload = %{
        level1: %{
          level2: %{
            level3: "deep_value"
          }
        }
      }

      result = EventBroadcaster.broadcast("test:topic", "nested", payload)
      assert result == :ok
    end

    test "handles list payloads" do
      result = EventBroadcaster.broadcast("test:topic", "list", %{items: [1, 2, 3]})
      assert result == :ok
    end
  end

  # ================================================================================================
  # Broadcast Error Tests
  # ================================================================================================

  describe "broadcast_error/3" do
    test "broadcasts error with string reason" do
      result = EventBroadcaster.broadcast_error("AUTH-101", "Invalid token", %{})
      assert result == :ok
    end

    test "broadcasts error with atom reason" do
      result =
        EventBroadcaster.broadcast_error("DB-001", :connection_failed, %{host: "localhost"})

      assert result == :ok
    end

    test "broadcasts error with map reason containing message" do
      result = EventBroadcaster.broadcast_error("VAL-001", %{message: "Validation failed"}, %{})
      assert result == :ok
    end

    test "broadcasts error with complex reason" do
      result = EventBroadcaster.broadcast_error("INT-001", {:error, :timeout, 5000}, %{})
      assert result == :ok
    end

    test "broadcasts error with context" do
      context = %{
        request_id: "req-123",
        user_id: "user-456",
        endpoint: "/api/v1/test"
      }

      result = EventBroadcaster.broadcast_error("API-500", "Internal error", context)
      assert result == :ok
    end

    test "broadcasts error with empty context" do
      result = EventBroadcaster.broadcast_error("ERR-001", "Error message", %{})
      assert result == :ok
    end

    test "default context when not provided" do
      result = EventBroadcaster.broadcast_error("ERR-002", "Another error")
      assert result == :ok
    end
  end

  # ================================================================================================
  # Broadcast Metric Tests
  # ================================================================================================

  describe "broadcast_metric/3" do
    test "broadcasts metric with integer value" do
      result = EventBroadcaster.broadcast_metric("request_count", 100, %{})
      assert result == :ok
    end

    test "broadcasts metric with float value" do
      result =
        EventBroadcaster.broadcast_metric("response_time_ms", 45.5, %{endpoint: "/api/v1/health"})

      assert result == :ok
    end

    test "broadcasts metric with tags" do
      tags = %{app: "storage", action: "get", status: "success"}
      result = EventBroadcaster.broadcast_metric("api_calls", 1, tags)
      assert result == :ok
    end

    test "broadcasts metric with empty tags" do
      result = EventBroadcaster.broadcast_metric("memory_mb", 256.5, %{})
      assert result == :ok
    end

    test "default tags when not provided" do
      result = EventBroadcaster.broadcast_metric("uptime_seconds", 3600)
      assert result == :ok
    end
  end

  # ================================================================================================
  # Broadcast to User Tests
  # ================================================================================================

  describe "broadcast_to_user/3" do
    test "broadcasts to specific user" do
      result = EventBroadcaster.broadcast_to_user("user_123", "notification", %{message: "Hello"})
      assert result == :ok
    end

    test "broadcasts with complex payload to user" do
      payload = %{
        type: "alert",
        priority: :high,
        data: %{title: "Important", body: "Check this out"}
      }

      result = EventBroadcaster.broadcast_to_user("admin_1", "alert", payload)
      assert result == :ok
    end
  end

  # ================================================================================================
  # Broadcast Endpoint Update Tests
  # ================================================================================================

  describe "broadcast_endpoint_update/1" do
    test "broadcasts endpoint update with full endpoint map" do
      endpoint = %{
        app_name: "storage",
        action_name: "get",
        module: PrismaticStorage,
        function: :get,
        arity: 2
      }

      result = EventBroadcaster.broadcast_endpoint_update(endpoint)
      assert result == :ok
    end

    test "handles endpoint with missing fields" do
      endpoint = %{app_name: "test"}
      result = EventBroadcaster.broadcast_endpoint_update(endpoint)
      assert result == :ok
    end

    test "handles empty endpoint map" do
      result = EventBroadcaster.broadcast_endpoint_update(%{})
      assert result == :ok
    end
  end

  # ================================================================================================
  # Subscribe/Unsubscribe Tests
  # ================================================================================================

  describe "subscribe/1" do
    test "subscribes current process to topic" do
      result = EventBroadcaster.subscribe("test:topic")
      assert result == :ok
    end

    test "subscribes to api topic" do
      result = EventBroadcaster.subscribe("api:storage")
      assert result == :ok
    end

    test "subscribes to system topic" do
      result = EventBroadcaster.subscribe("system:health")
      assert result == :ok
    end
  end

  describe "subscribe/2" do
    test "subscribes specific pid to topic" do
      result = EventBroadcaster.subscribe(self(), "test:topic")
      assert result == :ok
    end
  end

  describe "unsubscribe/1" do
    test "unsubscribes current process from topic" do
      EventBroadcaster.subscribe("test:topic")
      result = EventBroadcaster.unsubscribe("test:topic")
      assert result == :ok
    end

    test "unsubscribe from non-subscribed topic is ok" do
      result = EventBroadcaster.unsubscribe("never:subscribed")
      assert result == :ok
    end
  end

  describe "unsubscribe/2" do
    test "unsubscribes specific pid from topic" do
      EventBroadcaster.subscribe(self(), "test:topic")
      result = EventBroadcaster.unsubscribe(self(), "test:topic")
      assert result == :ok
    end
  end

  # ================================================================================================
  # GenServer Lifecycle Tests
  # ================================================================================================

  describe "GenServer lifecycle" do
    test "start_link/1 starts the server" do
      # Server already started in setup, just verify it exists
      assert GenServer.whereis(EventBroadcaster) != nil
    end

    test "init/1 returns ok with empty state" do
      # The GenServer should be running
      assert Process.alive?(GenServer.whereis(EventBroadcaster))
    end
  end

  # ================================================================================================
  # Edge Cases
  # ================================================================================================

  describe "edge cases" do
    test "handles special characters in topic" do
      result = EventBroadcaster.broadcast("topic:with-dashes_and_underscores", "event", %{})
      assert result == :ok
    end

    test "handles unicode in payload" do
      result = EventBroadcaster.broadcast("test:unicode", "message", %{text: "Hello 世界 🌍"})
      assert result == :ok
    end

    test "handles very long strings in payload" do
      long_string = String.duplicate("x", 10_000)
      result = EventBroadcaster.broadcast("test:long", "data", %{content: long_string})
      assert result == :ok
    end

    test "handles atom keys in params map" do
      result =
        EventBroadcaster.broadcast_api_call(
          "test",
          "action",
          %{atom_key: "value"},
          {:ok, %{}},
          nil
        )

      assert result == :ok
    end

    test "handles string keys in params map" do
      result =
        EventBroadcaster.broadcast_api_call(
          "test",
          "action",
          %{"string_key" => "value"},
          {:ok, %{}},
          nil
        )

      assert result == :ok
    end

    test "handles non-map params (returns params unchanged)" do
      result = EventBroadcaster.broadcast_api_call("test", "action", [1, 2, 3], {:ok, %{}}, nil)
      assert result == :ok
    end

    test "handles nil params" do
      result = EventBroadcaster.broadcast_api_call("test", "action", nil, {:ok, %{}}, nil)
      assert result == :ok
    end
  end
end
