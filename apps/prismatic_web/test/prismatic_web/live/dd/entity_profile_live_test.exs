defmodule PrismaticWeb.DD.EntityProfileLiveTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.DD.EntityProfileLive

  describe "module structure" do
    test "module loaded" do
      assert Code.ensure_loaded?(EntityProfileLive)
    end

    test "route is registered in router" do
      routes = PrismaticWeb.Router.__routes__()

      profile_route =
        Enum.find(routes, fn route ->
          route.path =~ "entities" and route.path =~ "profile"
        end)

      assert profile_route, "Entity profile route /hub/dd/entities/:id/profile not found"
    end

    test "implements required LiveView callbacks" do
      assert function_exported?(EntityProfileLive, :mount, 3)
      assert function_exported?(EntityProfileLive, :handle_params, 3)
      assert function_exported?(EntityProfileLive, :handle_info, 2)
      assert function_exported?(EntityProfileLive, :render, 1)
    end
  end

  describe "mount/3" do
    test "returns {:ok, socket} with initial assigns" do
      socket = %Phoenix.LiveView.Socket{
        assigns: %{__changed__: %{}, flash: %{}, live_action: nil}
      }

      assert {:ok, mounted} = EntityProfileLive.mount(%{}, %{}, socket)
      assert mounted.assigns[:page_title] == "Intelligence Profile"
      assert mounted.assigns[:entity] == nil
      assert mounted.assigns[:pipeline] == nil
      assert mounted.assigns[:findings] == []
      assert mounted.assigns[:loading] == true
      assert mounted.assigns[:error] == nil
    end
  end

  describe "handle_params/3" do
    test "assigns entity_id from params" do
      socket = build_socket(%{loading: true, error: nil, entity_id: nil})

      assert {:noreply, updated} =
               EntityProfileLive.handle_params(%{"id" => "test-123"}, "/", socket)

      assert updated.assigns[:entity_id] == "test-123"
    end

    test "fallback for missing id param sets error" do
      socket = build_socket(%{loading: true, error: nil})

      assert {:noreply, updated} =
               EntityProfileLive.handle_params(%{}, "/", socket)

      assert updated.assigns[:loading] == false
      assert updated.assigns[:error] == "Invalid entity ID"
    end

    test "fallback for empty params sets error" do
      socket = build_socket(%{loading: true, error: nil})

      assert {:noreply, updated} =
               EntityProfileLive.handle_params(%{"name" => "foo"}, "/", socket)

      assert updated.assigns[:error] == "Invalid entity ID"
    end
  end

  describe "handle_info/2" do
    test "unknown messages do not crash the LiveView" do
      socket = build_socket(%{})

      assert {:noreply, ^socket} = EntityProfileLive.handle_info(:unexpected, socket)
      assert {:noreply, ^socket} = EntityProfileLive.handle_info({:random, "data"}, socket)
      assert {:noreply, ^socket} = EntityProfileLive.handle_info("string_msg", socket)
    end
  end

  # Helper to build a minimal socket for testing
  defp build_socket(assigns) do
    base = %{__changed__: %{}, flash: %{}, live_action: nil}
    merged = Map.merge(base, assigns)
    %Phoenix.LiveView.Socket{assigns: merged}
  end
end
