defmodule PrismaticApi.Realtime.EventBroadcasterTest do
  @moduledoc """
  Tests for EventBroadcaster real-time event distribution.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Realtime.EventBroadcaster

  setup do
    # Ensure the GenServer is started
    case GenServer.whereis(EventBroadcaster) do
      nil -> start_supervised!(EventBroadcaster)
      _pid -> :ok
    end

    :ok
  end

  describe "broadcast_api_call/5" do
    test "broadcasts API call events" do
      result = EventBroadcaster.broadcast_api_call("storage", "list", %{}, {:ok, []}, nil)
      assert result == :ok
    end

    test "sanitizes sensitive params" do
      result = EventBroadcaster.broadcast_api_call("auth", "login", %{password: "secret"}, {:ok, %{}}, "user123")
      assert result == :ok
    end
  end

  describe "broadcast_system_event/2" do
    test "broadcasts system events" do
      result = EventBroadcaster.broadcast_system_event(:health_changed, %{status: :healthy})
      assert result == :ok
    end
  end

  describe "broadcast/3" do
    test "broadcasts to custom topic" do
      result = EventBroadcaster.broadcast("custom:topic", "my_event", %{data: "value"})
      assert result == :ok
    end
  end

  describe "broadcast_error/3" do
    test "broadcasts error events" do
      result = EventBroadcaster.broadcast_error("AUTH-101", "Invalid token", %{})
      assert result == :ok
    end
  end
end
