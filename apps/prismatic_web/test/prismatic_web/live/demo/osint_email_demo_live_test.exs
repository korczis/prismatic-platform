defmodule PrismaticWeb.Demo.OsintEmailDemoLiveTest do
  @moduledoc """
  Tests for the OSINT email investigation demo LiveView.
  """

  use ExUnit.Case, async: true

  alias Phoenix.LiveView.Socket
  alias PrismaticWeb.Demo.OsintEmailDemoLive

  test "module is a LiveView" do
    assert function_exported?(OsintEmailDemoLive, :mount, 3)
    assert function_exported?(OsintEmailDemoLive, :render, 1)
  end

  test "mount assigns default state" do
    socket = %Socket{assigns: %{__changed__: %{}, flash: %{}}}
    {:ok, socket} = OsintEmailDemoLive.mount(%{}, %{}, socket)

    assert socket.assigns.page_title == "Email OSINT Demo"
    assert socket.assigns.result == nil
    assert socket.assigns.running == false
    assert is_list(socket.assigns.sample_emails)
    refute Enum.empty?(socket.assigns.sample_emails)
  end
end
