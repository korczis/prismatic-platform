defmodule PrismaticWeb.DD.Cases.Components.StatusWorkflowBar do
  @moduledoc """
  Phoenix function component rendering the case workflow step
  indicator (draft → active → review → closed) with an optional
  "Advance to <next>" button.

  Reads `status` (the current case status atom). All workflow
  ordering is sourced from `PrismaticWeb.DD.Cases.Helpers.TabUtils`.

  Extracted from `PrismaticWeb.DD.CasesLiveNew` (Phase 3).
  """

  use PrismaticWeb, :html

  alias PrismaticWeb.DD.Cases.Helpers.TabUtils

  attr :status, :atom, required: true

  def status_workflow_bar(assigns) do
    current_index = TabUtils.status_index(assigns.status)
    steps = Enum.with_index(TabUtils.status_workflow())
    next = TabUtils.next_status(assigns.status)

    assigns =
      assigns
      |> assign(:current_index, current_index)
      |> assign(:steps, steps)
      |> assign(:next, next)

    ~H"""
    <div class="mb-4 sm:mb-6">
      <div class="flex items-center justify-between mb-3 sm:mb-4">
        <h3 class="text-xs sm:text-sm font-medium text-gray-400">Case Workflow</h3>
        <%= if @next do %>
          <button
            phx-click="advance_status"
            class="inline-flex items-center gap-1.5 px-2.5 sm:px-3 py-1.5 text-xs sm:text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 rounded-lg transition-colors"
          >
            <span class="hidden sm:inline">Advance to</span> {TabUtils.status_label(@next)}
            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 7l5 5m0 0l-5 5m5-5H6" />
            </svg>
          </button>
        <% end %>
      </div>
      <div class="flex items-center overflow-x-auto scrollbar-thin pb-1">
        <%= for {step, idx} <- @steps do %>
          <div class="flex items-center flex-1 last:flex-none min-w-0">
            <div class="flex flex-col items-center">
              <div class={[
                "w-6 h-6 sm:w-8 sm:h-8 rounded-full flex items-center justify-center border-2 transition-colors",
                cond do
                  idx < @current_index ->
                    "bg-green-500 border-green-500 text-white"

                  idx == @current_index ->
                    "bg-blue-500 border-blue-500 text-white"

                  true ->
                    "bg-transparent border-white/10 text-gray-500"
                end
              ]}>
                <%= if idx < @current_index do %>
                  <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2.5" d="M5 13l4 4L19 7" />
                  </svg>
                <% else %>
                  <span class="text-[10px] sm:text-xs font-bold">{idx + 1}</span>
                <% end %>
              </div>
              <span class={[
                "mt-1.5 sm:mt-2 text-[10px] sm:text-xs whitespace-nowrap",
                if(idx == @current_index,
                  do: "font-bold text-blue-400",
                  else:
                    if(idx < @current_index,
                      do: "font-medium text-green-400",
                      else: "text-gray-500"
                    )
                )
              ]}>
                {TabUtils.status_label(step)}
              </span>
            </div>
            <%= if idx < length(@steps) - 1 do %>
              <div class={[
                "flex-1 h-0.5 mx-1 sm:mx-2 mb-5 sm:mb-6",
                if(idx < @current_index,
                  do: "bg-green-500",
                  else: "bg-white/10"
                )
              ]}>
              </div>
            <% end %>
          </div>
        <% end %>
      </div>
    </div>
    """
  end
end
