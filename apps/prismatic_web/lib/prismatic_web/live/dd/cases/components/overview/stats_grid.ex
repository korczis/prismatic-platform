defmodule PrismaticWeb.DD.Cases.Components.Overview.StatsGrid do
  @moduledoc """
  4-stat overview grid: entity count, relationship count, document count,
  total identifier count. Pure presentation — no helper imports.

  Extracted from `PrismaticWeb.DD.CasesLiveNew.overview_tab/1` (Phase 5).
  """

  use PrismaticWeb, :html

  attr :entities, :list, required: true
  attr :graph, :list, required: true
  attr :documents_count, :integer, required: true
  attr :total_identifiers, :integer, required: true

  def stats_grid(assigns) do
    ~H"""
    <!-- Stats Grid -->
    <div class="grid grid-cols-2 lg:grid-cols-4 gap-2 sm:gap-4 mb-4 sm:mb-6">
      <div class="bg-gray-950 rounded-lg p-3 sm:p-4 border border-white/5">
        <div class="flex items-center gap-2 sm:gap-3">
          <div class="flex-shrink-0 w-8 h-8 sm:w-10 sm:h-10 flex items-center justify-center rounded-lg bg-purple-500/10">
            <svg class="w-4 h-4 sm:w-5 sm:h-5 text-purple-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0z"
              />
            </svg>
          </div>
          <div>
            <div class="text-lg sm:text-2xl font-bold text-white">{length(@entities)}</div>
            <div class="text-[10px] sm:text-xs text-gray-400">Entities</div>
          </div>
        </div>
      </div>
      <div class="bg-gray-950 rounded-lg p-3 sm:p-4 border border-white/5">
        <div class="flex items-center gap-2 sm:gap-3">
          <div class="flex-shrink-0 w-8 h-8 sm:w-10 sm:h-10 flex items-center justify-center rounded-lg bg-blue-500/10">
            <svg class="w-4 h-4 sm:w-5 sm:h-5 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M13.828 10.172a4 4 0 00-5.656 0l-4 4a4 4 0 105.656 5.656l1.102-1.101m-.758-4.899a4 4 0 005.656 0l4-4a4 4 0 00-5.656-5.656l-1.1 1.1"
              />
            </svg>
          </div>
          <div>
            <div class="text-lg sm:text-2xl font-bold text-white">{length(@graph)}</div>
            <div class="text-[10px] sm:text-xs text-gray-400">Relationships</div>
          </div>
        </div>
      </div>
      <div class="bg-gray-950 rounded-lg p-3 sm:p-4 border border-white/5">
        <div class="flex items-center gap-2 sm:gap-3">
          <div class="flex-shrink-0 w-8 h-8 sm:w-10 sm:h-10 flex items-center justify-center rounded-lg bg-green-500/10">
            <svg class="w-4 h-4 sm:w-5 sm:h-5 text-green-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M7 21h10a2 2 0 002-2V9.414a1 1 0 00-.293-.707l-5.414-5.414A1 1 0 0012.586 3H7a2 2 0 00-2 2v14a2 2 0 002 2z"
              />
            </svg>
          </div>
          <div>
            <div class="text-lg sm:text-2xl font-bold text-white">{@documents_count}</div>
            <div class="text-[10px] sm:text-xs text-gray-400">Documents</div>
          </div>
        </div>
      </div>
      <div class="bg-gray-950 rounded-lg p-3 sm:p-4 border border-white/5">
        <div class="flex items-center gap-2 sm:gap-3">
          <div class="flex-shrink-0 w-8 h-8 sm:w-10 sm:h-10 flex items-center justify-center rounded-lg bg-yellow-500/10">
            <svg class="w-4 h-4 sm:w-5 sm:h-5 text-yellow-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M10 6H5a2 2 0 00-2 2v9a2 2 0 002 2h14a2 2 0 002-2V8a2 2 0 00-2-2h-5m-4 0V5a2 2 0 114 0v1m-4 0a2 2 0 104 0m-5 8a2 2 0 100-4 2 2 0 000 4zm0 0c1.306 0 2.417.835 2.83 2M9 14a3.001 3.001 0 00-2.83 2M15 11h3m-3 4h2"
              />
            </svg>
          </div>
          <div>
            <div class="text-lg sm:text-2xl font-bold text-white">{@total_identifiers}</div>
            <div class="text-[10px] sm:text-xs text-gray-400">Identifiers</div>
          </div>
        </div>
      </div>
    </div>
    """
  end
end
