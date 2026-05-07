defmodule PrismaticWeb.DD.Cases.EventHandlersTest do
  @moduledoc """
  Locks down the public surface of the extracted `EventHandlers`
  module. The LiveView (`PrismaticWeb.DD.CasesLiveNew`) delegates
  every event to this module via a single dispatcher; the contract
  the dispatcher relies on is:

    * Module is loaded and exports `handle_event/3`.
    * Pure socket-only events return `{:noreply, %Phoenix.LiveView.Socket{}}`
      with the expected assigns mutated.

  Persistence-mutating clauses (set_status, set_risk, save_notes,
  remove_entity, …) are covered by the integration suite — exercising
  them here would couple unit tests to the DD persistence layer.
  Stick to the stateless and assigns-only handlers.
  """

  use ExUnit.Case, async: true

  alias Phoenix.LiveView.Socket
  alias PrismaticWeb.DD.Cases.EventHandlers

  describe "module surface" do
    test "module is loaded and exports handle_event/3" do
      assert Code.ensure_loaded?(EventHandlers)
      assert function_exported?(EventHandlers, :handle_event, 3)
    end
  end

  describe "footprint modal toggles (assigns-only)" do
    test "show_footprint_details flips modal flag and stores focus" do
      socket = %Socket{assigns: %{__changed__: %{}, show_footprint_modal: false, footprint_focus: nil}}

      {:noreply, updated} =
        EventHandlers.handle_event("show_footprint_details", %{"focus" => "summary"}, socket)

      assert updated.assigns.show_footprint_modal == true
      assert updated.assigns.footprint_focus == "summary"
    end

    test "hide_footprint_modal clears modal flag and focus" do
      socket = %Socket{
        assigns: %{__changed__: %{}, show_footprint_modal: true, footprint_focus: "platforms"}
      }

      {:noreply, updated} = EventHandlers.handle_event("hide_footprint_modal", %{}, socket)

      assert updated.assigns.show_footprint_modal == false
      assert is_nil(updated.assigns.footprint_focus)
    end
  end

  describe "inline editor toggles (assigns-only)" do
    test "edit_notes flips :editing_notes" do
      socket = %Socket{assigns: %{__changed__: %{}, editing_notes: false}}
      {:noreply, updated} = EventHandlers.handle_event("edit_notes", %{}, socket)
      assert updated.assigns.editing_notes == true
    end

    test "cancel_notes clears :editing_notes" do
      socket = %Socket{assigns: %{__changed__: %{}, editing_notes: true}}
      {:noreply, updated} = EventHandlers.handle_event("cancel_notes", %{}, socket)
      assert updated.assigns.editing_notes == false
    end

    test "edit_description flips :editing_description" do
      socket = %Socket{assigns: %{__changed__: %{}, editing_description: false}}
      {:noreply, updated} = EventHandlers.handle_event("edit_description", %{}, socket)
      assert updated.assigns.editing_description == true
    end

    test "edit_tags flips :editing_tags" do
      socket = %Socket{assigns: %{__changed__: %{}, editing_tags: false}}
      {:noreply, updated} = EventHandlers.handle_event("edit_tags", %{}, socket)
      assert updated.assigns.editing_tags == true
    end

    test "cancel_edit_field clears the matching :editing_<field> flag for description/tags" do
      for {field, key} <- [
            {"description", :editing_description},
            {"tags", :editing_tags}
          ] do
        assigns = %{:__changed__ => %{}} |> Map.put(key, true)
        socket = %Socket{assigns: assigns}
        {:noreply, updated} = EventHandlers.handle_event("cancel_edit_field", %{"field" => field}, socket)
        assert Map.get(updated.assigns, key) == false
      end
    end
  end

  describe "entity picker toggle" do
    test "toggle_add_entity flips :show_add_entity" do
      socket = %Socket{assigns: %{__changed__: %{}, show_add_entity: false}}
      {:noreply, updated} = EventHandlers.handle_event("toggle_add_entity", %{}, socket)
      assert updated.assigns.show_add_entity == true
    end
  end

  describe "entity-tab filters (assigns-only)" do
    test "search_entities stores the trimmed query string" do
      socket = %Socket{assigns: %{__changed__: %{}, entity_search_query: ""}}
      {:noreply, updated} = EventHandlers.handle_event("search_entities", %{"query" => "  alice  "}, socket)
      assert updated.assigns.entity_search_query == "alice"
    end

    test "filter_entities stores the filter atom" do
      socket = %Socket{assigns: %{__changed__: %{}, entity_filter: :all}}

      {:noreply, updated} =
        EventHandlers.handle_event("filter_entities", %{"filter" => "person"}, socket)

      assert updated.assigns.entity_filter == :person
    end
  end

  describe "graph layout toggle" do
    test "change_layout pushes the layout JS event without crashing" do
      socket = %Socket{assigns: %{__changed__: %{}}}

      assert {:noreply, %Socket{}} =
               EventHandlers.handle_event("change_layout", %{"layout" => "circular"}, socket)
    end
  end
end
