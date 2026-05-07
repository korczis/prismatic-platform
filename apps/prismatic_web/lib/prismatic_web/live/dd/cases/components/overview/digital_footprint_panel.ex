defmodule PrismaticWeb.DD.Cases.Components.Overview.DigitalFootprintPanel do
  @moduledoc """
  Sidebar "Enhanced Digital Footprint" panel inside the overview tab.
  Renders one of three states based on `@digital_footprint_aggregate.total_score`:

    1. **Aggregate populated** — central score gauge + platform-category
       breakdown grid + per-entity ring gauges (top 6 contributors).
    2. **Aggregate empty + metadata.digital_footprint present** — case-level
       fallback panel with platform-count badge and a sortable link grid.
    3. **Both empty** — "No digital footprint data" empty state.

  Read-only render — no `phx-click`, no Alpine state. Two attrs.

  Extracted from `PrismaticWeb.DD.CasesLiveNew.overview_tab/1` (Phase 7).
  """

  use PrismaticWeb, :html

  import PrismaticWeb.DD.Cases.Helpers.Badges,
    only: [
      footprint_score_badge_class: 1,
      footprint_score_label: 1,
      footprint_gauge_stroke_class: 1,
      footprint_gauge_text_class: 1,
      footprint_gauge_dasharray: 2,
      footprint_bar_class: 1,
      platform_category_dot_class: 1,
      entity_icon_class: 1,
      entity_icon: 1,
      social_icon_class: 1,
      social_icon_letter: 1
    ]

  import PrismaticWeb.DD.Cases.Helpers.Calculations, only: [footprint_platform_count: 1]

  attr :digital_footprint_aggregate, :map, required: true
  attr :case_data, :map, required: true

  def digital_footprint_panel(assigns) do
    ~H"""
    <!-- Enhanced Digital Footprint -->
    <div class="bg-gray-950 rounded-lg p-3 sm:p-5 border border-white/5">
      <div class="flex items-center justify-between mb-3 sm:mb-4">
        <div class="flex items-center gap-2">
          <svg class="w-4 h-4 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M21 12a9 9 0 01-9 9m9-9a9 9 0 00-9-9m9 9H3m9 9a9 9 0 01-9-9m9 9c1.657 0 3-4.03 3-9s-1.343-9-3-9m0 18c-1.657 0-3-4.03-3-9s1.343-9 3-9m-9 9a9 9 0 019-9"
            />
          </svg>
          <h3 class="text-sm font-semibold text-white">Digital Footprint</h3>
        </div>
        <%= if @digital_footprint_aggregate.total_score > 0 do %>
          <span class={[
            "px-2 py-0.5 text-[10px] font-bold rounded-full",
            footprint_score_badge_class(@digital_footprint_aggregate.total_score)
          ]}>
            {footprint_score_label(@digital_footprint_aggregate.total_score)}
          </span>
        <% end %>
      </div>

      <%= if @digital_footprint_aggregate.total_score > 0 do %>
        <!-- Central Score Gauge -->
        <div class="flex items-center gap-4 mb-4 p-3 bg-white/5 rounded-lg border border-white/5">
          <div class="relative flex-shrink-0">
            <svg width="56" height="56" viewBox="0 0 56 56" class="transform -rotate-90">
              <circle cx="28" cy="28" r="24" fill="none" stroke="currentColor" stroke-width="4" class="text-white/5" />
              <circle
                cx="28"
                cy="28"
                r="24"
                fill="none"
                stroke-width="4"
                stroke-linecap="round"
                class={footprint_gauge_stroke_class(@digital_footprint_aggregate.total_score)}
                stroke-dasharray={footprint_gauge_dasharray(@digital_footprint_aggregate.total_score, 10)}
              />
            </svg>
            <div class="absolute inset-0 flex items-center justify-center">
              <span class={[
                "text-base font-bold",
                footprint_gauge_text_class(@digital_footprint_aggregate.total_score)
              ]}>
                {@digital_footprint_aggregate.total_score}
              </span>
            </div>
          </div>
          <div class="flex-1 min-w-0">
            <div class="text-xs font-medium text-gray-300 mb-1">Aggregate Score</div>
            <div class="w-full bg-white/5 rounded-full h-1">
              <div
                class={[
                  "h-1 rounded-full transition-all",
                  footprint_bar_class(@digital_footprint_aggregate.total_score)
                ]}
                style={"width: #{min(@digital_footprint_aggregate.total_score * 10, 100)}%"}
              >
              </div>
            </div>
            <div class="flex items-center justify-between mt-1.5">
              <span class="text-[10px] text-gray-500">
                {length(@digital_footprint_aggregate.contributing_entities)} entities
              </span>
              <span class="text-[10px] text-gray-500">
                {footprint_platform_count(@digital_footprint_aggregate)} platforms
              </span>
            </div>
          </div>
        </div>
        
    <!-- Platform Category Breakdown -->
        <%= if map_size(@digital_footprint_aggregate.platform_categories) > 0 do %>
          <div class="grid grid-cols-1 sm:grid-cols-2 gap-2 mb-3">
            <%= for {category, count} <- Enum.sort_by(@digital_footprint_aggregate.platform_categories, fn {_, c} -> c end, :desc) do %>
              <div class="flex items-center gap-2 p-1.5 rounded bg-white/5">
                <div class={["w-1.5 h-1.5 rounded-full flex-shrink-0", platform_category_dot_class(category)]}></div>
                <span class="text-[10px] text-gray-400 truncate capitalize">{category}</span>
                <span class="text-[10px] font-medium text-gray-300 ml-auto">{count}</span>
              </div>
            <% end %>
          </div>
        <% end %>
        
    <!-- Per-Entity Footprint Scores -->
        <div class="space-y-1.5">
          <div class="text-[10px] font-medium text-gray-500 uppercase tracking-wider mb-2">Entity Breakdown</div>
          <%= for entity <- Enum.take(@digital_footprint_aggregate.contributing_entities, 6) do %>
            <div class="flex items-center gap-2 p-2 bg-white/5 rounded-lg border border-white/5 hover:border-white/10 transition-colors">
              <span class={entity_icon_class(entity.type) <> " !p-1 !text-xs flex-shrink-0"}>
                {entity_icon(entity.type)}
              </span>
              <div class="min-w-0 flex-1">
                <div class="text-xs font-medium text-white truncate">{entity.name}</div>
                <%= if Map.get(entity, :platforms, []) != [] do %>
                  <div class="flex flex-wrap gap-0.5 mt-0.5">
                    <%= for platform <- Enum.take(entity.platforms, 4) do %>
                      <span class={[
                        "inline-flex items-center justify-center w-4 h-4 rounded text-[7px] font-bold",
                        social_icon_class(platform)
                      ]}>
                        {String.upcase(String.slice(to_string(platform), 0, 1))}
                      </span>
                    <% end %>
                    <%= if length(Map.get(entity, :platforms, [])) > 4 do %>
                      <span class="text-[7px] text-gray-500">+{length(entity.platforms) - 4}</span>
                    <% end %>
                  </div>
                <% end %>
              </div>
              <div class="flex items-center gap-1.5 flex-shrink-0">
                <!-- Mini ring gauge -->
                <div class="relative">
                  <svg width="24" height="24" viewBox="0 0 24 24" class="transform -rotate-90">
                    <circle
                      cx="12"
                      cy="12"
                      r="9"
                      fill="none"
                      stroke="currentColor"
                      stroke-width="2"
                      class="text-white/5"
                    />
                    <circle
                      cx="12"
                      cy="12"
                      r="9"
                      fill="none"
                      stroke-width="2"
                      stroke-linecap="round"
                      class={footprint_gauge_stroke_class(entity.footprint_score)}
                      stroke-dasharray={footprint_gauge_dasharray(entity.footprint_score, 10)}
                    />
                  </svg>
                  <div class="absolute inset-0 flex items-center justify-center">
                    <span class={["text-[8px] font-bold", footprint_gauge_text_class(entity.footprint_score)]}>
                      {entity.footprint_score}
                    </span>
                  </div>
                </div>
              </div>
            </div>
          <% end %>
          <%= if length(@digital_footprint_aggregate.contributing_entities) > 6 do %>
            <div class="text-[10px] text-gray-500 text-center pt-1">
              +{length(@digital_footprint_aggregate.contributing_entities) - 6} more entities
            </div>
          <% end %>
        </div>
      <% else %>
        <!-- Case-Level Digital Footprint (from metadata) -->
        <%= if is_map(@case_data.metadata) && is_map(Map.get(@case_data.metadata, "digital_footprint")) do %>
          <% footprint_map = @case_data.metadata["digital_footprint"] %>
          <% platform_count = map_size(footprint_map) %>
          <!-- Platform count summary -->
          <div class="flex items-center gap-3 mb-3 p-2.5 bg-blue-500/5 border border-blue-500/10 rounded-lg">
            <div class="flex items-center justify-center w-8 h-8 rounded-full bg-blue-500/10">
              <span class="text-sm font-bold text-blue-400">{platform_count}</span>
            </div>
            <div>
              <div class="text-xs font-medium text-blue-300">Platforms Found</div>
              <div class="text-[10px] text-blue-400/60">Across social and professional networks</div>
            </div>
          </div>
          
    <!-- Platform grid -->
          <div class="space-y-1.5">
            <%= for {platform, url} <- Enum.sort_by(footprint_map, fn {k, _} -> k end) do %>
              <a
                href={url}
                target="_blank"
                rel="noopener noreferrer"
                class="flex items-center gap-2.5 px-3 py-2 rounded-lg bg-white/5 border border-white/5 hover:border-white/10 hover:bg-white/5 transition-all group"
              >
                <span class={[
                  "flex items-center justify-center w-7 h-7 rounded-md text-xs font-bold flex-shrink-0",
                  social_icon_class(platform)
                ]}>
                  {social_icon_letter(platform)}
                </span>
                <div class="flex-1 min-w-0">
                  <div class="text-xs font-medium text-white group-hover:text-blue-400 capitalize">{platform}</div>
                  <div class="text-[10px] text-gray-500 truncate">{url}</div>
                </div>
                <div class="flex items-center gap-1 flex-shrink-0">
                  <span class="w-1.5 h-1.5 rounded-full bg-green-500/60"></span>
                  <svg
                    class="w-3 h-3 text-gray-500 group-hover:text-blue-400 transition-colors"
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
                </div>
              </a>
            <% end %>
          </div>
        <% else %>
          <div class="text-center py-6">
            <div class="mx-auto w-12 h-12 rounded-full bg-white/5 flex items-center justify-center mb-3">
              <svg class="w-6 h-6 text-gray-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="1.5"
                  d="M21 12a9 9 0 01-9 9m9-9a9 9 0 00-9-9m9 9H3m9 9a9 9 0 01-9-9m9 9c1.657 0 3-4.03 3-9s-1.343-9-3-9m0 18c-1.657 0-3-4.03-3-9s1.343-9 3-9m-9 9a9 9 0 019-9"
                />
              </svg>
            </div>
            <p class="text-xs text-gray-500 mb-1">No digital footprint data</p>
            <p class="text-[10px] text-gray-500">Run entity analysis to generate footprint scores</p>
          </div>
        <% end %>
      <% end %>
    </div>
    """
  end
end
