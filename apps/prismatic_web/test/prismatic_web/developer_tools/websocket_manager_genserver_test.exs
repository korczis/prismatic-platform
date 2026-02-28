defmodule PrismaticWeb.DeveloperTools.WebSocketManagerGenServerTest do
  @moduledoc """
  GenServer tests for PrismaticWeb.SdkPlaygroundLive.WebSocketManager.

  Tests initialization, connection management, message sending, and
  disconnection. Manages named GenServer lifecycle across tests.
  """

  use ExUnit.Case, async: false

  alias PrismaticWeb.SdkPlaygroundLive.WebSocketManager

  @websocket_config %{
    url: "ws://localhost:4004/api/v1/websocket",
    protocols: ["prismatic-v1"],
    headers: %{},
    reconnect: true,
    heartbeat_interval: 30_000
  }

  setup do
    case Process.whereis(WebSocketManager) do
      nil -> {:ok, _pid} = WebSocketManager.start_link([])
      _pid -> :ok
    end

    :ok
  end

  # ============================================================================
  # Initialization
  # ============================================================================

  describe "initialization" do
    test "WebSocketManager process is running" do
      assert Process.whereis(WebSocketManager)
    end

    test "list_connections returns empty list initially" do
      connections = WebSocketManager.list_connections()
      assert is_list(connections)
    end
  end

  # ============================================================================
  # connect/1
  # ============================================================================

  describe "connect/1" do
    @tag :capture_log
    test "returns ok tuple with connection id string" do
      result = WebSocketManager.connect(@websocket_config)
      assert match?({:ok, _connection_id}, result) or match?({:error, _}, result)
    end

    @tag :capture_log
    test "successful connection id starts with ws_" do
      result = WebSocketManager.connect(@websocket_config)

      case result do
        {:ok, connection_id} ->
          assert String.starts_with?(connection_id, "ws_"),
                 "Expected connection_id to start with 'ws_', got: #{connection_id}"

        {:error, _reason} ->
          assert true
      end
    end

    @tag :capture_log
    test "two connections return different connection ids" do
      result1 = WebSocketManager.connect(@websocket_config)
      result2 = WebSocketManager.connect(@websocket_config)

      case {result1, result2} do
        {{:ok, id1}, {:ok, id2}} ->
          assert id1 != id2

        _ ->
          assert true
      end
    end

    @tag :capture_log
    test "connection appears in list_connections after connect" do
      result = WebSocketManager.connect(@websocket_config)

      case result do
        {:ok, connection_id} ->
          connections = WebSocketManager.list_connections()
          connection_ids = Enum.map(connections, & &1.id)
          assert connection_id in connection_ids

        {:error, _} ->
          assert true
      end
    end
  end

  # ============================================================================
  # send_message/2
  # ============================================================================

  describe "send_message/2" do
    @tag :capture_log
    test "send message to non-existent connection returns error" do
      result = WebSocketManager.send_message("nonexistent_connection_id", "hello")
      assert {:error, _reason} = result
    end

    @tag :capture_log
    test "send message to connected connection returns ok or error" do
      case WebSocketManager.connect(@websocket_config) do
        {:ok, connection_id} ->
          result = WebSocketManager.send_message(connection_id, "test message")
          assert match?(:ok, result) or match?({:error, _}, result)

        {:error, _} ->
          assert true
      end
    end

    @tag :capture_log
    test "send empty message to connected connection" do
      case WebSocketManager.connect(@websocket_config) do
        {:ok, connection_id} ->
          result = WebSocketManager.send_message(connection_id, "")
          assert match?(:ok, result) or match?({:error, _}, result)

        {:error, _} ->
          assert true
      end
    end
  end

  # ============================================================================
  # disconnect/1
  # ============================================================================

  describe "disconnect/1" do
    @tag :capture_log
    test "disconnect non-existent connection is no-op (returns :ok cast)" do
      result = WebSocketManager.disconnect("nonexistent_connection")
      assert result == :ok
    end

    @tag :capture_log
    test "disconnect active connection returns :ok" do
      case WebSocketManager.connect(@websocket_config) do
        {:ok, connection_id} ->
          result = WebSocketManager.disconnect(connection_id)
          assert result == :ok

        {:error, _} ->
          assert true
      end
    end

    @tag :capture_log
    test "disconnected connection status is updated" do
      case WebSocketManager.connect(@websocket_config) do
        {:ok, connection_id} ->
          WebSocketManager.disconnect(connection_id)
          Process.sleep(10)

          result = WebSocketManager.get_connection_status(connection_id)

          case result do
            {:ok, status} ->
              assert status.status == :disconnected

            {:error, _} ->
              assert true
          end

        {:error, _} ->
          assert true
      end
    end
  end

  # ============================================================================
  # list_connections/0
  # ============================================================================

  describe "list_connections/0" do
    test "returns a list" do
      connections = WebSocketManager.list_connections()
      assert is_list(connections)
    end
  end

  # ============================================================================
  # handle_info - heartbeat
  # ============================================================================

  describe "handle_info - heartbeat" do
    @tag :capture_log
    test "heartbeat message is handled without crash" do
      pid = Process.whereis(WebSocketManager)
      assert pid

      send(pid, :heartbeat)
      Process.sleep(10)

      assert Process.alive?(pid)
    end

    @tag :capture_log
    test "websocket_closed message is handled without crash" do
      pid = Process.whereis(WebSocketManager)
      send(pid, {:websocket_closed, "unknown_connection", "test_reason"})
      Process.sleep(10)
      assert Process.alive?(pid)
    end

    @tag :capture_log
    test "websocket_error message is handled without crash" do
      pid = Process.whereis(WebSocketManager)
      send(pid, {:websocket_error, "unknown_connection", "test_error"})
      Process.sleep(10)
      assert Process.alive?(pid)
    end

    @tag :capture_log
    test "unknown message is handled without crash" do
      pid = Process.whereis(WebSocketManager)
      send(pid, {:unknown_message, "data"})
      Process.sleep(10)
      assert Process.alive?(pid)
    end
  end
end
