defmodule PrismaticWeb.DD.Cases.Components.Overview.InvestigationIntelligence do
  @moduledoc """
  Sidebar "Investigation Intelligence" panel inside the overview tab.
  Surfaces the values stored in `@case_data.metadata` (the JSONB blob
  attached to a case): subject header, confidence gauge, four metric
  tiles (findings / agents / entities / relations), investigation
  depth + execution waves, and the OSINT sources badge list.

  The whole panel is gated on `is_map(@metadata) && map_size(@metadata) > 0`
  — empty/missing metadata renders nothing, preserving the parent's
  conditional render contract verbatim.

  Read-only render — no `phx-click`, no Alpine state. One attr.

  Extracted from `PrismaticWeb.DD.CasesLiveNew.overview_tab/1` (Phase 8).
  """

  use PrismaticWeb, :html

  import PrismaticWeb.DD.Cases.Helpers.Badges,
    only: [
      metadata_subject_icon: 1,
      metadata_subject_bg: 1,
      metadata_subject_label: 1,
      metadata_investigation_depth_label: 1,
      confidence_color_class: 1,
      confidence_bar_class: 1,
      confidence_label: 1,
      osint_source_class: 1,
      osint_source_dot: 1
    ]

  import PrismaticWeb.DD.Cases.Helpers.Formatting, only: [format_osint_source: 1]

  attr :metadata, :map, required: true

  def investigation_intelligence(assigns) do
    ~H"""
    <%= if is_map(@metadata) && map_size(@metadata) > 0 do %>
      <div class="bg-gray-950 rounded-lg border border-white/5 overflow-hidden">
        <!-- Subject Header -->
        <%= if @metadata["subject"] do %>
          <div class="px-5 py-4 bg-gradient-to-r from-indigo-600/10 to-blue-600/10 border-b border-white/5">
            <div class="flex items-center gap-3">
              <div class={"flex-shrink-0 w-9 h-9 flex items-center justify-center rounded-lg #{metadata_subject_bg(@metadata["subject_type"])}"}>
                <span class="text-lg">{metadata_subject_icon(@metadata["subject_type"])}</span>
              </div>
              <div class="min-w-0 flex-1">
                <div class="text-sm font-semibold text-white truncate">{@metadata["subject"]}</div>
                <div class="text-[10px] text-gray-400 uppercase tracking-wider">
                  {metadata_subject_label(@metadata["subject_type"])} Investigation
                </div>
              </div>
            </div>
          </div>
        <% end %>

        <div class="p-5 space-y-4">
          <!-- Confidence Gauge -->
          <%= if @metadata["confidence"] do %>
            <% confidence_pct = Float.round((@metadata["confidence"] || 0) * 100, 0) %>
            <div>
              <div class="flex items-center justify-between mb-2">
                <span class="text-xs font-medium text-gray-400">Confidence Level</span>
                <span class={["text-sm font-bold", confidence_color_class(confidence_pct)]}>{confidence_pct}%</span>
              </div>
              <div class="w-full bg-white/5 rounded-full h-2">
                <div
                  class={["h-2 rounded-full transition-all duration-700", confidence_bar_class(confidence_pct)]}
                  style={"width: #{confidence_pct}%"}
                >
                </div>
              </div>
              <div class="flex items-center justify-between mt-1">
                <span class="text-[10px] text-gray-500">Low</span>
                <span class={["text-[10px] font-medium", confidence_color_class(confidence_pct)]}>
                  {confidence_label(confidence_pct)}
                </span>
                <span class="text-[10px] text-gray-500">High</span>
              </div>
            </div>
          <% end %>
          
    <!-- Key Metrics Grid -->
          <div class="grid grid-cols-1 sm:grid-cols-2 gap-2">
            <%= if @metadata["findings_count"] do %>
              <div class="p-3 bg-white/5 rounded-lg border border-white/5 hover:border-blue-500/20 transition-colors group">
                <div class="text-xl font-bold text-white group-hover:text-blue-400 transition-colors">
                  {@metadata["findings_count"]}
                </div>
                <div class="text-[10px] text-gray-400 uppercase tracking-wider mt-0.5">Findings</div>
              </div>
            <% end %>
            <%= if @metadata["agents_deployed"] do %>
              <div class="p-3 bg-white/5 rounded-lg border border-white/5 hover:border-purple-500/20 transition-colors group">
                <div class="text-xl font-bold text-white group-hover:text-purple-400 transition-colors">
                  {@metadata["agents_deployed"]}
                </div>
                <div class="text-[10px] text-gray-400 uppercase tracking-wider mt-0.5">Agents</div>
              </div>
            <% end %>
            <%= if @metadata["entities_count"] do %>
              <div class="p-3 bg-white/5 rounded-lg border border-white/5 hover:border-emerald-500/20 transition-colors group">
                <div class="text-xl font-bold text-white group-hover:text-emerald-400 transition-colors">
                  {@metadata["entities_count"]}
                </div>
                <div class="text-[10px] text-gray-400 uppercase tracking-wider mt-0.5">Entities</div>
              </div>
            <% end %>
            <%= if @metadata["relationships_count"] do %>
              <div class="p-3 bg-white/5 rounded-lg border border-white/5 hover:border-yellow-500/20 transition-colors group">
                <div class="text-xl font-bold text-white group-hover:text-yellow-400 transition-colors">
                  {@metadata["relationships_count"]}
                </div>
                <div class="text-[10px] text-gray-400 uppercase tracking-wider mt-0.5">Relations</div>
              </div>
            <% end %>
          </div>
          
    <!-- Investigation Depth -->
          <%= if @metadata["investigation_level"] || @metadata["execution_waves"] do %>
            <div class="flex items-center gap-3">
              <%= if @metadata["investigation_level"] do %>
                <div class="flex-1 p-2.5 bg-white/5 rounded-lg border border-white/5">
                  <div class="flex items-center gap-2">
                    <div class="flex items-center justify-center w-7 h-7 rounded-md bg-blue-500/10">
                      <span class="text-xs font-bold text-blue-400">L{@metadata["investigation_level"]}</span>
                    </div>
                    <div>
                      <div class="text-xs font-medium text-white">
                        Level {metadata_investigation_depth_label(@metadata["investigation_level"])}
                      </div>
                      <div class="text-[10px] text-gray-500">Investigation Depth</div>
                    </div>
                  </div>
                </div>
              <% end %>
              <%= if @metadata["execution_waves"] do %>
                <div class="flex-1 p-2.5 bg-white/5 rounded-lg border border-white/5">
                  <div class="flex items-center gap-2">
                    <div class="flex items-center justify-center w-7 h-7 rounded-md bg-purple-500/10">
                      <span class="text-xs font-bold text-purple-400">{@metadata["execution_waves"]}</span>
                    </div>
                    <div>
                      <div class="text-xs font-medium text-white">{@metadata["execution_waves"]} Waves</div>
                      <div class="text-[10px] text-gray-500">Execution Rounds</div>
                    </div>
                  </div>
                </div>
              <% end %>
            </div>
          <% end %>
          
    <!-- OSINT Sources -->
          <%= if is_list(@metadata["osint_sources_used"]) && @metadata["osint_sources_used"] != [] do %>
            <div>
              <div class="flex items-center justify-between mb-2">
                <span class="text-[10px] font-medium text-gray-500 uppercase tracking-wider">OSINT Sources</span>
                <span class="px-1.5 py-0.5 text-[10px] font-medium bg-blue-500/10 text-blue-400 rounded-full">
                  {length(@metadata["osint_sources_used"])}
                </span>
              </div>
              <div class="flex flex-wrap gap-1.5">
                <%= for source <- @metadata["osint_sources_used"] do %>
                  <span class={[
                    "inline-flex items-center gap-1 px-2 py-1 text-[10px] font-medium rounded-md border transition-colors cursor-default",
                    osint_source_class(source)
                  ]}>
                    <span class={"w-1.5 h-1.5 rounded-full flex-shrink-0 " <> osint_source_dot(source)}></span>
                    {format_osint_source(source)}
                  </span>
                <% end %>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    <% end %>
    """
  end
end
