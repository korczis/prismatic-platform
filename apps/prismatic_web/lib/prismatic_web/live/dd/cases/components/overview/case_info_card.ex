defmodule PrismaticWeb.DD.Cases.Components.Overview.CaseInfoCard do
  @moduledoc """
  Sidebar "Case Information" card inside the overview tab — shows
  status badge, risk-level badge, case ID, created-at and updated-at
  timestamps in a definition list.

  Single attr (`:case_data`) — caller passes the whole case map
  because every row reads a different field; passing the map is
  more honest than five scalar attrs that always travel together.

  Pure display — zero conditionals, four helper calls
  (`case_status_badge/1`, `case_risk_badge/1`, `format_date/1`,
  `relative_time/1`) plus two label fns from `PrismaticDd.Case`.

  Extracted from `PrismaticWeb.DD.CasesLiveNew.overview_tab/1`
  (Phase 12 / M5M Task 2).
  """

  use PrismaticWeb, :html

  import PrismaticWeb.DD.Cases.Helpers.Badges,
    only: [case_status_badge: 1, case_risk_badge: 1]

  import PrismaticWeb.DD.Cases.Helpers.Formatting,
    only: [format_date: 1, relative_time: 1]

  alias PrismaticDd.Case

  attr :case_data, :map, required: true

  def case_info_card(assigns) do
    ~H"""
    <div class="bg-gray-950 rounded-lg p-3 sm:p-5 border border-white/5">
      <h3 class="text-sm font-semibold text-white mb-3 sm:mb-4">Case Information</h3>
      <dl class="space-y-3">
        <div class="flex items-center justify-between">
          <dt class="text-xs text-gray-400">Status</dt>
          <dd>
            <span class={case_status_badge(@case_data.status)}>{Case.status_label(@case_data.status)}</span>
          </dd>
        </div>
        <div class="flex items-center justify-between">
          <dt class="text-xs text-gray-400">Risk Level</dt>
          <dd>
            <span class={case_risk_badge(@case_data.risk_level)}>
              {Case.risk_label(@case_data.risk_level)} risk
            </span>
          </dd>
        </div>
        <div class="border-t border-white/5 pt-3">
          <dt class="text-xs text-gray-400 mb-1">Case ID</dt>
          <dd class="text-xs font-mono text-gray-300 break-all">{@case_data.id}</dd>
        </div>
        <div>
          <dt class="text-xs text-gray-400 mb-1">Created</dt>
          <dd class="text-sm text-white" title={format_date(@case_data.created_at)}>
            {relative_time(@case_data.created_at)}
            <span class="text-[10px] text-gray-500 ml-1">({format_date(@case_data.created_at)})</span>
          </dd>
        </div>
        <div>
          <dt class="text-xs text-gray-400 mb-1">Last Updated</dt>
          <dd class="text-sm text-white" title={format_date(@case_data.updated_at)}>
            {relative_time(@case_data.updated_at)}
            <span class="text-[10px] text-gray-500 ml-1">({format_date(@case_data.updated_at)})</span>
          </dd>
        </div>
      </dl>
    </div>
    """
  end
end
