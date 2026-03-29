defmodule PrismaticWeb.Demo.DemoHubLiveTest do
  @moduledoc """
  Tests for the public demo hub landing page.
  """

  use ExUnit.Case, async: true

  alias Phoenix.LiveView.Socket
  alias PrismaticWeb.Demo.DemoHubLive

  test "module exists and is a LiveView" do
    assert Code.ensure_loaded?(DemoHubLive)
    assert function_exported?(DemoHubLive, :mount, 3)
    assert function_exported?(DemoHubLive, :render, 1)
  end

  test "mount returns ok tuple with assigns" do
    socket = %Socket{
      assigns: %{__changed__: %{}, flash: %{}}
    }

    assert {:ok, socket} = DemoHubLive.mount(%{}, %{}, socket)
    assert socket.assigns.page_title == "Prismatic Demo - Decision Infrastructure"
    assert is_list(socket.assigns.demo_flows)
    assert length(socket.assigns.demo_flows) == 6
  end

  test "demo flows have required fields" do
    socket = %Socket{
      assigns: %{__changed__: %{}, flash: %{}}
    }

    {:ok, socket} = DemoHubLive.mount(%{}, %{}, socket)

    for flow <- socket.assigns.demo_flows do
      assert Map.has_key?(flow, :title)
      assert Map.has_key?(flow, :path)
      assert Map.has_key?(flow, :description)
      assert Map.has_key?(flow, :tags)
      assert String.starts_with?(flow.path, "/demo/")
    end
  end
end
