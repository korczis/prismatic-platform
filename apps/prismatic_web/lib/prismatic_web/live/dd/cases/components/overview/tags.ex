defmodule PrismaticWeb.DD.Cases.Components.Overview.Tags do
  @moduledoc """
  Sidebar "Tags" panel inside the overview tab — shows the case's tag
  list as small pill badges, or an empty-state message when no tags
  are assigned.

  Single attr (`:tags`) — caller passes the tag list directly so the
  component does not need to dig into `case_data`.

  Extracted from `PrismaticWeb.DD.CasesLiveNew.overview_tab/1`
  (Phase 12 / M5M Task 1).
  """

  use PrismaticWeb, :html

  attr :tags, :list, required: true

  def tags(assigns) do
    ~H"""
    <div class="bg-gray-950 rounded-lg p-3 sm:p-5 border border-white/5">
      <h3 class="text-sm font-semibold text-white mb-3">Tags</h3>
      <%= if @tags != [] do %>
        <div class="flex flex-wrap gap-2">
          <%= for tag <- @tags do %>
            <span class="px-2.5 py-1 text-xs font-medium bg-white/10 text-gray-300 rounded-lg">
              {tag}
            </span>
          <% end %>
        </div>
      <% else %>
        <p class="text-xs text-gray-500">No tags assigned.</p>
      <% end %>
    </div>
    """
  end
end
