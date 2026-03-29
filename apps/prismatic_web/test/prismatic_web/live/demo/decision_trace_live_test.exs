defmodule PrismaticWeb.Demo.DecisionTraceLiveTest do
  @moduledoc """
  Tests for the decision trace explorer LiveView.
  """

  use ExUnit.Case, async: true

  alias Phoenix.LiveView.Socket
  alias PrismaticWeb.Demo.DecisionTraceLive

  test "module exists and is a LiveView" do
    assert Code.ensure_loaded?(DecisionTraceLive)
    assert function_exported?(DecisionTraceLive, :mount, 3)
    assert function_exported?(DecisionTraceLive, :render, 1)
  end

  test "mount returns ok tuple with default assigns" do
    socket = %Socket{
      assigns: %{__changed__: %{}, flash: %{}}
    }

    assert {:ok, socket} = DecisionTraceLive.mount(%{}, %{}, socket)
    assert socket.assigns.page_title == "Decision Trace - Demo"
    assert socket.assigns.selected_scenario == :osint_email
    assert socket.assigns.result == nil
    assert socket.assigns.running == false
  end

  test "handle_params with scenario id updates selection" do
    socket = %Socket{
      assigns: %{
        __changed__: %{},
        flash: %{},
        selected_scenario: :osint_email,
        result: nil,
        running: false,
        page_title: "Decision Trace - Demo"
      }
    }

    {:noreply, socket} =
      DecisionTraceLive.handle_params(%{"id" => "dd-company"}, "/demo/decision-trace/dd-company", socket)

    assert socket.assigns.selected_scenario == :dd_company
  end

  test "handle_event select_scenario changes scenario" do
    socket = %Socket{
      assigns: %{
        __changed__: %{},
        flash: %{},
        selected_scenario: :osint_email,
        result: nil,
        running: false
      }
    }

    {:noreply, socket} = DecisionTraceLive.handle_event("select_scenario", %{"scenario" => "agent_decision"}, socket)
    assert socket.assigns.selected_scenario == :agent_decision
    assert socket.assigns.result == nil
  end
end
