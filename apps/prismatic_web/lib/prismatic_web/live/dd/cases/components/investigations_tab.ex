defmodule PrismaticWeb.DD.Cases.Components.InvestigationsTab do
  @moduledoc """
  Phoenix function component rendering the case investigations tab —
  list of persisted investigation runs with their findings.

  Reads `investigations` (list of investigation maps loaded by
  `Queries.load_case_investigations/1`) and `case_id` (used for the
  "+ New Investigation" navigation link).

  Extracted from `PrismaticWeb.DD.CasesLiveNew` (Phase 3).
  """

  use PrismaticWeb, :html

  import PrismaticWeb.DD.Cases.Helpers.Badges,
    only: [investigation_status_class: 1, finding_risk_class: 1]

  import PrismaticWeb.DD.Cases.Helpers.Formatting,
    only: [format_investigation_time: 1]

  attr :investigations, :list, required: true
  attr :case_id, :string, required: true

  def investigations_tab(assigns) do
    ~H"""
    <div class="space-y-4">
      <%= if @investigations == [] do %>
        <div class="text-center py-12">
          <svg class="w-12 h-12 mx-auto text-gray-600 mb-3" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
            />
          </svg>
          <p class="text-gray-400 text-sm mb-3">No investigations yet</p>
          <.link
            navigate={~p"/hub/dd/cases/#{@case_id}/investigate"}
            class="inline-flex items-center gap-2 px-4 py-2 text-sm font-medium bg-indigo-600 text-white rounded-lg hover:bg-indigo-500 transition-colors"
          >
            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
              />
            </svg>
            Run Investigation
          </.link>
        </div>
      <% else %>
        <div class="flex items-center justify-between mb-4">
          <h3 class="text-lg font-semibold text-white">
            {length(@investigations)} Investigation(s) — Persisted Results
          </h3>
          <.link
            navigate={~p"/hub/dd/cases/#{@case_id}/investigate"}
            class="px-3 py-1.5 text-xs font-medium bg-indigo-600 text-white rounded-lg hover:bg-indigo-500"
          >
            + New Investigation
          </.link>
        </div>

        <%= for investigation <- @investigations do %>
          <div class="bg-gray-800/50 rounded-lg border border-white/10 p-4 space-y-3">
            <!-- Investigation Header -->
            <div class="flex items-center justify-between">
              <div class="flex items-center gap-3">
                <span class={[
                  "px-2 py-0.5 text-xs font-medium rounded",
                  investigation_status_class(investigation.status)
                ]}>
                  {investigation.status}
                </span>
                <span class="text-white font-medium">{investigation.target_display_name}</span>
                <span class="text-gray-500 text-xs">({investigation.target_type})</span>
              </div>
              <span class="text-gray-500 text-xs">
                {format_investigation_time(investigation.completed_at || investigation.inserted_at)}
              </span>
            </div>
            
    <!-- Investigation Stats -->
            <div class="grid grid-cols-2 sm:grid-cols-4 gap-3">
              <div>
                <div class="text-lg font-bold text-white">{investigation.total_findings}</div>
                <div class="text-xs text-gray-500">Findings</div>
              </div>
              <div>
                <div class="text-lg font-bold text-white">{investigation.sources_queried}</div>
                <div class="text-xs text-gray-500">Sources Queried</div>
              </div>
              <div>
                <div class="text-lg font-bold text-white">{length(investigation.successful_sources)}</div>
                <div class="text-xs text-gray-500">Successful</div>
              </div>
              <div>
                <div class="text-lg font-bold text-white">
                  {if investigation.duration_ms, do: "#{div(investigation.duration_ms, 1000)}s", else: "-"}
                </div>
                <div class="text-xs text-gray-500">Duration</div>
              </div>
            </div>
            
    <!-- Findings List -->
            <%= if investigation.findings != [] do %>
              <div class="mt-3 pt-3 border-t border-white/5">
                <h4 class="text-sm font-medium text-gray-300 mb-2">Findings</h4>
                <div class="space-y-1.5 max-h-64 overflow-y-auto">
                  <%= for finding <- investigation.findings do %>
                    <div class="flex items-start gap-2 p-2 bg-gray-900/50 rounded text-sm">
                      <span class={[
                        "mt-0.5 px-1.5 py-0.5 text-[10px] font-bold rounded",
                        finding_risk_class(finding.risk_level)
                      ]}>
                        {finding.risk_level}
                      </span>
                      <div class="flex-1 min-w-0">
                        <div class="text-white text-sm truncate">{finding.title}</div>
                        <%= if finding.snippet do %>
                          <div class="text-gray-500 text-xs truncate">{finding.snippet}</div>
                        <% end %>
                      </div>
                      <span class="text-gray-600 text-xs whitespace-nowrap">{finding.category}</span>
                    </div>
                  <% end %>
                </div>
              </div>
            <% end %>
          </div>
        <% end %>
      <% end %>
    </div>
    """
  end
end
