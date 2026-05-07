defmodule PrismaticWeb.DD.Cases.Components.Overview.RelationshipTypes do
  @moduledoc """
  Sidebar "Relationship Types" badge cluster inside the overview tab.
  Renders a flex-wrap row of pill-shaped badges, one per relationship
  type, each showing the human-readable label and a small count chip.

  The whole panel is gated on `@rel_types != []` — empty case renders
  nothing, preserving the parent's conditional render contract.

  Pre-computed list passed in (parent already computes
  `rel_types = assigns.graph |> Enum.group_by(& &1.type) |> ... |> sort`)
  so the component carries no `Relationship.label/1` dependency.

  Read-only render — single `phx-click="switch_tab"` toggles the view to
  the graph tab. Zero helper-function imports.

  Extracted from `PrismaticWeb.DD.CasesLiveNew.overview_tab/1`
  (Phase 11 / M5M Task 1).
  """

  use PrismaticWeb, :html

  attr :rel_types, :list, required: true

  def relationship_types(assigns) do
    ~H"""
    <%= if @rel_types != [] do %>
      <div class="bg-gray-950 rounded-lg p-3 sm:p-5 border border-white/5">
        <div class="flex items-center justify-between mb-3 sm:mb-4">
          <h3 class="text-sm font-semibold text-white">Relationship Types</h3>
          <button
            phx-click="switch_tab"
            phx-value-tab="graph"
            class="text-xs text-blue-400 hover:underline"
          >
            View graph
          </button>
        </div>
        <div class="flex flex-wrap gap-1.5 sm:gap-2">
          <%= for {label, count} <- @rel_types do %>
            <span class="inline-flex items-center gap-1.5 px-3 py-1.5 text-sm bg-blue-500/10 text-blue-300 rounded-lg border border-blue-500/20">
              {label}
              <span class="px-1.5 py-0.5 text-xs font-medium bg-blue-500/10 rounded">{count}</span>
            </span>
          <% end %>
        </div>
      </div>
    <% end %>
    """
  end
end
