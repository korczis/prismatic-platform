defmodule PrismaticWeb.Demo.DdDemoLiveTest do
  @moduledoc """
  Tests for the DD case walkthrough demo LiveView.
  """

  use ExUnit.Case, async: false

  alias Phoenix.LiveView.Socket
  alias Prismatic.Demo.SimulationEngine
  alias PrismaticWeb.Demo.DdDemoLive

  setup do
    case GenServer.whereis(SimulationEngine) do
      nil -> {:ok, _} = SimulationEngine.start_link([])
      _pid -> :ok
    end

    :ok
  end

  test "module is a LiveView" do
    assert function_exported?(DdDemoLive, :mount, 3)
    assert function_exported?(DdDemoLive, :render, 1)
  end

  test "mount auto-runs DD simulation" do
    socket = %Socket{assigns: %{__changed__: %{}, flash: %{}}}
    {:ok, socket} = DdDemoLive.mount(%{}, %{}, socket)

    assert socket.assigns.page_title == "Due Diligence Demo"
    assert socket.assigns.result
    assert socket.assigns.result._trace.simulated == true
    assert socket.assigns.active_tab == "overview"
  end

  test "switch_tab changes active tab" do
    socket = %Socket{assigns: %{__changed__: %{}, flash: %{}}}
    {:ok, socket} = DdDemoLive.mount(%{}, %{}, socket)

    {:noreply, socket} = DdDemoLive.handle_event("switch_tab", %{"tab" => "directors"}, socket)
    assert socket.assigns.active_tab == "directors"
  end
end
