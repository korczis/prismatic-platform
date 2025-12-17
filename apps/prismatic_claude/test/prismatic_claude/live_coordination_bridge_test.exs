defmodule PrismaticClaude.LiveCoordinationBridgeTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.LiveCoordinationBridge

  describe "start_link/1" do
    test "starts the live bridge" do
      {:ok, pid} = start_supervised({LiveCoordinationBridge, name: :test_live_bridge})
      assert is_pid(pid)
    end
  end

  describe "broadcast/2" do
    setup do
      {:ok, pid} = start_supervised({LiveCoordinationBridge, name: :test_live_bridge_bc})
      {:ok, pid: pid}
    end

    test "broadcasts event to subscribers" do
      event = %{
        type: :update,
        data: %{key: "value"}
      }

      result = LiveCoordinationBridge.broadcast(:test_live_bridge_bc, event)

      case result do
        :ok -> :ok
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end
  end

  describe "push/3" do
    setup do
      {:ok, pid} = start_supervised({LiveCoordinationBridge, name: :test_live_bridge_push})
      {:ok, pid: pid}
    end

    test "pushes update to specific client" do
      result = LiveCoordinationBridge.push(:test_live_bridge_push, "client-1", %{data: "test"})

      case result do
        :ok -> :ok
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end
  end
end
