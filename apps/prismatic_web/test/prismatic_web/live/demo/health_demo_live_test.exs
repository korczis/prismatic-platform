defmodule PrismaticWeb.Demo.HealthDemoLiveTest do
  use ExUnit.Case, async: true

  alias Phoenix.LiveView.Socket
  alias PrismaticWeb.Demo.HealthDemoLive

  test "module is a LiveView" do
    assert function_exported?(HealthDemoLive, :mount, 3)
    assert function_exported?(HealthDemoLive, :render, 1)
  end

  test "mount assigns stats and health" do
    socket = %Socket{assigns: %{__changed__: %{}, flash: %{}}}
    {:ok, socket} = HealthDemoLive.mount(%{}, %{}, socket)

    assert socket.assigns.page_title == "System Health - Demo"
    assert is_list(socket.assigns.stats)
    assert is_list(socket.assigns.health)
    refute Enum.empty?(socket.assigns.stats)
    refute Enum.empty?(socket.assigns.health)
  end

  test "health metrics have required fields" do
    socket = %Socket{assigns: %{__changed__: %{}, flash: %{}}}
    {:ok, socket} = HealthDemoLive.mount(%{}, %{}, socket)

    for metric <- socket.assigns.health do
      assert Map.has_key?(metric, :name)
      assert Map.has_key?(metric, :value)
      assert Map.has_key?(metric, :status)
      assert Map.has_key?(metric, :description)
    end
  end
end
