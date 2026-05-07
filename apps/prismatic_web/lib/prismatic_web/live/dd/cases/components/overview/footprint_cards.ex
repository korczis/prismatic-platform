defmodule PrismaticWeb.DD.Cases.Components.Overview.FootprintCards do
  @moduledoc """
  Top-of-overview "Digital Footprint Quick Cards" — 4-card grid surfacing
  total score, platform coverage, top contributors, and analysis progress.
  Each card carries a `phx-click="show_footprint_details"` handler with a
  distinct `phx-value-focus` to open the modal at the matching tab.

  Extracted from `PrismaticWeb.DD.CasesLiveNew.overview_tab/1` (Phase 5).
  """

  use PrismaticWeb, :html

  import PrismaticWeb.DD.Cases.Helpers.Badges,
    only: [
      footprint_score_badge_class: 1,
      footprint_score_label: 1,
      platform_category_class: 1
    ]

  import PrismaticWeb.DD.Cases.Helpers.Calculations,
    only: [
      footprint_platform_count: 1,
      avg_entity_score: 1,
      calculate_footprint_progress: 2
    ]

  attr :digital_footprint_aggregate, :map, required: true
  attr :entities, :list, required: true

  def footprint_cards(assigns) do
    ~H"""
    <!-- Digital Footprint Quick Cards -->
    <div class="mb-6" x-data="{ showDetails: false }">
      <div class="flex items-center justify-between mb-4">
        <h2 class="text-lg font-semibold text-white">Digital Footprint Analysis</h2>
        <button phx-click="switch_tab" phx-value-tab="timeline" class="text-sm text-blue-400 hover:underline">
          View timeline →
        </button>
      </div>

      <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <!-- Total Score Card -->
        <div
          class="bg-gray-950 rounded-lg p-4 border border-white/5 hover:border-blue-500/20
                    cursor-pointer transition-all group"
          phx-click="show_footprint_details"
          phx-value-focus="score"
        >
          <div class="flex items-center justify-between mb-3">
            <div class="flex items-center gap-2">
              <div class="w-2 h-2 rounded-full bg-blue-400"></div>
              <span class="text-xs text-gray-400">Total Score</span>
            </div>
            <span class={[
              "px-2 py-0.5 text-[10px] font-bold rounded-full",
              footprint_score_badge_class(@digital_footprint_aggregate.total_score)
            ]}>
              {footprint_score_label(@digital_footprint_aggregate.total_score)}
            </span>
          </div>
          <div class="flex items-center gap-3">
            <div class="text-2xl font-bold text-white">
              {@digital_footprint_aggregate.total_score}/10
            </div>
            <svg
              class="w-6 h-6 text-gray-400 group-hover:text-blue-400 transition-colors"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
            </svg>
          </div>
        </div>
        
    <!-- Platform Coverage Card -->
        <div
          class="bg-gray-950 rounded-lg p-4 border border-white/5 hover:border-emerald-500/20
                    cursor-pointer transition-all group"
          phx-click="show_footprint_details"
          phx-value-focus="platforms"
        >
          <div class="flex items-center justify-between mb-3">
            <span class="text-xs text-gray-400">Platform Coverage</span>
            <span class="text-xs bg-emerald-500/10 text-emerald-400 px-2 py-0.5 rounded-full">
              {map_size(@digital_footprint_aggregate.platform_categories || %{})} types
            </span>
          </div>
          <div class="flex items-center justify-between">
            <div class="flex -space-x-1">
              <%= for {category, _count} <- Enum.take(@digital_footprint_aggregate.platform_categories || [], 4) do %>
                <div class={[
                  "w-6 h-6 rounded-full border-2 border-gray-950 flex items-center justify-center text-[8px] font-bold",
                  platform_category_class(category)
                ]}>
                  {String.upcase(String.slice(to_string(category), 0, 1))}
                </div>
              <% end %>
            </div>
            <span class="text-lg font-bold text-white">
              {footprint_platform_count(@digital_footprint_aggregate)}
            </span>
          </div>
        </div>
        
    <!-- Top Contributors Card -->
        <div
          class="bg-gray-950 rounded-lg p-4 border border-white/5 hover:border-purple-500/20
                    cursor-pointer transition-all group"
          phx-click="show_footprint_details"
          phx-value-focus="entities"
        >
          <div class="flex items-center justify-between mb-3">
            <span class="text-xs text-gray-400">Top Contributors</span>
            <span class="text-xs bg-purple-500/10 text-purple-400 px-2 py-0.5 rounded-full">
              {length(@digital_footprint_aggregate.contributing_entities || [])} entities
            </span>
          </div>
          <div class="flex items-center justify-between">
            <div class="flex -space-x-2">
              <%= for entity <- Enum.take(@digital_footprint_aggregate.contributing_entities || [], 3) do %>
                <div
                  class="w-8 h-8 rounded-full bg-purple-500/10 border-2 border-gray-950
                            flex items-center justify-center text-xs font-bold text-purple-400"
                  title={entity.name || "Entity"}
                >
                  {entity.footprint_score || 0}
                </div>
              <% end %>
            </div>
            <span class="text-sm text-gray-300">
              {avg_entity_score(@digital_footprint_aggregate.contributing_entities || [])} avg
            </span>
          </div>
        </div>
        
    <!-- Analysis Progress Card -->
        <div
          class="bg-gray-950 rounded-lg p-4 border border-white/5 hover:border-amber-500/20
                    cursor-pointer transition-all group"
          phx-click="show_footprint_details"
          phx-value-focus="progress"
        >
          <div class="flex items-center justify-between mb-3">
            <span class="text-xs text-gray-400">Analysis Progress</span>
            <span class="text-xs bg-amber-500/10 text-amber-400 px-2 py-0.5 rounded-full">
              {calculate_footprint_progress(@entities, @digital_footprint_aggregate)}% complete
            </span>
          </div>
          <div class="space-y-2">
            <div class="w-full bg-white/5 rounded-full h-2">
              <div
                class="bg-amber-500 h-2 rounded-full transition-all"
                style={"width: #{calculate_footprint_progress(@entities, @digital_footprint_aggregate)}%"}
              >
              </div>
            </div>
            <div class="flex justify-between text-xs text-gray-400">
              <span>Analyzed: {length(@digital_footprint_aggregate.contributing_entities || [])}</span>
              <span>Total: {length(@entities)}</span>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end
end
