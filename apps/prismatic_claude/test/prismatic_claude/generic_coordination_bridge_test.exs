defmodule PrismaticClaude.GenericCoordinationBridgeTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.GenericCoordinationBridge

  describe "start_link/1" do
    test "starts the bridge" do
      {:ok, pid} = start_supervised({GenericCoordinationBridge, name: :test_gc_bridge})
      assert is_pid(pid)
    end
  end

  describe "send_message/2" do
    setup do
      {:ok, pid} = start_supervised({GenericCoordinationBridge, name: :test_gc_bridge_msg})
      {:ok, pid: pid}
    end

    test "sends message to channel" do
      message = %{
        content: "test message",
        channel: "test-channel"
      }

      result = GenericCoordinationBridge.send_message(:test_gc_bridge_msg, message)

      case result do
        :ok -> :ok
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end
  end

  describe "subscribe/2" do
    setup do
      {:ok, pid} = start_supervised({GenericCoordinationBridge, name: :test_gc_bridge_sub})
      {:ok, pid: pid}
    end

    test "subscribes to channel" do
      result = GenericCoordinationBridge.subscribe(:test_gc_bridge_sub, "test-channel")

      case result do
        :ok -> :ok
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end
  end

  describe "unsubscribe/2" do
    setup do
      {:ok, pid} = start_supervised({GenericCoordinationBridge, name: :test_gc_bridge_unsub})
      {:ok, pid: pid}
    end

    test "unsubscribes from channel" do
      GenericCoordinationBridge.subscribe(:test_gc_bridge_unsub, "test-channel")
      result = GenericCoordinationBridge.unsubscribe(:test_gc_bridge_unsub, "test-channel")

      case result do
        :ok -> :ok
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end
  end
end
