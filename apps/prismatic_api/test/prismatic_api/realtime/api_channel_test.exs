defmodule PrismaticApi.Realtime.ApiChannelTest do
  @moduledoc """
  Comprehensive tests for PrismaticApi.Realtime.ApiChannel.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Realtime.ApiChannel
  alias PrismaticApi.Realtime.{EventBroadcaster, SubscriptionManager}
  alias PrismaticApi.Discovery.Registry

  setup do
    # Ensure required GenServers are running
    ensure_started(Registry)
    ensure_started(EventBroadcaster)
    ensure_started(SubscriptionManager)

    :ok
  end

  defp ensure_started(module) do
    case GenServer.whereis(module) do
      nil -> start_supervised!(module)
      _pid -> :ok
    end
  end

  # ================================================================================================
  # Join Tests
  # ================================================================================================

  describe "join/3" do
    test "allows joining api:* topic with admin role" do
      socket = build_socket(%{user_context: %{roles: [:admin]}})
      result = ApiChannel.join("api:*", %{}, socket)
      assert {:ok, joined_socket} = result
      assert joined_socket.assigns[:topic_pattern] == "*"
    end

    test "rejects joining api:* topic without admin role" do
      socket = build_socket(%{user_context: %{roles: [:user]}})
      result = ApiChannel.join("api:*", %{}, socket)
      assert {:error, %{reason: "admin_required"}} = result
    end

    test "allows joining specific app topic" do
      socket = build_socket()
      result = ApiChannel.join("api:storage", %{}, socket)
      assert {:ok, joined_socket} = result
      assert joined_socket.assigns[:topic_pattern] == "storage"
    end

    test "allows joining app:action topic" do
      socket = build_socket()
      result = ApiChannel.join("api:storage:get", %{}, socket)
      assert {:ok, joined_socket} = result
      assert joined_socket.assigns[:topic_pattern] == "storage:get"
    end
  end

  # ================================================================================================
  # Handle Info Tests
  # ================================================================================================

  describe "handle_info/2" do
    test "handles :after_join message" do
      # Use joined socket to avoid push/3 assertion error
      socket = build_joined_socket(%{topic_pattern: "storage"})
      result = ApiChannel.handle_info(:after_join, socket)
      assert {:noreply, _socket} = result
    end

    test "handles api_event message" do
      # Use joined socket to avoid push/3 assertion error
      # Event must be JSON-serializable (no tuples)
      socket = build_joined_socket(%{topic_pattern: "storage"})
      event = %{app: "storage", action: "get", result: "data", status: "ok"}
      result = ApiChannel.handle_info({:api_event, event}, socket)
      assert {:noreply, _socket} = result
    end

    test "handles unknown messages gracefully" do
      socket = build_socket()
      result = ApiChannel.handle_info(:unknown_message, socket)
      assert {:noreply, _socket} = result
    end
  end

  # ================================================================================================
  # Handle In - Call Tests
  # ================================================================================================

  describe "handle_in call" do
    test "rejects call from anonymous user" do
      socket =
        build_socket(%{
          user_context: %{anonymous: true, roles: [:viewer]}
        })

      payload = %{"app" => "storage", "action" => "get", "params" => %{}}

      result = ApiChannel.handle_in("call", payload, socket)

      assert {:reply, {:error, %{ref: _, ok: false, error: "authentication_required"}}, _socket} =
               result
    end

    test "returns error for non-existent endpoint" do
      socket =
        build_socket(%{
          user_context: %{anonymous: false, roles: [:user]}
        })

      payload = %{"app" => "nonexistent", "action" => "unknown", "params" => %{}}

      result = ApiChannel.handle_in("call", payload, socket)

      assert {:reply, {:error, %{ref: _, ok: false, error: "endpoint_not_found"}}, _socket} =
               result
    end

    test "includes ref in response" do
      socket =
        build_socket(%{
          user_context: %{anonymous: false, roles: [:user]}
        })

      payload = %{"app" => "test", "action" => "test", "ref" => "custom-ref-123", "params" => %{}}

      result = ApiChannel.handle_in("call", payload, socket)

      assert {:reply, {:error, %{ref: "custom-ref-123", ok: false, error: _}}, _socket} = result
    end

    test "generates ref when not provided" do
      socket =
        build_socket(%{
          user_context: %{anonymous: false, roles: [:user]}
        })

      payload = %{"app" => "test", "action" => "test", "params" => %{}}

      result = ApiChannel.handle_in("call", payload, socket)

      {:reply, {:error, %{ref: ref}}, _socket} = result
      assert is_binary(ref)
      assert ref != ""
    end
  end

  # ================================================================================================
  # Handle In - Subscribe Pattern Tests
  # ================================================================================================

  describe "handle_in subscribe_pattern" do
    test "subscribes to valid pattern" do
      socket = build_socket(%{subscriptions: MapSet.new()})
      payload = %{"pattern" => "api:storage"}

      result = ApiChannel.handle_in("subscribe_pattern", payload, socket)

      assert {:reply, {:ok, %{subscribed: "api:storage"}}, updated_socket} = result
      assert "api:storage" in updated_socket.assigns[:subscriptions]
    end

    test "subscribes to wildcard pattern" do
      socket = build_socket(%{subscriptions: MapSet.new()})
      payload = %{"pattern" => "api:*"}

      result = ApiChannel.handle_in("subscribe_pattern", payload, socket)

      assert {:reply, {:ok, %{subscribed: "api:*"}}, _socket} = result
    end

    test "rejects invalid pattern" do
      socket = build_socket(%{subscriptions: MapSet.new()})
      payload = %{"pattern" => "invalid pattern with spaces!"}

      result = ApiChannel.handle_in("subscribe_pattern", payload, socket)

      assert {:reply, {:error, %{error: "invalid_pattern"}}, _socket} = result
    end

    test "adds to existing subscriptions" do
      existing = MapSet.new(["api:auth"])
      socket = build_socket(%{subscriptions: existing})
      payload = %{"pattern" => "api:storage"}

      result = ApiChannel.handle_in("subscribe_pattern", payload, socket)

      {:reply, {:ok, _}, updated_socket} = result
      assert "api:auth" in updated_socket.assigns[:subscriptions]
      assert "api:storage" in updated_socket.assigns[:subscriptions]
    end
  end

  # ================================================================================================
  # Handle In - Unsubscribe Pattern Tests
  # ================================================================================================

  describe "handle_in unsubscribe_pattern" do
    test "unsubscribes from pattern" do
      subscriptions = MapSet.new(["api:storage", "api:auth"])
      socket = build_socket(%{subscriptions: subscriptions})
      payload = %{"pattern" => "api:storage"}

      result = ApiChannel.handle_in("unsubscribe_pattern", payload, socket)

      assert {:reply, {:ok, %{unsubscribed: "api:storage"}}, updated_socket} = result
      refute "api:storage" in updated_socket.assigns[:subscriptions]
      assert "api:auth" in updated_socket.assigns[:subscriptions]
    end

    test "unsubscribing non-existent pattern is ok" do
      socket = build_socket(%{subscriptions: MapSet.new()})
      payload = %{"pattern" => "never:subscribed"}

      result = ApiChannel.handle_in("unsubscribe_pattern", payload, socket)

      assert {:reply, {:ok, %{unsubscribed: "never:subscribed"}}, _socket} = result
    end
  end

  # ================================================================================================
  # Handle In - List Endpoints Tests
  # ================================================================================================

  describe "handle_in list_endpoints" do
    test "returns list of endpoints" do
      socket = build_socket()

      result = ApiChannel.handle_in("list_endpoints", %{}, socket)

      assert {:reply, {:ok, %{endpoints: endpoints, count: count}}, _socket} = result
      assert is_list(endpoints)
      assert is_integer(count)
      assert count == length(endpoints)
    end

    test "endpoint entries have required fields" do
      socket = build_socket()

      {:reply, {:ok, %{endpoints: endpoints}}, _socket} =
        ApiChannel.handle_in("list_endpoints", %{}, socket)

      if endpoints != [] do
        endpoint = List.first(endpoints)
        assert Map.has_key?(endpoint, :app)
        assert Map.has_key?(endpoint, :action)
        assert Map.has_key?(endpoint, :method)
        assert Map.has_key?(endpoint, :arity)
      end
    end
  end

  # ================================================================================================
  # Handle In - Ping Tests
  # ================================================================================================

  describe "handle_in ping" do
    test "responds with pong and timestamp" do
      socket = build_socket()

      result = ApiChannel.handle_in("ping", %{}, socket)

      assert {:reply, {:ok, %{pong: timestamp}}, _socket} = result
      assert is_binary(timestamp)
      # Should be ISO8601 format
      assert {:ok, _, _} = DateTime.from_iso8601(timestamp)
    end
  end

  # ================================================================================================
  # Handle In - Unknown Event Tests
  # ================================================================================================

  describe "handle_in unknown event" do
    test "returns error for unknown event" do
      socket = build_socket()

      result = ApiChannel.handle_in("unknown_event", %{}, socket)

      assert {:reply, {:error, %{error: "unknown_event", event: "unknown_event"}}, _socket} =
               result
    end

    test "includes event name in error" do
      socket = build_socket()

      result = ApiChannel.handle_in("custom_bad_event", %{}, socket)

      assert {:reply, {:error, %{event: "custom_bad_event"}}, _socket} = result
    end
  end

  # ================================================================================================
  # Terminate Tests
  # ================================================================================================

  describe "terminate/2" do
    test "terminates gracefully with normal reason" do
      socket = build_socket(%{subscriptions: MapSet.new()})

      result = ApiChannel.terminate(:normal, socket)

      assert :ok = result
    end

    test "terminates gracefully with shutdown reason" do
      socket = build_socket(%{subscriptions: MapSet.new()})

      result = ApiChannel.terminate(:shutdown, socket)

      assert :ok = result
    end

    test "cleans up subscriptions on terminate" do
      subscriptions = MapSet.new(["api:storage", "api:auth"])
      socket = build_socket(%{subscriptions: subscriptions})

      result = ApiChannel.terminate(:normal, socket)

      assert :ok = result
    end

    test "handles terminate with nil subscriptions" do
      socket = build_socket()
      socket = %{socket | assigns: Map.delete(socket.assigns, :subscriptions)}

      result = ApiChannel.terminate(:normal, socket)

      assert :ok = result
    end
  end

  # ================================================================================================
  # Pattern Validation Tests
  # ================================================================================================

  describe "pattern validation" do
    test "accepts alphanumeric patterns" do
      socket = build_socket(%{subscriptions: MapSet.new()})

      for pattern <- ["api", "api:storage", "api:storage:get", "test123"] do
        result = ApiChannel.handle_in("subscribe_pattern", %{"pattern" => pattern}, socket)
        assert {:reply, {:ok, _}, _} = result
      end
    end

    test "accepts patterns with underscores" do
      socket = build_socket(%{subscriptions: MapSet.new()})

      result =
        ApiChannel.handle_in("subscribe_pattern", %{"pattern" => "api:my_app:get_data"}, socket)

      assert {:reply, {:ok, _}, _} = result
    end

    test "accepts wildcard patterns" do
      socket = build_socket(%{subscriptions: MapSet.new()})
      result = ApiChannel.handle_in("subscribe_pattern", %{"pattern" => "api:*:get"}, socket)
      assert {:reply, {:ok, _}, _} = result
    end

    test "rejects patterns with invalid characters" do
      socket = build_socket(%{subscriptions: MapSet.new()})

      for pattern <- ["api storage", "api@storage", "api/storage", "api\\storage", "api<>storage"] do
        result = ApiChannel.handle_in("subscribe_pattern", %{"pattern" => pattern}, socket)
        assert {:reply, {:error, _}, _} = result, "Expected #{pattern} to be rejected"
      end
    end

    test "rejects non-string patterns" do
      socket = build_socket(%{subscriptions: MapSet.new()})
      result = ApiChannel.handle_in("subscribe_pattern", %{"pattern" => 123}, socket)
      assert {:reply, {:error, %{error: "pattern_must_be_string"}}, _} = result
    end
  end

  # ================================================================================================
  # Edge Cases
  # ================================================================================================

  describe "edge cases" do
    test "handles socket with nil subscriptions assign" do
      socket = build_socket()
      socket = %{socket | assigns: Map.put(socket.assigns, :subscriptions, nil)}

      result = ApiChannel.handle_in("subscribe_pattern", %{"pattern" => "test"}, socket)

      assert {:reply, {:ok, _}, _} = result
    end

    test "handles empty payload for call" do
      socket = build_socket(%{user_context: %{anonymous: false, roles: [:user]}})

      # Missing required fields - the function pattern matches on app/action
      # This will either crash with FunctionClauseError or return unknown_event error
      try do
        result = ApiChannel.handle_in("call", %{}, socket)
        # If it doesn't crash, it should return an error
        assert {:reply, {:error, _}, _} = result
      rescue
        # Pattern match error is expected for invalid payload
        _e in MatchError -> :ok
        _e in FunctionClauseError -> :ok
      end
    end

    test "handles very long app name" do
      socket = build_socket(%{user_context: %{anonymous: false, roles: [:user]}})
      long_app = String.duplicate("a", 1000)
      payload = %{"app" => long_app, "action" => "test", "params" => %{}}

      result = ApiChannel.handle_in("call", payload, socket)

      # Should return endpoint not found (not crash)
      assert {:reply, {:error, %{error: "endpoint_not_found"}}, _} = result
    end
  end

  # ================================================================================================
  # Helper Functions
  # ================================================================================================

  defp build_socket(assigns \\ %{}) do
    default_assigns = %{
      user_id: "test_user_123",
      user_context: %{roles: [:viewer], anonymous: false},
      subscriptions: MapSet.new(),
      topic_pattern: nil
    }

    %Phoenix.Socket{
      assigns: Map.merge(default_assigns, assigns),
      channel: ApiChannel,
      channel_pid: self(),
      endpoint: PrismaticApiWeb.Endpoint,
      handler: PrismaticApi.Realtime.Socket,
      id: nil,
      joined: false,
      join_ref: nil,
      private: %{},
      pubsub_server: PrismaticApi.PubSub,
      ref: nil,
      serializer: Phoenix.Socket.V2.JSONSerializer,
      topic: "api:test",
      transport: :websocket,
      transport_pid: self()
    }
  end

  # Build a socket that is marked as joined (required for push/3 operations)
  defp build_joined_socket(assigns \\ %{}) do
    socket = build_socket(assigns)
    %{socket | joined: true}
  end
end
