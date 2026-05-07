defmodule PrismaticWeb.DD.Cases.Components.Overview.TopEntitiesPreview do
  @moduledoc """
  Sidebar "Entities" preview inside the overview tab — shows the first 6
  case entities as compact rows with icon, name, optional risk badge,
  social-link icons (URL identifiers only, max 3), an IDs counter,
  per-row Investigate + Detail action buttons, and an Alpine-powered
  hover popover that surfaces the entity's digital footprint score and
  top 6 platform categories.

  The whole panel is gated on `@entities != []` — empty case renders
  nothing, preserving the parent's conditional render contract.

  Each entity row carries its own `x-data="{ showQuickView: false }"`
  scope so popovers don't cross-talk; Alpine state lives entirely
  inside the moved range.

  Extracted from `PrismaticWeb.DD.CasesLiveNew.overview_tab/1` (Phase 9).
  """

  use PrismaticWeb, :html

  import PrismaticWeb.DD.Cases.Helpers.Badges,
    only: [
      entity_icon_class: 1,
      entity_icon: 1,
      entity_risk_class: 1,
      social_icon_class: 1,
      social_icon_letter: 1
    ]

  import PrismaticWeb.DD.Cases.Helpers.Calculations,
    only: [calculate_digital_footprint_aggregate: 1]

  import PrismaticWeb.DD.Cases.Helpers.Formatting,
    only: [
      identifier_display_key: 1,
      identifier_is_url?: 1,
      platform_url: 2,
      platform_display_name: 1
    ]

  attr :entities, :list, required: true

  def top_entities_preview(assigns) do
    ~H"""
    <%= if @entities != [] do %>
      <div class="bg-gray-950 rounded-lg p-3 sm:p-5 border border-white/5">
        <div class="flex items-center justify-between mb-3 sm:mb-4">
          <h3 class="text-sm font-semibold text-white">Entities</h3>
          <button
            phx-click="switch_tab"
            phx-value-tab="entities"
            class="text-xs text-blue-400 hover:underline"
          >
            View all ({length(@entities)})
          </button>
        </div>
        <div class="space-y-1 sm:space-y-2">
          <%= for entity <- Enum.take(@entities, 6) do %>
            <div
              class="relative flex items-center justify-between p-2 sm:p-3 rounded-lg hover:bg-white/5 active:bg-white/5 transition-colors group"
              x-data="{ showQuickView: false }"
              x-on:mouseenter="showQuickView = true"
              x-on:mouseleave="showQuickView = false"
            >
              <.link
                navigate={~p"/hub/dd/entities/#{entity.id}"}
                class="flex items-center gap-3 min-w-0 flex-1"
              >
                <span class={entity_icon_class(entity.type) <> " !p-1.5 !text-sm flex-shrink-0"}>
                  {entity_icon(entity.type)}
                </span>
                <div class="min-w-0">
                  <div class="text-sm font-medium text-white truncate">{entity.name}</div>
                  <div class="text-xs text-gray-500 flex items-center gap-2">
                    <span>{String.capitalize(to_string(entity.type))}</span>
                    <%= if risk = get_in(entity.analysis, ["risk_assessment", "results", "overall_risk"]) do %>
                      <span class={[
                        "px-1 py-0 text-[9px] font-semibold rounded",
                        entity_risk_class(risk)
                      ]}>
                        {risk}
                      </span>
                    <% end %>
                  </div>
                </div>
              </.link>
              <div class="flex items-center gap-1 sm:gap-1.5 flex-shrink-0">
                <!-- Social links from entity identifiers (hidden on small mobile) -->
                <%= for {k, v} <- Enum.take(Enum.filter(entity.identifiers, fn {_k, v} -> identifier_is_url?(v) end), 3) do %>
                  <a
                    href={v}
                    target="_blank"
                    rel="noopener"
                    class="p-1 rounded hover:bg-white/10 transition-colors"
                    title={identifier_display_key(k)}
                  >
                    <span class={[
                      "flex items-center justify-center w-5 h-5 rounded text-[8px] font-bold",
                      social_icon_class(k)
                    ]}>
                      {social_icon_letter(k)}
                    </span>
                  </a>
                <% end %>
                <span class="px-2 py-0.5 text-xs bg-white/10 rounded text-gray-400">
                  {map_size(entity.identifiers)} IDs
                </span>
                <button
                  phx-click="quick_investigate_entity"
                  phx-value-entity_id={entity.id}
                  class="p-1.5 rounded text-gray-500 hover:text-indigo-400 hover:bg-indigo-500/10 sm:opacity-0 sm:group-hover:opacity-100 transition-opacity"
                  title="Investigate"
                >
                  <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                    />
                  </svg>
                </button>
                <.link
                  navigate={~p"/hub/dd/entities/#{entity.id}"}
                  class="p-1.5 rounded text-gray-500 hover:text-blue-400 hover:bg-blue-500/10"
                >
                  <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
                  </svg>
                </.link>
              </div>
              
    <!-- Quick Preview Popover -->
              <div
                x-show="showQuickView"
                x-transition:enter="transition ease-out duration-200"
                x-transition:enter-start="opacity-0 transform scale-95"
                x-transition:enter-end="opacity-100 transform scale-100"
                x-transition:leave="transition ease-in duration-200"
                x-transition:leave-start="opacity-100 transform scale-100"
                x-transition:leave-end="opacity-0 transform scale-95"
                class="absolute z-50 top-full mt-2 left-0 right-0 bg-gray-800 border border-gray-700 rounded-lg shadow-xl p-4"
                x-cloak
              >
                <div class="space-y-3">
                  <!-- Entity Header -->
                  <div class="flex items-center gap-3">
                    <span class={entity_icon_class(entity.type) <> " !p-2 !text-base"}>
                      {entity_icon(entity.type)}
                    </span>
                    <div class="min-w-0 flex-1">
                      <h4 class="text-white font-medium truncate">{entity.name}</h4>
                      <p class="text-gray-400 text-sm">{String.capitalize(to_string(entity.type))}</p>
                    </div>
                    <%= if footprint = calculate_digital_footprint_aggregate(entity) do %>
                      <div class="text-right">
                        <div class="text-lg font-bold text-blue-400">{footprint.total_score}</div>
                        <div class="text-xs text-gray-500">Footprint</div>
                      </div>
                    <% end %>
                  </div>
                  
    <!-- Platform Badges (Top 6) -->
                  <%= if footprint = calculate_digital_footprint_aggregate(entity) do %>
                    <div class="flex flex-wrap gap-1">
                      <%= for {platform, confidence} <- Enum.take(footprint.platform_categories, 6) do %>
                        <a
                          href={platform_url(platform, entity)}
                          target="_blank"
                          rel="noopener"
                          class="inline-flex items-center px-2 py-1 text-xs rounded bg-blue-500/20 text-blue-300 hover:bg-blue-500/30 transition-colors"
                        >
                          {platform_display_name(platform)}
                          <span class="ml-1 text-[10px] opacity-75">({confidence}%)</span>
                        </a>
                      <% end %>
                      <%= if map_size(footprint.platform_categories) > 6 do %>
                        <span class="inline-flex items-center px-2 py-1 text-xs rounded bg-gray-600 text-gray-300">
                          +{map_size(footprint.platform_categories) - 6} more
                        </span>
                      <% end %>
                    </div>
                  <% end %>
                  
    <!-- Navigation Prompt -->
                  <div class="flex items-center justify-between pt-2 border-t border-gray-700">
                    <p class="text-xs text-gray-400">Click to view full details</p>
                    <div class="flex items-center text-xs text-blue-400">
                      <span>View details</span>
                      <svg class="w-3 h-3 ml-1" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
                      </svg>
                    </div>
                  </div>
                </div>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    <% end %>
    """
  end
end
