defmodule PrismaticWeb.DD.Cases.Components.TabNav do
  @moduledoc """
  Detail-view tab navigation row — seven `<button>` tabs (Overview,
  Entities, Graph, README, AGENTS, Timeline, Investigations), each
  emitting `phx-click="switch_tab"` with a `phx-value-tab` payload.

  Pure presentation. No internal state; the active tab is passed in
  via `:active_tab` and visual selection is computed by the
  `tab_class/2` helper. Four count badges and two dot indicators are
  driven by pre-computed scalar attrs (caller passes integers and
  booleans, not the underlying lists) — matches the Phase 11
  scalar-attrs convention.

  Extracted from `PrismaticWeb.DD.CasesLiveNew.render(%{view: :detail})`
  (Phase 12 / M5M Task 3).
  """

  use PrismaticWeb, :html

  import PrismaticWeb.DD.Cases.Helpers.Badges, only: [tab_class: 2]

  attr :active_tab, :atom, required: true
  attr :entities_count, :integer, required: true
  attr :graph_count, :integer, required: true
  attr :timeline_count, :integer, required: true
  attr :investigations_count, :integer, required: true
  attr :readme_present, :boolean, required: true
  attr :agents_md_present, :boolean, required: true

  def case_tab_nav(assigns) do
    ~H"""
    <div class="mb-4 sm:mb-6 border-b border-white/10 -mx-3 px-3 sm:mx-0 sm:px-0">
      <nav class="flex gap-0.5 sm:gap-1 -mb-px overflow-x-auto scrollbar-thin pb-px" role="tablist">
        <button
          phx-click="switch_tab"
          phx-value-tab="overview"
          role="tab"
          aria-selected={@active_tab == :overview}
          class={tab_class(@active_tab, :overview)}
        >
          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M4 6a2 2 0 012-2h2a2 2 0 012 2v2a2 2 0 01-2 2H6a2 2 0 01-2-2V6zm10 0a2 2 0 012-2h2a2 2 0 012 2v2a2 2 0 01-2 2h-2a2 2 0 01-2-2V6zM4 16a2 2 0 012-2h2a2 2 0 012 2v2a2 2 0 01-2 2H6a2 2 0 01-2-2v-2zm10 0a2 2 0 012-2h2a2 2 0 012 2v2a2 2 0 01-2 2h-2a2 2 0 01-2-2v-2z"
            />
          </svg>
          Overview
        </button>
        <button
          phx-click="switch_tab"
          phx-value-tab="entities"
          role="tab"
          aria-selected={@active_tab == :entities}
          class={tab_class(@active_tab, :entities)}
        >
          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0z"
            />
          </svg>
          Entities
          <span class={[
            "ml-1.5 px-1.5 py-0.5 text-[10px] font-semibold rounded-full",
            if(@active_tab == :entities, do: "bg-blue-500/20 text-blue-300", else: "bg-white/10 text-gray-400")
          ]}>
            {@entities_count}
          </span>
        </button>
        <button
          phx-click="switch_tab"
          phx-value-tab="graph"
          role="tab"
          aria-selected={@active_tab == :graph}
          class={tab_class(@active_tab, :graph)}
        >
          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M13.828 10.172a4 4 0 00-5.656 0l-4 4a4 4 0 105.656 5.656l1.102-1.101m-.758-4.899a4 4 0 005.656 0l4-4a4 4 0 00-5.656-5.656l-1.1 1.1"
            />
          </svg>
          Graph
          <span class={[
            "ml-1.5 px-1.5 py-0.5 text-[10px] font-semibold rounded-full",
            if(@active_tab == :graph, do: "bg-blue-500/20 text-blue-300", else: "bg-white/10 text-gray-400")
          ]}>
            {@graph_count}
          </span>
        </button>
        <button
          phx-click="switch_tab"
          phx-value-tab="readme"
          role="tab"
          aria-selected={@active_tab == :readme}
          class={tab_class(@active_tab, :readme)}
        >
          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
            />
          </svg>
          README
          <%= if @readme_present do %>
            <span class="ml-1 w-2 h-2 rounded-full bg-emerald-400 inline-block"></span>
          <% end %>
        </button>
        <button
          phx-click="switch_tab"
          phx-value-tab="agents"
          role="tab"
          aria-selected={@active_tab == :agents}
          class={tab_class(@active_tab, :agents)}
        >
          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M9.75 17L9 20l-1 1h8l-1-1-.75-3M3 13h18M5 17h14a2 2 0 002-2V5a2 2 0 00-2-2H5a2 2 0 00-2 2v10a2 2 0 002 2z"
            />
          </svg>
          AGENTS
          <%= if @agents_md_present do %>
            <span class="ml-1 w-2 h-2 rounded-full bg-emerald-400 inline-block"></span>
          <% end %>
        </button>
        <button
          phx-click="switch_tab"
          phx-value-tab="timeline"
          role="tab"
          aria-selected={@active_tab == :timeline}
          class={tab_class(@active_tab, :timeline)}
        >
          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
            />
          </svg>
          Timeline
          <span class={[
            "ml-1.5 px-1.5 py-0.5 text-[10px] font-semibold rounded-full",
            if(@active_tab == :timeline, do: "bg-blue-500/20 text-blue-300", else: "bg-white/10 text-gray-400")
          ]}>
            {@timeline_count}
          </span>
        </button>
        <button
          phx-click="switch_tab"
          phx-value-tab="investigations"
          role="tab"
          aria-selected={@active_tab == :investigations}
          class={tab_class(@active_tab, :investigations)}
        >
          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
            />
          </svg>
          Investigations
          <span class={[
            "ml-1.5 px-1.5 py-0.5 text-[10px] font-semibold rounded-full",
            if(@active_tab == :investigations, do: "bg-blue-500/20 text-blue-300", else: "bg-white/10 text-gray-400")
          ]}>
            {@investigations_count}
          </span>
        </button>
      </nav>
    </div>
    """
  end
end
