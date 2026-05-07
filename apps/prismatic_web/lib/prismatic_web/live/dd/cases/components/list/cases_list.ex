defmodule PrismaticWeb.DD.Cases.Components.List.CasesList do
  @moduledoc """
  List-view cases renderer — shows the case list as a mobile-friendly
  card stack (`sm:hidden`) on small screens and a sortable desktop
  table (`hidden sm:block`) on larger screens. Both layouts iterate
  the same `@cases` list and emit the same `phx-click="delete_case"`
  events so the EventHandlers dispatcher does not need to distinguish
  the breakpoint.

  Three attrs:
    `:cases`    — list of case structs/maps with `name`, `description`,
                  `id`, `status`, `risk_level`, `entity_ids`, `updated_at`
    `:sort_by`  — :name | :status | :risk_level | :updated_at (atom)
    `:sort_dir` — :asc | :desc (atom)

  The desktop table headers are click-sortable via
  `phx-click="sort_cases"` with a `phx-value-field` payload, and they
  render an up/down chevron SVG when their column matches `@sort_by`.

  Helpers (`case_status_badge/1`, `case_risk_badge/1`, `format_date/1`,
  `PrismaticDd.Case.status_label/1`, `PrismaticDd.Case.risk_label/1`)
  are imported here AND remain in `cases_live_new.ex` because the
  detail-view header still uses the badge helpers — no parent trim.

  Extracted from `PrismaticWeb.DD.CasesLiveNew.render/1` (default list
  view; Phase 13 / M5M Task 2).
  """

  use PrismaticWeb, :html

  import PrismaticWeb.DD.Cases.Helpers.Badges,
    only: [case_status_badge: 1, case_risk_badge: 1]

  import PrismaticWeb.DD.Cases.Helpers.Formatting, only: [format_date: 1]

  alias PrismaticDd.Case

  attr :cases, :list, required: true
  attr :sort_by, :atom, required: true
  attr :sort_dir, :atom, required: true

  def cases_list(assigns) do
    ~H"""
    <div>
      <!-- Mobile Card Layout -->
      <div class="space-y-2 sm:hidden">
        <%= for c <- @cases do %>
          <.link
            navigate={~p"/hub/dd/cases/#{c.id}"}
            class="block bg-white/5 rounded-lg p-4 hover:bg-white/5 active:scale-[0.99] transition-all"
          >
            <div class="flex items-start justify-between gap-2 mb-2">
              <h3 class="font-medium text-blue-400 text-sm leading-tight break-words min-w-0">
                {c.name}
              </h3>
              <button
                phx-click="delete_case"
                phx-value-id={c.id}
                data-confirm="Delete this case?"
                class="text-indigo-400 hover:text-indigo-300 text-xs flex-shrink-0 p-1"
              >
                <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M19 7l-.867 12.142A2 2 0 0116.138 21H7.862a2 2 0 01-1.995-1.858L5 7m5 4v6m4-6v6m1-10V4a1 1 0 00-1-1h-4a1 1 0 00-1 1v3M4 7h16"
                  />
                </svg>
              </button>
            </div>
            <%= if (c.description || "") != "" do %>
              <p class="text-xs text-gray-500 mb-2 line-clamp-2">{c.description}</p>
            <% end %>
            <div class="flex items-center gap-2 flex-wrap">
              <span class={case_status_badge(c.status)}>{Case.status_label(c.status)}</span>
              <span class={case_risk_badge(c.risk_level)}>{Case.risk_label(c.risk_level)}</span>
              <span class="text-xs text-gray-500">{length(c.entity_ids)} entities</span>
              <span class="text-xs text-gray-600 ml-auto">{format_date(c.updated_at)}</span>
            </div>
          </.link>
        <% end %>
      </div>
      <!-- Desktop Table Layout -->
      <div class="hidden sm:block bg-white/5 rounded-lg shadow overflow-hidden">
        <table class="min-w-full divide-y divide-white/5">
          <thead class="bg-gray-950">
            <tr>
              <th
                class="px-4 md:px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase cursor-pointer hover:text-gray-200"
                phx-click="sort_cases"
                phx-value-field="name"
              >
                <span class="flex items-center gap-1">
                  Case
                  <%= if @sort_by == :name do %>
                    <svg class="w-3 h-3" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <%= if @sort_dir == :asc do %>
                        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 15l7-7 7 7" />
                      <% else %>
                        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7" />
                      <% end %>
                    </svg>
                  <% end %>
                </span>
              </th>
              <th class="px-4 md:px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase">Entities</th>
              <th
                class="px-4 md:px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase cursor-pointer hover:text-gray-200"
                phx-click="sort_cases"
                phx-value-field="status"
              >
                <span class="flex items-center gap-1">
                  Status
                  <%= if @sort_by == :status do %>
                    <svg class="w-3 h-3" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <%= if @sort_dir == :asc do %>
                        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 15l7-7 7 7" />
                      <% else %>
                        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7" />
                      <% end %>
                    </svg>
                  <% end %>
                </span>
              </th>
              <th
                class="px-4 md:px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase cursor-pointer hover:text-gray-200"
                phx-click="sort_cases"
                phx-value-field="risk_level"
              >
                <span class="flex items-center gap-1">
                  Risk
                  <%= if @sort_by == :risk_level do %>
                    <svg class="w-3 h-3" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <%= if @sort_dir == :asc do %>
                        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 15l7-7 7 7" />
                      <% else %>
                        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7" />
                      <% end %>
                    </svg>
                  <% end %>
                </span>
              </th>
              <th
                class="px-4 md:px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase cursor-pointer hover:text-gray-200"
                phx-click="sort_cases"
                phx-value-field="updated_at"
              >
                <span class="flex items-center gap-1">
                  Updated
                  <%= if @sort_by == :updated_at do %>
                    <svg class="w-3 h-3" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <%= if @sort_dir == :asc do %>
                        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 15l7-7 7 7" />
                      <% else %>
                        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7" />
                      <% end %>
                    </svg>
                  <% end %>
                </span>
              </th>
              <th class="px-4 md:px-6 py-3 text-right text-xs font-medium text-gray-400 uppercase">Actions</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-white/5">
            <%= for c <- @cases do %>
              <tr class="hover:bg-white/5">
                <td class="px-4 md:px-6 py-4">
                  <.link
                    navigate={~p"/hub/dd/cases/#{c.id}"}
                    class="font-medium text-blue-400 hover:underline hover:text-blue-300"
                  >
                    {c.name}
                  </.link>
                  <%= if (c.description || "") != "" do %>
                    <div class="text-xs text-gray-400 mt-1 line-clamp-1 max-w-xs" title={c.description}>
                      {c.description}
                    </div>
                  <% end %>
                </td>
                <td class="px-4 md:px-6 py-4 text-white">
                  {length(c.entity_ids)}
                </td>
                <td class="px-4 md:px-6 py-4">
                  <span class={case_status_badge(c.status)}>{Case.status_label(c.status)}</span>
                </td>
                <td class="px-4 md:px-6 py-4">
                  <span class={case_risk_badge(c.risk_level)}>{Case.risk_label(c.risk_level)}</span>
                </td>
                <td class="px-4 md:px-6 py-4 text-sm text-gray-400">
                  {format_date(c.updated_at)}
                </td>
                <td class="px-4 md:px-6 py-4 text-right">
                  <button
                    phx-click="delete_case"
                    phx-value-id={c.id}
                    data-confirm="Delete this case?"
                    class="text-indigo-400 hover:text-indigo-300 text-sm"
                  >
                    Delete
                  </button>
                </td>
              </tr>
            <% end %>
          </tbody>
        </table>
      </div>
    </div>
    """
  end
end
