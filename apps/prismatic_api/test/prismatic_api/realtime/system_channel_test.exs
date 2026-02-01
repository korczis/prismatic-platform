defmodule PrismaticApi.Realtime.SystemChannelTest do
  @moduledoc """
  Comprehensive tests for SystemChannel.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Realtime.SystemChannel
  alias PrismaticApi.Discovery.Registry

  setup do
    # Ensure Registry is running
    case GenServer.whereis(Registry) do
      nil -> start_supervised!(Registry)
      _pid -> :ok
    end

    :ok
  end

  describe "join/3" do
    test "allows joining system:health topic" do
      socket = build_socket()
      result = SystemChannel.join("system:health", %{}, socket)
      assert {:ok, joined_socket} = result
      assert joined_socket.assigns[:system_topic] == "health"
    end

    test "allows joining system:metrics topic" do
      socket = build_socket()
      result = SystemChannel.join("system:metrics", %{}, socket)
      assert {:ok, _} = result
    end

    test "allows joining system:registry topic" do
      socket = build_socket()
      result = SystemChannel.join("system:registry", %{}, socket)
      assert {:ok, _} = result
    end

    test "requires admin for system:config topic" do
      socket = build_socket(%{user_context: %{roles: [:user]}})
      result = SystemChannel.join("system:config", %{}, socket)
      assert {:error, %{reason: "admin_required"}} = result
    end

    test "allows admin to join system:config topic" do
      socket = build_socket(%{user_context: %{roles: [:admin]}})
      result = SystemChannel.join("system:config", %{}, socket)
      assert {:ok, _} = result
    end

    test "rejects unknown subtopic" do
      socket = build_socket()
      result = SystemChannel.join("system:unknown", %{}, socket)
      assert {:error, %{reason: "unknown_topic"}} = result
    end
  end

  describe "handle_in get_health" do
    test "returns health status" do
      socket = build_socket()
      {:ok, socket} = SystemChannel.join("system:health", %{}, socket)

      result = SystemChannel.handle_in("get_health", %{}, socket)
      assert {:reply, {:ok, health}, _socket} = result
      assert is_map(health)
      assert Map.has_key?(health, :status)
    end
  end

  describe "handle_in get_metrics" do
    test "returns current metrics" do
      socket = build_socket()
      {:ok, socket} = SystemChannel.join("system:metrics", %{}, socket)

      result = SystemChannel.handle_in("get_metrics", %{}, socket)
      assert {:reply, {:ok, metrics}, _socket} = result
      assert is_map(metrics)
      assert Map.has_key?(metrics, :timestamp)
    end
  end

  describe "handle_in get_registry" do
    test "returns registry state" do
      socket = build_socket()
      {:ok, socket} = SystemChannel.join("system:registry", %{}, socket)

      result = SystemChannel.handle_in("get_registry", %{}, socket)
      assert {:reply, {:ok, registry}, _socket} = result
      assert is_map(registry)
      assert Map.has_key?(registry, :total_endpoints)
    end
  end

  describe "handle_in subscribe_metric" do
    test "subscribes to specific metric" do
      socket = build_socket()
      {:ok, socket} = SystemChannel.join("system:metrics", %{}, socket)

      result = SystemChannel.handle_in("subscribe_metric", %{"metric" => "request_count"}, socket)
      assert {:reply, {:ok, %{subscribed: "request_count"}}, updated_socket} = result
      assert "request_count" in (updated_socket.assigns[:subscribed_metrics] || MapSet.new())
    end
  end

  describe "handle_in unsubscribe_metric" do
    test "unsubscribes from specific metric" do
      socket = build_socket()
      {:ok, socket} = SystemChannel.join("system:metrics", %{}, socket)

      # Subscribe first
      {:reply, {:ok, _}, socket} =
        SystemChannel.handle_in("subscribe_metric", %{"metric" => "request_count"}, socket)

      # Then unsubscribe
      result =
        SystemChannel.handle_in("unsubscribe_metric", %{"metric" => "request_count"}, socket)

      assert {:reply, {:ok, %{unsubscribed: "request_count"}}, updated_socket} = result
      refute "request_count" in (updated_socket.assigns[:subscribed_metrics] || MapSet.new())
    end
  end

  describe "handle_in rescan_registry" do
    test "requires admin role" do
      socket = build_socket(%{user_context: %{roles: [:user]}})
      {:ok, socket} = SystemChannel.join("system:registry", %{}, socket)

      result = SystemChannel.handle_in("rescan_registry", %{}, socket)
      assert {:reply, {:error, %{error: "admin_required"}}, _socket} = result
    end

    test "allows admin to trigger rescan" do
      socket = build_socket(%{user_context: %{roles: [:admin]}})
      {:ok, socket} = SystemChannel.join("system:registry", %{}, socket)

      result = SystemChannel.handle_in("rescan_registry", %{}, socket)
      assert {:reply, {:ok, %{status: "rescan_initiated"}}, _socket} = result
    end
  end

  describe "handle_in ping" do
    test "responds with pong" do
      socket = build_socket()
      {:ok, socket} = SystemChannel.join("system:health", %{}, socket)

      result = SystemChannel.handle_in("ping", %{}, socket)
      assert {:reply, {:ok, %{pong: pong_time}}, _socket} = result
      assert is_binary(pong_time)
    end
  end

  describe "handle_in unknown event" do
    test "returns error for unknown event" do
      socket = build_socket()
      {:ok, socket} = SystemChannel.join("system:health", %{}, socket)

      result = SystemChannel.handle_in("unknown_event", %{}, socket)
      assert {:reply, {:error, %{error: "unknown_event"}}, _socket} = result
    end
  end

  describe "handle_info" do
    test "handles registry_changed message" do
      socket = build_socket()
      {:ok, socket} = SystemChannel.join("system:registry", %{}, socket)
      # Mark socket as joined and set topic/join_ref for push/3 to work
      socket = %{socket | joined: true, topic: "system:registry", join_ref: "1"}

      result = SystemChannel.handle_info({:registry_changed, %{added: 1}}, socket)
      assert {:noreply, _socket} = result
    end

    test "handles config_changed message" do
      socket = build_socket()

      {:ok, socket} =
        SystemChannel.join(
          "system:config",
          %{},
          Map.put(socket, :assigns, Map.put(socket.assigns, :user_context, %{roles: [:admin]}))
        )

      # Mark socket as joined and set topic/join_ref for push/3 to work
      socket = %{socket | joined: true, topic: "system:config", join_ref: "1"}

      result = SystemChannel.handle_info({:config_changed, %{key: "value"}}, socket)
      assert {:noreply, _socket} = result
    end

    test "handles unknown messages gracefully" do
      socket = build_socket()
      {:ok, socket} = SystemChannel.join("system:health", %{}, socket)

      result = SystemChannel.handle_info(:unknown_message, socket)
      assert {:noreply, _socket} = result
    end
  end

  describe "terminate/2" do
    test "terminates gracefully" do
      socket = build_socket()
      {:ok, socket} = SystemChannel.join("system:health", %{}, socket)

      result = SystemChannel.terminate(:normal, socket)
      assert :ok = result
    end
  end

  defp build_socket(assigns \\ %{}) do
    default_assigns = %{
      user_context: %{roles: [:viewer]},
      subscribed_metrics: MapSet.new()
    }

    %Phoenix.Socket{
      assigns: Map.merge(default_assigns, assigns),
      channel: SystemChannel,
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
      topic: nil,
      transport: :websocket,
      transport_pid: self()
    }
  end
end
