defmodule PrismaticWeb.DD.Cases.Components.Overview.EntityBreakdown do
  @moduledoc """
  Left-column "Entity Breakdown" panel inside the overview tab — shows
  per-type tally bars (Persons, Companies, Domains, Assets) with each
  bar's width proportional to its share of the total entity count.

  Pure arithmetic — five integer attrs only, zero list passing,
  zero helper imports. Empty case (entity_count == 0) renders an
  empty-state link to /hub/dd/entities.

  Each per-type row is gated on `count > 0` so zero-count types are
  hidden. The width percentage is `round(count / entity_count * 100)`.

  First locals-passing extraction (Phase 11 / M5M Task 3) — the parent
  pre-computes all five counts in `overview_tab/1`'s head and passes
  them as scalar attrs.

  Extracted from `PrismaticWeb.DD.CasesLiveNew.overview_tab/1`.
  """

  use PrismaticWeb, :html

  attr :entity_count, :integer, required: true
  attr :persons, :integer, required: true
  attr :companies, :integer, required: true
  attr :domains, :integer, required: true
  attr :assets, :integer, required: true

  def entity_breakdown(assigns) do
    ~H"""
    <div class="bg-gray-950 rounded-lg p-3 sm:p-5 border border-white/5">
      <h3 class="text-sm font-semibold text-white mb-4">Entity Breakdown</h3>
      <%= if @entity_count > 0 do %>
        <div class="space-y-3">
          <%= if @persons > 0 do %>
            <div class="flex items-center justify-between">
              <div class="flex items-center gap-2">
                <span class="p-1.5 rounded bg-purple-500/10 text-sm">&#128100;</span>
                <span class="text-sm text-gray-300">Persons</span>
              </div>
              <div class="flex items-center gap-3">
                <div class="w-16 sm:w-32 bg-white/10 rounded-full h-2">
                  <div
                    class="bg-purple-500 h-2 rounded-full"
                    style={"width: #{round(@persons / @entity_count * 100)}%"}
                  >
                  </div>
                </div>
                <span class="text-sm font-medium text-white w-8 text-right">{@persons}</span>
              </div>
            </div>
          <% end %>
          <%= if @companies > 0 do %>
            <div class="flex items-center justify-between">
              <div class="flex items-center gap-2">
                <span class="p-1.5 rounded bg-blue-500/10 text-sm">&#127970;</span>
                <span class="text-sm text-gray-300">Companies</span>
              </div>
              <div class="flex items-center gap-3">
                <div class="w-16 sm:w-32 bg-white/10 rounded-full h-2">
                  <div
                    class="bg-blue-500 h-2 rounded-full"
                    style={"width: #{round(@companies / @entity_count * 100)}%"}
                  >
                  </div>
                </div>
                <span class="text-sm font-medium text-white w-8 text-right">{@companies}</span>
              </div>
            </div>
          <% end %>
          <%= if @domains > 0 do %>
            <div class="flex items-center justify-between">
              <div class="flex items-center gap-2">
                <span class="p-1.5 rounded bg-green-500/10 text-sm">&#127760;</span>
                <span class="text-sm text-gray-300">Domains</span>
              </div>
              <div class="flex items-center gap-3">
                <div class="w-16 sm:w-32 bg-white/10 rounded-full h-2">
                  <div
                    class="bg-green-500 h-2 rounded-full"
                    style={"width: #{round(@domains / @entity_count * 100)}%"}
                  >
                  </div>
                </div>
                <span class="text-sm font-medium text-white w-8 text-right">{@domains}</span>
              </div>
            </div>
          <% end %>
          <%= if @assets > 0 do %>
            <div class="flex items-center justify-between">
              <div class="flex items-center gap-2">
                <span class="p-1.5 rounded bg-yellow-500/10 text-sm">&#128176;</span>
                <span class="text-sm text-gray-300">Assets</span>
              </div>
              <div class="flex items-center gap-3">
                <div class="w-16 sm:w-32 bg-white/10 rounded-full h-2">
                  <div
                    class="bg-yellow-500 h-2 rounded-full"
                    style={"width: #{round(@assets / @entity_count * 100)}%"}
                  >
                  </div>
                </div>
                <span class="text-sm font-medium text-white w-8 text-right">{@assets}</span>
              </div>
            </div>
          <% end %>
        </div>
      <% else %>
        <div class="text-center py-6">
          <p class="text-sm text-gray-500">No entities in this case yet.</p>
          <.link
            navigate={~p"/hub/dd/entities"}
            class="mt-2 inline-block text-sm text-blue-400 hover:underline"
          >
            Add entities to get started
          </.link>
        </div>
      <% end %>
    </div>
    """
  end
end
