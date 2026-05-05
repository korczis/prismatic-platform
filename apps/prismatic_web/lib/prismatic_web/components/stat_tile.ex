defmodule PrismaticWeb.Components.StatTile do
  @moduledoc """
  Shared `<.stat_tile>` component — wraps the recurring "navigable
  KPI card" pattern: a clickable tile with a label, a chevron arrow,
  and a large numeric value below.

  Used by case/DD dashboards to surface counts (cases, entities,
  relationships, persons, companies) where each tile links to a
  filtered listing.

  ## Usage

      import PrismaticWeb.Components.StatTile

      ~H\"\"\"
      <.stat_tile
        label="Cases"
        value={@stats.total_cases}
        navigate={~p"/hub/dd/cases"}
      />

      <.stat_tile
        label="Active"
        value={@stats.active_cases}
        navigate={~p"/hub/dd/cases?status=active"}
        value_color="text-green-600"
        chevron_color="green-500"
      />
      \"\"\"

  ## Doctrine (CDUP — Component Duplication Prevention)

  When you find yourself copy-pasting a navigable KPI card structure
  (link wrapper + label + chevron + big number) more than once in a
  template, this component is the single source of truth. Future
  styling/aria upgrades land here.
  """
  use Phoenix.Component

  attr :label, :string, required: true
  attr :value, :any, required: true
  attr :navigate, :string, required: true
  attr :value_color, :string, default: "text-white"
  attr :chevron_color, :string, default: "blue-500"

  @doc "Navigable KPI tile."
  def stat_tile(assigns) do
    ~H"""
    <.link
      navigate={@navigate}
      class="bg-white/[0.03] rounded-lg shadow p-3 sm:p-4 hover:shadow-lg transition-shadow cursor-pointer group block active:scale-[0.98]"
    >
      <div class="flex items-center justify-between">
        <div class="text-sm text-gray-400">{@label}</div>
        <svg
          class={"w-4 h-4 text-gray-400 group-hover:text-#{@chevron_color} transition-colors"}
          fill="none"
          stroke="currentColor"
          viewBox="0 0 24 24"
        >
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
        </svg>
      </div>
      <div class={"text-xl sm:text-2xl font-bold #{@value_color}"}>{@value}</div>
    </.link>
    """
  end
end
