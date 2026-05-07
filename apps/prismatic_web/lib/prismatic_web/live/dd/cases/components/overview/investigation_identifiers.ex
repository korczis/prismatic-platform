defmodule PrismaticWeb.DD.Cases.Components.Overview.InvestigationIdentifiers do
  @moduledoc """
  Sidebar "References & Links" panel inside the overview tab —
  shows up to 5 entities × up to 5 identifiers each, with each
  URL-shaped identifier rendered as an external `<a target="_blank">`
  link and each non-URL identifier rendered as a static row.

  Single attr `:entities` — caller passes the normalized entity
  list directly. Empty case (`@entities == []`) renders nothing.

  Each identifier row uses four helpers:
    `identifier_is_url?/1`     — branches between link vs static
    `identifier_icon_class/1`  — color class for the type icon
    `identifier_icon_letter/1` — letter inside the icon badge
    `identifier_display_key/1` — humanized key label

  Entities and identifiers are pre-sorted via `Enum.sort_by/2`
  on the identifier key so output is deterministic.

  Extracted from `PrismaticWeb.DD.CasesLiveNew.overview_tab/1`.
  """

  use PrismaticWeb, :html

  import PrismaticWeb.DD.Cases.Helpers.Badges,
    only: [identifier_icon_class: 1, identifier_icon_letter: 1]

  import PrismaticWeb.DD.Cases.Helpers.Formatting,
    only: [identifier_display_key: 1, identifier_is_url?: 1]

  attr :entities, :list, required: true

  def investigation_identifiers(assigns) do
    ~H"""
    <%= if @entities != [] do %>
      <div class="bg-gray-950 rounded-lg border border-white/5 overflow-hidden">
        <div class="px-4 py-3 border-b border-white/5">
          <div class="flex items-center gap-2">
            <svg class="w-4 h-4 text-emerald-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M13.828 10.172a4 4 0 00-5.656 0l-4 4a4 4 0 105.656 5.656l1.102-1.101m-.758-4.899a4 4 0 005.656 0l4-4a4 4 0 00-5.656-5.656l-1.1 1.1"
              />
            </svg>
            <span class="text-xs font-semibold text-white">References & Links</span>
          </div>
        </div>
        <div class="p-3 space-y-1.5">
          <%= for entity <- Enum.take(@entities, 5) do %>
            <%= for {key, value} <- Enum.take(Enum.sort_by(entity.identifiers, fn {k, _} -> k end), 5) do %>
              <%= if identifier_is_url?(value) do %>
                <a
                  href={value}
                  target="_blank"
                  rel="noopener noreferrer"
                  class="flex items-center gap-2 px-2.5 py-1.5 rounded-md hover:bg-white/5 transition-colors group"
                >
                  <span class={[
                    "flex items-center justify-center w-5 h-5 rounded text-[9px] font-bold flex-shrink-0",
                    identifier_icon_class(key)
                  ]}>
                    {identifier_icon_letter(key)}
                  </span>
                  <div class="flex-1 min-w-0">
                    <div class="text-[11px] text-gray-300 group-hover:text-blue-400 truncate">{entity.name}</div>
                    <div class="text-[10px] text-gray-600 truncate">{identifier_display_key(key)}</div>
                  </div>
                  <svg
                    class="w-3 h-3 text-gray-600 group-hover:text-blue-400 flex-shrink-0"
                    fill="none"
                    stroke="currentColor"
                    viewBox="0 0 24 24"
                  >
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M10 6H6a2 2 0 00-2 2v10a2 2 0 002 2h10a2 2 0 002-2v-4M14 4h6m0 0v6m0-6L10 14"
                    />
                  </svg>
                </a>
              <% else %>
                <div class="flex items-center gap-2 px-2.5 py-1.5 rounded-md">
                  <span class={[
                    "flex items-center justify-center w-5 h-5 rounded text-[9px] font-bold flex-shrink-0",
                    identifier_icon_class(key)
                  ]}>
                    {identifier_icon_letter(key)}
                  </span>
                  <div class="flex-1 min-w-0">
                    <div class="text-[11px] text-gray-300 truncate">{value}</div>
                    <div class="text-[10px] text-gray-600">{identifier_display_key(key)} / {entity.name}</div>
                  </div>
                </div>
              <% end %>
            <% end %>
          <% end %>
        </div>
      </div>
    <% end %>
    """
  end
end
