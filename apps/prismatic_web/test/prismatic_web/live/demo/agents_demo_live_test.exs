defmodule PrismaticWeb.Demo.AgentsDemoLiveTest do
  @moduledoc """
  Tests for the multi-agent decision demo LiveView.
  """

  use ExUnit.Case, async: false

  alias Phoenix.LiveView.Socket
  alias Prismatic.Demo.SimulationEngine
  alias PrismaticWeb.Demo.AgentsDemoLive

  setup do
    case GenServer.whereis(SimulationEngine) do
      nil -> {:ok, _} = SimulationEngine.start_link([])
      _pid -> :ok
    end

    :ok
  end

  test "module is a LiveView" do
    assert function_exported?(AgentsDemoLive, :mount, 3)
    assert function_exported?(AgentsDemoLive, :render, 1)
  end

  test "mount auto-runs agent decision simulation" do
    socket = %Socket{assigns: %{__changed__: %{}, flash: %{}}}
    {:ok, socket} = AgentsDemoLive.mount(%{}, %{}, socket)

    assert socket.assigns.page_title == "Agent Decision Demo"
    assert socket.assigns.result
    assert socket.assigns.result._trace.simulated == true
    assert socket.assigns.show_detail == nil
  end

  test "toggle_detail shows agent detail" do
    socket = %Socket{assigns: %{__changed__: %{}, flash: %{}}}
    {:ok, socket} = AgentsDemoLive.mount(%{}, %{}, socket)

    {:noreply, socket} = AgentsDemoLive.handle_event("toggle_detail", %{"agent" => "risk-assessor"}, socket)
    assert socket.assigns.show_detail == "risk-assessor"

    # Toggle off
    {:noreply, socket} = AgentsDemoLive.handle_event("toggle_detail", %{"agent" => "risk-assessor"}, socket)
    assert socket.assigns.show_detail == nil
  end
end
