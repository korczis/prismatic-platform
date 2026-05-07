defmodule PrismaticWeb.DD.Cases.Components.TabHeader do
  @moduledoc """
  Phoenix function component rendering the per-tab summary line +
  export dropdown (JSON / CSV / Markdown). Used at the top of every
  detail tab as a consistent header.

  Reads `tab` (the active tab atom) plus the assigns required by the
  matching `tab_summary/2` clause:

    * `:overview`     → `case_entities`, `case_graph`, `case_data`
    * `:entities`     → `case_entities`
    * `:graph`        → `case_graph`
    * `:readme`       → `readme`
    * `:agents`       → `agents_md`
    * `:timeline`     → `case_entities`, `timeline_entries`

  Extracted from `PrismaticWeb.DD.CasesLiveNew` (Phase 3).
  """

  use PrismaticWeb, :html

  alias Phoenix.LiveView.JS
  alias PrismaticDd.Case
  alias PrismaticDd.Graph.Relationship

  attr :tab, :atom, required: true
  attr :case_data, :map, default: nil
  attr :case_entities, :list, default: []
  attr :case_graph, :list, default: []
  attr :readme, :string, default: ""
  attr :agents_md, :string, default: ""
  attr :timeline_entries, :list, default: []

  def section_header(assigns) do
    summary = tab_summary(assigns.tab, assigns)
    assigns = assign(assigns, :summary, summary)

    ~H"""
    <div class="flex flex-col sm:flex-row sm:items-center justify-between gap-2 mb-4 sm:mb-5 pb-3 border-b border-white/5">
      <p class="text-xs sm:text-sm text-gray-500">{@summary}</p>
      <div class="relative sm:ml-4 self-end sm:self-auto" id={"export-menu-#{@tab}"}>
        <button
          type="button"
          phx-click={JS.toggle(to: "#export-dropdown-#{@tab}")}
          class="inline-flex items-center gap-1.5 px-2.5 py-1 text-xs font-medium text-gray-400 rounded-md hover:bg-white/5 hover:text-gray-300 transition-colors"
          title="Export this tab's data"
        >
          <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M4 16v1a3 3 0 003 3h10a3 3 0 003-3v-1m-4-4l-4 4m0 0l-4-4m4 4V4"
            />
          </svg>
          Export
          <svg class="w-3 h-3" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7" />
          </svg>
        </button>
        <div
          id={"export-dropdown-#{@tab}"}
          class="hidden absolute right-0 mt-1 w-36 bg-gray-900 rounded-lg shadow-xl border border-white/10 z-10 py-1"
        >
          <button
            phx-click="export_tab"
            phx-value-tab={@tab}
            phx-value-format="json"
            class="w-full text-left px-3 py-1.5 text-xs text-gray-300 hover:bg-white/5 flex items-center gap-2"
          >
            <span class="w-1.5 h-1.5 rounded-full bg-blue-400"></span> JSON
          </button>
          <button
            phx-click="export_tab"
            phx-value-tab={@tab}
            phx-value-format="csv"
            class="w-full text-left px-3 py-1.5 text-xs text-gray-300 hover:bg-white/5 flex items-center gap-2"
          >
            <span class="w-1.5 h-1.5 rounded-full bg-emerald-400"></span> CSV
          </button>
          <button
            phx-click="export_tab"
            phx-value-tab={@tab}
            phx-value-format="markdown"
            class="w-full text-left px-3 py-1.5 text-xs text-gray-300 hover:bg-white/5 flex items-center gap-2"
          >
            <span class="w-1.5 h-1.5 rounded-full bg-purple-400"></span> Markdown
          </button>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Returns a one-line summary string for the given tab. Public so
  callers (and tests) can introspect the same string the
  `section_header/1` component renders.
  """
  @spec tab_summary(atom(), map()) :: String.t()
  def tab_summary(:overview, assigns) do
    entity_count = length(assigns.case_entities)
    rel_count = length(assigns.case_graph)
    persons = Enum.count(assigns.case_entities, &(&1.type == :person))
    companies = Enum.count(assigns.case_entities, &(&1.type == :company))

    "Case \"#{assigns.case_data.name}\" — #{entity_count} entities " <>
      "(#{persons} persons, #{companies} companies), #{rel_count} relationships. " <>
      "Status: #{Case.status_label(assigns.case_data.status)}, " <>
      "Risk: #{Case.risk_label(assigns.case_data.risk_level)}."
  end

  def tab_summary(:entities, assigns) do
    entities = assigns.case_entities
    count = length(entities)

    if count == 0 do
      "No entities attached to this case."
    else
      types =
        entities
        |> Enum.group_by(& &1.type)
        |> Enum.map_join(", ", fn {type, list} -> "#{length(list)} #{type}s" end)

      "#{count} entities: #{types}."
    end
  end

  def tab_summary(:graph, assigns) do
    rels = assigns.case_graph
    count = length(rels)

    if count == 0 do
      "No relationships between case entities."
    else
      types =
        rels
        |> Enum.group_by(& &1.type)
        |> Enum.map_join(", ", fn {type, list} ->
          "#{length(list)} #{Relationship.label(type)}"
        end)

      "#{count} relationships: #{types}."
    end
  end

  def tab_summary(:readme, assigns) do
    content = assigns.readme
    word_count = content |> String.split(~r/\s+/, trim: true) |> length()
    "README.md — #{word_count} words."
  end

  def tab_summary(:agents, assigns) do
    content = assigns.agents_md
    word_count = content |> String.split(~r/\s+/, trim: true) |> length()
    "AGENTS.md — #{word_count} words."
  end

  def tab_summary(:timeline, assigns) do
    entry_count = length(Map.get(assigns, :timeline_entries, []))
    entity_count = length(assigns.case_entities)

    "Timeline — #{entry_count} events. #{entity_count} entities tracked."
  end
end
