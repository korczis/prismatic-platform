defmodule PrismaticWeb.DD.Cases.Components.CaseTimeline do
  @moduledoc """
  Phoenix function component rendering the DD case timeline tab.

  Pure render. Reads only the `entries` assign (a list of maps with
  `:type`, `:label`, `:description`, `:timestamp` keys produced by
  `PrismaticWeb.DD.Cases.Queries.build_timeline/1`).

  Extracted from `PrismaticWeb.DD.CasesLiveNew` (Phase 3).
  """

  use PrismaticWeb, :html

  import PrismaticWeb.DD.Cases.Helpers.Badges,
    only: [timeline_dot_class: 1, timeline_icon_path: 1]

  attr :entries, :list, required: true

  def case_timeline(assigns) do
    ~H"""
    <%= if Enum.empty?(@entries) do %>
      <div class="p-12 text-center">
        <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
          />
        </svg>
        <h3 class="mt-4 text-lg font-medium text-white">No timeline events</h3>
        <p class="mt-2 text-sm text-gray-400 max-w-sm mx-auto">
          Timeline events will appear as the case evolves.
        </p>
      </div>
    <% else %>
      <ol class="relative border-l border-white/5 ml-2 sm:ml-3">
        <%= for entry <- @entries do %>
          <li class="mb-6 sm:mb-8 ml-4 sm:ml-6">
            <span class={[
              "absolute flex items-center justify-center w-5 h-5 sm:w-6 sm:h-6 rounded-full -left-2.5 sm:-left-3 ring-4 ring-gray-950",
              timeline_dot_class(entry.type)
            ]}>
              <svg class="w-2.5 h-2.5 sm:w-3 sm:h-3 text-white" fill="currentColor" viewBox="0 0 20 20">
                <path d={timeline_icon_path(entry.type)} />
              </svg>
            </span>
            <div class="p-3 sm:p-4 bg-gray-950 rounded-lg border border-white/5">
              <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between mb-1 gap-0.5">
                <span class="text-xs sm:text-sm font-medium text-white">
                  {entry.label}
                </span>
                <time class="text-[10px] sm:text-xs font-normal text-gray-400">
                  {entry.timestamp}
                </time>
              </div>
              <p class="text-xs sm:text-sm text-gray-400">{entry.description}</p>
            </div>
          </li>
        <% end %>
      </ol>
    <% end %>
    """
  end
end
