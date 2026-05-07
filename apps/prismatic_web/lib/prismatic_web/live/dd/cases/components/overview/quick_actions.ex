defmodule PrismaticWeb.DD.Cases.Components.Overview.QuickActions do
  @moduledoc """
  Sticky-sidebar "Quick Actions" panel inside the overview tab. Pure
  navigation links + tab-switch buttons + JSON export trigger. Six
  affordances total:

    1. Run OSINT Investigation — navigate to /hub/dd/cases/{case_id}/investigate
    2. Entities (N)            — phx-click="switch_tab" phx-value-tab="entities"
    3. Graph (N)               — phx-click="switch_tab" phx-value-tab="graph"
    4. Report                  — phx-click="switch_tab" phx-value-tab="readme"
    5. Timeline                — phx-click="switch_tab" phx-value-tab="timeline"
    6. Export JSON             — phx-click="export_case_json"

  Zero conditionals, zero loops, zero helper-function imports — pure
  static markup with three scalar attrs (no list passing).

  Extracted from `PrismaticWeb.DD.CasesLiveNew.overview_tab/1` (Phase 10).
  """

  use PrismaticWeb, :html

  attr :case_id, :string, required: true
  attr :entities_count, :integer, required: true
  attr :graph_count, :integer, required: true

  def quick_actions(assigns) do
    ~H"""
    <div class="bg-gray-950 rounded-lg border border-white/5 overflow-hidden">
      <div class="px-4 py-3 border-b border-white/5">
        <div class="flex items-center gap-2">
          <svg class="w-4 h-4 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 10V3L4 14h7v7l9-11h-7z" />
          </svg>
          <span class="text-xs font-semibold text-white">Quick Actions</span>
        </div>
      </div>
      <div class="p-2 space-y-0.5">
        <.link
          navigate={~p"/hub/dd/cases/#{@case_id}/investigate"}
          class="w-full flex items-center gap-2.5 px-3 py-2 text-xs text-left rounded-md bg-indigo-600/5 text-indigo-400 hover:bg-indigo-600/10 transition-colors font-medium"
        >
          <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
            />
          </svg>
          Run OSINT Investigation
        </.link>
        <button
          phx-click="switch_tab"
          phx-value-tab="entities"
          class="w-full flex items-center gap-2.5 px-3 py-2 text-xs text-left rounded-md hover:bg-white/5 text-gray-400 hover:text-gray-200 transition-colors"
        >
          <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0z"
            />
          </svg>
          Entities ({@entities_count})
        </button>
        <button
          phx-click="switch_tab"
          phx-value-tab="graph"
          class="w-full flex items-center gap-2.5 px-3 py-2 text-xs text-left rounded-md hover:bg-white/5 text-gray-400 hover:text-gray-200 transition-colors"
        >
          <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M13.828 10.172a4 4 0 00-5.656 0l-4 4a4 4 0 105.656 5.656l1.102-1.101m-.758-4.899a4 4 0 005.656 0l4-4a4 4 0 00-5.656-5.656l-1.1 1.1"
            />
          </svg>
          Graph ({@graph_count})
        </button>
        <button
          phx-click="switch_tab"
          phx-value-tab="readme"
          class="w-full flex items-center gap-2.5 px-3 py-2 text-xs text-left rounded-md hover:bg-white/5 text-gray-400 hover:text-gray-200 transition-colors"
        >
          <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
            />
          </svg>
          Report
        </button>
        <button
          phx-click="switch_tab"
          phx-value-tab="timeline"
          class="w-full flex items-center gap-2.5 px-3 py-2 text-xs text-left rounded-md hover:bg-white/5 text-gray-400 hover:text-gray-200 transition-colors"
        >
          <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
            />
          </svg>
          Timeline
        </button>
        <button
          phx-click="export_case_json"
          class="w-full flex items-center gap-2.5 px-3 py-2 text-xs text-left rounded-md hover:bg-white/5 text-gray-400 hover:text-gray-200 transition-colors"
        >
          <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M12 10v6m0 0l-3-3m3 3l3-3m2 8H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
            />
          </svg>
          Export JSON
        </button>
      </div>
    </div>
    """
  end
end
