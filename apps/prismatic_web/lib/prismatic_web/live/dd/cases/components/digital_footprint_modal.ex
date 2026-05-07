defmodule PrismaticWeb.DD.Cases.Components.DigitalFootprintModal do
  @moduledoc """
  Modal surfacing detailed digital-footprint analysis with 4 focus tabs:
  `score`, `platforms`, `entities`, `progress` (default fallback shows
  a "select a focus" prompt). Visibility is gated by `@show_footprint_modal`.

  Extracted from `PrismaticWeb.DD.CasesLiveNew.digital_footprint_modal/1`
  (Phase 5). Behavior preserved verbatim — same ESC handler, same
  `phx-click="hide_footprint_modal"` close affordances.
  """

  use PrismaticWeb, :html

  import PrismaticWeb.DD.Cases.Helpers.Badges,
    only: [
      footprint_score_badge_class: 1,
      footprint_score_label: 1,
      footprint_bar_class: 1,
      platform_category_class: 1
    ]

  import PrismaticWeb.DD.Cases.Helpers.Calculations, only: [calculate_footprint_progress: 2]

  attr :show_footprint_modal, :boolean, required: true
  attr :footprint_focus, :any, default: nil
  attr :digital_footprint_aggregate, :map, required: true
  attr :entities, :list, required: true
  attr :case_entities, :list, required: true

  def digital_footprint_modal(assigns) do
    ~H"""
    <%= if @show_footprint_modal do %>
      <div
        class="fixed inset-0 z-50 overflow-y-auto"
        x-data="{}"
        x-on:keydown.escape="$el.querySelector('[phx-click=hide_footprint_modal]').click()"
      >
        <div class="flex items-center justify-center min-h-screen px-4">
          <div class="fixed inset-0 bg-black bg-opacity-50" phx-click="hide_footprint_modal"></div>

          <div class="relative bg-gray-900 rounded-xl shadow-xl max-w-4xl w-full max-h-[90vh] overflow-hidden">
            <!-- Modal Header -->
            <div class="border-b border-gray-700 p-6">
              <div class="flex items-center justify-between">
                <h2 class="text-xl font-semibold text-white">Digital Footprint Analysis</h2>
                <button phx-click="hide_footprint_modal" class="text-gray-400 hover:text-white">
                  <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
                  </svg>
                </button>
              </div>
            </div>
            
    <!-- Modal Content -->
            <div class="p-6 overflow-y-auto max-h-[70vh]">
              <%= case @footprint_focus do %>
                <% "score" -> %>
                  <div class="space-y-6">
                    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
                      <!-- Score Breakdown -->
                      <div class="bg-gray-950 rounded-lg p-4">
                        <h3 class="text-lg font-medium text-white mb-4">Score Analysis</h3>
                        <div class="space-y-3">
                          <div class="flex items-center justify-between">
                            <span class="text-gray-400">Total Score</span>
                            <span class="text-white font-bold">{@digital_footprint_aggregate.total_score}/10</span>
                          </div>
                          <div class="flex items-center justify-between">
                            <span class="text-gray-400">Quality Rating</span>
                            <span class={[
                              "px-2 py-1 text-xs font-bold rounded",
                              footprint_score_badge_class(@digital_footprint_aggregate.total_score)
                            ]}>
                              {footprint_score_label(@digital_footprint_aggregate.total_score)}
                            </span>
                          </div>
                          <div class="flex items-center justify-between">
                            <span class="text-gray-400">Contributing Entities</span>
                            <span class="text-white">
                              {length(@digital_footprint_aggregate.contributing_entities || [])}
                            </span>
                          </div>
                        </div>
                      </div>
                      
    <!-- Score Visualization -->
                      <div class="bg-gray-950 rounded-lg p-4">
                        <h3 class="text-lg font-medium text-white mb-4">Score Distribution</h3>
                        <div class="space-y-3">
                          <%= for entity <- Enum.take(@digital_footprint_aggregate.contributing_entities || [], 5) do %>
                            <div class="flex items-center justify-between">
                              <span class="text-gray-400 text-sm">{entity.name || "Unknown Entity"}</span>
                              <div class="flex items-center gap-2">
                                <div class="w-16 bg-gray-700 rounded-full h-2">
                                  <div
                                    class={[
                                      "h-2 rounded-full transition-all",
                                      footprint_bar_class(entity.footprint_score || 0)
                                    ]}
                                    style={"width: #{min((entity.footprint_score || 0) * 10, 100)}%"}
                                  >
                                  </div>
                                </div>
                                <span class="text-white text-sm font-medium">{entity.footprint_score || 0}</span>
                              </div>
                            </div>
                          <% end %>
                        </div>
                      </div>
                    </div>
                  </div>
                <% "platforms" -> %>
                  <div class="space-y-6">
                    <h3 class="text-lg font-medium text-white">Platform Coverage Details</h3>
                    <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
                      <%= for {category, count} <- @digital_footprint_aggregate.platform_categories || [] do %>
                        <div class="bg-gray-950 rounded-lg p-4">
                          <div class="flex items-center gap-2 mb-2">
                            <div class={["w-4 h-4 rounded-full", platform_category_class(category)]}></div>
                            <span class="text-white font-medium capitalize">{to_string(category)}</span>
                          </div>
                          <div class="text-gray-400 text-sm">{count} platforms</div>
                        </div>
                      <% end %>
                    </div>
                  </div>
                <% "entities" -> %>
                  <div class="space-y-6">
                    <h3 class="text-lg font-medium text-white">Entity Breakdown</h3>
                    <div class="space-y-3">
                      <%= for entity <- @digital_footprint_aggregate.contributing_entities || [] do %>
                        <div class="bg-gray-950 rounded-lg p-4">
                          <div class="flex items-center justify-between mb-2">
                            <span class="text-white font-medium">{entity.name || "Unknown Entity"}</span>
                            <span class="text-gray-400 text-sm">Score: {entity.footprint_score || 0}/10</span>
                          </div>
                          <div class="flex flex-wrap gap-1">
                            <%= for platform <- (entity.platforms || []) do %>
                              <span class={["text-xs px-2 py-1 rounded", "bg-gray-700 text-gray-200"]}>
                                {to_string(platform)}
                              </span>
                            <% end %>
                          </div>
                        </div>
                      <% end %>
                    </div>
                  </div>
                <% "progress" -> %>
                  <div class="space-y-6">
                    <h3 class="text-lg font-medium text-white">Analysis Progress</h3>
                    <div class="bg-gray-950 rounded-lg p-6">
                      <div class="space-y-4">
                        <div class="flex justify-between items-center">
                          <span class="text-gray-400">Entities Analyzed</span>
                          <span class="text-white font-bold">
                            {length(@digital_footprint_aggregate.contributing_entities || [])}/{length(@case_entities)}
                          </span>
                        </div>
                        <div class="w-full bg-gray-700 rounded-full h-3">
                          <div
                            class="bg-amber-500 h-3 rounded-full transition-all"
                            style={"width: #{calculate_footprint_progress(@entities, @digital_footprint_aggregate)}%"}
                          >
                          </div>
                        </div>
                        <div class="text-center text-gray-400 text-sm">
                          {calculate_footprint_progress(@entities, @digital_footprint_aggregate)}% Complete
                        </div>
                      </div>
                    </div>
                  </div>
                <% _ -> %>
                  <div class="text-center text-gray-400">
                    <p>Select a focus area to view detailed analysis.</p>
                  </div>
              <% end %>
            </div>
          </div>
        </div>
      </div>
    <% end %>
    """
  end
end
