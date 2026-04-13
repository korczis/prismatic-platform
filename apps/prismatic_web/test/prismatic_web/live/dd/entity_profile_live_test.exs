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

  describe "render/1 with nil pipeline" do
    test "renders without crash when pipeline is nil" do
      entity = %{
        id: "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee",
        name: "Test Entity",
        type: :company,
        identifiers: %{"ICO" => "12345678"}
      }

      assigns =
        %{
          __changed__: %{},
          flash: %{},
          live_action: nil,
          loading: false,
          error: nil,
          entity: entity,
          pipeline: nil,
          findings: []
        }
        |> Map.put(:__given__, true)

      socket = %Phoenix.LiveView.Socket{assigns: assigns}

      # render/1 receives assigns, not a socket — extract and call
      rendered = EntityProfileLive.render(socket.assigns)
      html = Phoenix.HTML.Safe.to_iodata(rendered) |> IO.iodata_to_binary()

      # Should contain entity name and type badge
      assert html =~ "Test Entity"
      assert html =~ "COMPANY"
      # Should show "No pipeline data" status since pipeline is nil
      assert html =~ "No pipeline data"
      # Should not show any error state
      refute html =~ "Entity not found"
    end

    test "renders hypotheses panel with empty list when pipeline is nil" do
      entity = %{
        id: "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee",
        name: "Nil Pipeline Entity",
        type: :person
      }

      assigns = %{
        __changed__: %{},
        flash: %{},
        live_action: nil,
        loading: false,
        error: nil,
        entity: entity,
        pipeline: nil,
        findings: []
      }

      rendered = EntityProfileLive.render(assigns)
      html = Phoenix.HTML.Safe.to_iodata(rendered) |> IO.iodata_to_binary()

      assert html =~ "No hypotheses generated"
      assert html =~ "No dimension scores available"
      assert html =~ "No outcome predictions available"
      assert html =~ "No sources available"
    end
  end

  describe "render/1 with empty pipeline" do
    test "renders gracefully when pipeline is an empty map" do
      entity = %{
        id: "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee",
        name: "Empty Pipeline Entity",
        type: :domain,
        identifiers: nil
      }

      assigns = %{
        __changed__: %{},
        flash: %{},
        live_action: nil,
        loading: false,
        error: nil,
        entity: entity,
        pipeline: %{},
        findings: []
      }

      rendered = EntityProfileLive.render(assigns)
      html = Phoenix.HTML.Safe.to_iodata(rendered) |> IO.iodata_to_binary()

      # Entity name and type rendered
      assert html =~ "Empty Pipeline Entity"
      assert html =~ "DOMAIN"
      # Empty pipeline yields empty panels
      assert html =~ "No hypotheses generated"
      assert html =~ "No outcome predictions available"
      # Calibration panel shows zero defaults
      assert html =~ "Model Diagnostics"
    end

    test "renders gracefully when pipeline has partial data" do
      entity = %{
        id: "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee",
        name: "Partial Pipeline Entity",
        type: :asset
      }

      assigns = %{
        __changed__: %{},
        flash: %{},
        live_action: nil,
        loading: false,
        error: nil,
        entity: entity,
        pipeline: %{
          recommendation: %{verdict: "proceed", confidence: 0.85, risk_level: "low"},
          hypotheses: [
            %{"label" => "Financial risk", "confidence" => 0.72, "category" => "risk"}
          ]
        },
        findings: []
      }

      rendered = EntityProfileLive.render(assigns)
      html = Phoenix.HTML.Safe.to_iodata(rendered) |> IO.iodata_to_binary()

      assert html =~ "Partial Pipeline Entity"
      assert html =~ "ASSET"
      # Verdict badge should appear
      assert html =~ "PROCEED"
      # Hypothesis should render
      assert html =~ "Financial risk"
      assert html =~ "0.72"
    end

    test "renders loading state" do
      assigns = %{
        __changed__: %{},
        flash: %{},
        live_action: nil,
        loading: true,
        error: nil,
        entity: nil,
        pipeline: nil,
        findings: []
      }

      rendered = EntityProfileLive.render(assigns)
      html = Phoenix.HTML.Safe.to_iodata(rendered) |> IO.iodata_to_binary()

      # Should show loading skeleton
      assert html =~ "animate-pulse"
    end

    test "renders error state" do
      assigns = %{
        __changed__: %{},
        flash: %{},
        live_action: nil,
        loading: false,
        error: "Entity not found",
        entity: nil,
        pipeline: nil,
        findings: []
      }

      rendered = EntityProfileLive.render(assigns)
      html = Phoenix.HTML.Safe.to_iodata(rendered) |> IO.iodata_to_binary()

      assert html =~ "Entity not found"
      assert html =~ "Back to Entities"
    end
  end

  describe "handle_info with load_profile for non-existent entity" do
    test "sets error assign for non-existent entity" do
      socket =
        build_socket(%{
          loading: true,
          error: nil,
          entity: nil,
          pipeline: nil,
          findings: [],
          entity_id: "nonexistent-id-00000000"
        })

      assert {:noreply, updated} =
               EntityProfileLive.handle_info({:load_profile, "nonexistent-id-00000000"}, socket)

      # PrismaticDd.get_entity returns {:error, _} for unknown IDs,
      # which load_entity_profile maps to an error assign.
      # If the DB is unreachable, the rescue block catches and sets error.
      assert updated.assigns[:loading] == false

      assert updated.assigns[:error] in [
               "Entity not found",
               "Failed to load entity profile"
             ]
    end

    test "sets error assign for invalid UUID format" do
      socket =
        build_socket(%{
          loading: true,
          error: nil,
          entity: nil,
          pipeline: nil,
          findings: [],
          entity_id: "not-a-uuid"
        })

      assert {:noreply, updated} =
               EntityProfileLive.handle_info({:load_profile, "not-a-uuid"}, socket)

      assert updated.assigns[:loading] == false

      assert updated.assigns[:error] in [
               "Entity not found",
               "Failed to load entity profile"
             ]
    end

    test "does not crash on empty string entity_id" do
      socket =
        build_socket(%{
          loading: true,
          error: nil,
          entity: nil,
          pipeline: nil,
          findings: [],
          entity_id: ""
        })

      assert {:noreply, updated} =
               EntityProfileLive.handle_info({:load_profile, ""}, socket)

      assert updated.assigns[:loading] == false

      assert updated.assigns[:error] in [
               "Entity not found",
               "Failed to load entity profile"
             ]
    end
  end

  # Helper to build a minimal socket for testing
  defp build_socket(assigns) do
    base = %{__changed__: %{}, flash: %{}, live_action: nil}
    merged = Map.merge(base, assigns)
    %Phoenix.LiveView.Socket{assigns: merged}
  end
end
