defmodule PrismaticWeb.Demo.ArchitectureDemoLiveTest do
  use ExUnit.Case, async: true

  alias Phoenix.LiveView.Socket
  alias PrismaticWeb.Demo.ArchitectureDemoLive

  test "module is a LiveView" do
    assert function_exported?(ArchitectureDemoLive, :mount, 3)
    assert function_exported?(ArchitectureDemoLive, :render, 1)
  end

  test "mount assigns domains" do
    socket = %Socket{assigns: %{__changed__: %{}, flash: %{}}}
    {:ok, socket} = ArchitectureDemoLive.mount(%{}, %{}, socket)

    assert socket.assigns.page_title == "Architecture - Demo"
    assert is_list(socket.assigns.domains)
    assert length(socket.assigns.domains) >= 9
    assert socket.assigns.selected_domain == nil
  end

  test "domains have required fields" do
    socket = %Socket{assigns: %{__changed__: %{}, flash: %{}}}
    {:ok, socket} = ArchitectureDemoLive.mount(%{}, %{}, socket)

    for domain <- socket.assigns.domains do
      assert Map.has_key?(domain, :id)
      assert Map.has_key?(domain, :name)
      assert Map.has_key?(domain, :description)
      assert Map.has_key?(domain, :apps)
      assert is_list(domain.apps)
    end
  end

  test "select_domain toggles selection" do
    socket = %Socket{assigns: %{__changed__: %{}, flash: %{}}}
    {:ok, socket} = ArchitectureDemoLive.mount(%{}, %{}, socket)

    {:noreply, socket} = ArchitectureDemoLive.handle_event("select_domain", %{"domain" => "core"}, socket)
    assert socket.assigns.selected_domain == "core"

    {:noreply, socket} = ArchitectureDemoLive.handle_event("select_domain", %{"domain" => "core"}, socket)
    assert socket.assigns.selected_domain == nil
  end
end
